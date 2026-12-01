// client_errors (#500, ADR 0048): paczka raportów błędów z gry (logger Godota). Id gracza idzie wyłącznie
// z tokenu JWT, nigdy z treści. Klient nie ma uprawnień do `public.client_errors`, więc to jedyna droga zapisu.
// Treść: {"version": "0.9.1", "platform": "Android", "errors": [{"kind": "script", "message": "...", "stack": "...",
// "count": 3}, ...]} (1..20 wpisów). Odpowiedź: {"saved": <ile zapisano>}; ponad limit 100 wierszy na godzinę
// nadmiar odpada po cichu. Zła treść: 400. Treści raportów nie logujemy.
// Bez sprawdzenia wersji klienta (`_shared/client_version.ts`): błędy starej wersji są właśnie potrzebne,
// a 426 zablokowałoby grę z powodu raportu.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

// Granice jak w migracji `*_client_errors.sql`; serwer i tak przycina pola.
const BATCH_MAX = 20;
const BODY_MAX = 64 * 1024;
const VERSION = /^[0-9A-Za-z.+-]{1,32}$/;
const PLATFORM = /^[A-Za-z0-9 ._-]{1,32}$/;
const BAD_CODES = new Set(["bad_errors", "bad_version", "bad_platform"]);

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

  // najpierw zadeklarowany rozmiar, żeby nie czytać dużej treści; potem rzeczywisty (bez nagłówka albo z fałszywym)
  const declared = Number(req.headers.get("Content-Length") ?? "0");
  if (Number.isFinite(declared) && declared > BODY_MAX) {
    return json({ error: "too_large" }, 413);
  }
  const text = await req.text();
  if (text.length > BODY_MAX) {
    return json({ error: "too_large" }, 413);
  }
  let body: unknown;
  try {
    body = JSON.parse(text);
  } catch {
    return json({ error: "invalid_json" }, 400);
  }
  if (typeof body !== "object" || body === null || Array.isArray(body)) {
    return json({ error: "invalid_body" }, 400);
  }
  const b = body as Record<string, unknown>;
  if (Object.keys(b).sort().join(",") !== "errors,platform,version") {
    return json({ error: "invalid_body" }, 400);
  }
  if (typeof b.version !== "string" || !VERSION.test(b.version)) {
    return json({ error: "bad_version" }, 400);
  }
  if (typeof b.platform !== "string" || !PLATFORM.test(b.platform)) {
    return json({ error: "bad_platform" }, 400);
  }
  if (!Array.isArray(b.errors) || b.errors.length < 1 || b.errors.length > BATCH_MAX) {
    return json({ error: "bad_errors" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  const { data, error } = await admin.rpc("report_client_errors", {
    p_player: userData.user.id,
    p_version: b.version,
    p_platform: b.platform,
    p_errors: b.errors,
  });
  if (error) {
    const detail = `${error.message ?? ""}`;
    for (const code of BAD_CODES) {
      if (error.code === "P0001" && detail.includes(code)) {
        return json({ error: code }, 400);
      }
    }
    console.error("client_errors rpc", error.code);
    return json({ error: "client_errors_failed" }, 500);
  }
  return json({ saved: typeof data === "number" ? data : 0 });
});

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
}
