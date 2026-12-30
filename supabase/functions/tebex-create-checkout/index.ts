import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

type AdminKey = { key: string; isJwt: boolean };
type JsonObject = Record<string, unknown>;

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json; charset=utf-8" },
  });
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
    } catch { /* no secret values are logged */ }
  }
  return null;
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

function cleanString(value: unknown, max: number): string | null {
  if (typeof value !== "string") return null;
  const s = value.trim().replace(/[\u0000-\u001F\u007F]/g, "").slice(0, max);
  return s.length ? s : null;
}

async function readJson(response: Response): Promise<any> {
  const raw = await response.text();
  let body: any = null;
  try { body = raw ? JSON.parse(raw) : null; } catch { /* handled by status below */ }
  if (!response.ok) {
    const detail = cleanString(body?.detail || body?.message || body?.error || body?.title, 180);
    throw new Error(detail || `Upstream request failed (${response.status}).`);
  }
  return body;
}

async function adminRequest(
  baseUrl: string,
  key: AdminKey,
  path: string,
  method = "GET",
  body?: unknown,
  prefer?: string,
): Promise<any> {
  const headers = adminHeaders(key, prefer ? { Prefer: prefer } : {});
  const response = await fetch(`${baseUrl.replace(/\/+$/, "")}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return await readJson(response);
}

function safeCheckoutUrl(value: unknown): string | null {
  if (typeof value !== "string") return null;
  try {
    const u = new URL(value);
    if (u.protocol !== "https:" || !["checkout.tebex.io", "pay.tebex.io"].includes(u.hostname)) return null;
    return u.toString();
  } catch {
    return null;
  }
}

function parsePriceLabel(value: unknown): number | null {
  if (typeof value !== "string") return null;
  const match = value.trim().match(/^\$([0-9]{1,5}(?:\.[0-9]{1,2})?)$/);
  if (!match) return null;
  const amount = Number(match[1]);
  return Number.isFinite(amount) && amount > 0 ? Math.round(amount * 100) / 100 : null;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const adminKey = getAdminApiKey();
  const publicToken = Deno.env.get("TEBEX_PUBLIC_TOKEN") || Deno.env.get("TEBEX_API_KEY");
  const currency = (Deno.env.get("TEBEX_CURRENCY") || "USD").toUpperCase();
  if (!supabaseUrl || !adminKey) return json({ error: "Checkout service is not configured." }, 503);
  if (!publicToken) return json({ error: "Tebex Headless public token is not configured." }, 503);
  if (!/^[A-Z]{3}$/.test(currency)) return json({ error: "Tebex currency configuration is invalid." }, 503);

  const authorization = req.headers.get("Authorization") || "";
  if (!/^Bearer\s+\S+/i.test(authorization)) return json({ error: "Sign in before purchasing." }, 401);

  // Verify the bearer token against Supabase Auth. Never accept a user ID from the client.
  const authApiKey = Deno.env.get("SUPABASE_ANON_KEY") || Deno.env.get("SUPABASE_PUBLISHABLE_KEY") || adminKey.key;
  let user: any;
  try {
    const authResponse = await fetch(`${supabaseUrl.replace(/\/+$/, "")}/auth/v1/user`, {
      headers: { apikey: authApiKey, Authorization: authorization },
    });
    if (!authResponse.ok) return json({ error: "Your session is invalid or has expired." }, 401);
    user = await authResponse.json();
  } catch {
    return json({ error: "Could not verify your LongLast session." }, 503);
  }

  const userId = cleanString(user?.id, 64);
  if (!userId || !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(userId)) {
    return json({ error: "Authenticated player identity is invalid." }, 401);
  }

  let requestBody: any;
  try { requestBody = await req.json(); } catch { return json({ error: "Invalid JSON request." }, 400); }
  const productId = cleanString(requestBody?.product_id, 64);
  const requestId = cleanString(requestBody?.request_id, 64);
  if (!productId || !/^[a-z0-9_]{3,64}$/i.test(productId)) return json({ error: "Invalid store product." }, 400);
  if (!requestId || !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(requestId)) {
    return json({ error: "Invalid checkout request reference." }, 400);
  }

  try {
    const mappings = await adminRequest(
      supabaseUrl, adminKey,
      `/rest/v1/tebex_package_mappings?product_id=eq.${encodeURIComponent(productId)}&active=eq.true&select=package_id,product_id,product_name,category,price_label,embers_delta,gems_delta,coins_delta&limit=1`,
    );
    const mapping = Array.isArray(mappings) ? mappings[0] : null;
    if (!mapping) {
      return json({ error: "This package is not enabled for checkout yet." }, 409);
    }

    const amount = parsePriceLabel(mapping.price_label);
    if (amount === null) return json({ error: "The configured game price is invalid. Contact support." }, 409);
    if (!["currency_pack", "bundle"].includes(String(mapping.category))) {
      return json({ error: "This package is not a supported real-money product." }, 409);
    }

    // Same request ID always resolves to the same order. It cannot create duplicate baskets.
    const orderQuery = `/rest/v1/tebex_orders?user_id=eq.${encodeURIComponent(userId)}&client_request_id=eq.${encodeURIComponent(requestId)}&select=id,status,checkout_url,basket_ident,product_id,product_name&limit=1`;
    const existingRows = await adminRequest(supabaseUrl, adminKey, orderQuery);
    const existing = Array.isArray(existingRows) ? existingRows[0] : null;
    if (existing) {
      if (existing.product_id !== productId) return json({ error: "Checkout request ID was already used for another product." }, 409);
      if (existing.status === "checkout_created" && safeCheckoutUrl(existing.checkout_url)) {
        return json({ success: true, order_id: existing.id, checkout_url: existing.checkout_url, reused: true });
      }
      return json({ error: "This checkout request is already being processed. Start a new checkout if needed." }, 409);
    }

    // Keep the current app catalog and Tebex product aligned. No client-supplied price is trusted.
    const packageUrl = `https://headless.tebex.io/api/accounts/${encodeURIComponent(publicToken)}/packages/${encodeURIComponent(String(mapping.package_id))}`;
    const packageResponse = await readJson(await fetch(packageUrl, { headers: { Accept: "application/json" } }));
    const packageInfo = packageResponse?.data || packageResponse;
    const apiPackageId = String(packageInfo?.id ?? "");
    const apiPackageName = cleanString(packageInfo?.name, 80);
    const apiPrice = Number(packageInfo?.base_price);
    const apiCurrency = String(packageInfo?.currency || "").toUpperCase();
    const apiType = String(packageInfo?.type || "").toLowerCase();
    if (apiPackageId !== String(mapping.package_id) || apiPackageName !== mapping.product_name ||
        !Number.isFinite(apiPrice) || Math.abs(apiPrice - amount) > 0.009 ||
        apiCurrency !== currency || apiType !== "single") {
      return json({ error: "Tebex package details do not match the LongLast one-time purchase configuration." }, 409);
    }

    const orderRows = await adminRequest(
      supabaseUrl, adminKey,
      "/rest/v1/tebex_orders?on_conflict=user_id,client_request_id",
      "POST",
      {
        user_id: userId,
        client_request_id: requestId,
        product_id: mapping.product_id,
        product_name: mapping.product_name,
        package_id: String(mapping.package_id),
        category: mapping.category,
        expected_amount: amount,
        expected_currency: currency,
        embers_delta: Number(mapping.embers_delta) || 0,
        gems_delta: Number(mapping.gems_delta) || 0,
        coins_delta: Number(mapping.coins_delta) || 0,
        status: "pending",
      },
      "resolution=ignore-duplicates,return=representation",
    );
    let order = Array.isArray(orderRows) ? orderRows[0] : null;
    if (!order) {
      const rows = await adminRequest(supabaseUrl, adminKey, orderQuery);
      order = Array.isArray(rows) ? rows[0] : null;
    }
    if (!order?.id) return json({ error: "Could not create a secure payment order." }, 503);

    const profileRows = await adminRequest(
      supabaseUrl, adminKey,
      `/rest/v1/profiles?id=eq.${encodeURIComponent(userId)}&select=username&limit=1`,
    );
    const profile = Array.isArray(profileRows) ? profileRows[0] : null;
    const tebexUsername = cleanString(
      profile?.username || user?.user_metadata?.username,
      64,
    );
    if (!tebexUsername) {
      return json({ error: "Your LongLast player profile is not ready for Tebex checkout." }, 409);
    }

    const accountBase = `https://headless.tebex.io/api/accounts/${encodeURIComponent(publicToken)}`;
    try {
      const basketResponse = await readJson(await fetch(`${accountBase}/baskets`, {
        method: "POST",
        headers: { "Content-Type": "application/json", Accept: "application/json" },
        body: JSON.stringify({
          username: tebexUsername,
          email: cleanString(user?.email, 254),
          complete_auto_redirect: false,
          custom: {
            longlast_order_id: order.id,
            longlast_user_id: userId,
            longlast_product_id: productId,
            longlast_schema: 1,
          },
        }),
      }));
      const basket = basketResponse?.data || basketResponse;
      const basketIdent = cleanString(basket?.ident, 160);
      if (!basketIdent) throw new Error("Tebex did not return a basket identifier.");

      const addResponse = await readJson(await fetch(
        `https://headless.tebex.io/api/baskets/${encodeURIComponent(basketIdent)}/packages`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json", Accept: "application/json" },
          body: JSON.stringify({ package_id: String(mapping.package_id), quantity: 1 }),
        },
      ));
      const addedBasket = addResponse?.data || addResponse;
      const finalResponse = await readJson(await fetch(`${accountBase}/baskets/${encodeURIComponent(basketIdent)}`, {
        headers: { Accept: "application/json" },
      }));
      const finalBasket = finalResponse?.data || finalResponse || addedBasket;
      const packages = Array.isArray(finalBasket?.packages) ? finalBasket.packages : [];
      const basketPackage = packages.find((p: any) => String(p?.id) === String(mapping.package_id));
      const quantity = Number(basketPackage?.in_basket?.quantity ?? basketPackage?.quantity ?? basketPackage?.qty ?? 0);
      const basketCurrency = String(finalBasket?.currency || "").toUpperCase();
      const basketBasePrice = Number(finalBasket?.base_price);
      if (packages.length !== 1 || !basketPackage ||
          cleanString(basketPackage?.name, 80) !== mapping.product_name || quantity !== 1 ||
          basketCurrency !== currency || !Number.isFinite(basketBasePrice) ||
          Math.abs(basketBasePrice - amount) > 0.009) {
        throw new Error("Tebex basket does not match the selected LongLast package.");
      }
      const checkoutUrl = safeCheckoutUrl(finalBasket?.links?.checkout || addedBasket?.links?.checkout || basket?.links?.checkout);
      if (!checkoutUrl) throw new Error("Tebex did not return a valid checkout URL.");

      const updated = await adminRequest(
        supabaseUrl, adminKey,
        `/rest/v1/tebex_orders?id=eq.${encodeURIComponent(order.id)}&user_id=eq.${encodeURIComponent(userId)}`,
        "PATCH",
        {
          basket_ident: basketIdent,
          checkout_url: checkoutUrl,
          status: "checkout_created",
          checkout_created_at: new Date().toISOString(),
          payload: { basket_currency: basketCurrency, basket_base_price: basketBasePrice },
        },
        "return=minimal",
      );
      return json({ success: true, order_id: order.id, checkout_url: checkoutUrl });
    } catch (error) {
      await adminRequest(
        supabaseUrl, adminKey,
        `/rest/v1/tebex_orders?id=eq.${encodeURIComponent(order.id)}`,
        "PATCH",
        { status: "failed", processing_error: cleanString(error?.message, 500) || "Tebex basket creation failed." },
        "return=minimal",
      ).catch(() => null);
      throw error;
    }
  } catch (error) {
    // Do not return environment values, credentials, or upstream response bodies.
    const message = cleanString(error?.message, 180) || "Could not create Tebex checkout.";
    return json({ error: message }, 502);
  }
});
