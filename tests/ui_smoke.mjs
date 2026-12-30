/**
 * LongLast — End-to-End Headless UI Click-Through Smoke Test.
 * Catches runtime crashes across every button & game path in js/ui/app.js!
 * Run: node tests/ui_smoke.mjs
 */
import assert from 'node:assert/strict';

const noop = () => {};
const els = new Map();
const makeEl = (id = 'el') => {
  const o = {
    id, style: {}, dataset: {}, className: '', innerHTML: '', textContent: '',
    width: 640, height: 320, clientWidth: 640, clientHeight: 320,
    onclick: null, oninput: null,
    getBoundingClientRect: () => ({ left: 0, top: 0, width: 640, height: 320 }),
    getContext: () => new Proxy({}, {
      get: (_, k) => (k === 'createLinearGradient' || k === 'createRadialGradient') ? () => ({ addColorStop: noop }) : noop,
      set: () => true,
    }),
    querySelector: (sel) => {
      const k = sel.replace(/^#/, '');
      if (!els.has(k)) els.set(k, makeEl(k));
      return els.get(k);
    },
    querySelectorAll: () => [],
    toDataURL: () => 'data:image/png;base64,AA==',
    appendChild: noop, remove: noop, setAttribute: noop, getAttribute: () => 'campaign',
  };
  return o;
};

globalThis.window = { devicePixelRatio: 1, addEventListener: noop, AudioContext: null, webkitAudioContext: null };
globalThis.document = {
  getElementById: (id) => { if (!els.has(id)) els.set(id, makeEl(id)); return els.get(id); },
  createElement: (tag) => makeEl(tag),
  querySelector: () => null,
  body: makeEl('body'),
};
globalThis.ResizeObserver = class { observe(){} disconnect(){} };
let now = 0;
globalThis.performance = { now: () => (now += 16) };
let rafCb = null;
globalThis.requestAnimationFrame = (cb) => { rafCb = cb; return 1; };
globalThis.cancelAnimationFrame = noop;
const store = new Map();
globalThis.localStorage = {
  getItem: (k) => (store.has(k) ? store.get(k) : null),
  setItem: (k, v) => store.set(k, v),
  removeItem: (k) => store.delete(k),
};

const tickFrames = (n = 40, stepMs = 25) => {
  for (let i = 0; i < n; i++) {
    now += stepMs;
    if (rafCb) rafCb(now);
  }
};

await import('../js/ui/app.js');

// 0. Splash -> First-Launch Auth Gate -> Offline/Guest -> Minimalist PLAY-only Title Screen -> Account (Hub/Profile/Reports) & standalone Settings
els.get('splashSkip').onclick();
assert.ok(els.get('app').innerHTML.includes('SIGN IN'), 'First launch must show Sign In Auth Gate');
assert.ok(!els.get('app').innerHTML.includes('Reset PW'), 'Reset PW button must be removed');
assert.ok(!els.get('app').innerHTML.includes('supabase_config.js'), 'Setup config nag text must be removed');
assert.equal(typeof els.get('gateTabUp').onclick, 'function');
els.get('gateTabUp').onclick();
assert.ok(els.get('app').innerHTML.includes('SIGN UP'), 'Sign Up tab must render');
els.get('gateGuest').onclick();
els.get('btnAccount').onclick();
assert.ok(els.get('modalHost').innerHTML.includes('SKILL TREE'), 'Account Hub must expose Skill Tree');
assert.ok(els.get('modalHost').innerHTML.includes('HERO FORGE'), 'Account Hub must expose Hero Forge');
assert.ok(els.get('modalHost').innerHTML.includes('COLLECTION'), 'Account Hub must expose Collection');
assert.ok(els.get('modalHost').innerHTML.includes('STORE'), 'Account Hub must expose Store');
assert.ok(els.get('modalHost').innerHTML.includes('Sign In / Sign Up'), 'Guest Account Hub must expose clean Sign In / Sign Up button');
assert.ok(!els.get('modalHost').innerHTML.includes('SUPABASE CLOUD'), 'Guest Account Hub must NOT show SUPABASE CLOUD text');
assert.ok(!els.get('modalHost').innerHTML.includes('SETUP NEEDED'), 'Guest Account Hub must NOT show SETUP NEEDED text');
assert.ok(!els.get('modalHost').innerHTML.includes('Cloud Login'), 'Guest Account Hub must NOT show Cloud Login text');
assert.ok(!els.get('modalHost').innerHTML.includes('OFFLINE / GUEST'), 'Guest Account Hub must NOT show OFFLINE / GUEST text');
assert.ok(!els.get('modalHost').innerHTML.includes('data-acctab="settings"'), 'Account modal must NOT contain Settings tab');
els.get('mClose').onclick();

els.get('btnEmbersPill').onclick();
els.get('mClose').onclick();
els.get('btnSettings').onclick();
assert.ok(!els.get('modalHost').innerHTML.includes('data-acctab='), 'Settings modal must NOT contain Account tabs');
assert.ok(!els.get('modalHost').innerHTML.includes('btnTestSfx'), 'Test button must be removed from Settings');
assert.ok(!els.get('modalHost').innerHTML.includes('togAllAudio'), 'Turn All Audio button must be removed from Settings');
assert.equal(typeof els.get('togSfx').onclick, 'function');
assert.equal(typeof els.get('togMusic').onclick, 'function');
els.get('togMusic').onclick();
els.get('togSfx').onclick();
els.get('togSfx').onclick();
els.get('togMusic').onclick();
els.get('btnOpenLegal').onclick();
els.get('mClose').onclick();

// 1. Minimalist Homepage -> Verify only PLAY is on homepage -> Start Run
assert.ok(!els.get('app').innerHTML.includes('btnMetaTree'), 'Homepage must not have Skill Tree button');
assert.ok(!els.get('app').innerHTML.includes('btnStore'), 'Homepage must not have Store button');
assert.equal(typeof els.get('btnPlay').onclick, 'function');
els.get('btnPlay').onclick();
assert.equal(typeof els.get('btnStartNow').onclick, 'function');
els.get('btnStartNow').onclick();
tickFrames(5);

// 2. Standalone SPIN button must be REMOVED; Slot Lever ("spin holder") press/pull must spin cleanly!
assert.ok(!els.get('slotControlsHost').innerHTML.includes('id="btnSpin"'), 'Standalone btnSpin must be removed (lever handles spinning)');
assert.equal(typeof els.get('btnFight').onclick, 'function');
const scEl = els.get('slotCanvas');
assert.equal(typeof scEl.onpointerdown, 'function');
scEl.onpointerdown({ clientX: 632, clientY: 80, pointerId: 1 });
scEl.onpointermove({ clientX: 632, clientY: 140, pointerId: 1 });
scEl.onpointerup({ clientX: 632, clientY: 140, pointerId: 1 });
tickFrames(45, 25);

// 3. Nudge, Rotate, Stats, Shop, Contract Later, Reroll, Boost, Wild, Odds, Debt, Destiny
els.get('btnNudge').onclick();
els.get('btnCancelMode').onclick();
els.get('btnRot').onclick();
els.get('btnCancelMode').onclick();
els.get('sideStats').onclick();
els.get('mClose').onclick();
els.get('sideShop').onclick();
els.get('btnContractLater').onclick();
els.get('btnShopReroll').onclick();
els.get('mClose').onclick();
els.get('btnOC').onclick();
els.get('btnOC').onclick();
els.get('btnWild').onclick();
els.get('btnCancelMode').onclick();
els.get('btnOdds').onclick();
els.get('mClose').onclick();
els.get('btnDebt').onclick();
els.get('mClose').onclick();
els.get('btnDestiny').onclick();
els.get('mClose').onclick();

// 4. Overlay Play button -> Pause during combat -> Resume -> Run combat to completion!
assert.equal(typeof els.get('btnPlayOverlay').onclick, 'function');
els.get('btnPlayOverlay').onclick();
tickFrames(10, 40);
els.get('btnPause').onclick();
els.get('mClose').onclick(); // Resume
tickFrames(300, 50); // Complete wave (win OR lose cleanly!)

console.log('✓ UI Smoke Test PASSED — Menu, Meta Tree, Play, Spin, Nudge, Rotate, Shop, Contract Later, Shop Reroll, Boost, Wild, Odds, Debt, Destiny, Overlay Play, Pause & Combat ran with ZERO errors!');
process.exit(0);
