# Habar Control for LongLast

Private administration site for Habar Studio's LongLast game.

## Hosting

- Production site: Vercel project `longlast-admin`.
- Domain: `admin.habarstudio.fun`.
- Root directory: `admin`.
- No build command or package install is required. Vercel serves the static files in this directory.
- The public game and studio website remains a separate Vercel project on `habarstudio.fun`.

## Connected backend

- Supabase project: LongLast, ref `fwrjbabtgdatlfgxewby`, region `eu-west-1`.
- Edge Function: `habar-admin`, JWT verification enabled.
- Admin tables: `public.habar_admin_users` and `public.habar_admin_audit_log`.
- Both admin tables have RLS enabled and forced. Browser roles have no direct grants.
- The browser uses a public publishable key. Secret keys stay in Supabase Edge Function environment variables.

## Sign-in requirements

1. Email must be verified and included in the admin allowlist.
2. Password must have at least 12 characters with uppercase, lowercase, a number and a symbol.
3. TOTP authenticator verification is required for every new sign-in session. The Edge Function requires the Supabase `aal2` claim.
4. The first successful login binds the allowlist entry to that Auth user ID.
5. Staff invitations are sent through Supabase Auth.

The database currently seeds `habarstudio@rediffmail.com` as the owner because it is the contact address in the source website. Confirm that you control this mailbox before registering the first owner account. Change the allowlist email first if you use another mailbox.

In Supabase Authentication settings, set minimum password length to 12 and enable leaked-password protection. Add `https://admin.habarstudio.fun/` to the allowed redirect URLs for signup and password recovery.

## Admin sections

- Overview: player, support, deletion, payment, webhook, match and receipt counts.
- Players: search, profile details, sign-in history, suspend/restore sign-in, cloud state, battle reports, inventory, purchase receipts and Tebex orders.
- Bug reports: status changes plus full diagnostic inspection.
- Deletion requests: review workflow and permanent account deletion after marking a request completed.
- Store packages: edit Tebex package mapping, price, reward and activation.
- Tebex orders: read-only payment ledger with payload and processing detail.
- Webhooks: inspect event products, status and processing failures.
- Staff and permissions: invite, change role and enable/disable staff.
- Audit trail: actor, action, resource and before/after values.
- Security: current role, password guidance, TOTP and backend access model.

## Owner account

The configured owner allowlist entry is `habarstudio@rediffmail.com`, with the active `owner` role. The first sign-in must use that email address, complete email verification and enrol TOTP MFA. The first successful login binds the allowlist row to the Supabase Auth user ID.

## Game balance publication

The Game Balance page publishes a versioned configuration through the `habar-admin` Edge Function. The 20 evolutions have separate bonus multipliers and do not require changing the corresponding base unit. All multipliers are restricted to 0.50× through 2.00×. Arena starting waves are restricted to 1–30. Node map coordinates are restricted to 5–95. The server rejects unknown entity IDs and invalid route links.

The LÖVE2D client downloads the published configuration over TLS at startup. The game keeps bundled defaults for offline launches and when remote controls are disabled. Existing active fights keep their copied combat values. New runs and newly generated waves use the current published version.

## Guardrails

- Player wallet balances and paid-currency counters cannot be edited here.
- Tebex order status and fulfilment cannot be forced manually. The verified Tebex callback remains authoritative.
- Permanent deletion is a separate owner-level action. It is only available after a deletion request reaches the completed state, and it removes the Auth account and linked player data.
- Staff accounts cannot be suspended or deleted from the player tools.
- Each supported write action records an audit entry.
- This is an audited admin control plane, not a general SQL console. New game-content editing requires a versioned game-configuration API and corresponding game-client support.
