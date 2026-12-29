/**
 * LongLast — Game Info, Privacy Policy, Terms & Conditions, Contact & Bug Report.
 * Clean, honest offline-first disclosures ready for mobile (Android/iOS) & web release.
 * Update SUPPORT_EMAIL before publishing to Google Play / Apple App Store.
 */

export const GAME_VERSION = 'In Development';
export const SUPPORT_EMAIL = 'support@longlast-game.example';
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
      <h3>LongLast</h3>
      <p>An original single-player &amp; local 2-player roguelite <b>3×3 slot-based tactical auto-battler defense</b> game crafted for mobile (Android &amp; iOS) and desktop.</p>
      <ul>
        <li><b>Genre:</b> Slot-Draft Tactical Auto-Battler / Roguelite Defense</li>
        <li><b>Modes:</b> Campaign (12 Waves / 4 Biomes), Boss Rush (5 Bosses), Daily Challenge, Build Lab, Local 2P Duel, Async Army Code PvP</li>
        <li><b>Progression:</b> 6 Commanders, 10 Unit Families / 20 Evolutions, 10 Cores, 12 Relics, 20 Synergies, Branching Skill Tree, Collectible Store Heroes</li>
        <li><b>Platforms:</b> HTML5/PWA (Android &amp; iOS ready via Capacitor) &amp; LÖVE2D 11.5 (Lua)</li>
        <li><b>Monetization:</b> 100% Free-to-Play offline. Zero ads, zero real-money gambling, zero pay-to-win. Store items use earned in-game Embers (◆).</li>
      </ul>
      <p class="legal-note">LongLast is an original clean-room project created independently. All game systems, text, artwork, and synthesized audio are built specifically for LongLast.</p>
    `;
  }

  if (tabId === 'privacy') {
    return `
      <h3>Privacy Policy</h3>
      <p class="legal-meta">Effective Date: December 28, 2026</p>
      <p>LongLast respects your privacy and is designed to work <b>completely offline</b>.</p>
      <h4>1. Information We Store</h4>
      <p>All game progress, settings, achievements, cosmetic unlocks, and optional local profiles are saved exclusively on your device using browser/app local storage (<code>localStorage</code>).</p>
      <h4>2. Local Accounts &amp; Passcodes</h4>
      <p>If you create an offline profile inside LongLast, your passcode is converted into a salted hash on your device before saving. No username, password, email, or personal data is sent to any external server.</p>
      <h4>3. Zero Tracking &amp; Zero Ads</h4>
      <ul>
        <li>No advertising SDKs or personalized ad profiling.</li>
        <li>No third-party analytics, cookies, or location tracking.</li>
        <li>No camera, microphone, contacts, or phone-file permissions required.</li>
      </ul>
      <h4>4. Bug Reports</h4>
      <p>Reports submitted in the <b>Report</b> tab are stored locally on your device so you can copy and share diagnostic details manually if you choose.</p>
      <h4>5. Deleting Your Data</h4>
      <p>You can permanently erase all saved data at any time via your browser/app settings (Clear Site Data / App Storage) or from the Data Reset control below.</p>
    `;
  }

  if (tabId === 'terms') {
    return `
      <h3>Terms &amp; Conditions</h3>
      <p class="legal-meta">Last Updated: December 28, 2026</p>
      <h4>1. License to Play</h4>
      <p>You are granted a personal, non-exclusive license to play LongLast on supported mobile and desktop devices for entertainment purposes.</p>
      <h4>2. Virtual Currency &amp; No Gambling</h4>
      <p>Gold, Essence, Shards, and Embers (◆) are fictional in-game items earned purely through gameplay. They have <b>zero real-world monetary value</b>, cannot be redeemed for cash, and cannot be bought with real currency. The 3×3 relic reel is a fantasy tactical draft mechanic, not real-money gambling.</p>
      <h4>3. Offline Saves</h4>
      <p>Because saves live locally on your device, clearing browser/app storage, uninstalling the app, or using private browsing may permanently remove progress.</p>
      <h4>4. Fair Play &amp; Content</h4>
      <p>Do not redistribute the game commercially or claim its artwork/code as your own without written permission.</p>
      <h4>5. Disclaimer</h4>
      <p>LongLast is provided &ldquo;as is&rdquo; without warranty of uninterrupted availability. Future updates may rebalance units, odds, modes, or visuals.</p>
    `;
  }

  if (tabId === 'contact') {
    return `
      <h3>Contact Us</h3>
      <p>Questions, feedback, balance suggestions, or partnership inquiries? We&rsquo;d love to hear from you.</p>
      <div class="legal-card">
        <div class="legal-label">Support Email</div>
        <div class="legal-email-row">
          <code id="supportEmailTxt">${SUPPORT_EMAIL}</code>
          <button id="btnCopyEmail" class="btn-xs btn-sky">Copy</button>
        </div>
        <p class="legal-note" style="margin:6px 0 0;">Replace this placeholder address with your live studio email before publishing to Google Play or the Apple App Store.</p>
      </div>
      <div class="legal-card">
        <div class="legal-label">Helpful Things to Include</div>
        <ul>
          <li>Device &amp; OS (e.g., Android 14, iOS 18, Chrome/Safari)</li>
          <li>Build: <b>Under Development</b></li>
          <li>Mode, Wave &amp; Commander when the issue happened</li>
        </ul>
      </div>
      <p class="legal-meta">Typical reply time: 2–3 business days (once live support inbox is connected).</p>
    `;
  }

  // report tab
  const savedReports = loadBugReports();
  const diag = escapeHtml(`Build: Dev | Wave: ${context.wave || 'Menu'} | Mode: ${context.mode || 'menu'} | Screen: ${context.screen || 'menu'}`);
  return `
    <h3>Report a Bug / Issue</h3>
    <p>Submit an issue report locally. Your device snapshot is attached automatically so you can also copy &amp; send it.</p>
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
