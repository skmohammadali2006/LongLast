# LongLast — Supabase Cloud Save & Auth Setup

Follow these 5 steps to activate cloud login, signup, and full cross-device save sync:

## 1. Create a Supabase Project
1. Go to https://supabase.com and sign in.
2. Click **New Project**, name it `longlast`, choose a region, and set a database password.

## 2. Run the Database Schema
1. Open **SQL Editor → New Query**.
2. Paste the entire contents of `supabase/schema.sql`.
3. Click **Run**. This creates:
   - `public.profiles` (username, avatar, frame, badge, level, XP, embers, gems, coins, equipped sword/theme)
   - `public.player_game_state` (complete JSONB snapshot of **all** local state: meta, unlocks, achievements, discoveries, bandages, settings, owned items, purchase history, custom heroes, active run + slots 1–3, audio prefs, bug reports)
   - `public.battle_reports` (full battle report history per user)
   - Strict **Row Level Security (RLS)** so players can only access their own records.

## 3. Configure Email Auth (Important for Instant Signup)
- In **Authentication → Providers → Email**:
  - If you want players to play **immediately** after clicking Create Account (without verifying their email first), toggle **Confirm email** OFF.
  - Otherwise keep it ON and players will confirm via email before signing in.

## 4. Paste Your Project URL & Anon Key
Copy **Project URL** and **anon / publishable public key** from **Settings → API** (never paste your `service_role` secret key into client code!).

Paste them into **both** config files:
- **HTML5 Preview:** `js/core/supabase_config.js`
  ```js
  export const SUPABASE_CONFIG = {
    url: 'https://YOUR-PROJECT.supabase.co',
    anonKey: 'YOUR_PUBLIC_ANON_KEY',
    ...
  };
  ```
- **LÖVE2D Android APK:** `love2d/src/core/supabase_config.lua` (and mirror in `fateforge-love2d/src/core/supabase_config.lua`)
  ```lua
  M.url = "https://YOUR-PROJECT.supabase.co"
  M.anon_key = "YOUR_PUBLIC_ANON_KEY"
  ```

## 5. Build & Test Cross-Device Sync
- **HTML5:** Works immediately over HTTPS via built-in `fetch()`.
- **LÖVE2D Android APK:** Uses async background threads (`love.thread`) so gameplay never stalls. If stock LÖVE 11.5 Android does not include TLS (`lua-https` / `ssl.https`), the game safely keeps all saves queued locally with an honest status badge instead of crashing. To enable live HTTPS directly inside the LÖVE 11.5 APK, bundle `lua-https` (or upgrade the build runner to LÖVE 12.x when available).
- Commit and push changes to trigger `.github/workflows/build-love2d-android.yml`.
