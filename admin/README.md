# Habar Control · LongLast Admin

Private admin console for Habar Studio's LongLast game.

## Backend already connected

- Supabase project: LongLast, ref `fwrjbabtgdatlfgxewby`, region `eu-west-1`.
- Edge Function: `habar-admin`, active, JWT verification enabled.
- Admin tables: `public.habar_admin_users` and `public.habar_admin_audit_log`. Both have RLS enabled and forced. Direct anon/authenticated grants are revoked.
- The allowlist currently seeds `habarstudio@rediffmail.com` as owner because that is the public support address in the repository README. Make sure this is the mailbox you actually control for admin ownership. If not, update the owner email before onboarding.
 
## Security

- Verified email plus Supabase Auth password.
- Password policy in the web UI: minimum 12 characters, uppercase, lowercase, number and symbol.
- Required TOTP authenticator. The Edge Function rejects JWTs without `aal2`.
- Active email allowlist. First successful MFA login binds the allowlist record to the verified Supabase user ID.
- Browser uses only the Supabase publishable key. Server credentials remain inside the Edge Function.
- Roles: owner, admin, moderator, support, finance and analyst.
- Supported writes are logged with before/after data.
- Player wallet balances, paid currency, Tebex order states and webhook evidence cannot be manually edited here.

## Features

Overview metrics, player search and inspection, profile editing, cloud save metadata, battle history, inventory and receipts, bug triage, account-deletion request review, Tebex package mapping, read-only order ledger, webhook exception monitor, staff invitation and role management, audit trail and security view.

## Separate Netlify site

Netlify project created: `habar-longlast-admin` (site ID `b99394f6-ae33-4576-a92a-15c845d9d38b`). Temporary site URL: `https://habar-longlast-admin.netlify.app`. The custom domain is not yet attached.

In the Netlify project's Build settings, select `netlify-admin.toml` as the config file. It publishes only the `admin/` folder. The `admin/_headers` file also applies browser security headers to static deployments.

Keep the repository root `netlify.toml` unchanged. It deploys the public Habar Studio/LongLast landing page.

1. Create a new Netlify site from GitHub repository `skmohammadali2006/LongLast`.
2. Choose branch `main`.
3. Set build command to blank and publish directory to `admin`.
4. Alternatively deploy with `netlify deploy --prod --config netlify-admin.toml`.
5. Add custom domain `admin.habarstudio.fun` in that Netlify site's domain settings.
6. Create the DNS record shown by Netlify for this site, usually a CNAME to the generated `*.netlify.app` hostname. Do not reuse the landing page's DNS target.
7. Enable HTTPS.

## First owner login

1. Confirm the owner allowlist email is your actual admin mailbox.
2. Open `https://admin.habarstudio.fun`, choose First-time setup and register with that approved email.
3. Confirm the email from Supabase.
4. Sign in, enrol a TOTP authenticator and verify the six-digit code.
5. After that first verified login, the server links the owner row to that Auth user ID.
6. Invite additional staff from Staff & access.

## Auth settings to finish in Supabase

The UI checks complexity on sign-up and password changes. Also set **Minimum password length = 12** and enable **Leaked password protection** in Supabase Authentication password settings. The project security advisor currently reports leaked-password protection as disabled.

## Limits

This console is not a general SQL editor. It only exposes audited operations that match the current LongLast schema. Marking a deletion request completed does not delete the Auth user. Payment state and fulfilment must come from verified Tebex webhooks. Additional game-content editing requires a versioned game configuration system and client support.
