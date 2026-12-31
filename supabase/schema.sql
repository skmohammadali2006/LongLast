-- ============================================================================
-- LongLast — Hardened Supabase Postgres Schema & Row Level Security (RLS)
-- File: supabase/schema.sql
-- Run this entire script inside: Supabase Dashboard -> SQL Editor -> New Query
-- Safe to re-run (fully idempotent).
-- ============================================================================

-- 1. User Profiles (mirrors account identity, cosmetics, currencies & XP)
--    NOTE: `email` is strictly private to the owning user (`auth.uid() = id`).
--    NEVER add a public SELECT policy on `public.profiles`.
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text check (email is null or char_length(email) <= 254),
  username text not null default 'Forgemaster' check (char_length(username) between 1 and 24),
  avatar text not null default 'vanguard' check (char_length(avatar) between 1 and 40),
  frame_color integer not null default 1 check (frame_color between 1 and 6),
  title_badge text not null default 'Forge Knight' check (char_length(title_badge) between 1 and 32),
  bio text not null default 'Forge Challenger' check (char_length(bio) <= 80),
  level integer not null default 1 check (level between 1 and 9999),
  xp integer not null default 0 check (xp >= 0 and xp <= 100000000),
  embers integer not null default 120 check (embers >= 0 and embers <= 100000000),
  banked_gems integer not null default 0 check (banked_gems >= 0 and banked_gems <= 10000000),
  banked_coins integer not null default 0 check (banked_coins >= 0 and banked_coins <= 10000000),
  paid_embers integer not null default 0 check (paid_embers >= 0 and paid_embers <= 100000000),
  paid_gems integer not null default 0 check (paid_gems >= 0 and paid_gems <= 10000000),
  paid_coins integer not null default 0 check (paid_coins >= 0 and paid_coins <= 10000000),
  equipped_theme text not null default 'theme_plum' check (char_length(equipped_theme) <= 40),
  equipped_sword text not null default 'sword_iron' check (char_length(equipped_sword) <= 40),
  active_custom_hero_id text check (active_custom_hero_id is null or char_length(active_custom_hero_id) <= 64),
  starter_hero_id text check (starter_hero_id is null or char_length(starter_hero_id) <= 64),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. Complete Game State Snapshot (ALL local save fields for cross-device restore)
--    JSONB type & byte-size CHECK constraints prevent oversized blob DoS.
create table if not exists public.player_game_state (
  user_id uuid primary key references auth.users (id) on delete cascade,
  schema_version integer not null default 2 check (schema_version between 1 and 99),
  client_updated_at timestamptz not null default now(),
  meta jsonb not null default '{}'::jsonb check (jsonb_typeof(meta) = 'object' and octet_length(meta::text) <= 262144),
  account_snapshot jsonb not null default '{}'::jsonb check (jsonb_typeof(account_snapshot) = 'object' and octet_length(account_snapshot::text) <= 262144),
  custom_heroes jsonb not null default '[]'::jsonb check (jsonb_typeof(custom_heroes) = 'array' and octet_length(custom_heroes::text) <= 131072),
  save_slots jsonb not null default '{}'::jsonb check (jsonb_typeof(save_slots) = 'object' and octet_length(save_slots::text) <= 1048576),
  audio_prefs jsonb not null default '{}'::jsonb check (jsonb_typeof(audio_prefs) = 'object' and octet_length(audio_prefs::text) <= 16384),
  bug_reports jsonb not null default '[]'::jsonb check (jsonb_typeof(bug_reports) = 'array' and octet_length(bug_reports::text) <= 131072),
  updated_at timestamptz not null default now()
);

-- 3. Persistent Battle Report History (every battle record per user)
create table if not exists public.battle_reports (
  id text not null check (char_length(id) between 1 and 80),
  user_id uuid not null references auth.users (id) on delete cascade,
  wave integer not null default 1 check (wave between 1 and 100000),
  wave_name text check (wave_name is null or char_length(wave_name) <= 80),
  arena_id text check (arena_id is null or char_length(arena_id) <= 48),
  mode text not null default 'campaign' check (char_length(mode) <= 32),
  commander_id text check (commander_id is null or char_length(commander_id) <= 48),
  outcome text not null default 'loss' check (outcome in ('win', 'loss', 'lose', 'defeat')),
  grade text not null default 'B' check (char_length(grade) <= 4),
  total_dmg integer not null default 0 check (total_dmg >= 0 and total_dmg <= 1000000000),
  total_heal integer not null default 0 check (total_heal >= 0 and total_heal <= 1000000000),
  squad_count integer not null default 0 check (squad_count between 0 and 64),
  mvp_name text check (mvp_name is null or char_length(mvp_name) <= 48),
  duration numeric not null default 0 check (duration >= 0 and duration <= 86400),
  payload jsonb not null default '{}'::jsonb check (jsonb_typeof(payload) = 'object' and octet_length(payload::text) <= 65536),
  fought_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists idx_battle_reports_user_time
  on public.battle_reports (user_id, fought_at desc);

-- ============================================================================
-- Triggers: updated_at + immutable ownership + safe auth.users bootstrap
-- (locked search_path = public, pg_temp prevents schema-shadowing attacks!)
-- ============================================================================
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.prevent_owner_change()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if tg_table_name = 'profiles' then
    if new.id is distinct from old.id then
      raise exception 'Cannot change profile owner id';
    end if;
  elsif tg_table_name in ('player_game_state', 'battle_reports', 'custom_heroes') then
    if new.user_id is distinct from old.user_id then
      raise exception 'Cannot change row owner user_id';
    end if;
  end if;
  return new;
end;
$$;

alter table public.profiles add column if not exists updated_at timestamptz not null default now();
alter table public.player_game_state add column if not exists updated_at timestamptz not null default now();

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists trg_profiles_owner_lock on public.profiles;
create trigger trg_profiles_owner_lock
  before update on public.profiles
  for each row execute function public.prevent_owner_change();

drop trigger if exists trg_game_state_updated_at on public.player_game_state;
create trigger trg_game_state_updated_at
  before update on public.player_game_state
  for each row execute function public.set_updated_at();

drop trigger if exists trg_game_state_owner_lock on public.player_game_state;
create trigger trg_game_state_owner_lock
  before update on public.player_game_state
  for each row execute function public.prevent_owner_change();

drop trigger if exists trg_reports_owner_lock on public.battle_reports;
create trigger trg_reports_owner_lock
  before update on public.battle_reports
  for each row execute function public.prevent_owner_change();

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  safe_name text;
begin
  safe_name := left(
    regexp_replace(
      coalesce(nullif(trim(new.raw_user_meta_data ->> 'username'), ''), split_part(coalesce(new.email, 'Forgemaster'), '@', 1)),
      '[[:cntrl:]]',
      '',
      'g'
    ),
    24
  );
  if safe_name is null or char_length(safe_name) = 0 then
    safe_name := 'Forgemaster';
  end if;

  insert into public.profiles (id, email, username)
  values (new.id, new.email, safe_name)
  on conflict (id) do nothing;

  insert into public.player_game_state (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.prevent_owner_change() from public, anon, authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============================================================================
-- Strict Grants + FORCE Row Level Security (ZERO anon/public access!)
-- ============================================================================
revoke all on table public.profiles from anon, public;
revoke all on table public.player_game_state from anon, public;
revoke all on table public.battle_reports from anon, public;

grant select, delete on table public.profiles to authenticated;
grant insert (id, email, username, avatar, frame_color, title_badge, bio, level, xp, equipped_theme, equipped_sword, active_custom_hero_id, starter_hero_id) on table public.profiles to authenticated;
grant update (id, email, username, avatar, frame_color, title_badge, bio, level, xp, equipped_theme, equipped_sword, active_custom_hero_id, starter_hero_id) on table public.profiles to authenticated;
grant select, insert, update, delete on table public.player_game_state to authenticated;
grant select, insert, update, delete on table public.battle_reports to authenticated;

alter table public.profiles enable row level security;
alter table public.profiles force row level security;
alter table public.player_game_state enable row level security;
alter table public.player_game_state force row level security;
alter table public.battle_reports enable row level security;
alter table public.battle_reports force row level security;

-- profiles policies
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own" on public.profiles
  for select to authenticated using (auth.uid() = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles
  for insert to authenticated with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles
  for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

drop policy if exists "profiles_delete_own" on public.profiles;
create policy "profiles_delete_own" on public.profiles
  for delete to authenticated using (auth.uid() = id);

-- player_game_state policies
drop policy if exists "state_select_own" on public.player_game_state;
create policy "state_select_own" on public.player_game_state
  for select to authenticated using (auth.uid() = user_id);

drop policy if exists "state_insert_own" on public.player_game_state;
create policy "state_insert_own" on public.player_game_state
  for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "state_update_own" on public.player_game_state;
create policy "state_update_own" on public.player_game_state
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "state_delete_own" on public.player_game_state;
create policy "state_delete_own" on public.player_game_state
  for delete to authenticated using (auth.uid() = user_id);

-- battle_reports policies
drop policy if exists "reports_select_own" on public.battle_reports;
create policy "reports_select_own" on public.battle_reports
  for select to authenticated using (auth.uid() = user_id);

drop policy if exists "reports_insert_own" on public.battle_reports;
create policy "reports_insert_own" on public.battle_reports
  for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "reports_update_own" on public.battle_reports;
create policy "reports_update_own" on public.battle_reports
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "reports_delete_own" on public.battle_reports;
create policy "reports_delete_own" on public.battle_reports
  for delete to authenticated using (auth.uid() = user_id);

-- ============================================================================
-- 4. Immutable Purchase Receipts Ledger (In-App Currency Packs + Store Items)
--    Append-only: users can SELECT & INSERT their own receipts, NEVER alter/delete!
-- ============================================================================
create table if not exists public.purchases (
  id text not null check (char_length(id) between 1 and 96),
  user_id uuid not null references auth.users (id) on delete cascade,
  product_id text not null check (char_length(product_id) between 1 and 64),
  product_name text not null check (char_length(product_name) between 1 and 80),
  category text not null default 'currency_pack' check (category in ('currency_pack', 'character', 'sword', 'emote', 'theme', 'bundle', 'other')),
  price_label text not null default '' check (char_length(price_label) <= 32),
  embers_delta integer not null default 0 check (embers_delta between -1000000 and 10000000),
  gems_delta integer not null default 0 check (gems_delta between 0 and 1000000),
  coins_delta integer not null default 0 check (coins_delta between 0 and 1000000),
  mode text not null default 'simulated_iap' check (mode in ('simulated_iap', 'play_billing', 'app_store', 'ember_store', 'tebex_headless')),
  payload jsonb not null default '{}'::jsonb check (jsonb_typeof(payload) = 'object' and octet_length(payload::text) <= 16384),
  purchased_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists idx_purchases_user_time
  on public.purchases (user_id, purchased_at desc);

-- ============================================================================
-- 5. Permanent Normalized Inventory (Unlocked Heroes, Swords, Emotes, Themes)
--    Append-only ownership prevents losing unlocked items on state conflicts!
-- ============================================================================
create table if not exists public.player_inventory (
  user_id uuid not null references auth.users (id) on delete cascade,
  item_id text not null check (char_length(item_id) between 1 and 64),
  item_type text not null default 'other' check (item_type in ('character', 'sword', 'emote', 'theme', 'other')),
  acquired_via text not null default 'store' check (char_length(acquired_via) <= 32),
  acquired_at timestamptz not null default now(),
  primary key (user_id, item_id)
);

-- ============================================================================
-- 6. Dedicated Custom Heroes Table (queryable per user)
-- ============================================================================
create table if not exists public.custom_heroes (
  id text not null check (char_length(id) between 1 and 80),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 24),
  base_id text not null default 'vanguard' check (char_length(base_id) <= 32),
  element text not null default '' check (char_length(element) <= 24),
  trait text not null default 'loyal' check (char_length(trait) <= 24),
  payload jsonb not null default '{}'::jsonb check (jsonb_typeof(payload) = 'object' and octet_length(payload::text) <= 16384),
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

-- ============================================================================
-- 7. Dedicated Bug Reports Table (triage players' reports in Supabase Studio!)
-- ============================================================================
create table if not exists public.bug_reports (
  id text not null check (char_length(id) between 1 and 80),
  user_id uuid not null references auth.users (id) on delete cascade,
  category text not null default 'general' check (char_length(category) <= 40),
  description text not null check (char_length(description) between 1 and 1000),
  diagnostics jsonb not null default '{}'::jsonb check (jsonb_typeof(diagnostics) = 'object' and octet_length(diagnostics::text) <= 16384),
  status text not null default 'open' check (status in ('open', 'triaged', 'fixed')),
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);

alter table public.custom_heroes add column if not exists updated_at timestamptz not null default now();

drop trigger if exists trg_custom_heroes_updated_at on public.custom_heroes;
create trigger trg_custom_heroes_updated_at
  before update on public.custom_heroes
  for each row execute function public.set_updated_at();

drop trigger if exists trg_custom_heroes_owner_lock on public.custom_heroes;
create trigger trg_custom_heroes_owner_lock
  before update on public.custom_heroes
  for each row execute function public.prevent_owner_change();

-- Strict Privileges (ZERO anon access; purchases & inventory are append-only!)
revoke all on table public.purchases from anon, public;
revoke all on table public.player_inventory from anon, public;
revoke all on table public.custom_heroes from anon, public;
revoke all on table public.bug_reports from anon, public;

grant select, insert on table public.purchases to authenticated;
grant select, insert on table public.player_inventory to authenticated;
grant select, insert, update, delete on table public.custom_heroes to authenticated;
grant select, insert on table public.bug_reports to authenticated;

alter table public.purchases enable row level security;
alter table public.purchases force row level security;
alter table public.player_inventory enable row level security;
alter table public.player_inventory force row level security;
alter table public.custom_heroes enable row level security;
alter table public.custom_heroes force row level security;
alter table public.bug_reports enable row level security;
alter table public.bug_reports force row level security;

-- purchases policies (append-only: NO update/delete!)
drop policy if exists "purchases_select_own" on public.purchases;
create policy "purchases_select_own" on public.purchases
  for select to authenticated using (auth.uid() = user_id);

drop policy if exists "purchases_insert_own" on public.purchases;
create policy "purchases_insert_own" on public.purchases
  for insert to authenticated with check (auth.uid() = user_id and mode <> 'tebex_headless');

-- player_inventory policies (append-only ownership)
drop policy if exists "inventory_select_own" on public.player_inventory;
create policy "inventory_select_own" on public.player_inventory
  for select to authenticated using (auth.uid() = user_id);

drop policy if exists "inventory_insert_own" on public.player_inventory;
create policy "inventory_insert_own" on public.player_inventory
  for insert to authenticated with check (auth.uid() = user_id);

-- custom_heroes policies
drop policy if exists "heroes_select_own" on public.custom_heroes;
create policy "heroes_select_own" on public.custom_heroes
  for select to authenticated using (auth.uid() = user_id);

drop policy if exists "heroes_insert_own" on public.custom_heroes;
create policy "heroes_insert_own" on public.custom_heroes
  for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "heroes_update_own" on public.custom_heroes;
create policy "heroes_update_own" on public.custom_heroes
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "heroes_delete_own" on public.custom_heroes;
create policy "heroes_delete_own" on public.custom_heroes
  for delete to authenticated using (auth.uid() = user_id);

-- bug_reports policies (append-only for players)
drop policy if exists "bugs_select_own" on public.bug_reports;
create policy "bugs_select_own" on public.bug_reports
  for select to authenticated using (auth.uid() = user_id);

drop policy if exists "bugs_insert_own" on public.bug_reports;
create policy "bugs_insert_own" on public.bug_reports
  for insert to authenticated with check (auth.uid() = user_id);

-- ============================================================================
-- 8. Account Deletion Requests (user-submitted form, reviewed in Supabase!)
--    Append-only for players: users can INSERT & SELECT their own requests only.
--    ZERO anon access; players cannot alter or delete submitted requests.
-- ============================================================================
create table if not exists public.account_deletion_requests (
  id text not null check (char_length(id) between 1 and 96),
  user_id uuid not null references auth.users (id) on delete cascade,
  email text not null default '' check (char_length(email) <= 120),
  username text not null default '' check (char_length(username) <= 48),
  reason text not null default 'other' check (reason in ('privacy', 'switching_account', 'taking_break', 'bugs', 'other')),
  details text not null default '' check (char_length(details) <= 1000),
  status text not null default 'pending' check (status in ('pending', 'reviewing', 'completed', 'cancelled')),
  requested_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists idx_deletion_requests_status_time
  on public.account_deletion_requests (status, requested_at desc);

revoke all on table public.account_deletion_requests from anon, public;
grant select, insert on table public.account_deletion_requests to authenticated;

alter table public.account_deletion_requests enable row level security;
alter table public.account_deletion_requests force row level security;

drop policy if exists "del_req_select_own" on public.account_deletion_requests;
create policy "del_req_select_own" on public.account_deletion_requests
  for select to authenticated using (auth.uid() = user_id);

drop policy if exists "del_req_insert_own" on public.account_deletion_requests;
create policy "del_req_insert_own" on public.account_deletion_requests
  for insert to authenticated with check (auth.uid() = user_id);


-- ============================================================================
-- Tebex Headless checkout, webhook, order and wallet security
-- ============================================================================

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


-- ============================================================================
-- Wallet first-sync baseline fix
-- ============================================================================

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


-- First-sync wallet safety override.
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
  -- Without a saved baseline, accept only positive local earning deltas.
  -- This preserves server-held currency if the first sync is from a stale device.
  v_delta_embers := case when p_base_embers is null
    then greatest(0::bigint, p_local_embers::bigint - v_profile.embers::bigint)
    else p_local_embers::bigint - p_base_embers::bigint end;
  v_delta_gems := case when p_base_gems is null
    then greatest(0::bigint, p_local_gems::bigint - v_profile.banked_gems::bigint)
    else p_local_gems::bigint - p_base_gems::bigint end;
  v_delta_coins := case when p_base_coins is null
    then greatest(0::bigint, p_local_coins::bigint - v_profile.banked_coins::bigint)
    else p_local_coins::bigint - p_base_coins::bigint end;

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


revoke all on function private.merge_game_wallet_snapshot_internal(uuid,integer,integer,integer,integer,integer,integer) from public, anon;
grant execute on function private.merge_game_wallet_snapshot_internal(uuid,integer,integer,integer,integer,integer,integer) to authenticated;


-- Latest purchase history retention behavior.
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
