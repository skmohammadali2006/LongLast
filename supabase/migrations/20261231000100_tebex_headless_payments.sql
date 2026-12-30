-- LongLast Tebex Headless payments and paid-wallet security.
-- Idempotent bootstrap migration. All currency credits originate from the verified webhook.

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

alter table public.profiles
  add column if not exists paid_embers integer not null default 0,
  add column if not exists paid_gems integer not null default 0,
  add column if not exists paid_coins integer not null default 0;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'profiles_paid_embers_check' and conrelid = 'public.profiles'::regclass) then
    alter table public.profiles add constraint profiles_paid_embers_check check (paid_embers >= 0 and paid_embers <= 100000000);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'profiles_paid_gems_check' and conrelid = 'public.profiles'::regclass) then
    alter table public.profiles add constraint profiles_paid_gems_check check (paid_gems >= 0 and paid_gems <= 10000000);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'profiles_paid_coins_check' and conrelid = 'public.profiles'::regclass) then
    alter table public.profiles add constraint profiles_paid_coins_check check (paid_coins >= 0 and paid_coins <= 10000000);
  end if;
end $$;

-- Authenticated clients can edit profile attributes, but not wallet balances.
revoke insert, update on table public.profiles from authenticated;
grant insert (
  id, email, username, avatar, frame_color, title_badge, bio, level, xp,
  equipped_theme, equipped_sword, active_custom_hero_id, starter_hero_id
) on table public.profiles to authenticated;
grant update (
  id, email, username, avatar, frame_color, title_badge, bio, level, xp,
  equipped_theme, equipped_sword, active_custom_hero_id, starter_hero_id
) on table public.profiles to authenticated;

alter table public.purchases drop constraint if exists purchases_mode_check;
alter table public.purchases add constraint purchases_mode_check
  check (mode in ('simulated_iap','play_billing','app_store','ember_store','tebex_headless'));

drop policy if exists "purchases_insert_own" on public.purchases;
create policy "purchases_insert_own" on public.purchases
  for insert to authenticated
  with check ((select auth.uid()) = user_id and mode <> 'tebex_headless');

create table if not exists public.tebex_package_mappings (
  package_id text primary key check (char_length(package_id) between 1 and 32),
  product_id text not null check (char_length(product_id) between 1 and 64),
  product_name text not null check (char_length(product_name) between 1 and 80),
  category text not null default 'currency_pack'
    check (category in ('currency_pack','character','sword','emote','theme','bundle','other')),
  price_label text not null default '' check (char_length(price_label) <= 32),
  embers_delta integer not null default 0 check (embers_delta between 0 and 10000000),
  gems_delta integer not null default 0 check (gems_delta between 0 and 1000000),
  coins_delta integer not null default 0 check (coins_delta between 0 and 1000000),
  inventory_item_id text,
  inventory_item_type text,
  active boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.tebex_package_mappings alter column active set default false;

create unique index if not exists tebex_package_mappings_product_id_uidx
  on public.tebex_package_mappings(product_id);
create index if not exists tebex_package_mappings_active_idx
  on public.tebex_package_mappings(active, package_id);

create table if not exists public.tebex_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_request_id uuid not null,
  product_id text not null check (char_length(product_id) between 1 and 64),
  product_name text not null check (char_length(product_name) between 1 and 80),
  package_id text not null check (char_length(package_id) between 1 and 32),
  category text not null check (category in ('currency_pack','bundle')),
  expected_amount numeric(12,2) not null check (expected_amount > 0 and expected_amount <= 10000),
  expected_currency text not null check (expected_currency ~ '^[A-Z]{3}$'),
  embers_delta integer not null default 0 check (embers_delta between 0 and 10000000),
  gems_delta integer not null default 0 check (gems_delta between 0 and 1000000),
  coins_delta integer not null default 0 check (coins_delta between 0 and 1000000),
  basket_ident text unique,
  checkout_url text,
  transaction_id text unique,
  status text not null default 'pending'
    check (status in ('pending','checkout_created','fulfilled','failed','cancelled','refunded','disputed','review')),
  processing_error text check (processing_error is null or char_length(processing_error) <= 500),
  checkout_created_at timestamptz,
  paid_at timestamptz,
  fulfilled_at timestamptz,
  refunded_at timestamptz,
  payload jsonb not null default '{}'::jsonb
    check (jsonb_typeof(payload) = 'object' and octet_length(payload::text) <= 16384),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(user_id, client_request_id)
);

create index if not exists idx_tebex_orders_user_created
  on public.tebex_orders(user_id, created_at desc);
create index if not exists idx_tebex_orders_status_created
  on public.tebex_orders(status, created_at desc);

create table if not exists public.tebex_webhook_events (
  event_id text primary key check (char_length(event_id) between 1 and 96),
  event_type text not null check (char_length(event_type) between 1 and 80),
  transaction_id text,
  event_date timestamptz,
  player_username text,
  products jsonb not null default '[]'::jsonb
    check (jsonb_typeof(products) = 'array' and octet_length(products::text) <= 65536),
  processing_status text not null default 'received'
    check (processing_status in ('received','pending_mapping','processed','ignored','failed')),
  processing_error text,
  received_at timestamptz not null default now(),
  processed_at timestamptz
);

alter table public.tebex_webhook_events
  add column if not exists order_id uuid;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'tebex_webhook_events_order_id_fkey'
      and conrelid = 'public.tebex_webhook_events'::regclass
  ) then
    alter table public.tebex_webhook_events
      add constraint tebex_webhook_events_order_id_fkey
      foreign key (order_id) references public.tebex_orders(id) on delete set null;
  end if;
end $$;

create index if not exists idx_tebex_events_status_received
  on public.tebex_webhook_events(processing_status, received_at desc);
create index if not exists idx_tebex_events_transaction
  on public.tebex_webhook_events(transaction_id);

alter table public.tebex_package_mappings enable row level security;
alter table public.tebex_package_mappings force row level security;
alter table public.tebex_orders enable row level security;
alter table public.tebex_orders force row level security;
alter table public.tebex_webhook_events enable row level security;
alter table public.tebex_webhook_events force row level security;

revoke all on table public.tebex_package_mappings from anon, authenticated, public;
revoke all on table public.tebex_orders from anon, authenticated, public;
revoke all on table public.tebex_webhook_events from anon, authenticated, public;
grant all on table public.tebex_package_mappings to service_role;
grant select on table public.tebex_orders to authenticated;
grant all on table public.tebex_orders to service_role;
grant all on table public.tebex_webhook_events to service_role;

drop policy if exists tebex_package_mappings_service_role_only on public.tebex_package_mappings;
create policy tebex_package_mappings_service_role_only
  on public.tebex_package_mappings for all to service_role
  using (true) with check (true);

drop policy if exists tebex_orders_select_own on public.tebex_orders;
create policy tebex_orders_select_own
  on public.tebex_orders for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists tebex_orders_service_role_all on public.tebex_orders;
create policy tebex_orders_service_role_all
  on public.tebex_orders for all to service_role
  using (true) with check (true);

drop policy if exists tebex_events_service_role_only on public.tebex_webhook_events;
create policy tebex_events_service_role_only
  on public.tebex_webhook_events for all to service_role
  using (true) with check (true);

-- Package IDs from the LongLast Tebex webstore. They remain inactive until tested.
insert into public.tebex_package_mappings
  (package_id, product_id, product_name, category, price_label, embers_delta, gems_delta, coins_delta, active)
values
  ('7929909','pack_emb_s','Spark Pouch','currency_pack','$0.99',150,0,0,false),
  ('7929910','pack_emb_m','Blaze Chest','currency_pack','$2.99',550,0,0,false),
  ('7929928','pack_emb_l','Inferno Vault','currency_pack','$9.99',2200,0,0,false),
  ('7929930','pack_gem_s','Gem Satchel','currency_pack','$0.99',0,8,0,false),
  ('7929933','pack_gem_l','Starlight Coffer','currency_pack','$4.99',0,50,0,false),
  ('7929934','pack_coin_s','Valor Purse','currency_pack','$0.99',0,0,12,false),
  ('7929935','pack_coin_l','Warlord Treasury','currency_pack','$4.99',0,0,75,false),
  ('7929936','pack_royal','Royal Forge Box','bundle','$6.99',900,25,35,false)
on conflict (package_id) do nothing;

CREATE OR REPLACE FUNCTION private.merge_game_wallet_snapshot_internal(p_user_id uuid, p_local_embers integer, p_local_gems integer, p_local_coins integer, p_base_embers integer, p_base_gems integer, p_base_coins integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
     or p_base_embers is null or p_base_gems is null or p_base_coins is null
     or p_local_embers < 0 or p_local_gems < 0 or p_local_coins < 0
     or p_base_embers < 0 or p_base_gems < 0 or p_base_coins < 0 then
    raise exception 'Invalid wallet snapshot' using errcode = '22023';
  end if;

  select * into v_profile
  from public.profiles
  where id = p_user_id
  for update;

  if not found then
    raise exception 'Player profile is not ready' using errcode = 'P0002';
  end if;

  -- Positive client deltas become ordinary earned currency. They never raise
  -- the server-owned paid_* counters. Negative deltas represent in-game spend,
  -- consuming earned balance first and paid balance only when necessary.
  v_delta_embers := p_local_embers::bigint - p_base_embers::bigint;
  v_delta_gems := p_local_gems::bigint - p_base_gems::bigint;
  v_delta_coins := p_local_coins::bigint - p_base_coins::bigint;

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


CREATE OR REPLACE FUNCTION public.merge_game_wallet_snapshot(p_user_id uuid, p_local_embers integer, p_local_gems integer, p_local_coins integer, p_base_embers integer DEFAULT NULL::integer, p_base_gems integer DEFAULT NULL::integer, p_base_coins integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if auth.uid() is null or auth.uid() <> p_user_id then
    raise exception 'Not authorized to merge this wallet' using errcode = '42501';
  end if;
  return private.merge_game_wallet_snapshot_internal(
    p_user_id,
    p_local_embers,
    p_local_gems,
    p_local_coins,
    coalesce(p_base_embers, p_local_embers),
    coalesce(p_base_gems, p_local_gems),
    coalesce(p_base_coins, p_local_coins)
  );
end;
$function$;


CREATE OR REPLACE FUNCTION public.fulfill_tebex_order(p_order_id uuid, p_transaction_id text, p_webhook_event_id text, p_paid_amount numeric, p_currency text, p_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_order public.tebex_orders%rowtype;
  v_profile public.profiles%rowtype;
  v_purchase_payload jsonb;
  v_history jsonb;
  v_purchase_id text;
  v_new_embers integer;
  v_new_gems integer;
  v_new_coins integer;
  v_new_paid_embers integer;
  v_new_paid_gems integer;
  v_new_paid_coins integer;
begin
  if p_order_id is null
     or p_transaction_id is null
     or char_length(p_transaction_id) < 1
     or char_length(p_transaction_id) > 96
     or p_webhook_event_id is null
     or char_length(p_webhook_event_id) > 96 then
    raise exception 'Invalid Tebex fulfillment identifiers' using errcode = '22023';
  end if;

  select * into v_order
  from public.tebex_orders
  where id = p_order_id
  for update;

  if not found then
    raise exception 'Tebex order not found' using errcode = 'P0002';
  end if;

  if v_order.status = 'fulfilled' then
    update public.tebex_webhook_events
      set processing_status = 'processed',
          processing_error = null,
          order_id = p_order_id,
          processed_at = coalesce(processed_at, now())
    where event_id = p_webhook_event_id;

    select * into v_profile from public.profiles where id = v_order.user_id;
    return jsonb_build_object(
      'ok', true, 'already_fulfilled', true,
      'embers', v_profile.embers,
      'banked_gems', v_profile.banked_gems,
      'banked_coins', v_profile.banked_coins
    );
  end if;

  if v_order.status <> 'checkout_created' then
    raise exception 'Tebex order is not awaiting payment' using errcode = '55000';
  end if;

  if exists (
    select 1 from public.tebex_orders
    where transaction_id = p_transaction_id and id <> p_order_id
  ) then
    raise exception 'Tebex transaction is already attached to another order' using errcode = '23505';
  end if;

  if upper(coalesce(p_currency, '')) <> v_order.expected_currency
     or p_paid_amount is null
     or p_paid_amount + 0.0001 < v_order.expected_amount then
    raise exception 'Tebex payment amount or currency does not match the order' using errcode = '22023';
  end if;

  select * into v_profile
  from public.profiles
  where id = v_order.user_id
  for update;

  if not found then
    raise exception 'Player profile is not ready for fulfillment' using errcode = 'P0002';
  end if;

  v_new_embers := v_profile.embers + v_order.embers_delta;
  v_new_gems := v_profile.banked_gems + v_order.gems_delta;
  v_new_coins := v_profile.banked_coins + v_order.coins_delta;
  v_new_paid_embers := v_profile.paid_embers + v_order.embers_delta;
  v_new_paid_gems := v_profile.paid_gems + v_order.gems_delta;
  v_new_paid_coins := v_profile.paid_coins + v_order.coins_delta;

  if v_new_embers > 100000000 or v_new_gems > 10000000 or v_new_coins > 10000000
     or v_new_paid_embers > 100000000 or v_new_paid_gems > 10000000 or v_new_paid_coins > 10000000 then
    raise exception 'Player wallet limit would be exceeded' using errcode = '22003';
  end if;

  v_purchase_id := p_transaction_id;
  v_purchase_payload := jsonb_build_object(
    'receiptId', v_purchase_id, 'id', v_order.product_id,
    'productId', v_order.product_id, 'name', v_order.product_name,
    'category', v_order.category,
    'price', v_order.expected_currency || ' ' || to_char(v_order.expected_amount, 'FM999999990.00'),
    'at', now(), 'embers', v_order.embers_delta,
    'gems', v_order.gems_delta, 'coins', v_order.coins_delta,
    'mode', 'tebex_headless', 'tebexTransactionId', p_transaction_id
  );

  update public.profiles
  set embers = v_new_embers,
      banked_gems = v_new_gems,
      banked_coins = v_new_coins,
      paid_embers = v_new_paid_embers,
      paid_gems = v_new_paid_gems,
      paid_coins = v_new_paid_coins
  where id = v_order.user_id;

  insert into public.purchases (
    id, user_id, product_id, product_name, category, price_label,
    embers_delta, gems_delta, coins_delta, mode, payload, purchased_at
  ) values (
    v_purchase_id, v_order.user_id, v_order.product_id, v_order.product_name,
    v_order.category, '$' || to_char(v_order.expected_amount, 'FM999999990.00'),
    v_order.embers_delta, v_order.gems_delta, v_order.coins_delta,
    'tebex_headless',
    v_purchase_payload || jsonb_build_object(
      'tebexTransactionId', p_transaction_id,
      'tebexWebhookEventId', p_webhook_event_id,
      'payment', coalesce(p_payload, '{}'::jsonb)
    ),
    now()
  );

  select coalesce(jsonb_agg(x.value order by x.ordinality), '[]'::jsonb)
  into v_history
  from (
    select value, ordinality
    from jsonb_array_elements(
      case
        when jsonb_typeof(coalesce(
          (select account_snapshot->'purchaseHistory'
           from public.player_game_state where user_id = v_order.user_id),
          '[]'::jsonb
        )) = 'array'
        then coalesce(
          (select account_snapshot->'purchaseHistory'
           from public.player_game_state where user_id = v_order.user_id),
          '[]'::jsonb
        )
        else '[]'::jsonb
      end
    ) with ordinality
    order by ordinality desc
    limit 99
  ) as x;

  v_history := v_history || jsonb_build_array(v_purchase_payload);

  insert into public.player_game_state (user_id, account_snapshot, client_updated_at)
  values (
    v_order.user_id,
    jsonb_build_object(
      'embers', v_new_embers, 'bankedGems', v_new_gems,
      'bankedCoins', v_new_coins, 'purchaseHistory', v_history
    ),
    now()
  )
  on conflict (user_id) do update
  set account_snapshot = coalesce(public.player_game_state.account_snapshot, '{}'::jsonb)
        || jsonb_build_object(
          'embers', v_new_embers, 'bankedGems', v_new_gems,
          'bankedCoins', v_new_coins, 'purchaseHistory', v_history
        ),
      client_updated_at = now();

  update public.tebex_orders
  set status = 'fulfilled',
      transaction_id = p_transaction_id,
      paid_at = coalesce(paid_at, now()),
      fulfilled_at = now(),
      processing_error = null,
      payload = coalesce(p_payload, '{}'::jsonb)
  where id = p_order_id;

  update public.tebex_webhook_events
  set processing_status = 'processed',
      processing_error = null,
      order_id = p_order_id,
      processed_at = now()
  where event_id = p_webhook_event_id;

  return jsonb_build_object(
    'ok', true, 'already_fulfilled', false,
    'embers', v_new_embers, 'banked_gems', v_new_gems,
    'banked_coins', v_new_coins
  );
end;
$function$;


revoke all on function private.merge_game_wallet_snapshot_internal(uuid,integer,integer,integer,integer,integer,integer) from public, anon;
grant execute on function private.merge_game_wallet_snapshot_internal(uuid,integer,integer,integer,integer,integer,integer) to authenticated;

revoke all on function public.merge_game_wallet_snapshot(uuid,integer,integer,integer,integer,integer,integer) from public, anon;
grant execute on function public.merge_game_wallet_snapshot(uuid,integer,integer,integer,integer,integer,integer) to authenticated;

revoke all on function public.fulfill_tebex_order(uuid,text,text,numeric,text,jsonb) from public, anon, authenticated;
grant execute on function public.fulfill_tebex_order(uuid,text,text,numeric,text,jsonb) to service_role;
