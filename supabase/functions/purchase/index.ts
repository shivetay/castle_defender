// purchase (#893, ADR 0116, ADR 0167): zakupy Google Play od strony gracza. POST z JWT gracza, id gracza z tokenu.
// - `{"action": "catalog"}` → `purchase_catalog`: płatne oferty, limity, blokada; bez flagi `purchases` pusta lista;
// - `{"action": "start", "offer_id": n}` → `purchase_start`: zgoda przed zapłatą. Telefon podaje Google `account_id`
//   jako obfuscatedAccountId i `intent_id` jako obfuscatedProfileId; bez nich zakup nie da złota;
// - `{"action": "start", "kind": "castle_flag", "item": 7}` → `purchase_start_decoration`: to samo dla dekoracji z listy
//   `decorations` w katalogu (ADR 0241); wspólny produkt na rodzaj, a element pamięta zgoda;
// - `{"action": "confirm", "product_id", "purchase_token"}` → odczyt zakupu w Google, złoto, władca (#1217), portret (#1357)
//   albo dekoracja raz na token, consume.
// Wynik liczy serwer: telefon nie podaje ceny, ilości ani stanu zakupu. Tokenu zakupu nie logujemy.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { clientOutdated } from "../_shared/client_version.ts";
import { isProductId, isPurchaseToken, playAccount, settlePurchase, sha256Hex } from "../_shared/google_play.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const KEYS: Record<string, Set<string>> = {
  catalog: new Set(["action"]),
  start: new Set(["action", "offer_id", "kind", "item"]),
  confirm: new Set(["action", "product_id", "purchase_token"]),
};

// Rodzaje dekoracji za pieniądze i najwyższe id (CHECK w `cosmetic_items`); resztę rozstrzyga baza.
const DECORATIONS = new Set(["portrait_set", "portrait_ornament", "castle_flag"]);
const ITEM_MAX = 255;

// błędy z RPC (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  purchases_disabled: 409,
  google_required: 409,
  purchases_blocked: 409,
  weekly_limit: 409,
  season_limit: 409,
  already_owned: 409,
  purchase_pending: 409,
  rate_limited: 429,
  offer_unavailable: 404,
  player_not_found: 404,
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: cors });
  }
  if (req.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }
  const auth = req.headers.get("Authorization") ?? "";
  if (!auth.startsWith("Bearer ")) {
    return json({ error: "unauthorized" }, 401);
  }
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!supabaseUrl || !anonKey || !serviceKey) {
    return json({ error: "misconfigured" }, 500);
  }
  const userClient = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: auth } } });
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
  const action = typeof b.action === "string" && Object.hasOwn(KEYS, b.action) ? b.action : "";
  if (!action) {
    return json({ error: "bad_action" }, 400);
  }
  if (Object.keys(b).some((k) => !KEYS[action]!.has(k))) {
    return json({ error: "unknown_field" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }

  if (action === "catalog") {
    const { data, error } = await admin.rpc("purchase_catalog", { p_player: playerId });
    return error ? failed("purchase_catalog", error) : json(data);
  }

  // bez konta serwisowego serwer nie sprawdzi zapłaty, więc nie daje też zgody
  const sa = playAccount();
  if (!sa) {
    return json({ error: "misconfigured" }, 500);
  }

  if (action === "start") {
    const decoration = b.kind !== undefined || b.item !== undefined;
    if (decoration ? !isDecoration(b) : !isOffer(b.offer_id)) {
      return json({ error: "bad_offer" }, 400);
    }
    const rpc = decoration ? "purchase_start_decoration" : "purchase_start";
    const { data, error } = await admin.rpc(rpc, decoration
      ? { p_player: playerId, p_kind: b.kind, p_item: b.item }
      : { p_player: playerId, p_offer: b.offer_id });
    if (error) {
      return failed(rpc, error);
    }
    const row = Array.isArray(data) ? data[0] : null;
    if (!row) {
      return json({ error: "purchase_failed" }, 500);
    }
    return json({ intent_id: row.intent_id, product_id: row.product_id, account_id: row.account_id, gold: row.gold });
  }

  if (!isProductId(b.product_id) || !isPurchaseToken(b.purchase_token)) {
    return json({ error: "bad_purchase" }, 400);
  }
  const { error: limitErr } = await admin.rpc("purchase_call", { p_player: playerId });
  if (limitErr) {
    return failed("purchase_call", limitErr);
  }
  const r = await settlePurchase(admin, sa, b.product_id, b.purchase_token, await sha256Hex(playerId));
  switch (r.status) {
    case "retry":
      return json({ error: "try_again" }, 503);
    case "invalid":
      return json({ error: "bad_purchase" }, 400);
    case "wrong_account":
      return json({ error: "wrong_account" }, 409);
    default:
      return json({ status: r.status, gold: r.gold });
  }
});

function isOffer(v: unknown): boolean {
  return typeof v === "number" && Number.isSafeInteger(v) && v >= 1;
}

// Dekoracja: rodzaj i id, bez id oferty.
function isDecoration(b: Record<string, unknown>): boolean {
  return b.offer_id === undefined && typeof b.kind === "string" && DECORATIONS.has(b.kind) &&
    Number.isInteger(b.item) && (b.item as number) >= 0 && (b.item as number) <= ITEM_MAX;
}

function failed(rpc: string, error: { code?: string; message?: string; details?: string }): Response {
  const code = known(error);
  if (code) {
    return json({ error: code }, ERRORS[code]!);
  }
  console.error("purchase", rpc, error.code);
  return json({ error: "purchase_failed" }, 500);
}

// Kod błędu z `raise exception '<kod>'`; PostgREST może dodać prefiks albo przenieść treść do details.
function known(error: { code?: string; message?: string; details?: string }): string | null {
  if (error.code !== "P0001") {
    return null;
  }
  const text = `${error.message ?? ""} ${error.details ?? ""}`;
  return Object.keys(ERRORS).find((code) => new RegExp(`\\b${code}\\b`).test(text)) ?? null;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
