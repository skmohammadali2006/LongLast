-- Keep the most recent 99 in-game purchase receipts when appending a Tebex receipt.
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
    order by ordinality asc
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
$function$
;

revoke all on function public.fulfill_tebex_order(uuid,text,text,numeric,text,jsonb) from public, anon, authenticated;
grant execute on function public.fulfill_tebex_order(uuid,text,text,numeric,text,jsonb) to service_role;
