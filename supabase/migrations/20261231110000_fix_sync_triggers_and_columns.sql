-- ============================================================================
-- Fix cross-device sync trigger crash:
--   ERROR 42703: record "new" has no field "user_id" (on public.profiles)
--   ERROR 42703: record "new" has no field "id"      (on player_game_state / battle_reports / custom_heroes)
--
-- Root cause:
--   In PL/pgSQL, `if tg_table_name = 'profiles' and new.id ... elsif tg_table_name in (...) and new.user_id ...`
--   evaluates the whole boolean expression as a single SQL statement, so `new.user_id`
--   was bound on `public.profiles` (which only has `id`) whenever `new.id = old.id`.
--   That aborted every UPDATE on `public.profiles` and blocked `merge_game_wallet_snapshot`,
--   `player_game_state`, `battle_reports`, `purchases`, and `player_inventory` sync.
--
-- Also idempotently ensures `updated_at` exists on tables using `set_updated_at()`.
-- Safe to re-run in Supabase Dashboard -> SQL Editor.
-- ============================================================================

alter table public.profiles
  add column if not exists updated_at timestamptz not null default now();

alter table public.player_game_state
  add column if not exists updated_at timestamptz not null default now();

alter table public.custom_heroes
  add column if not exists updated_at timestamptz not null default now();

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

revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.prevent_owner_change() from public, anon, authenticated;

drop trigger if exists trg_profiles_owner_lock on public.profiles;
create trigger trg_profiles_owner_lock
  before update on public.profiles
  for each row execute function public.prevent_owner_change();

drop trigger if exists trg_game_state_owner_lock on public.player_game_state;
create trigger trg_game_state_owner_lock
  before update on public.player_game_state
  for each row execute function public.prevent_owner_change();

drop trigger if exists trg_reports_owner_lock on public.battle_reports;
create trigger trg_reports_owner_lock
  before update on public.battle_reports
  for each row execute function public.prevent_owner_change();

drop trigger if exists trg_custom_heroes_owner_lock on public.custom_heroes;
create trigger trg_custom_heroes_owner_lock
  before update on public.custom_heroes
  for each row execute function public.prevent_owner_change();

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists trg_game_state_updated_at on public.player_game_state;
create trigger trg_game_state_updated_at
  before update on public.player_game_state
  for each row execute function public.set_updated_at();

drop trigger if exists trg_custom_heroes_updated_at on public.custom_heroes;
create trigger trg_custom_heroes_updated_at
  before update on public.custom_heroes
  for each row execute function public.set_updated_at();
