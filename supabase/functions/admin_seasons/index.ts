// admin_seasons (#440): tabela sezonu dla panelu admina (`castle_defender_admin`).
// Rolę admina sprawdza serwer: użytkownik z tokenu (Supabase Auth, `auth.getUser`) musi mieć
// `app_metadata.role = 'admin'` (gracz nie zmieni app_metadata). Dopiero wtedy funkcja woła jako service_role:
// - `{"action": "standings", "season": 1, "limit": 100}` → `public.admin_season_standings` (limit 1..500,
//   domyślnie 100), zwraca `{rows: [...]}`.
// Pozostałe akcje sezonu (utwórz, przesuń koniec, zakończ teraz, anuluj, ustawienia, oznaczone pary) panel woła
// wprost przez RPC `admin_season_*` z JWT admina. Bez id graczy i nicków w logach.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const KEYS: Record<string, Set<string>> = {
  standings: new Set(["action", "season", "limit"]),
};

// granice z `admin_season_standings` (i tak rozstrzyga funkcja w bazie)
const LIMIT_MAX = 500;
const SEASON_MAX = 1_000_000;

// błędy z admin_season_standings (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  bad_args: 400,
  season_not_found: 404,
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

  // standings
  const season = b.season;
  const limit = b.limit === undefined ? 100 : b.limit;
  if (typeof season !== "number" || !Number.isSafeInteger(season) || season < 1 || season > SEASON_MAX ||
    typeof limit !== "number" || !Number.isSafeInteger(limit) || limit < 1 || limit > LIMIT_MAX) {
    return json({ error: "bad_args" }, 400);
  }
  const service = createClient(supabaseUrl, serviceKey);
  const { data, error } = await service.rpc("admin_season_standings", { p_season: season, p_limit: limit });
  return error ? failure(action, error) : json({ rows: data ?? [] });
});

function failure(action: string, error: { code?: string; message?: string; details?: string }): Response {
  if (error.code === "P0001") {
    const msg = `${error.message ?? ""} ${error.details ?? ""}`;
    for (const code of Object.keys(ERRORS)) {
      if (new RegExp(`\\b${code}\\b`).test(msg)) {
        return json({ error: code }, ERRORS[code]!);
      }
    }
  }
  // sam kod błędu, bez treści żądania (zasada: bez danych graczy w logach)
  console.error("admin_seasons", action, error.code);
  return json({ error: "seasons_failed" }, 500);
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
