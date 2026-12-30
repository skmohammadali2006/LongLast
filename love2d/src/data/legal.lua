-- LongLast LÖVE2D — Info, Privacy Policy, Terms & Conditions, Contact & Bug Reports
-- Synced directly with https://habarstudio.fun (Habar Studio)
local M = {}

M.SUPPORT_EMAIL = "habarstudio@rediffmail.com"
M.WEBSITE = "https://habarstudio.fun"

M.TABS = {
  { id = "about",   label = "About" },
  { id = "privacy", label = "Privacy" },
  { id = "terms",   label = "Terms" },
  { id = "contact", label = "Contact" },
  { id = "report",  label = "Report" },
}

M.TEXT = {
  about = {
    "LongLast — Developed by Habar Studio (habarstudio.fun)",
    "A single-player and local 2P tactical auto-battler where you draft on a 3x3 slot reel, lock/nudge tiles, merge matching heroes, and clash in real time.",
    "Includes: 8 arenas with 10-node branching maps, 5 world bosses, Boss Rush, Infinite Mode (10-20% harder per stage), 12-node Skill Tree, Hero Forge, forged swords, battle emotes, and UI themes.",
    "Offline Guest mode works out of the box. Optional cloud accounts auto-sync heroes, saves, purchases, and battle history. No forced ads.",
  },
  privacy = {
    "Privacy Policy (Effective Dec 30, 2026) — Habar Studio",
    "Guest Mode: Saves, settings, custom heroes, and battle reports stay on your device only. No email or password required.",
    "Cloud Accounts (Supabase): If you sign up, we store email, hashed password, username, profile customization, saves, currency balances, purchases, battle reports, and requests you submit.",
    "Diagnostics: Sentry (scrubbed error reports) and PostHog EU (anonymous usage metrics). No ad SDKs, camera, microphone, contacts, or location access.",
    "Deletion: Use Account -> Hub -> Delete Account in-game or email habarstudio@rediffmail.com. Verified requests complete within 30 days.",
  },
  terms = {
    "Terms & Conditions (Effective Dec 30, 2026) — Habar Studio",
    "By playing LongLast you accept these Terms, our Privacy Policy, and our Refund Policy (habarstudio.fun/refund-policy).",
    "Real-money IAP packs (USD): Spark Pouch $0.99 (150 Emb), Blaze Chest $2.99 (550 Emb), Inferno Vault $9.99 (2,200 Emb), Gem Satchel $0.99 (8 Gems), Starlight Coffer $4.99 (50 Gems), Valor Purse $0.99 (12 Coins), Warlord Treasury $4.99 (75 Coins), Royal Forge Box $6.99 (900 Emb/25 Gems/35 Coins).",
    "Virtual items have no cash value and cannot be traded/cashed out. The 3x3 slot mechanic is tactical drafting, not gambling.",
    "Provided as-is; liability capped at amount paid in prior 12 months. Do not exploit, tamper, or redistribute modified APKs.",
  },
  contact = {
    "Contact Us — Habar Studio",
    "Support Email: habarstudio@rediffmail.com",
    "Website: https://habarstudio.fun",
    "Refunds & Policies: habarstudio.fun/refund-policy",
    "Typical reply time: 1-3 business days. Please include your device/OS, account email, and receipt ID (for billing questions).",
  },
}

return M
