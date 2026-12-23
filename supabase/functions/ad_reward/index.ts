// ad_reward (#33, ADR 0074): reklamy z nagrodą AdMob z weryfikacją po stronie serwera (SSV).
//
// POST (JWT gracza): `{"offer_id": n, "resource": r?}` woła `public.ad_start` (flaga ads, oferta za reklamę,
// limity doby, zamek, budowa albo miejsce w magazynie, wybór surowca dla ×2, talon i ochrona) i zwraca nonce, który telefon podaje
// AdMob jako `custom_data`, razem z `user_id` = id gracza. Id gracza idzie wyłącznie z tokenu.
// GET (AdMob, bez JWT): callback SSV. Podpis ECDSA sprawdzamy kluczami Google (`ssv.ts`), a dopiero potem
// `public.ad_grant` przyznaje nagrodę jeden raz na transakcję i nonce. Odpowiedź 200 także przy odmowie
// (limit, przeterminowany nonce), żeby AdMob nie ponawiał; zły podpis to 403.
// Telefon nie dostaje nagrody z tej funkcji: czyta własny wiersz `ad_rewards` po nonce (RLS).
//
// `verify_jwt = false` (config.toml, wgranie z `--no-verify-jwt`), bo AdMob nie ma tokenu; POST sprawdza token sam.
// Opcjonalny sekret `ADMOB_AD_UNITS` (lista id jednostek po przecinku, sama liczba po `/`): callback z innej
// jednostki jest pomijany, więc cudza aplikacja z tym samym adresem SSV nie przyzna nagrody.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { clientOutdated } from "../_shared/client_version.ts";
import { importKeys, parseSsv, rewardFields, VERIFIER_KEYS_URL, verifySsv } from "./ssv.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const ALLOWED_KEYS = new Set(["offer_id", "resource"]);

// błędy z ad_start (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  ads_disabled: 409,
  daily_limit: 409,
  total_limit: 409,
  no_build: 409,
  storage_full: 409,
  no_castle: 409,
  bad_resource: 400,
  // talon na zwiad czeka albo ochrona magazynu trwa (#636, #638, ADR 0144)
  voucher_waiting: 409,
  protection_active: 409,
  protection_better: 409,
  too_many_pending: 429,
  // oferta wozu kupca odebrana już w tej wizycie (ADR 0174)
  bought: 409,
  // oferta z odnowieniem jeszcze się nie odnowiła (ADR 0202)
  cooldown: 409,
  offer_unavailable: 404,
  player_not_found: 404,
};

// KEYS_TTL_MS = 24 h; nieznany keyId odświeża klucze najwyżej raz na KEYS_RETRY_MS = 1 min
const KEYS_TTL_MS = 24 * 3600 * 1000;
const KEYS_RETRY_MS = 60 * 1000;
let keys = new Map<string, CryptoKey>();
let keysAt = 0;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: cors });
  }
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!supabaseUrl || !anonKey || !serviceKey) {
    return json({ error: "misconfigured" }, 500);
  }
  if (req.method === "GET") {
    return await ssv(req, supabaseUrl, serviceKey);
  }
  if (req.method === "POST") {
    return await start(req, supabaseUrl, anonKey, serviceKey);
  }
  return json({ error: "method_not_allowed" }, 405);
});

async function start(req: Request, supabaseUrl: string, anonKey: string, serviceKey: string): Promise<Response> {
  const auth = req.headers.get("Authorization") ?? "";
  if (!auth.startsWith("Bearer ")) {
    return json({ error: "unauthorized" }, 401);
  }
  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: auth } },
  });
  const { data: userData, error: userErr } = await userClient.auth.getUser();
  if (userErr || !userData.user) {
    return json({ error: "unauthorized" }, 401);
  }
  const playerId = userData.user.id;

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return json({ error: "invalid_json" }, 400);
  }
  if (typeof body !== "object" || body === null || Array.isArray(body)) {
    return json({ error: "invalid_body" }, 400);
  }
  const b = body as Record<string, unknown>;
  if (Object.keys(b).some((k) => !ALLOWED_KEYS.has(k))) {
    return json({ error: "unknown_field" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }
  if (typeof b.offer_id !== "number" || !Number.isSafeInteger(b.offer_id) || b.offer_id < 1) {
    return json({ error: "bad_offer" }, 400);
  }
  const resource = b.resource ?? null;
  if (resource !== null && (typeof resource !== "number" || !Number.isInteger(resource) || resource < 0 || resource > 2)) {
    return json({ error: "bad_resource" }, 400);
  }

  const { data, error } = await admin.rpc("ad_start", { p_player: playerId, p_offer: b.offer_id, p_resource: resource });
  if (error) {
    const code = known(error);
    if (code) {
      return json({ error: code }, ERRORS[code]!);
    }
    console.error("ad_reward ad_start", error.code);
    return json({ error: "start_failed" }, 500);
  }
  const row = Array.isArray(data) ? data[0] : null;
  if (!row) {
    return json({ error: "start_failed" }, 500);
  }
  return json({
    nonce: row.nonce,
    user_id: playerId,
    expires_at: row.expires_at,
    used_today: row.used_today,
    daily_limit: row.daily_limit,
    total_today: row.total_today,
    total_limit: row.total_limit,
  });
}

async function ssv(req: Request, supabaseUrl: string, serviceKey: string): Promise<Response> {
  const url = new URL(req.url);
  const cb = parseSsv(url.search);
  if (!cb) {
    return json({ error: "bad_request" }, 400);
  }
  const key = await keyFor(cb.keyId);
  if (!key || !(await verifySsv(cb, key))) {
    return json({ error: "bad_signature" }, 403);
  }
  // podpis się zgadza; wywołanie testowe z konsoli AdMob nie ma user_id ani custom_data
  const units = (Deno.env.get("ADMOB_AD_UNITS") ?? "").split(",").map((u) => u.trim()).filter((u) => u !== "");
  if (units.length > 0 && !units.includes(cb.params.get("ad_unit") ?? "")) {
    console.warn("ad_reward ssv foreign_unit");
    return json({ status: "ignored" });
  }
  const fields = rewardFields(cb.params);
  if (!fields) {
    return json({ status: "ignored" });
  }
  const admin = createClient(supabaseUrl, serviceKey);
  const { data, error } = await admin.rpc("ad_grant", {
    p_player: fields.player,
    p_nonce: fields.nonce,
    p_transaction: fields.transaction,
  });
  if (error) {
    // 500: AdMob ponowi callback, a ad_grant jest idempotentny po transakcji
    console.error("ad_reward ad_grant", error.code);
    return json({ error: "grant_failed" }, 500);
  }
  const row = Array.isArray(data) ? data[0] : null;
  const status = typeof row?.status === "string" ? row.status : "unknown";
  if (status !== "granted") {
    // sam status i powód, bez id gracza, nonce ani transakcji (zasada: bez danych graczy w logach)
    console.warn("ad_reward ssv", status, row?.reason ?? "");
  }
  return json({ status });
}

async function keyFor(keyId: string): Promise<CryptoKey | null> {
  const now = Date.now();
  const stale = now - keysAt > KEYS_TTL_MS;
  if (stale || (!keys.has(keyId) && now - keysAt > KEYS_RETRY_MS)) {
    try {
      const res = await fetch(VERIFIER_KEYS_URL);
      if (res.ok) {
        const fresh = await importKeys(await res.json());
        if (fresh.size > 0) {
          keys = fresh;
          keysAt = now;
        }
      } else {
        console.error("ad_reward keys", res.status);
      }
    } catch {
      console.error("ad_reward keys fetch");
    }
  }
  return keys.get(keyId) ?? null;
}

// Kod błędu z `raise exception '<kod>'`; PostgREST może dodać prefiks albo przenieść treść do details.
function known(error: { code?: string; message?: string; details?: string }): string | null {
  if (error.code !== "P0001") {
    return null;
  }
  const text = `${error.message ?? ""} ${error.details ?? ""}`;
  for (const code of Object.keys(ERRORS)) {
    if (new RegExp(`\\b${code}\\b`).test(text)) {
      return code;
    }
  }
  return null;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
