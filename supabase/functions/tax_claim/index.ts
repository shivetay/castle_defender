// tax_claim (#372, ADR 0090; Kopalnia złota #1036, ADR 0148): odbiór skrzyni złota. Id gracza idzie wyłącznie
// z tokenu, a treść żądania to pusty obiekt `{}`. Woła `public.claim_tax` (złoto Poborcy za pełne doby i Kopalni złota
// za pełne cykle zegarem serwera, najwyżej 7 dób, z Kantorem 10, #1040) i zwraca `{gold, days, claimed_at}`: `gold` to suma, `days` doby Poborcy. Złoto dopisuje serwer do zamku (`castle_loot_pending`, migracja *_tax_collector.sql);
// telefon dolicza je z odpowiedzi na najbliższy zapis zamku (`loot_applied`). Pusta skrzynia: `tax_empty`.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { clientOutdated } from "../_shared/client_version.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const ALLOWED_KEYS = new Set<string>();

// błędy z claim_tax (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  tax_empty: 409,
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

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }

  const { data, error } = await admin.rpc("claim_tax", { p_player: playerId });
  if (error) {
    return failure(error);
  }
  const row = Array.isArray(data) ? data[0] : null;
  if (!row) {
    return json({ error: "claim_failed" }, 500);
  }
  return json({
    gold: row.gold,
    days: row.days,
    claimed_at: row.claimed_at,
  });
});

function failure(error: { code?: string; message?: string; details?: string }): Response {
  const code = known(error);
  if (code) {
    return json({ error: code }, ERRORS[code]!);
  }
  // sam kod błędu, bez treści żądania (zasada: bez danych graczy w logach)
  console.error("tax_claim claim_tax", error.code);
  return json({ error: "claim_failed" }, 500);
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
