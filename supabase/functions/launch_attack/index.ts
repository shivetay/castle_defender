// launch_attack (#28): zatwierdzenie planu ataku na gracza. Dopiero teraz klient dostaje pełne kopie
// zamku i obrony obrońcy z chwili startu (bez jego stanu zwiadu), z których liczy bitwę; plan ataku
// widział tylko zarys i to, co odsłonił zwiad. `public.launch_attack` zapisuje chwilę zatwierdzenia,
// a `end_attack` przyjmuje wynik tylko po niej. Ponowienie dla tego samego ataku zwraca to samo.
// #29: żądanie niesie plan ataku (rozkazy oddziałów), który serwer sprawdza i zapisuje do powtórki
// u obrońcy, a odpowiedź oddaje zapisany plan i badania atakującego z jego zamku na serwerze. Klient
// liczy bitwę z nich, więc obrońca w powtórce widzi ten sam przebieg.
// #31: żądanie może nieść rodzaj generała ataku (`general`, liczba 0..2). Poziom i perk serwer bierze
// z zamku atakującego na serwerze (`private.castle_general`) i oddaje w odpowiedzi.
// #32: perk władcy atakującego serwer bierze z zamku atakującego na serwerze (`ruler_perk` w odpowiedzi).
// #107: tak samo doktrynę zamku atakującego (`doctrine`: CastleDoctrine.Doctrine albo -1).
// #354 (ADR 0008): żądanie niesie `sim_version` (kod wersji gry, MAJOR*10000 + MINOR*100 + PATCH), którym
// worker weryfikacji wybiera pack. Wersja bez packa (`private.sim_versions`) to 409 `unsupported_version`;
// brak pola (starszy klient) oznacza najnowszą wspieraną wersję.
// #427 (ADR 0019): odpowiedź mówi (`server_losses`), czy straty armii atakującego odejmie serwer.
// #601 (ADR 0084): pole `side` (0..3: północ, wschód, południe, zachód) to pierwsza strona startu. Od ADR 0127
// pierwszy start jest zawsze domyślny: baza odrzuca każde `side` jako `bad_side` (wyzwalacz attacks_side_default).
// Odpowiedź oddaje zapisaną stronę (`side`, null: domyślna; inną mają tylko stare ataki).
// #834 (ADR 0110): żądanie może nieść drugi start (`side2`, 0..3). Serwer przyjmuje tylko stronę odsłoniętą zwiadem
// atakującego zapisanym na serwerze (409 `side_hidden`), inną niż `side` i nie przy zamku-bocie (400 `bad_side`),
// i oddaje zapisany drugi start w odpowiedzi (`side2`, null: bez drugiego startu).
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { attackRulers } from "../_shared/attack_rulers.ts";
import { clientOutdated } from "../_shared/client_version.ts";
import { MAX_GENERAL } from "../_shared/generals.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const ALLOWED_KEYS = new Set(["attack_id", "plan", "general", "sim_version", "side", "side2"]);
// AttackPlan.MAX_SQUADS_BY_AGE[-1] na falę i BattleConfig.ATTACK_WAVES fal (ADR 0176); dokładny limit (liczba oddziałów
// armii) sprawdza check_plan
const MAX_ORDERS = 8;
const MAX_WAVES = 4;
// kod wersji do 99.99.99; czy wersja ma pack, sprawdza private.checked_sim_version
const MAX_SIM_VERSION = 999999;
// AttackSide.Side w grze: 0 północ .. 3 zachód; czy drugi start jest odsłonięty, sprawdza launch_attack
const MAX_SIDE = 3;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const ERRORS: Record<string, number> = {
  attack_not_found: 404,
  attack_expired: 409,
  bad_plan: 400,
  bad_general: 400,
  // #826: unikalny generał ataku niezdobyty w drafcie (private.attacks_check_unique_general)
  general_not_owned: 403,
  unsupported_version: 409,
  bad_side: 400,
  side_hidden: 409,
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
  const attackId = typeof b.attack_id === "string" ? b.attack_id : "";
  if (!UUID.test(attackId)) {
    return json({ error: "bad_attack" }, 400);
  }
  // kształt i zakresy rozkazów sprawdza check_plan w bazie; tu tylko typ i rozmiar żądania
  if (!Array.isArray(b.plan) || b.plan.length < 1 || b.plan.length > MAX_WAVES * MAX_ORDERS) {
    return json({ error: "bad_plan" }, 400);
  }

  let general: number | null = null;
  if (b.general !== undefined) {
    if (typeof b.general !== "number" || !Number.isInteger(b.general) || b.general < 0 || b.general > MAX_GENERAL) {
      return json({ error: "bad_general" }, 400);
    }
    general = b.general;
  }

  let simVersion: number | null = null;
  if (b.sim_version !== undefined) {
    const v = b.sim_version;
    if (typeof v !== "number" || !Number.isInteger(v) || v < 1 || v > MAX_SIM_VERSION) {
      return json({ error: "bad_sim_version" }, 400);
    }
    simVersion = v;
  }

  let side: number | null = null;
  if (b.side !== undefined) {
    if (typeof b.side !== "number" || !Number.isInteger(b.side) || b.side < 0 || b.side > MAX_SIDE) {
      return json({ error: "bad_side" }, 400);
    }
    side = b.side;
  }

  let side2: number | null = null;
  if (b.side2 !== undefined) {
    if (typeof b.side2 !== "number" || !Number.isInteger(b.side2) || b.side2 < 0 || b.side2 > MAX_SIDE) {
      return json({ error: "bad_side" }, 400);
    }
    side2 = b.side2;
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }
  const { data, error } = await admin.rpc("launch_attack", {
    p_attacker: userData.user.id,
    p_attack: attackId,
    p_plan: b.plan,
    p_general: general,
    p_sim_version: simVersion,
    p_side: side,
    p_side2: side2,
  });
  if (error) {
    const code = known(error);
    if (code) {
      return json({ error: code }, ERRORS[code]!);
    }
    console.error("launch_attack rpc", error.code);
    return json({ error: "launch_failed" }, 500);
  }
  const row = Array.isArray(data) ? data[0] : null;
  if (!row) {
    return json({ error: "launch_failed" }, 500);
  }
  const rulers = await attackRulers(admin, attackId);
  if (!rulers) {
    return json({ error: "launch_failed" }, 500);
  }
  return json({
    id: attackId,
    castle: row.castle ?? {},
    defense: row.defense ?? {},
    plan: row.plan ?? [],
    techs: row.techs ?? [],
    general: row.general ?? null,
    ruler_perk: row.ruler_perk ?? -1,
    doctrine: row.doctrine ?? -1,
    // #427 (ADR 0019): straty armii odejmie serwer przy zapisie zamku (telefon nie odejmuje ich na stałe)
    server_losses: row.server_losses === true,
    // #601: strona startu zapisana na serwerze (null: domyślna, droga wejścia)
    side: row.side ?? null,
    // #834: drugi start zapisany na serwerze (null: bez drugiego startu)
    side2: row.side2 ?? null,
    // #872: władcy sezonowi obu stron z chwili startu
    attacker_ruler: rulers.attacker_ruler,
    defender_ruler: rulers.defender_ruler,
  });
});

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
  return new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
}
