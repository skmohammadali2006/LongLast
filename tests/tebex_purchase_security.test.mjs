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

const { readFile } = await import('node:fs/promises');
const [checkoutSource, webhookSource, bootstrapSchema, walletMigration] = await Promise.all([
  readFile(new URL('../supabase/functions/tebex-create-checkout/index.ts', import.meta.url), 'utf8'),
  readFile(new URL('../supabase/functions/tebex-webhook/index.ts', import.meta.url), 'utf8'),
  readFile(new URL('../supabase/schema.sql', import.meta.url), 'utf8'),
  readFile(new URL('../supabase/migrations/20261231000300_preserve_paid_wallet_first_sync.sql', import.meta.url), 'utf8'),
]);

assert.match(checkoutSource, /auth\/v1\/user/, 'Checkout must verify the Supabase bearer token');
assert.match(checkoutSource, /active=eq\.true/, 'Checkout must reject inactive package mappings');
assert.match(checkoutSource, /package_id: String\(mapping\.package_id\), quantity: 1/, 'Checkout must add one server-mapped package');
assert.match(checkoutSource, /username: tebexUsername/, 'Tebex basket must be associated with the signed-in game username');
assert.match(checkoutSource, /longlast_order_id: order\.id/, 'Checkout must bind the Tebex basket to a unique LongLast order');
assert.match(checkoutSource, /apiType !== "single"/, 'Checkout must reject subscriptions');
assert.match(checkoutSource, /apiPackageName !== mapping\.product_name/, 'Checkout must verify the Tebex package name');
assert.match(checkoutSource, /basketPackage\?\.name/, 'Checkout must verify the final basket package name');
assert.match(checkoutSource, /basketBasePrice/, 'Checkout must verify the final basket amount');
assert.match(checkoutSource, /basketCurrency/, 'Checkout must verify the final basket currency');

assert.match(webhookSource, /X-Signature/, 'Webhook must verify Tebex signatures');
assert.match(webhookSource, /crypto\.subtle\.digest\("SHA-256"/, 'Webhook must hash the raw body');
assert.match(webhookSource, /customOrderId !== order\.id/, 'Webhook must require the exact matching order metadata');
assert.match(webhookSource, /customUserId !== order\.user_id/, 'Webhook must require the matching player UUID');
assert.match(webhookSource, /Number\(subject\?\.status\?\.id\) !== 1/, 'Webhook must require Tebex Complete status');
assert.match(webhookSource, /subject\?\.payment_sequence === "oneoff"/, 'Webhook must require a one-time purchase');
assert.match(webhookSource, /cleanString\(product\?\.name, 80\) === order\.product_name/, 'Webhook must verify the purchased product name');
assert.match(webhookSource, /fulfill_tebex_order/, 'Webhook must use the atomic database fulfillment function');

assert.match(bootstrapSchema, /paid_embers integer not null default 0/, 'Bootstrap schema must track paid currency separately');
assert.match(bootstrapSchema, /purchases_insert_own[\s\S]*mode <> 'tebex_headless'/, 'Clients must not insert Tebex purchase receipts');
assert.match(bootstrapSchema, /embers integer not null default 120/, 'New profiles must retain the configured starter Embers');
assert.match(walletMigration, /greatest\(0::bigint, p_local_embers::bigint - v_profile\.embers::bigint\)/, 'First sync must not reduce cloud wallet without a baseline');

console.log('✓ Tebex purchase security tests passed (8 packs, authenticated checkout, signed webhook, order binding, protected paid wallet).');
