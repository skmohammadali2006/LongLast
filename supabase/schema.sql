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
  if tg_table_name = 'profiles' and new.id is distinct from old.id then
    raise exception 'Cannot change profile owner id';
  elsif tg_table_name in ('player_game_state', 'battle_reports') and new.user_id is distinct from old.user_id then
    raise exception 'Cannot change row owner user_id';
  end if;
  return new;
end;
$$;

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

grant select, insert, update, delete on table public.profiles to authenticated;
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
  mode text not null default 'simulated_iap' check (mode in ('simulated_iap', 'play_billing', 'app_store', 'ember_store')),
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
  for insert to authenticated with check (auth.uid() = user_id);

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
