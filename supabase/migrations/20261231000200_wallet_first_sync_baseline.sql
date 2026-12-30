-- Preserve the configured starter wallet on first cloud sync without
-- allowing a client to increase the server-owned paid-currency counters.

create or replace function private.merge_game_wallet_snapshot_internal(
  p_user_id uuid,
  p_local_embers integer,
  p_local_gems integer,
  p_local_coins integer,
  p_base_embers integer,
  p_base_gems integer,
  p_base_coins integer
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_profile public.profiles%rowtype;
  v_embers bigint;
  v_gems bigint;
  v_coins bigint;
  v_paid_embers bigint;
  v_paid_gems bigint;
  v_paid_coins bigint;
  v_delta_embers bigint;
  v_delta_gems bigint;
  v_delta_coins bigint;
  v_spend bigint;
  v_earned bigint;
begin
  if auth.uid() is null or auth.uid() <> p_user_id then
    raise exception 'Not authorized to merge this wallet' using errcode = '42501';
  end if;

  if p_local_embers is null or p_local_gems is null or p_local_coins is null
     or p_local_embers < 0 or p_local_gems < 0 or p_local_coins < 0
     or (p_base_embers is not null and p_base_embers < 0)
     or (p_base_gems is not null and p_base_gems < 0)
     or (p_base_coins is not null and p_base_coins < 0) then
    raise exception 'Invalid wallet snapshot' using errcode = '22023';
  end if;

  select * into v_profile
  from public.profiles
  where id = p_user_id
  for update;

  if not found then
    raise exception 'Player profile is not ready' using errcode = 'P0002';
  end if;

  -- On the first sync, use the current cloud profile as the baseline.
  -- Positive local deltas become ordinary earned currency, never paid_*.
  -- Negative deltas represent in-game spend, earned balance first, then paid.
  v_delta_embers := p_local_embers::bigint - coalesce(p_base_embers, v_profile.embers)::bigint;
  v_delta_gems := p_local_gems::bigint - coalesce(p_base_gems, v_profile.banked_gems)::bigint;
  v_delta_coins := p_local_coins::bigint - coalesce(p_base_coins, v_profile.banked_coins)::bigint;

  v_embers := v_profile.embers::bigint + v_delta_embers;
  v_gems := v_profile.banked_gems::bigint + v_delta_gems;
  v_coins := v_profile.banked_coins::bigint + v_delta_coins;

  v_paid_embers := v_profile.paid_embers::bigint;
  v_paid_gems := v_profile.paid_gems::bigint;
  v_paid_coins := v_profile.paid_coins::bigint;

  if v_delta_embers < 0 then
    v_spend := -v_delta_embers;
    v_earned := greatest(0::bigint, v_profile.embers::bigint - v_profile.paid_embers::bigint);
    v_paid_embers := greatest(0::bigint, v_paid_embers - greatest(0::bigint, v_spend - v_earned));
  end if;
  if v_delta_gems < 0 then
    v_spend := -v_delta_gems;
    v_earned := greatest(0::bigint, v_profile.banked_gems::bigint - v_profile.paid_gems::bigint);
    v_paid_gems := greatest(0::bigint, v_paid_gems - greatest(0::bigint, v_spend - v_earned));
  end if;
  if v_delta_coins < 0 then
    v_spend := -v_delta_coins;
    v_earned := greatest(0::bigint, v_profile.banked_coins::bigint - v_profile.paid_coins::bigint);
    v_paid_coins := greatest(0::bigint, v_paid_coins - greatest(0::bigint, v_spend - v_earned));
  end if;

  v_embers := least(100000000::bigint, greatest(0::bigint, v_embers));
  v_gems := least(10000000::bigint, greatest(0::bigint, v_gems));
  v_coins := least(10000000::bigint, greatest(0::bigint, v_coins));

  update public.profiles
  set embers = v_embers::integer,
      banked_gems = v_gems::integer,
      banked_coins = v_coins::integer,
      paid_embers = least(v_paid_embers, v_embers)::integer,
      paid_gems = least(v_paid_gems, v_gems)::integer,
      paid_coins = least(v_paid_coins, v_coins)::integer
  where id = p_user_id;

  update public.player_game_state
  set account_snapshot = coalesce(account_snapshot, '{}'::jsonb)
        || jsonb_build_object(
          'embers', v_embers,
          'bankedGems', v_gems,
          'bankedCoins', v_coins
        ),
      client_updated_at = now()
  where user_id = p_user_id;

  return jsonb_build_object(
    'embers', v_embers,
    'banked_gems', v_gems,
    'banked_coins', v_coins
  );
end;
$function$;

create or replace function public.merge_game_wallet_snapshot(
  p_user_id uuid,
  p_local_embers integer,
  p_local_gems integer,
  p_local_coins integer,
  p_base_embers integer default null,
  p_base_gems integer default null,
  p_base_coins integer default null
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $function$
begin
  if auth.uid() is null or auth.uid() <> p_user_id then
    raise exception 'Not authorized to merge this wallet' using errcode = '42501';
  end if;
  return private.merge_game_wallet_snapshot_internal(
    p_user_id,
    p_local_embers,
    p_local_gems,
    p_local_coins,
    p_base_embers,
    p_base_gems,
    p_base_coins
  );
end;
$function$;

revoke all on function private.merge_game_wallet_snapshot_internal(uuid,integer,integer,integer,integer,integer,integer) from public, anon;
grant execute on function private.merge_game_wallet_snapshot_internal(uuid,integer,integer,integer,integer,integer,integer) to authenticated;

revoke all on function public.merge_game_wallet_snapshot(uuid,integer,integer,integer,integer,integer,integer) from public, anon;
grant execute on function public.merge_game_wallet_snapshot(uuid,integer,integer,integer,integer,integer,integer) to authenticated;
