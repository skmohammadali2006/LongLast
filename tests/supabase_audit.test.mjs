/**
 * LongLast — Supabase Security & Sync Audit Test Suite.
 * Verifies every critical bug, security guard, and edge case found in audit!
 * Run: node tests/supabase_audit.test.mjs
 */
import assert from 'node:assert/strict';
import {
  isSecretSupabaseKey,
  isValidSupabaseUrl,
  getConfigIssue,
  isSupabaseConfigured,
} from '../js/core/supabase_config.js';
import {
  isValidUuid,
  sanitizeUsername,
  toSafeIso,
  mergeBattleReports,
  buildFullLocalSnapshot,
  writeRestoredRawStorage,
  isDirty,
  setDirty,
  getDataOwner,
  setDataOwner,
  canMigrateLocalToUser,
  clearCloudOwnedLocalCache,
  buildPurchaseRows,
  buildInventoryRows,
  formatConfigError,
} from '../js/core/supabase_sync.js';

function makeMemStorage() {
  const m = new Map();
  return {
    getItem: (k) => (m.has(k) ? m.get(k) : null),
    setItem: (k, v) => m.set(k, String(v)),
    removeItem: (k) => m.delete(k),
    _map: m,
  };
}

function makeFakeJwt(payload) {
  const b64u = (obj) => Buffer.from(JSON.stringify(obj)).toString('base64url');
  return `${b64u({ alg: 'HS256', typ: 'JWT' })}.${b64u(payload)}.sig`;
}

// 1. Secret / service_role key MUST be blocked!
const serviceRoleJwt = makeFakeJwt({ role: 'service_role', iss: 'supabase' });
const anonJwt = makeFakeJwt({ role: 'anon', iss: 'supabase' });
assert.equal(isSecretSupabaseKey(serviceRoleJwt), true, 'service_role JWT must be flagged as secret');
assert.equal(isSecretSupabaseKey('sb_secret_abcdef1234567890'), true, 'sb_secret_ key must be flagged as secret');
assert.equal(isSecretSupabaseKey(anonJwt), false, 'anon JWT must be allowed');
assert.equal(isSecretSupabaseKey('sb_publishable_1234567890abcdef'), false, 'sb_publishable_ key must be allowed');
assert.equal(getConfigIssue({ url: 'https://demo.supabase.co', anonKey: serviceRoleJwt }), 'secret_key_blocked');
assert.equal(isSupabaseConfigured({ url: 'https://demo.supabase.co', anonKey: serviceRoleJwt }), false);
assert.match(formatConfigError({ url: 'https://demo.supabase.co', anonKey: serviceRoleJwt }), /SECURITY BLOCK/);

// 2. URL validation rejects http://, query injection, whitespace, placeholders
assert.equal(isValidSupabaseUrl('http://demo.supabase.co'), false);
assert.equal(isValidSupabaseUrl('https://YOUR-PROJECT.supabase.co'), false);
assert.equal(isValidSupabaseUrl('https://demo.supabase.co?evil=1'), false);
assert.equal(isValidSupabaseUrl('https://demo.supabase.co/ path'), false);
assert.equal(isValidSupabaseUrl('https://abcdefghij.supabase.co'), true);
assert.equal(isSupabaseConfigured({ url: 'https://abcdefghij.supabase.co', anonKey: anonJwt }), true);

// 3. UUID validation prevents PostgREST filter injection
assert.equal(isValidUuid('123e4567-e89b-12d3-a456-426614174000'), true);
assert.equal(isValidUuid('abc&or=(id.neq.null)'), false);
assert.equal(isValidUuid('not-a-uuid'), false);

// 4. Username sanitization strips control chars & caps length
assert.equal(sanitizeUsername('Hero\u0000\nName   '), 'HeroName');
assert.equal(sanitizeUsername('   ', 'Fallback'), 'Fallback');
assert.equal(sanitizeUsername('A'.repeat(40)).length, 18);

// 5. toSafeIso handles seconds, ms, ISO strings, and invalid junk without throwing!
assert.match(toSafeIso('2026-12-30T10:00:00Z'), /^2026-12-30T10:00:00\.000Z$/);
assert.match(toSafeIso(1700000000), /^2023-11-14T/);
assert.match(toSafeIso(1700000000000), /^2023-11-14T/);
assert.match(toSafeIso('garbage-date', '2026-01-01T00:00:00.000Z'), /^2026-01-01T00:00:00\.000Z$/);
assert.match(toSafeIso(-5, '2026-01-01T00:00:00.000Z'), /^2026-01-01T00:00:00\.000Z$/);

// 6. Per-user dirty flag isolation prevents User B overwriting User A!
const st = makeMemStorage();
setDirty(true, st, '11111111-1111-1111-1111-111111111111');
assert.equal(isDirty(st, '11111111-1111-1111-1111-111111111111'), true);
assert.equal(isDirty(st, '22222222-2222-2222-2222-222222222222'), false);
setDirty(false, st, '11111111-1111-1111-1111-111111111111');
assert.equal(isDirty(st, '11111111-1111-1111-1111-111111111111'), false);

// 7. Battle report merge deduplicates by id & sorts newest-first!
const merged = mergeBattleReports(
  [
    { id: 'r1', savedAt: '2026-12-30T10:00:00Z', totalDmg: 500 },
    { id: 'r3', savedAt: '2026-12-30T12:00:00Z', totalDmg: 900 },
  ],
  [
    { id: 'r1', savedAt: '2026-12-30T10:00:00Z', totalDmg: 400 },
    { id: 'r2', savedAt: '2026-12-30T11:00:00Z', totalDmg: 700 },
  ],
);
assert.deepEqual(merged.map((r) => r.id), ['r3', 'r2', 'r1']);
assert.equal(merged.find((r) => r.id === 'r1').totalDmg, 500, 'primary cloud copy wins dedupe');

// 8. writeRestoredRawStorage preserves existing local reports if cloud array is empty!
const st2 = makeMemStorage();
st2.setItem('fateforge_battle_reports_v1', JSON.stringify([{ id: 'local1', savedAt: '2026-12-30T09:00:00Z' }]));
writeRestoredRawStorage({ battleReports: [], meta: { embers: 42 } }, st2);
assert.equal(JSON.parse(st2.getItem('fateforge_battle_reports_v1')).length, 1, 'empty cloud list must not wipe local reports');
assert.equal(JSON.parse(st2.getItem('fateforge_meta_v2')).embers, 42);

// 9. buildFullLocalSnapshot clamps frameColor/embers/level/arrays cleanly
const snap = buildFullLocalSnapshot({
  account: { username: 'A\u0007B', frameColor: 99, level: -3, embers: -50, ownedItems: ['sword_iron', 123] },
  customHeroes: Array.from({ length: 20 }, (_, i) => ({ id: `h${i}` })),
}, st2);
assert.equal(snap.accountSnapshot.username, 'AB');
assert.equal(snap.accountSnapshot.frameColor, 6);
assert.equal(snap.accountSnapshot.level, 1);
assert.equal(snap.accountSnapshot.embers, 0);
assert.deepEqual(snap.accountSnapshot.ownedItems, ['sword_iron']);
assert.equal(snap.customHeroes.length, 12);

// 10. Guest -> Sign Up migration captures ALL local data (slots, heroes, reports, meta, audio, bugs)!
const gStore = makeMemStorage();
gStore.setItem('fateforge_meta_v2', JSON.stringify({ embers: 340, unlocks: ['start_gold'], wins: 5, bestWave: 9 }));
gStore.setItem('fateforge_custom_heroes_v1', JSON.stringify([{ id: 'ch_1', name: 'GuestKnight' }]));
gStore.setItem('fateforge_battle_reports_v1', JSON.stringify([{ id: 'br_g1', accountId: 'guest', wave: 3, outcome: 'win' }]));
gStore.setItem('fateforge_slot_1_v2', JSON.stringify({ schemaVersion: 2, run: { wave: 4 } }));
gStore.setItem('fateforge_bug_reports_v1', JSON.stringify([{ text: 'test bug' }]));
gStore.setItem('fateforge_audio_prefs_v1', JSON.stringify({ sfxEnabled: true, musicEnabled: false, volume: 0.7 }));
const gSnap = buildFullLocalSnapshot({ account: { id: 'guest', username: 'Traveler', embers: 340, ownedItems: ['sword_ember', 'hero_ironclad'] } }, gStore);
assert.equal(gSnap.meta.embers, 340);
assert.equal(gSnap.meta.wins, 5);
assert.equal(gSnap.customHeroes[0].name, 'GuestKnight');
assert.equal(gSnap.battleReports[0].id, 'br_g1');
assert.equal(gSnap.saveSlots.slot1.run.wave, 4);
assert.equal(gSnap.bugReports[0].text, 'test bug');
assert.equal(gSnap.audioPrefs.musicEnabled, false);
assert.deepEqual(gSnap.accountSnapshot.ownedItems, ['sword_ember', 'hero_ironclad']);

// 11. Cross-account data isolation: Guest -> User A allowed; User A -> User B blocked & wiped!
const oStore = makeMemStorage();
setDataOwner('guest', oStore);
assert.equal(canMigrateLocalToUser('11111111-1111-1111-1111-111111111111', oStore), true, 'Guest data must migrate on Sign Up');
setDataOwner('11111111-1111-1111-1111-111111111111', oStore);
oStore.setItem('fateforge_meta_v2', JSON.stringify({ embers: 999 }));
oStore.setItem('fateforge_battle_reports_v1', JSON.stringify([{ id: 'a_rep' }]));
assert.equal(canMigrateLocalToUser('11111111-1111-1111-1111-111111111111', oStore), true, 'Same user keeps local data');
assert.equal(canMigrateLocalToUser('22222222-2222-2222-2222-222222222222', oStore), false, 'User B MUST NOT inherit User A local cache');
clearCloudOwnedLocalCache(oStore);
assert.equal(oStore.getItem('fateforge_meta_v2'), null);
assert.equal(oStore.getItem('fateforge_battle_reports_v1'), null);
assert.equal(getDataOwner(oStore), 'guest');

// 12. Purchase receipt & permanent inventory row builders (unique ids, clamped bounds, dedupe)!
const pRows = buildPurchaseRows('11111111-1111-1111-1111-111111111111', [
  { receiptId: 'pur_a', id: 'pack_royal', name: 'Royal Box', category: 'bundle', price: '$6.99', embers: 900, gems: 25, coins: 35, mode: 'simulated_iap', at: '2026-12-30T10:00:00Z' },
  { receiptId: 'pur_b', id: 'sword_ember', name: 'Emberbrand', category: 'sword', price: '45 Emb', embers: -45, gems: -5, mode: 'ember_store', at: 'bad-date' },
]);
assert.equal(pRows.length, 2);
assert.equal(pRows[0].id, 'pur_a');
assert.equal(pRows[0].embers_delta, 900);
assert.equal(pRows[1].category, 'sword');
assert.equal(pRows[1].gems_delta, 0, 'negative gems must clamp to 0');
assert.equal(pRows[1].mode, 'ember_store');

const iRows = buildInventoryRows('11111111-1111-1111-1111-111111111111', ['hero_ironclad', 'sword_ember', 'sword_ember', 'emote_gg', 'theme_frost']);
assert.equal(iRows.length, 4, 'inventory rows must dedupe');
assert.deepEqual(iRows.map((x) => x.item_type), ['character', 'sword', 'emote', 'theme']);

console.log('✓ Supabase Security & Sync Audit Test Suite PASSED (12/12 groups verified)!');
