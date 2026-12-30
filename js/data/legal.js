/**
 * LongLast — Game Info, Privacy Policy, Terms & Conditions, Contact & Bug Report.
 * Synced directly with https://habarstudio.fun (Habar Studio).
 */

export const GAME_VERSION = '1.0.0';
export const SUPPORT_EMAIL = 'habarstudio@rediffmail.com';
export const WEBSITE_URL = 'https://habarstudio.fun';
export const REPORT_KEY = 'fateforge_bug_reports_v1';

export const LEGAL_TABS = [
  { id: 'about',   label: 'About' },
  { id: 'privacy', label: 'Privacy' },
  { id: 'terms',   label: 'Terms' },
  { id: 'contact', label: 'Contact' },
  { id: 'report',  label: 'Report' },
];

export function getLegalHtml(tabId, context = {}) {
  if (tabId === 'about') {
    return `
      <h3>About LongLast</h3>
      <p>LongLast is developed and published by <b>Habar Studio</b> (${WEBSITE_URL}).</p>
      <p>A single-player and local pass-and-play tactical auto-battler where your draft happens on a 3×3 slot machine. Pull the lever, lock useful tiles, nudge bad reels, merge matching heroes, and watch your squad clash in real time.</p>
      <ul>
        <li><b>8 Arenas:</b> Sunlit Glade, Deep Cavern, Redrock Canyon, Frostveil Citadel, Sky Citadel, Sunken Sanctum, Obsidian Caldera, and Starlight Nexus (10-node branching maps).</li>
        <li><b>Modes:</b> Campaign, Boss Rush (5 bosses), Daily Challenge, Local 2P Duel, and Infinite Mode (10–20% harder every stage).</li>
        <li><b>Progression:</b> 12-node Skill Tree, Hero Forge, forged swords, battle emotes, and UI themes.</li>
        <li><b>Sync &amp; Ads:</b> Offline Guest mode works right away; optional cloud accounts auto-sync progress across devices. No forced ads.</li>
      </ul>
    `;
  }

  if (tabId === 'privacy') {
    return `
      <h3>Privacy Policy</h3>
      <p class="legal-meta">Effective Date: December 30, 2026 · Habar Studio</p>
      <p>LongLast has no advertising SDKs and never sells personal data.</p>
      <h4>1. Guest Mode</h4>
      <p>When playing as a Guest, saves, settings, custom heroes, unlocks, and battle reports stay on your device only. No email or password is collected.</p>
      <h4>2. Optional Cloud Accounts (Supabase)</h4>
      <p>If you sign up, Habar Studio stores email, hashed password, username, profile customization, game saves, currency balances (Embers, Gems, Coins), owned items, purchase records, battle reports, and any bug/contact/deletion requests you submit.</p>
      <h4>3. Crash &amp; Usage Data</h4>
      <ul>
        <li><b>Sentry:</b> Error messages, stack traces, OS name, and app version (passwords, tokens, emails, and auth headers are stripped).</li>
        <li><b>PostHog (EU):</b> Random anonymous device ID, screen names, and basic gameplay events with no email or username attached.</li>
      </ul>
      <p>We do not access your camera, microphone, contacts, or location.</p>
      <h4>4. Security &amp; Account Deletion</h4>
      <p>All traffic uses HTTPS (TLS 1.2/1.3) with PostgreSQL Row Level Security. To delete your account, open <b>Account → Hub → Delete Account</b> in-game or email <code>${SUPPORT_EMAIL}</code>. Verified requests are completed within 30 days.</p>
      <p class="legal-note">Full policy: <b>habarstudio.fun/privacy</b></p>
    `;
  }

  if (tabId === 'terms') {
    return `
      <h3>Terms &amp; Conditions</h3>
      <p class="legal-meta">Effective Date: December 30, 2026 · Habar Studio</p>
      <p>By downloading or playing LongLast, you agree to these Terms, our Privacy Policy, and our Refund Policy (<b>habarstudio.fun/refund-policy</b>).</p>
      <h4>1. License &amp; Accounts</h4>
      <p>Habar Studio grants a personal, non-exclusive, revocable license to play LongLast. Keep your password private; you are responsible for activity under your account.</p>
      <h4>2. Real-Money In-App Purchases</h4>
      <ul>
        <li><b>Spark Pouch</b> — 150 Embers ($0.99)</li>
        <li><b>Blaze Chest</b> — 550 Embers ($2.99)</li>
        <li><b>Inferno Vault</b> — 2,200 Embers ($9.99)</li>
        <li><b>Gem Satchel</b> — 8 Astral Gems ($0.99)</li>
        <li><b>Starlight Coffer</b> — 50 Astral Gems ($4.99)</li>
        <li><b>Valor Purse</b> — 12 Valor Coins ($0.99)</li>
        <li><b>Warlord Treasury</b> — 75 Valor Coins ($4.99)</li>
        <li><b>Royal Forge Box</b> — 900 Embers, 25 Astral Gems, 35 Valor Coins ($6.99)</li>
      </ul>
      <p>Virtual items have no cash value and cannot be traded or cashed out. The 3×3 slot mechanic is a tactical draft system, not real-money gambling.</p>
      <h4>3. Acceptable Use &amp; Liability</h4>
      <p>Do not bypass security controls, redistribute modified APKs, run bots, or abuse exploits. Provided &ldquo;as is&rdquo; with liability capped at the amount paid in the prior 12 months.</p>
      <p class="legal-note">Full terms &amp; refund policy: <b>habarstudio.fun/terms</b> · <b>habarstudio.fun/refund-policy</b></p>
    `;
  }

  if (tabId === 'contact') {
    return `
      <h3>Contact Us — Habar Studio</h3>
      <p>Write to us about bugs, cloud sync issues, refunds, or account deletion.</p>
      <div class="legal-card">
        <div class="legal-label">Support Email</div>
        <div class="legal-email-row">
          <code id="supportEmailTxt">${SUPPORT_EMAIL}</code>
          <button id="btnCopyEmail" class="btn-xs btn-sky">Copy</button>
        </div>
        <p class="legal-note" style="margin:6px 0 0;">Website: <b>${WEBSITE_URL}</b></p>
      </div>
      <div class="legal-card">
        <div class="legal-label">Helpful Details to Include</div>
        <ul>
          <li>Device &amp; OS (e.g., Android 14)</li>
          <li>Account email, mode &amp; wave when the issue happened</li>
          <li>Receipt ID (<code>pur_...</code> or <code>GPA.XXXX-XXXX</code>) for refund requests</li>
        </ul>
      </div>
      <p class="legal-meta">Typical reply time: 1–3 business days.</p>
    `;
  }

  // report tab
  const savedReports = loadBugReports();
  const diag = escapeHtml(`Version: ${GAME_VERSION} | Wave: ${context.wave || 'Menu'} | Mode: ${context.mode || 'menu'} | Screen: ${context.screen || 'menu'}`);
  return `
    <h3>Report a Bug / Issue</h3>
    <p>Submit an issue report. Your diagnostic snapshot is attached automatically.</p>
    <div class="form-field">
      <label style="color:#cbd5e1;">Category</label>
      <select id="repCat" class="legal-select">
        <option value="bug">Gameplay / Button Bug</option>
        <option value="visual">Graphics / UI / Animation</option>
        <option value="audio">Audio / Music / SFX</option>
        <option value="balance">Unit / Boss Balance</option>
        <option value="suggestion">Feature Suggestion</option>
      </select>
    </div>
    <div class="form-field">
      <label style="color:#cbd5e1;">What happened?</label>
      <textarea id="repDesc" class="legal-textarea" rows="3" maxlength="500" placeholder="Describe the bug or suggestion clearly..."></textarea>
    </div>
    <div class="legal-card" style="padding:7px 9px;">
      <div class="legal-label">Diagnostic Snapshot</div>
      <code style="font-size:10px;color:#cbd5e1;">${diag}</code>
    </div>
    <div style="display:flex;gap:6px;flex-wrap:wrap;margin-top:8px;">
      <button id="btnSubmitReport" class="btn-spin" style="height:32px;font-size:11px;flex:1;">Save Report</button>
      <button id="btnCopyDiag" class="btn-sky" style="height:32px;font-size:11px;">Copy Diagnostics</button>
    </div>
    <div class="legal-meta" style="margin-top:8px;">Saved local reports: <b>${savedReports.length}</b>${savedReports.length ? ` · Latest: "${escapeHtml(savedReports[0].desc.slice(0, 48))}${savedReports[0].desc.length > 48 ? '…' : ''}"` : ''}</div>
  `;
}

function escapeHtml(s) {
  return String(s || '').replace(/[&<>"']/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[ch]));
}

export function loadBugReports() {
  try {
    if (typeof localStorage === 'undefined') return [];
    const raw = localStorage.getItem(REPORT_KEY);
    const parsed = raw ? JSON.parse(raw) : [];
    if (!Array.isArray(parsed)) return [];
    return parsed.filter((r) => r && typeof r === 'object' && typeof r.desc === 'string');
  } catch {
    return [];
  }
}

export function saveBugReport(category, desc, diag) {
  const clean = String(desc || '').trim();
  if (clean.length < 4) return { ok: false, reason: 'Please enter at least 4 characters.' };
  const list = loadBugReports();
  const entry = {
    id: `rpt_${Date.now()}`,
    at: new Date().toISOString(),
    category,
    desc: clean.slice(0, 500),
    diag,
  };
  list.unshift(entry);
  try {
    if (typeof localStorage !== 'undefined') {
      localStorage.setItem(REPORT_KEY, JSON.stringify(list.slice(0, 20)));
    }
  } catch { /* ignore */ }
  return { ok: true, entry, count: list.length };
}
