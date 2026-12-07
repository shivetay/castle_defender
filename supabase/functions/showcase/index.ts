// showcase (Skarbiec, #832): wybór nagród, które gracz pokazuje innym. Id gracza zawsze z tokenu, nigdy z treści żądania.
// `{"action": "pick", "slot": ..., ...}` → `showcase_pick`, odpowiedź `{"showcase": {...}}` (nowy pokaz):
// - `{"slot": "crest", "season": 2}`: herb z sezonu; bez `season` herb domyślny (ostatni);
// - `{"slot": "badge", "kind": "league_badge" | "pioneer" | "pve_top10", "season": 1}`: odznaka; bez obu domyślna;
// - `{"slot": "title", "hidden": true}`: ukrycie albo pokazanie tytułu;
// - `{"slot": "pennant", "season": 1}`: wariant proporca jednostki dziedzictwa z sezonu.
// Serwer odrzuca nagrodę spoza kolekcji (`reward_not_owned`). Przepuszcza tylko znane pola. Bez id gracza w logach.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { clientOutdated } from "../_shared/client_version.ts";
import { cleanShowcase } from "../_shared/showcase.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const KEYS: Record<string, Set<string>> = {
  crest: new Set(["action", "slot", "season"]),
  badge: new Set(["action", "slot", "kind", "season"]),
  title: new Set(["action", "slot", "hidden"]),
  pennant: new Set(["action", "slot", "season"]),
};

const BADGES = new Set(["league_badge", "pioneer", "pve_top10"]);
const SEASON_MAX = 100000;

// błędy z RPC (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  bad_pick: 400,
  player_not_found: 404,
  reward_not_owned: 403,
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
  if (b.action !== "pick") {
    return json({ error: "bad_action" }, 400);
  }
  const slot = typeof b.slot === "string" ? b.slot : "";
  const allowed = KEYS[slot];
  if (!allowed) {
    return json({ error: "bad_pick" }, 400);
  }
  if (Object.keys(b).some((k) => !allowed.has(k))) {
    return json({ error: "unknown_field" }, 400);
  }

  const season = b.season === undefined ? null : b.season;
  if (season !== null && !(Number.isInteger(season) && (season as number) >= 1 && (season as number) <= SEASON_MAX)) {
    return json({ error: "bad_pick" }, 400);
  }
  const kind = b.kind === undefined ? null : b.kind;
  if (kind !== null && !(typeof kind === "string" && BADGES.has(kind))) {
    return json({ error: "bad_pick" }, 400);
  }
  const hidden = b.hidden === undefined ? null : b.hidden;
  if (hidden !== null && typeof hidden !== "boolean") {
    return json({ error: "bad_pick" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }

  const { data, error } = await admin.rpc("showcase_pick", {
    p_player: userData.user.id,
    p_slot: slot,
    p_kind: kind,
    p_season: season,
    p_hidden: hidden,
  });
  if (error) {
    return failure(slot, error);
  }
  return json({ showcase: cleanShowcase(data) });
});

function failure(slot: string, error: { code?: string; message?: string; details?: string }): Response {
  if (error.code === "P0001") {
    const msg = `${error.message ?? ""} ${error.details ?? ""}`;
    for (const code of Object.keys(ERRORS)) {
      if (new RegExp(`\\b${code}\\b`).test(msg)) {
        return json({ error: code }, ERRORS[code]!);
      }
    }
  }
  // sam kod błędu, bez treści żądania (zasada: bez danych graczy w logach)
  console.error("showcase", slot, error.code);
  return json({ error: "showcase_failed" }, 500);
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
