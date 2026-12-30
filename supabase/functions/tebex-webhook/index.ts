import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const encoder = new TextEncoder();
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info, x-signature",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

type AdminKey = { key: string; isJwt: boolean };

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
}

function toHex(bytes: Uint8Array): string {
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

async function tebexSignature(rawBody: string, secret: string): Promise<string> {
  const bodyHash = toHex(new Uint8Array(await crypto.subtle.digest("SHA-256", encoder.encode(rawBody))));
  const key = await crypto.subtle.importKey(
    "raw", encoder.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"],
  );
  const mac = await crypto.subtle.sign("HMAC", key, encoder.encode(bodyHash));
  return toHex(new Uint8Array(mac));
}

function getAdminApiKey(): AdminKey | null {
  const legacy = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (legacy) return { key: legacy, isJwt: true };
  const raw = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (raw) {
    try {
      const keys = JSON.parse(raw);
      const key = keys?.default;
      if (typeof key === "string" && key.length) return { key, isJwt: !key.startsWith("sb_secret_") };
    } catch { /* do not log environment data */ }
  }
  return null;
}

function cleanString(value: unknown, max: number): string | null {
  if (typeof value !== "string") return null;
  const result = value.trim().replace(/[\u0000-\u001F\u007F]/g, "").slice(0, max);
  return result.length ? result : null;
}

function isUuid(value: unknown): value is string {
  return typeof value === "string" &&
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

function adminHeaders(key: AdminKey, extra: Record<string, string> = {}): HeadersInit {
  const headers: Record<string, string> = {
    apikey: key.key,
    "Content-Type": "application/json",
    ...extra,
  };
  if (key.isJwt) headers.Authorization = `Bearer ${key.key}`;
  return headers;
}

async function adminRequest(
  supabaseUrl: string,
  key: AdminKey,
  path: string,
  method = "GET",
  body?: unknown,
  prefer?: string,
): Promise<any> {
  const extra = prefer ? { Prefer: prefer } : {};
  const response = await fetch(`${supabaseUrl.replace(/\/+$/, "")}${path}`, {
    method,
    headers: adminHeaders(key, extra),
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const raw = await response.text();
  let parsed: any = null;
  try { parsed = raw ? JSON.parse(raw) : null; } catch { /* empty or non-JSON */ }
  if (!response.ok) {
    throw new Error(`Supabase request failed (${response.status}).`);
  }
  return parsed;
}

async function markEvent(
  supabaseUrl: string,
  key: AdminKey,
  eventId: string,
  status: "received" | "pending_mapping" | "processed" | "ignored" | "failed",
  error: string | null = null,
  orderId: string | null = null,
): Promise<void> {
  await adminRequest(
    supabaseUrl, key,
    `/rest/v1/tebex_webhook_events?event_id=eq.${encodeURIComponent(eventId)}`,
    "PATCH",
    {
      processing_status: status,
      processing_error: error ? error.slice(0, 500) : null,
      ...(orderId ? { order_id: orderId } : {}),
      ...(status === "processed" || status === "ignored" ? { processed_at: new Date().toISOString() } : {}),
    },
    "return=minimal",
  );
}

async function findOrder(
  supabaseUrl: string,
  key: AdminKey,
  orderId: string | null,
  transactionId: string | null,
): Promise<any | null> {
  let path = "";
  if (orderId && isUuid(orderId)) {
    path = `/rest/v1/tebex_orders?id=eq.${encodeURIComponent(orderId)}&select=id,user_id,product_id,product_name,package_id,category,expected_amount,expected_currency,embers_delta,gems_delta,coins_delta,basket_ident,status,transaction_id&limit=1`;
  } else if (transactionId) {
    path = `/rest/v1/tebex_orders?transaction_id=eq.${encodeURIComponent(transactionId)}&select=id,user_id,product_id,product_name,package_id,category,expected_amount,expected_currency,embers_delta,gems_delta,coins_delta,basket_ident,status,transaction_id&limit=1`;
  } else {
    return null;
  }
  const rows = await adminRequest(supabaseUrl, key, path);
  return Array.isArray(rows) ? rows[0] || null : null;
}

function getBasketCustom(subject: any): any {
  const candidates = [
    subject?.custom,
    subject?.basket?.custom,
    subject?.checkout?.custom,
  ];
  return candidates.find((value) => value && typeof value === "object" && !Array.isArray(value)) || null;
}

function extractOrderId(subject: any): string | null {
  const basketCustom = getBasketCustom(subject);
  const values = [
    basketCustom?.longlast_order_id,
    basketCustom?.order_id,
    subject?.products?.[0]?.custom?.longlast_order_id,
    subject?.products?.[0]?.custom?.order_id,
  ];
  return values.find((v) => isUuid(v)) || null;
}

async function setOrderStatus(
  supabaseUrl: string,
  key: AdminKey,
  orderId: string,
  status: "failed" | "cancelled" | "refunded" | "disputed" | "review" | "fulfilled",
  error: string | null,
  transactionId?: string | null,
): Promise<void> {
  const patch: Record<string, unknown> = { status, processing_error: error };
  if (status === "refunded") patch.refunded_at = new Date().toISOString();
  if (transactionId) patch.transaction_id = transactionId;
  await adminRequest(
    supabaseUrl, key,
    `/rest/v1/tebex_orders?id=eq.${encodeURIComponent(orderId)}`,
    "PATCH", patch, "return=minimal",
  );
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);

  const webhookSecret = Deno.env.get("TEBEX_WEBHOOK_SECRET");
  if (!webhookSecret) return json({ error: "Webhook receiver is not configured." }, 503);

  const signature = req.headers.get("X-Signature");
  if (!signature) return json({ error: "Missing webhook signature." }, 401);

  const rawBody = await req.text();
  if (!rawBody || rawBody.length > 262144) return json({ error: "Invalid webhook body size." }, 413);

  let expectedSignature: string;
  try {
    expectedSignature = await tebexSignature(rawBody, webhookSecret);
  } catch {
    return json({ error: "Could not verify webhook signature." }, 500);
  }
  if (!safeEqual(signature.trim().toLowerCase(), expectedSignature)) {
    return json({ error: "Invalid webhook signature." }, 401);
  }

  let event: any;
  try { event = JSON.parse(rawBody); } catch { return json({ error: "Invalid JSON body." }, 400); }

  const eventId = cleanString(event?.id, 96);
  const eventType = cleanString(event?.type, 80);
  if (!eventId || !eventType) return json({ error: "Missing event ID or type." }, 400);

  // Tebex endpoint validation requires this exact acknowledgement.
  if (eventType === "validation.webhook") return json({ id: eventId }, 200);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const adminKey = getAdminApiKey();
  if (!supabaseUrl || !adminKey) return json({ error: "Database connection is not configured." }, 503);

  const subject = event?.subject && typeof event.subject === "object" ? event.subject : {};
  const products = Array.isArray(subject.products) ? subject.products.slice(0, 10) : [];
  const normalizedProducts = products.map((p: any) => ({
    package_id: p?.id === undefined || p?.id === null ? null : String(p.id).slice(0, 32),
    name: cleanString(p?.name, 80),
    quantity: Math.max(1, Math.min(99, Number.isFinite(Number(p?.quantity)) ? Math.floor(Number(p.quantity)) : 1)),
    base_price: p?.base_price && typeof p.base_price === "object"
      ? { amount: Number.isFinite(Number(p.base_price.amount)) ? Number(p.base_price.amount) : null, currency: cleanString(p.base_price.currency, 8) }
      : null,
    paid_price: p?.paid_price && typeof p.paid_price === "object"
      ? { amount: Number.isFinite(Number(p.paid_price.amount)) ? Number(p.paid_price.amount) : null, currency: cleanString(p.paid_price.currency, 8) }
      : null,
  }));
  const transactionId = cleanString(subject?.transaction_id, 96);
  const eventDate = typeof event?.date === "string" && !Number.isNaN(Date.parse(event.date))
    ? new Date(event.date).toISOString() : null;
  const customerUsername = cleanString(subject?.customer?.username?.username, 64);

  const eventRow = {
    event_id: eventId,
    event_type: eventType,
    transaction_id: transactionId,
    event_date: eventDate,
    player_username: customerUsername,
    products: normalizedProducts,
    processing_status: "received",
  };

  try {
    await adminRequest(
      supabaseUrl, adminKey,
      "/rest/v1/tebex_webhook_events?on_conflict=event_id",
      "POST", eventRow, "resolution=ignore-duplicates,return=minimal",
    );
    const savedRows = await adminRequest(
      supabaseUrl, adminKey,
      `/rest/v1/tebex_webhook_events?event_id=eq.${encodeURIComponent(eventId)}&select=processing_status&limit=1`,
    );
    const saved = Array.isArray(savedRows) ? savedRows[0] : null;
    if (saved?.processing_status === "processed" || saved?.processing_status === "ignored") {
      return json({ id: eventId, received: true, duplicate: true }, 200);
    }

    const actionable = eventType.startsWith("payment.");
    if (!actionable) {
      await markEvent(supabaseUrl, adminKey, eventId, "ignored", null);
      return json({ id: eventId, received: true }, 200);
    }

    const customOrderId = extractOrderId(subject);
    const order = await findOrder(supabaseUrl, adminKey, customOrderId, transactionId);
    if (!order) {
      await markEvent(supabaseUrl, adminKey, eventId, "pending_mapping", "No matching LongLast order reference was present in this Tebex event.");
      return json({ id: eventId, received: true, pending_mapping: true }, 200);
    }

    const isCompleted = eventType === "payment.completed";
    if (!isCompleted) {
      if (eventType === "payment.declined") {
        await setOrderStatus(supabaseUrl, adminKey, order.id, "failed", "Tebex reported that the payment was declined.", transactionId);
      } else if (eventType === "payment.refunded") {
        await setOrderStatus(supabaseUrl, adminKey, order.id, "refunded", "Tebex refund recorded. Wallet reversal requires review because game currency may already have been spent.", transactionId);
      } else if (eventType === "payment.dispute.opened" || eventType === "payment.dispute.lost") {
        await setOrderStatus(supabaseUrl, adminKey, order.id, "disputed", "Tebex payment dispute recorded. Wallet balance requires manual review.", transactionId);
      } else if (eventType === "payment.dispute.won") {
        await setOrderStatus(supabaseUrl, adminKey, order.id, order.status === "disputed" ? "fulfilled" : "review", null, transactionId);
      } else if (eventType === "payment.dispute.closed") {
        await setOrderStatus(supabaseUrl, adminKey, order.id, "review", "Tebex dispute closed. Check the final financial outcome before changing player currency.", transactionId);
      } else {
        await markEvent(supabaseUrl, adminKey, eventId, "ignored", null, order.id);
        return json({ id: eventId, received: true }, 200);
      }
      await markEvent(supabaseUrl, adminKey, eventId, "processed", null, order.id);
      return json({ id: eventId, received: true }, 200);
    }

    // Tebex documents payment status ID 1 as Complete. Missing or any other
    // status is held for review rather than granting currency.
    if (Number(subject?.status?.id) !== 1) {
      await setOrderStatus(supabaseUrl, adminKey, order.id, "review", "Tebex payment.completed event did not contain status ID 1 (Complete).", transactionId);
      await markEvent(supabaseUrl, adminKey, eventId, "pending_mapping", "Payment status did not match Complete (ID 1).", order.id);
      return json({ id: eventId, received: true, pending_mapping: true }, 200);
    }

    if (!transactionId) {
      await setOrderStatus(supabaseUrl, adminKey, order.id, "review", "Completed payment did not contain a transaction ID.");
      await markEvent(supabaseUrl, adminKey, eventId, "pending_mapping", "Missing transaction ID.", order.id);
      return json({ id: eventId, received: true, pending_mapping: true }, 200);
    }

    if (order.status === "fulfilled") {
      await markEvent(supabaseUrl, adminKey, eventId, "processed", null, order.id);
      return json({ id: eventId, received: true, duplicate: true }, 200);
    }

    if (order.status !== "checkout_created") {
      await setOrderStatus(supabaseUrl, adminKey, order.id, "review", "Payment arrived for an order that was not in checkout_created status.", transactionId);
      await markEvent(supabaseUrl, adminKey, eventId, "pending_mapping", "Order state did not match checkout state.", order.id);
      return json({ id: eventId, received: true, pending_mapping: true }, 200);
    }

    if (!customOrderId || customOrderId !== order.id) {
      await setOrderStatus(supabaseUrl, adminKey, order.id, "review", "Completed payment did not include the exact LongLast order reference.", transactionId);
      await markEvent(supabaseUrl, adminKey, eventId, "pending_mapping", "Missing or mismatched LongLast order metadata.", order.id);
      return json({ id: eventId, received: true, pending_mapping: true }, 200);
    }
    const customUserId = cleanString(getBasketCustom(subject)?.longlast_user_id, 64);
    if (!customUserId || customUserId !== order.user_id) {
      await setOrderStatus(supabaseUrl, adminKey, order.id, "review", "Completed payment did not include the matching LongLast player reference.", transactionId);
      await markEvent(supabaseUrl, adminKey, eventId, "pending_mapping", "Missing or mismatched LongLast player metadata.", order.id);
      return json({ id: eventId, received: true, pending_mapping: true }, 200);
    }
    const eventBasketIdent = cleanString(
      subject?.basket?.ident ?? subject?.basket_ident ?? subject?.basket_id,
      160,
    );
    if (eventBasketIdent && eventBasketIdent !== order.basket_ident) {
      await setOrderStatus(supabaseUrl, adminKey, order.id, "review", "Tebex basket identifier did not match the stored checkout basket.", transactionId);
      await markEvent(supabaseUrl, adminKey, eventId, "pending_mapping", "Basket identifier mismatch.", order.id);
      return json({ id: eventId, received: true, pending_mapping: true }, 200);
    }

    if (products.length !== 1) {
      await setOrderStatus(supabaseUrl, adminKey, order.id, "review", "Expected exactly one package in the LongLast currency-pack basket.", transactionId);
      await markEvent(supabaseUrl, adminKey, eventId, "pending_mapping", "Unexpected number of purchased packages.", order.id);
      return json({ id: eventId, received: true, pending_mapping: true }, 200);
    }

    const product = products[0];
    const packageId = String(product?.id ?? "");
    const quantity = Number(product?.quantity ?? 0);
    const baseAmount = Number(product?.base_price?.amount);
    const paidLineAmount = Number(product?.paid_price?.amount ?? product?.base_price?.amount);
    const baseCurrency = String(product?.base_price?.currency || "").toUpperCase();
    const paidCurrency = String(product?.paid_price?.currency || baseCurrency).toUpperCase();
    const totalPaidAmount = Number(subject?.price_paid?.amount);
    const totalPaidCurrency = String(subject?.price_paid?.currency || "").toUpperCase();
    const expected = Number(order.expected_amount);
    const expectedCurrency = String(order.expected_currency || "").toUpperCase();

    const priceMatches = packageId === String(order.package_id) &&
      cleanString(product?.name, 80) === order.product_name &&
      subject?.payment_sequence === "oneoff" &&
      quantity === 1 &&
      baseCurrency === expectedCurrency &&
      paidCurrency === expectedCurrency &&
      Math.abs(baseAmount - expected) <= 0.009 &&
      paidLineAmount + 0.0001 >= expected &&
      totalPaidCurrency === expectedCurrency &&
      Number.isFinite(totalPaidAmount) &&
      totalPaidAmount + 0.0001 >= expected;

    if (!priceMatches) {
      await setOrderStatus(supabaseUrl, adminKey, order.id, "review", "Tebex package, quantity, amount, or currency did not match the stored order.", transactionId);
      await markEvent(supabaseUrl, adminKey, eventId, "pending_mapping", "Package, price, or currency validation failed.", order.id);
      return json({ id: eventId, received: true, pending_mapping: true }, 200);
    }

    const paymentSummary = {
      event_type: eventType,
      transaction_id: transactionId,
      price_paid: { amount: totalPaidAmount, currency: totalPaidCurrency },
      package: {
        id: packageId,
        name: cleanString(product?.name, 80),
        quantity,
        base_price: { amount: baseAmount, currency: baseCurrency },
        paid_price: { amount: paidLineAmount, currency: paidCurrency },
      },
      event_date: eventDate,
    };

    const fulfillment = await adminRequest(
      supabaseUrl, adminKey,
      "/rest/v1/rpc/fulfill_tebex_order",
      "POST",
      {
        p_order_id: order.id,
        p_transaction_id: transactionId,
        p_webhook_event_id: eventId,
        p_paid_amount: totalPaidAmount,
        p_currency: totalPaidCurrency,
        p_payload: paymentSummary,
      },
    );

    if (!fulfillment?.ok) {
      throw new Error("Database did not confirm Tebex order fulfillment.");
    }
    return json({ id: eventId, received: true, fulfilled: true }, 200);
  } catch (error) {
    // Return 5xx only for transient processing failures so Tebex retries delivery.
    // Never log webhook bodies, customer data, or secret values.
    console.error("Tebex webhook processing failed:", cleanString(error?.message, 180) || "unknown error");
    return json({ error: "Webhook processing failed. Tebex should retry this event." }, 503);
  }
});
