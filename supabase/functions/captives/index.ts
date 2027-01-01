// captives (#1424, ADR 0256): jeńcy z wygranych ataków na graczy. Id gracza idzie wyłącznie z tokenu, a treść żądania to
// `{"action": "status"}` albo `{"action": "send", "count": 1..30, "key": "<uuid>"}`:
// - status: `public.captives_status` (ilu jest, ilu jeszcze dziś, ilu dał ostatni atak);
// - send: `public.captives_send` (za 15 zł praca jeńców do budowy w toku; powtórka z tym samym kluczem niczego
//   nie zużywa).
// Jeńców dopisuje tylko wyzwalacz bazy po rozstrzygnięciu ataku, więc klient nie ma tu czego zawyżyć.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { clientOutdated } from "../_shared/client_version.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const KEYS: Record<string, string[]> = {
  status: ["action"],
  send: ["action", "count", "key"],
};
const RPC: Record<string, string> = {
  status: "captives_status",
  send: "captives_send",
};
// SEND_MAX = 30 (HELD_MAX z migracji)
const SEND_MAX = 30;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

// błędy z funkcji (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  bad_count: 400,
  not_enough_captives: 409,
  no_build: 409,
  no_gold: 409,
  season_reset_pending: 409,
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
  const action = b.action;
  if (typeof action !== "string" || !Object.hasOwn(RPC, action)) {
    return json({ error: "invalid_action" }, 400);
  }
  if (Object.keys(b).some((k) => !KEYS[action]!.includes(k))) {
    return json({ error: "unknown_field" }, 400);
  }
  const args: Record<string, unknown> = { p_player: playerId };
  if (action === "send") {
    const { count, key } = b;
    if (typeof count !== "number" || !Number.isInteger(count) || count < 1 || count > SEND_MAX) {
      return json({ error: "bad_count" }, 400);
    }
    if (typeof key !== "string" || !UUID.test(key)) {
      return json({ error: "bad_key" }, 400);
    }
    args.p_count = count;
    args.p_key = key;
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }

  const { data, error } = await admin.rpc(RPC[action]!, args);
  if (error) {
    return failure(action, error);
  }
  const row = Array.isArray(data) ? data[0] : null;
  if (!row) {
    return json({ error: "no_castle" }, 409);
  }
  return json(row);
});

function failure(action: string, error: { code?: string; message?: string; details?: string }): Response {
  const code = known(error);
  if (code) {
    return json({ error: code }, ERRORS[code]!);
  }
  // sam kod błędu, bez treści żądania (zasada: bez danych graczy w logach)
  console.error("captives", action, error.code);
  return json({ error: "captives_failed" }, 500);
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
