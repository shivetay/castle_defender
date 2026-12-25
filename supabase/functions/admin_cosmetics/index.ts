// admin_cosmetics (#1068, ADR 0157, ADR 0158): kosmetyka od strony panelu admina (`castle_defender_admin`).
// Rolę admina sprawdza serwer: użytkownik z tokenu (Supabase Auth, `auth.getUser`) musi mieć
// `app_metadata.role = 'admin'` (gracz nie zmieni app_metadata). Dopiero wtedy funkcja woła jako service_role:
// - `{"action": "catalog"}` → `public.cosmetics_catalog` (katalog z liczbą graczy, którzy mają element);
// - `{"action": "find", "query": "bol"}` → `public.mail_find_players` (nick albo uuid, do 20 wyników, jak w Poczcie);
// - `{"action": "player", "player": uuid}` → `public.cosmetics_player` (nick i odblokowania ze źródłem);
// - `{"action": "grant", "player", "kind", "item", "reason"}` → `public.cosmetics_grant` (tylko element z `admin`
//   w sposobie zdobycia, źródło `admin`, wpis w logu z id admina z tokenu);
// - `{"action": "revoke", "player", "kind", "item", "reason"}` → `public.cosmetics_revoke` (tylko odblokowanie
//   od admina, wpis w logu);
// - `{"action": "sale", "kind", "items": [7, 8], "on_sale": true}` → `public.cosmetics_sale` (sprzedaż dekoracji za
//   pieniądze, ADR 0241; zwraca katalog);
// - `{"action": "audit"}` → `public.cosmetics_audit` (50 najnowszych wpisów logu).
// Grant i revoke zwracają kartę gracza. Bez id graczy, nicków i powodów w logach.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const KEYS: Record<string, Set<string>> = {
  catalog: new Set(["action"]),
  find: new Set(["action", "query"]),
  player: new Set(["action", "player"]),
  grant: new Set(["action", "player", "kind", "item", "reason"]),
  revoke: new Set(["action", "player", "kind", "item", "reason"]),
  sale: new Set(["action", "kind", "items", "on_sale"]),
  audit: new Set(["action"]),
};

// Granice z migracji `*_cosmetics_admin.sql`, `*_viking_rulers.sql` i `*_player_titles.sql` (CHECK-i i funkcje i tak rozstrzygają):
// rodzaje odblokowań, id 0..255, powód 1..120 znaków bez znaków sterujących.
const KINDS = new Set(["portrait_set", "portrait_ornament", "ruler", "player_title", "ruler_portrait", "castle_flag"]);
const ITEM_MAX = 255;
const REASON_MAX = 120;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
// znaki sterujące (CHECK `!~ '[[:cntrl:]]'`)
const CONTROL = /[\u0000-\u001f\u007f-\u009f]/;

// błędy z funkcji cosmetics_* i mail_find_players (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  bad_query: 400,
  bad_reason: 400,
  player_not_found: 404,
  not_owned: 404,
  not_for_sale: 409,
  not_grantable: 409,
  already_owned: 409,
  not_revocable: 409,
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

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: auth } },
  });
  const { data: userData, error: userErr } = await userClient.auth.getUser();
  if (userErr || !userData.user) {
    return json({ error: "unauthorized" }, 401);
  }
  // tylko app_metadata (ustawia serwer); user_metadata gracz zmienia sam
  if (userData.user.app_metadata?.role !== "admin") {
    return json({ error: "forbidden" }, 403);
  }
  const adminId = userData.user.id;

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
  const action = typeof b.action === "string" ? b.action : "";
  const allowed = KEYS[action];
  if (!allowed) {
    return json({ error: "bad_action" }, 400);
  }
  if (Object.keys(b).some((k) => !allowed.has(k))) {
    return json({ error: "unknown_field" }, 400);
  }

  const service = createClient(supabaseUrl, serviceKey);

  if (action === "catalog") {
    const { data, error } = await service.rpc("cosmetics_catalog");
    return error ? failure("catalog", error) : json({ items: data ?? [] });
  }

  if (action === "audit") {
    const { data, error } = await service.rpc("cosmetics_audit");
    return error ? failure("audit", error) : json({ entries: data ?? [] });
  }

  if (action === "find") {
    if (typeof b.query !== "string" || b.query.trim().length < 2 || b.query.length > 36) {
      return json({ error: "bad_query" }, 400);
    }
    const { data, error } = await service.rpc("mail_find_players", { p_query: b.query });
    return error ? failure("find", error) : json({ players: data ?? [] });
  }

  if (action === "sale") {
    if (typeof b.kind !== "string" || !KINDS.has(b.kind)) {
      return json({ error: "bad_kind" }, 400);
    }
    const items = b.items;
    if (!Array.isArray(items) || items.length < 1 || items.length > ITEM_MAX + 1 ||
        items.some((v) => !Number.isInteger(v) || v < 0 || v > ITEM_MAX)) {
      return json({ error: "bad_item" }, 400);
    }
    if (typeof b.on_sale !== "boolean") {
      return json({ error: "bad_sale" }, 400);
    }
    const { data, error } = await service.rpc("cosmetics_sale", {
      p_actor: adminId,
      p_kind: b.kind,
      p_items: items,
      p_on_sale: b.on_sale,
    });
    return error ? failure("sale", error) : json({ items: data ?? [] });
  }

  if (typeof b.player !== "string" || !UUID.test(b.player)) {
    return json({ error: "bad_player" }, 400);
  }

  if (action === "player") {
    const { data, error } = await service.rpc("cosmetics_player", { p_player: b.player });
    return error ? failure("player", error) : json({ player: data });
  }

  // grant | revoke
  if (typeof b.kind !== "string" || !KINDS.has(b.kind)) {
    return json({ error: "bad_kind" }, 400);
  }
  if (typeof b.item !== "number" || !Number.isSafeInteger(b.item) || b.item < 0 || b.item > ITEM_MAX) {
    return json({ error: "bad_item" }, 400);
  }
  if (!text(b.reason, REASON_MAX)) {
    return json({ error: "bad_reason" }, 400);
  }
  const { data, error } = await service.rpc(action === "grant" ? "cosmetics_grant" : "cosmetics_revoke", {
    p_actor: adminId,
    p_player: b.player,
    p_kind: b.kind,
    p_item: b.item,
    p_reason: b.reason,
  });
  return error ? failure(action, error) : json({ player: data });
});

function text(v: unknown, max: number): boolean {
  return typeof v === "string" && v.trim().length >= 1 && [...v].length <= max && !CONTROL.test(v);
}

function failure(action: string, error: { code?: string; message?: string; details?: string }): Response {
  if (error.code === "23514") {
    return json({ error: "bad_reason" }, 400);
  }
  if (error.code === "P0001") {
    const msg = `${error.message ?? ""} ${error.details ?? ""}`;
    for (const code of Object.keys(ERRORS)) {
      if (new RegExp(`\\b${code}\\b`).test(msg)) {
        return json({ error: code }, ERRORS[code]!);
      }
    }
  }
  // sam kod błędu, bez treści żądania (zasada: bez danych graczy w logach)
  console.error("admin_cosmetics", action, error.code);
  return json({ error: "cosmetics_failed" }, 500);
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
