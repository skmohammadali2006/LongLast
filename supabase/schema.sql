-- ============================================================================
-- LongLast — Hardened Supabase Postgres Schema & Row Level Security (RLS)
-- Run this entire script inside: Supabase Dashboard -> SQL Editor -> New Query
-- Safe to re-run (idempotent).
-- ============================================================================

-- 1. User Profiles (mirrors account identity, cosmetics, currencies & XP)
--    NOTE: `email` is private to the owning user via strict RLS (`auth.uid() = id`).
--    NEVER add a public SELECT policy to `public.profiles`.
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text,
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

-- 2. Complete Game State Snapshot (EVERY local save field synced for cross-device restore!)
--    JSONB size checks prevent accidental or malicious oversized blob uploads.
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

-- 3. Persistent Battle Report History (every single battle record synced per user!)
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
-- Automatic updated_at Trigger (locked search_path per Supabase Security Advisor)
-- ============================================================================
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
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

-- Restrict trigger function execution
revoke all on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============================================================================
-- Strict Privileges & Row Level Security (ZERO anon access!)
-- ============================================================================
revoke all on table public.profiles from anon, public;
revoke all on table public.player_game_state from anon, public;
revoke all on table public.battle_reports from anon, public;

grant select, insert, update, delete on table public.profiles to authenticated;
grant select, insert, update, delete on table public.player_game_state to authenticated;
grant select, insert, update, delete on table public.battle_reports to authenticated;

alter table public.profiles enable row level security;
alter table public.player_game_state enable row level security;
alter table public.battle_reports enable row level security;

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
