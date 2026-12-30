/**
 * LongLast Tebex Headless checkout client.
 * No Tebex credentials or privileged Supabase keys are shipped to the game.
 */
import { SUPABASE_CONFIG, normalizeBaseUrl } from './supabase_config.js';
import { getCloudSession, isCloudSignedIn } from './supabase_sync.js';

function makeRequestId() {
  try {
    if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
      return crypto.randomUUID();
    }
    if (typeof crypto !== 'undefined' && typeof crypto.getRandomValues === 'function') {
      const bytes = new Uint8Array(16);
      crypto.getRandomValues(bytes);
      bytes[6] = (bytes[6] & 0x0f) | 0x40;
      bytes[8] = (bytes[8] & 0x3f) | 0x80;
      const hex = Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
      return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
    }
  } catch { /* use fallback below */ }
  const seed = `${Date.now().toString(16)}${Math.random().toString(16).slice(2)}`.padEnd(32, '0').slice(0, 32);
  return `${seed.slice(0, 8)}-${seed.slice(8, 12)}-4${seed.slice(13, 16)}-a${seed.slice(17, 20)}-${seed.slice(20, 32)}`;
}

function getSessionHeaders() {
  if (!isCloudSignedIn()) throw new Error('Sign in to your LongLast account before purchasing.');
  const session = getCloudSession();
  if (!session?.access_token) throw new Error('Your session has expired. Sign in again.');
  return {
    apikey: SUPABASE_CONFIG.anonKey,
    Authorization: `Bearer ${session.access_token}`,
    'Content-Type': 'application/json',
  };
}

async function readJsonResponse(response) {
  const raw = await response.text();
  let data = null;
  try { data = raw ? JSON.parse(raw) : null; } catch { /* handled below */ }
  if (!response.ok) {
    const message = data?.error || data?.message || data?.msg || `Request failed (${response.status}).`;
    throw new Error(String(message).slice(0, 220));
  }
  if (!data || typeof data !== 'object') throw new Error('The payment service returned an invalid response.');
  return data;
}

export async function createTebexCheckout(productId) {
  const id = String(productId || '').trim();
  if (!/^[a-z0-9_]{3,64}$/i.test(id)) throw new Error('Invalid store product.');
  const headers = getSessionHeaders();
  const response = await fetch(`${normalizeBaseUrl()}/functions/v1/tebex-create-checkout`, {
    method: 'POST',
    headers,
    body: JSON.stringify({ product_id: id, request_id: makeRequestId() }),
  });
  const data = await readJsonResponse(response);
  const checkoutUrl = data.checkout_url || data.data?.checkout_url;
  const orderId = data.order_id || data.data?.order_id;
  if (typeof checkoutUrl !== 'string' || typeof orderId !== 'string') {
    throw new Error('The payment service did not return a checkout session.');
  }
  const url = new URL(checkoutUrl);
  if (url.protocol !== 'https:' || !['checkout.tebex.io', 'pay.tebex.io'].includes(url.hostname)) {
    throw new Error('The payment service returned an unsafe checkout URL.');
  }
  return { checkoutUrl: url.toString(), orderId };
}

export async function getTebexOrderStatus(orderId) {
  const id = String(orderId || '').trim();
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(id)) {
    throw new Error('Invalid order reference.');
  }
  const headers = getSessionHeaders();
  const query = new URLSearchParams({
    id: `eq.${id}`,
    select: 'id,status,product_name,expected_amount,expected_currency,embers_delta,gems_delta,coins_delta,created_at,paid_at,fulfilled_at,processing_error',
    limit: '1',
  });
  const response = await fetch(`${normalizeBaseUrl()}/rest/v1/tebex_orders?${query.toString()}`, {
    method: 'GET',
    headers: { apikey: headers.apikey, Authorization: headers.Authorization, Accept: 'application/json' },
  });
  const rows = await readJsonResponse(response);
  if (!Array.isArray(rows) || !rows[0]) throw new Error('Order not found for this account.');
  return rows[0];
}
