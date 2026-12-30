-- ============================================================================
-- LongLast — Supabase Postgres Schema & Row Level Security (RLS) Migration
-- Run this entire script inside: Supabase Dashboard -> SQL Editor -> New Query
-- ============================================================================

-- 1. User Profiles (mirrors account identity, cosmetics, currencies & XP)
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text,
  username text not null default 'Forgemaster',
  avatar text not null default 'vanguard',
  frame_color integer not null default 1,
  title_badge text not null default 'Forge Knight',
  bio text not null default 'Forge Challenger',
  level integer not null default 1,
  xp integer not null default 0,
  embers integer not null default 120,
  banked_gems integer not null default 0,
  banked_coins integer not null default 0,
  equipped_theme text not null default 'theme_plum',
  equipped_sword text not null default 'sword_iron',
  active_custom_hero_id text,
  starter_hero_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. Complete Game State Snapshot (EVERY local save field synced for cross-device restore!)
-- Stores: meta (unlocks, achievements, discoveries, bandages, settings, stats),
--         account_snapshot (ownedItems, purchaseHistory, prefs, full profile mirror),
--         custom_heroes, save_slots (active run + slots 1..3),
--         audio_prefs, bug_reports
create table if not exists public.player_game_state (
  user_id uuid primary key references auth.users (id) on delete cascade,
  schema_version integer not null default 2,
  client_updated_at timestamptz not null default now(),
  meta jsonb not null default '{}'::jsonb,
  account_snapshot jsonb not null default '{}'::jsonb,
  custom_heroes jsonb not null default '[]'::jsonb,
  save_slots jsonb not null default '{}'::jsonb,
  audio_prefs jsonb not null default '{}'::jsonb,
  bug_reports jsonb not null default '[]'::jsonb,
  updated_at timestamptz not null default now()
);

-- 3. Persistent Battle Report History (every single battle record synced per user!)
create table if not exists public.battle_reports (
  id text not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  wave integer not null default 1,
  wave_name text,
  arena_id text,
  mode text not null default 'campaign',
  commander_id text,
  outcome text not null default 'loss',
  grade text not null default 'B',
  total_dmg integer not null default 0,
  total_heal integer not null default 0,
  squad_count integer not null default 0,
  mvp_name text,
  duration numeric not null default 0,
  payload jsonb not null default '{}'::jsonb,
  fought_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists idx_battle_reports_user_time
  on public.battle_reports (user_id, fought_at desc);

-- ============================================================================
-- Automatic updated_at Trigger
-- ============================================================================
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists trg_game_state_updated_at on public.player_game_state;
create trigger trg_game_state_updated_at
  before update on public.player_game_state
  for each row execute function public.set_updated_at();

-- ============================================================================
-- Auto-create profile & empty game state row on new auth.users Sign Up
-- ============================================================================
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email, username)
  values (
    new.id,
    new.email,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'username'), ''), split_part(coalesce(new.email, 'Forgemaster'), '@', 1))
  )
  on conflict (id) do nothing;

  insert into public.player_game_state (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============================================================================
-- Strict Row Level Security (users can ONLY read/write their own rows!)
-- ============================================================================
alter table public.profiles enable row level security;
alter table public.player_game_state enable row level security;
alter table public.battle_reports enable row level security;

-- profiles policies
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own" on public.profiles
  for select using (auth.uid() = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles
  for insert with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles
  for update using (auth.uid() = id) with check (auth.uid() = id);

-- player_game_state policies
drop policy if exists "state_select_own" on public.player_game_state;
create policy "state_select_own" on public.player_game_state
  for select using (auth.uid() = user_id);

drop policy if exists "state_insert_own" on public.player_game_state;
create policy "state_insert_own" on public.player_game_state
  for insert with check (auth.uid() = user_id);

drop policy if exists "state_update_own" on public.player_game_state;
create policy "state_update_own" on public.player_game_state
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "state_delete_own" on public.player_game_state;
create policy "state_delete_own" on public.player_game_state
  for delete using (auth.uid() = user_id);

-- battle_reports policies
drop policy if exists "reports_select_own" on public.battle_reports;
create policy "reports_select_own" on public.battle_reports
  for select using (auth.uid() = user_id);

drop policy if exists "reports_insert_own" on public.battle_reports;
create policy "reports_insert_own" on public.battle_reports
  for insert with check (auth.uid() = user_id);

drop policy if exists "reports_update_own" on public.battle_reports;
create policy "reports_update_own" on public.battle_reports
  for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "reports_delete_own" on public.battle_reports;
create policy "reports_delete_own" on public.battle_reports
  for delete using (auth.uid() = user_id);
