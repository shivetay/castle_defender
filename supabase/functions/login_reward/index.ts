// login_reward (#49, ADR 0119): Dar władcy, nagroda za codzienne logowanie przez 7 dni z kołem jarmarcznym. Id gracza
// idzie wyłącznie z tokenu, a treść żądania to `{"action": "status" | "claim" | "build"}`:
// - status: `public.login_reward_status` (dzień serii, odbiór dziś, przerwana seria, pola dnia bez wag, dzisiejszy
//   wynik, czekające przyspieszenie, sekundy do następnej doby Europe/Warsaw);
// - claim: `public.login_reward_claim` (losowanie na serwerze raz na dobę, nagroda do `castle_loot_pending`,
//   przyspieszenie do `private.castle_build_bonus` albo czeka do 7 dni);
// - build: `public.login_reward_build` (czekające przyspieszenie do zlecenia budowy w toku).
// Wag koła telefon nie dostaje. Surowce, złoto i towary dolicza telefon z odpowiedzi na najbliższy zapis zamku
// (`loot_applied`, `goods_applied`), minuty przyspieszenia od razu z odpowiedzi.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { clientOutdated } from "../_shared/client_version.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const ALLOWED_KEYS = new Set(["action"]);
const RPC: Record<string, string> = {
  status: "login_reward_status",
  claim: "login_reward_claim",
  build: "login_reward_build",
};

// błędy z funkcji (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  already_claimed: 409,
  no_castle: 409,
  no_build: 409,
  no_pending: 409,
  reward_unavailable: 503,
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
  if (Object.keys(b).some((k) => !ALLOWED_KEYS.has(k))) {
    return json({ error: "unknown_field" }, 400);
  }
  const action = b.action;
  if (typeof action !== "string" || !Object.hasOwn(RPC, action)) {
    return json({ error: "invalid_action" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }

  const { data, error } = await admin.rpc(RPC[action]!, { p_player: playerId });
  if (error) {
    return failure(action, error);
  }
  const row = Array.isArray(data) ? data[0] : null;
  if (!row) {
    return json({ error: "reward_failed" }, 500);
  }
  return json(row);
});

function failure(action: string, error: { code?: string; message?: string; details?: string }): Response {
  const code = known(error);
  if (code) {
    return json({ error: code }, ERRORS[code]!);
  }
  // sam kod błędu, bez treści żądania (zasada: bez danych graczy w logach)
  console.error("login_reward", action, error.code);
  return json({ error: "reward_failed" }, 500);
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
