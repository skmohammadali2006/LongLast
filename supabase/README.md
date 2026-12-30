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


## 6. Configure Tebex Headless Payments

The game sells eight pre-created Tebex currency packages. The in-game client never credits a real-money reward. Supabase creates the checkout basket, and the signed Tebex webhook credits the wallet only after a verified completed payment.

### Database

- For a new project, run the complete `supabase/schema.sql`. It includes the Tebex orders, package mappings, webhook event table, protected paid-wallet counters, and the atomic fulfillment functions.
- For an existing LongLast database that already ran the original schema, apply `supabase/migrations/20261231000100_tebex_headless_payments.sql`.
- The eight package mappings are intentionally inserted with `active = false`. Checkout rejects inactive packages.

### Supabase Edge Function secrets

Set these in **Supabase Dashboard → Project Settings → Edge Functions → Secrets**:

- `TEBEX_PUBLIC_TOKEN`, or `TEBEX_API_KEY`. Use the Tebex Headless public webstore token, not a private Checkout API key.
- `TEBEX_WEBHOOK_SECRET`. Use the signing secret shown for the Tebex Developer Webhook endpoint.
- `TEBEX_CURRENCY` is optional. It defaults to `USD`, which matches the LongLast catalog.

Never put these values in JavaScript, Lua, GitHub commits, or the APK. The functions read them from the Edge Function environment.

### Deploy the functions

Deploy both functions to the LongLast Supabase project:

```bash
supabase functions deploy tebex-create-checkout
supabase functions deploy tebex-webhook --no-verify-jwt
```

The checkout function requires a Supabase player JWT. The webhook endpoint disables Supabase JWT verification because Tebex signs requests using `X-Signature`; the function verifies that HMAC signature itself.

### Tebex webhook endpoint

Set the endpoint URL to:

```
https://fwrjbabtgdatlfgxewby.supabase.co/functions/v1/tebex-webhook
```

Subscribe to these event types:

- `validation.webhook`
- `payment.completed`
- `payment.declined`
- `payment.refunded`
- `payment.dispute.opened`
- `payment.dispute.won`
- `payment.dispute.lost`
- `payment.dispute.closed`

Use Tebex's **Validate** action after saving the endpoint. The function responds with the required validation event ID.

### Safe testing and activation

1. Keep the Tebex store private and enable Tebex Test Mode.
2. Enable the package mappings for the test window only:

   ```sql
   update public.tebex_package_mappings
   set active = true, updated_at = now()
   where package_id in (
     '7929909','7929910','7929928','7929930',
     '7929933','7929934','7929935','7929936'
   );
   ```

3. Complete a test purchase from a signed-in LongLast account. Verify the matching `tebex_orders`, `tebex_webhook_events`, `purchases`, `profiles`, and `player_game_state` rows.
4. Repeat the same webhook event and confirm the balance does not increase again.
5. Test declined payments and a mismatched package/amount. Neither may grant currency.
6. After tests, either set all mappings back to inactive or keep Test Mode and store privacy enabled until the Tebex store is approved and ready for launch.
7. Only activate live packages after successful tests, Tebex store approval, and disabling Test Mode.

Refunds and disputes are recorded for support review. Currency is not blindly subtracted because a player may have already spent it. Reconcile those cases before adjusting the player's balance.

### Current Tebex package mapping

| Tebex package ID | LongLast product ID | Reward |
| --- | --- | --- |
| 7929909 | `pack_emb_s` | 150 Embers |
| 7929910 | `pack_emb_m` | 550 Embers |
| 7929928 | `pack_emb_l` | 2,200 Embers |
| 7929930 | `pack_gem_s` | 8 Gems |
| 7929933 | `pack_gem_l` | 50 Gems |
| 7929934 | `pack_coin_s` | 12 Valor Coins |
| 7929935 | `pack_coin_l` | 75 Valor Coins |
| 7929936 | `pack_royal` | 900 Embers, 25 Gems, 35 Valor Coins |

The HTML5 and LÖVE2D clients both use the same checkout Edge Function and only refresh rewards after the order status becomes `fulfilled`.
