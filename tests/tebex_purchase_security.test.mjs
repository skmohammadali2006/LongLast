import assert from 'node:assert/strict';
import { CURRENCY_PACKS, purchaseCurrencyPack } from '../js/core/accounts.js';
import { createTebexCheckout } from '../js/core/tebex.js';
import { buildPurchaseRows } from '../js/core/supabase_sync.js';

const expected = new Map([
  ['pack_emb_s', [150, 0, 0]],
  ['pack_emb_m', [550, 0, 0]],
  ['pack_emb_l', [2200, 0, 0]],
  ['pack_gem_s', [0, 8, 0]],
  ['pack_gem_l', [0, 50, 0]],
  ['pack_coin_s', [0, 0, 12]],
  ['pack_coin_l', [0, 0, 75]],
  ['pack_royal', [900, 25, 35]],
]);

assert.equal(CURRENCY_PACKS.length, 8, 'LongLast must expose exactly eight Tebex currency packs');
for (const pack of CURRENCY_PACKS) {
  const rewards = expected.get(pack.id);
  assert.ok(rewards, `Unexpected real-money pack: ${pack.id}`);
  assert.deepEqual([pack.embers, pack.gems, pack.coins], rewards, `Reward mismatch for ${pack.id}`);
}
assert.equal(expected.size, CURRENCY_PACKS.length, 'All mapped packs must exist in the game catalog');

const account = {
  id: 'acc_test',
  embers: 123,
  bankedGems: 7,
  bankedCoins: 4,
  purchaseHistory: [],
};
const before = JSON.stringify(account);
const legacyResult = purchaseCurrencyPack(account, 'pack_emb_s');
assert.equal(legacyResult.ok, false, 'Legacy simulated IAP must fail closed');
assert.equal(JSON.stringify(account), before, 'Legacy client call must not change balances or history');

const rows = buildPurchaseRows('11111111-1111-1111-1111-111111111111', [
  { receiptId: 'ordinary_receipt', id: 'sword_ember', name: 'Emberbrand', category: 'sword', price: '45 Emb', embers: -45, mode: 'ember_store' },
  { receiptId: 'server_receipt', id: 'pack_emb_s', name: 'Spark Pouch', category: 'currency_pack', price: '$0.99', embers: 150, mode: 'tebex_headless' },
]);
assert.equal(rows.length, 1, 'Client sync must not upload server-authored Tebex receipts');
assert.equal(rows[0].id, 'ordinary_receipt');

await assert.rejects(
  () => createTebexCheckout('pack_emb_s'),
  /Sign in to your LongLast account/,
  'Checkout helper must require a valid cloud session before network access',
);

console.log('✓ Tebex purchase security tests passed (8 packages, fail-closed legacy path, receipt filtering, session gate).');
