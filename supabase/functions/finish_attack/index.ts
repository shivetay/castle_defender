// finish_attack (#25): koniec ataku. Id atakującego idzie wyłącznie z tokenu, a całą walidację i zapis
// robi `public.end_attack` (migracja *_finish_attack.sql): tylko własny atak w toku, w 10 minut od
// startu; wynik zgodny z gwiazdkami; łup nie większy niż niechroniona część zapasów obrońcy z kopii
// z chwili startu i nie większy niż capacity ocalałych jednostek; tarcza obrońcy 8 h od 30 procent.
// Zawyżony wynik albo łup jest odrzucany. Ponowienie dla zakończonego ataku zwraca zapisany wynik.
// #417 (ADR 0023): w trybie enforce wynik czeka na weryfikację: `200 {"status":"verifying","result":…,"loot":null}`
// (klient odpytuje ponownym żądaniem), a po nieudanej weryfikacji `200 {"status":"failed"}`. Po wyniku workera
// ponowienie zwraca `finished` z wynikiem i łupem z serwera. Porzucony albo wygasły atak: `410 attack_expired`.
// Potem zapisuje zniszczone budynki obrońcy (#99, `public.record_destroyed`, migracja *_attack_ruins.sql),
// z których obrońca odbudowuje zamek. Odrzucona lista nie cofa wyniku: obrońca ma wtedy po prostu mniej ruin.
// Na końcu, w tle, push do obrońcy (#30, `_shared/fcm.ts`): raz na atak, błąd FCM nie zmienia odpowiedzi.
// #431 (ADR 0018): treść z samym `attack_id` (bez `result`) to pytanie o sam status własnego ataku
// (`public.attack_status`, migracja *_attack_status.sql); niczego nie zapisuje w ataku. Odpowiedź:
// `{"status":"verifying","result":null,"loot":null}`, `{"status":"finished","result":…,"loot":[…]}` (wynik i łup
// z serwera), `{"status":"failed"}` albo `{"status":"abandoned"}`; cudzy albo nieznany atak: `404 attack_not_found`.
// Tak telefon poznaje wynik bitwy przerwanej zamknięciem gry, którą rozstrzygnął worker. Starszy klient zawsze
// wysyła `result`, więc dla niego nic się nie zmienia.
// #260 (ADR 0082): szybka bitwa za złoto. Opcjonalne `"quick": true` (tylko razem z `result`; inna wartość to
// `400 bad_quick`) woła najpierw `public.mark_quick_attack` (migracja *_quick_battle.sql): własny atak w toku dostaje
// znacznik, a górna granica złota liczy QUICK_BATTLE_GOLD = 5 złota, które telefon odjął już u siebie. Bez znacznika
// worker nie honoruje wyniku szybszego niż oglądanie bitwy w tempie ×4 (`failed`). Ponowienie dla zakończonego ataku
// niczego już nie oznacza; reszta jak wyżej.
// ADR 0251: samo `attack_id` z `"quick": true` to Pomiń bez wyniku: bitwę kończy worker (`public.skip_attack`), a odpowiedź
// jest jak przy pytaniu o status. `{"status":"local"}`: serwer jej nie policzy, więc liczy telefon jak dotąd.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { clientOutdated } from "../_shared/client_version.ts";
import { notifyDefender } from "../_shared/fcm.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const ALLOWED_KEYS = new Set(["attack_id", "result", "loot", "survivors", "destroyed", "quick"]);
// AttackFinish.MAX_DESTROYED w grze
const MAX_DESTROYED = 200;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// błędy z end_attack (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  attack_not_found: 404,
  bad_result: 400,
  bad_survivors: 400,
  bad_loot: 400,
  loot_too_high: 422,
  // #28: wynik ataku na gracza tylko po zatwierdzeniu planu (launch_attack)
  not_launched: 409,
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
  if (Object.keys(b).some((k) => !ALLOWED_KEYS.has(k))) {
    return json({ error: "unknown_field" }, 400);
  }
  if (typeof b.attack_id !== "string" || !UUID.test(b.attack_id)) {
    return json({ error: "bad_attack" }, 400);
  }
  if (b.result === undefined && b.quick === true && Object.keys(b).length === 2) {
    return await skip(req, supabaseUrl, serviceKey, userData.user.id, b.attack_id);
  }
  if (b.result === undefined) {
    // #431: sam status; reszta pól (łup, ocaleli, ruiny) należy tylko do wysłania wyniku
    if (Object.keys(b).length !== 1) {
      return json({ error: "unknown_field" }, 400);
    }
    return await status(req, supabaseUrl, serviceKey, userData.user.id, b.attack_id);
  }
  // kształt i zakresy sprawdza end_attack; tu tylko typy i rozmiar żądania
  if (typeof b.result !== "object" || b.result === null || Array.isArray(b.result)) {
    return json({ error: "bad_result" }, 400);
  }
  if (!Array.isArray(b.loot) || b.loot.length !== 4) {
    return json({ error: "bad_loot" }, 400);
  }
  if (!Array.isArray(b.survivors) || b.survivors.length > 52) {
    return json({ error: "bad_survivors" }, 400);
  }
  // starszy klient nie wysyła listy; wtedy obrońca nie ma ruin
  if (b.destroyed !== undefined && (!Array.isArray(b.destroyed) || b.destroyed.length > MAX_DESTROYED ||
      !b.destroyed.every((v) => Number.isInteger(v)))) {
    return json({ error: "bad_destroyed" }, 400);
  }
  // #260: szybka bitwa tylko jako `true`; brak pola to zwykła bitwa
  if (b.quick !== undefined && b.quick !== true) {
    return json({ error: "bad_quick" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }
  if (b.quick === true) {
    // #260: znacznik przed wynikiem, żeby worker znał szybką bitwę; zakończony atak zostaje bez zmian
    const { error: quickErr } = await admin.rpc("mark_quick_attack", {
      p_attacker: userData.user.id,
      p_attack: b.attack_id,
    });
    if (quickErr) {
      const code = known(quickErr);
      if (code) {
        return json({ error: code }, ERRORS[code]!);
      }
      console.error("mark_quick_attack rpc", quickErr.code);
      return json({ error: "finish_failed" }, 500);
    }
  }
  const { data, error } = await admin.rpc("end_attack", {
    p_attacker: userData.user.id,
    p_attack: b.attack_id,
    p_result: b.result,
    p_loot: b.loot,
    p_survivors: b.survivors,
  });
  if (error) {
    const code = known(error);
    if (code) {
      return json({ error: code }, ERRORS[code]!);
    }
    console.error("finish_attack rpc", error.code);
    return json({ error: "finish_failed" }, 500);
  }
  const row = Array.isArray(data) ? data[0] : null;
  if (!row) {
    return json({ error: "finish_failed" }, 500);
  }
  if (row.status === "failed") {
    // #417: weryfikacja się nie udała (3 próby workera), skutków ataku nie będzie
    return json({ status: "failed" });
  }
  if (row.status === "abandoned" && b.quick === true) {
    // ADR 0251: odpowiedź na Pomiń zginęła i telefon policzył bitwę sam, a atak jest już u workera
    const { data: skipped } = await admin.rpc("attack_status", { p_attacker: userData.user.id, p_attack: b.attack_id });
    const now = Array.isArray(skipped) ? skipped[0]?.status : null;
    if (now === "verifying") {
      return json({ status: "verifying", result: null, loot: null });
    }
    if (now === "failed") {
      return json({ status: "failed" });
    }
  }
  if (row.status !== "finished" && row.status !== "verifying") {
    // atak porzucony albo wygasły (10 minut od startu): wyniku już się nie przyjmuje
    return json({ error: "attack_expired" }, 410);
  }
  if (b.destroyed !== undefined) {
    const { error: ruinErr } = await admin.rpc("record_destroyed", {
      p_attacker: userData.user.id,
      p_attack: b.attack_id,
      p_destroyed: b.destroyed,
    });
    if (ruinErr) {
      // sam kod błędu, bez treści żądania (zasada: bez danych graczy w logach)
      console.error("record_destroyed rpc", ruinErr.code);
    }
  }
  // push o ataku w tle, po odpowiedzi; atak na bota, ponowienie i atak bez skutków (verifying) nic nie wysyłają
  // (attack_push_claim); w enforce push idzie przy pierwszym odpytaniu po wyniku workera
  EdgeRuntime.waitUntil(notifyDefender(admin, userData.user.id, String(b.attack_id)));
  if (row.status === "verifying") {
    // #417: wynik z telefonu, łup dopiero z wyniku workera
    return json({ status: "verifying", result: row.result, loot: null });
  }
  // bez czasu tarczy obrońcy: atakujący go nie potrzebuje
  return json({ status: row.status, result: row.result, loot: row.loot });
});

// ADR 0251: pominięta bitwa idzie do workera; id atakującego tylko z tokenu.
async function skip(req: Request, url: string, serviceKey: string, attacker: string, attack: string): Promise<Response> {
  const admin = createClient(url, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }
  const { data, error } = await admin.rpc("skip_attack", { p_attacker: attacker, p_attack: attack });
  if (error) {
    const code = known(error);
    if (code) {
      return json({ error: code }, ERRORS[code]!);
    }
    console.error("skip_attack rpc", error.code);
    return json({ error: "finish_failed" }, 500);
  }
  return data === true ? await status(req, url, serviceKey, attacker, attack) : json({ status: "local" });
}

// #431: status własnego ataku bez zapisu w ataku. Push do obrońcy przy `finished` jak po zwykłym wyniku: porzucony
// atak rozstrzygnięty przez worker nie ma innego żądania atakującego, a attack_push_claim wysyła go najwyżej raz
// (tylko zakończony atak na gracza ze skutkami, wołany przez jego atakującego), więc ponowione odpytanie nic nie dubluje.
async function status(req: Request, url: string, serviceKey: string, attacker: string, attack: string): Promise<Response> {
  const admin = createClient(url, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }
  const { data, error } = await admin.rpc("attack_status", { p_attacker: attacker, p_attack: attack });
  if (error) {
    console.error("attack_status rpc", error.code);
    return json({ error: "finish_failed" }, 500);
  }
  const row = Array.isArray(data) ? data[0] : null;
  if (!row) {
    return json({ error: "attack_not_found" }, ERRORS.attack_not_found);
  }
  switch (row.status) {
    case "verifying":
      return json({ status: "verifying", result: null, loot: null });
    case "failed":
    case "abandoned":
      return json({ status: row.status });
    case "finished":
      EdgeRuntime.waitUntil(notifyDefender(admin, attacker, attack));
      return json({ status: "finished", result: row.result, loot: row.loot });
  }
  console.error("attack_status unknown status");
  return json({ error: "finish_failed" }, 500);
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
