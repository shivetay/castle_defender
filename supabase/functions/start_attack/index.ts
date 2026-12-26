// start_attack (#166, #25): start ataku po stronie serwera. Id atakującego idzie wyłącznie z tokenu.
// Całą walidację i zapis robi `public.begin_attack` w jednej transakcji (migracje *_finish_attack.sql
// i *_army_limits.sql): limit 10 startów na 10 minut, armia nie większa niż w zamku atakującego
// i w jego limicie miejsc oraz utrzymania żywności (#249), cel bez tarczy, z tej samej epoki (#383)
// i rankingu, nieatakowany przez niego w 24 h i bez innego ataku w toku (blokada celu).
// Odpowiedź: id ataku, seed terenu obrońcy (`map_seed`) osobno od seeda bitwy (`battle_seed`). Przy
// ataku na gracza (#28, pełne ukrycie obrony) tylko zarys budynków, donżon i to, co odsłonił ostatni
// udany zwiad (`public.attack_preview`); pełne kopie zamku i obrony daje dopiero `launch_attack`.
// Zamek-bot tylko odblokowany w kampanii (#386, ADR 0015): przy odmowie `bot_locked` odpowiedź niesie
// postęp z serwera (`bots_beaten`), żeby telefon wyrównał swój licznik.
// #413 (ADR 0016): atak na zamek-bota z planem (`plan`, opcjonalnie `general` i `sim_version`, jak w
// launch_attack) idzie przez `public.begin_bot_attack`, która w tej samej transakcji zatwierdza plan.
// Odpowiedź oddaje wtedy plan, badania, generała i perk władcy z zamku na serwerze, z których telefon
// liczy bitwę, a worker weryfikacji tę samą bitwę jeszcze raz. Bez planu (starszy klient) jak dotąd.
// #427 (ADR 0019): z planem odpowiedź mówi też (`server_losses`), czy straty armii odejmie serwer.
// #691 (ADR 0070): armia z rezerwami idzie w kolejności wejścia z `front` (oddziały 1. fali). Limity fal sprawdza
// begin_attack; odpowiedź oddaje zapisane fale (`front`, `squad_limit`), z których telefon i worker liczą bitwę.
// #1147 (ADR 0172): od 3 fal żądanie niesie też `waves` (liczby oddziałów w falach), a odpowiedź je oddaje.
// #601 (ADR 0084): pole `side` (0..3) to pierwsza strona startu na zamek-bota. Na bota start jest zawsze
// domyślny i baza odrzuca każde `side` jako `bad_side`; odpowiedź oddaje zapisaną stronę (`side`, bez klucza: domyślna).
// #642 (ADR 0194): pole `tent` mówi tylko, czy z atakiem jedzie namiot medyka. Wolny namiot w zamku sprawdza baza
// (`tent_not_owned`), a rannych i stratę namiotu liczy serwer z przyjętego wyniku.
// #1377 (ADR 0243): pole `wagons` mówi tylko, ile wozów taborowych jedzie z atakiem. Limit epoki (`bad_wagons`) i wolne wozy
// w zamku (`wagons_not_owned`) sprawdza baza, a łup i stratę wozów liczy serwer z przyjętego wyniku.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { attackRulers } from "../_shared/attack_rulers.ts";
import { clientOutdated } from "../_shared/client_version.ts";
import { MAX_GENERAL } from "../_shared/generals.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const ALLOWED_KEYS = new Set(["defender_id", "bot_idx", "army", "plan", "general", "sim_version", "front", "waves", "side", "revenge_of", "tent", "wagons"]);
// jak w launch_attack: AttackPlan.MAX_SQUADS (z U12, #794), kod wersji do 99.99.99 (MAX_GENERAL z _shared/generals.ts)
const MAX_ORDERS = 9;
// #1343: wpisy armii w jednej fali razem z 4 pomocnikami (AttackPlan.MAX_WAVE_ENTRIES)
const MAX_ENTRIES = 13;
// #1147: BattleConfig.ATTACK_WAVES
const MAX_WAVES = 4;
const MAX_SIM_VERSION = 999999;
// #601: strona startu ataku na zamek-bota (AttackSide.Side 0..3); na bocie każda strona jest wolna
const MAX_SIDE = 3;
// #1377: RecruitmentConfig.MAX_WAGONS; limit epoki sprawdza begin_attack
const MAX_WAGONS = 10;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// błędy z begin_attack (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  rate_limited: 429,
  target_busy: 409,
  target_shielded: 409,
  target_recent: 409,
  target_out_of_range: 409,
  attacker_no_castle: 409,
  army_over_limit: 409,
  army_over_upkeep: 409,
  // #535: machina nieopłacona w ostatniej dobie utrzymania nie idzie do ataku (ADR 0146)
  army_siege_unpaid: 409,
  // #274: zamek atakującego na serwerze spoza limitów surowców (zapis sprzed reguł) nie wchodzi do PvP
  castle_invalid: 409,
  // #421: układ obrony celu inny niż obrona w zamku na serwerze (ADR 0020); cel wraca po zapisie z jego telefonu
  defense_invalid: 409,
  // #386: zamek-bot powyżej postępu kampanii na serwerze (players.bots_beaten)
  bot_locked: 409,
  target_not_found: 404,
  attacker_not_found: 404,
  army_not_owned: 400,
  // #642: w kopii zamku na serwerze nie ma wolnego namiotu medyka (jedzie już z innym atakiem albo przepadł)
  tent_not_owned: 409,
  // #1377: za dużo wozów na epokę albo wozy zajęte innym atakiem
  bad_wagons: 400,
  wagons_not_owned: 409,
  bad_army: 400,
  bad_target: 400,
  self_attack: 400,
  bad_seed: 500,
  // #413: zatwierdzenie planu ataku na bota (launch_attack w begin_bot_attack)
  bad_plan: 400,
  bad_general: 400,
  // #826: unikalny generał ataku niezdobyty w drafcie (private.attacks_check_unique_general)
  general_not_owned: 403,
  unsupported_version: 409,
  bad_side: 400,
  // #41 (ADR 0105): Odwet za atak `revenge_of` (private.revenge_target)
  revenge_not_found: 404,
  revenge_taken: 409,
  revenge_cooldown: 409,
  // #639 (ADR 0106): godzina przed końcem sezonu i do rozliczenia bez nowych ataków na graczy
  season_closing: 409,
  // #813 (ADR 0107): zamek gracza albo celu czeka na zerowanie na start sezonu
  season_reset_pending: 409,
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
  const attackerId = userData.user.id;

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

  const defenderId = typeof b.defender_id === "string" ? b.defender_id : null;
  const botIdx = typeof b.bot_idx === "number" && Number.isInteger(b.bot_idx) ? b.bot_idx : null;
  if ((defenderId == null) === (botIdx == null)) {
    return json({ error: "target_required" }, 400);
  }
  if (defenderId != null && !UUID.test(defenderId)) {
    return json({ error: "bad_target" }, 400);
  }
  // #41 (ADR 0105): Odwet za atak na zamek gracza; napastnika z ataku i warunki sprawdza begin_attack
  const revengeOf = typeof b.revenge_of === "string" ? b.revenge_of : null;
  if (b.revenge_of !== undefined && (revengeOf == null || !UUID.test(revengeOf) || defenderId == null)) {
    return json({ error: "bad_target" }, 400);
  }
  // BotRoster.COUNT = 120 (#230, #433, #608, #966, #1092: 20 zamków na epokę I–VI); bazę pilnuje check na bot_castles.idx
  if (botIdx != null && (botIdx < 0 || botIdx > 119)) {
    return json({ error: "bad_bot" }, 400);
  }
  // kształt i zakresy armii sprawdza begin_attack; tu tylko rozmiar żądania
  if (!Array.isArray(b.army) || b.army.length < 1 || b.army.length > MAX_WAVES * MAX_ENTRIES) {
    return json({ error: "bad_army" }, 400);
  }
  // #691: liczba oddziałów 1. fali; limity fal względem epoki sprawdza begin_attack
  let front: number | null = null;
  if (b.front !== undefined) {
    if (typeof b.front !== "number" || !Number.isInteger(b.front) || b.front < 1 || b.front > MAX_ENTRIES) {
      return json({ error: "bad_army" }, 400);
    }
    front = b.front;
  }
  // #1147: wielkości fal tylko od 3 fal; sumę i limit epoki sprawdza begin_attack
  let waves: number[] | null = null;
  if (b.waves !== undefined) {
    if (front == null || !Array.isArray(b.waves) || b.waves.length < 3 || b.waves.length > MAX_WAVES ||
      !b.waves.every((n) => typeof n === "number" && Number.isInteger(n) && n >= 1 && n <= MAX_ENTRIES)) {
      return json({ error: "bad_army" }, 400);
    }
    waves = b.waves as number[];
  }

  // #642: namiot medyka przy każdym celu; bez pola (starszy klient) nie jedzie
  if (b.tent !== undefined && typeof b.tent !== "boolean") {
    return json({ error: "bad_tent" }, 400);
  }
  const tent = b.tent === true;

  // #1377: liczba wozów taborowych przy każdym celu; bez pola (starszy klient) żaden nie jedzie
  let wagons = 0;
  if (b.wagons !== undefined) {
    if (typeof b.wagons !== "number" || !Number.isInteger(b.wagons) || b.wagons < 0 || b.wagons > MAX_WAGONS) {
      return json({ error: "bad_wagons" }, 400);
    }
    wagons = b.wagons;
  }

  // #413: plan tylko przy zamku-bocie; kształt i zakresy rozkazów sprawdza check_plan w bazie
  const withPlan = b.plan !== undefined;
  if ((withPlan || b.general !== undefined || b.sim_version !== undefined || b.side !== undefined) && botIdx == null) {
    return json({ error: "unknown_field" }, 400);
  }
  if (withPlan && (!Array.isArray(b.plan) || b.plan.length < 1 || b.plan.length > MAX_WAVES * MAX_ORDERS)) {
    return json({ error: "bad_plan" }, 400);
  }
  if (!withPlan && (b.general !== undefined || b.sim_version !== undefined || b.side !== undefined)) {
    return json({ error: "bad_plan" }, 400);
  }
  let side: number | null = null;
  if (b.side !== undefined) {
    if (typeof b.side !== "number" || !Number.isInteger(b.side) || b.side < 0 || b.side > MAX_SIDE) {
      return json({ error: "bad_side" }, 400);
    }
    side = b.side;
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

  // seed bitwy z kryptograficznego źródła; osobny od map_seed
  const battleSeed = crypto.getRandomValues(new Uint32Array(1))[0]! & 0x7fffffff;

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }
  const { data, error } = withPlan
    ? await admin.rpc("begin_bot_attack", {
      p_attacker: attackerId,
      p_bot: botIdx,
      p_army: b.army,
      p_battle_seed: battleSeed,
      p_plan: b.plan,
      p_general: general,
      p_sim_version: simVersion,
      p_front: front,
      p_side: side,
      p_waves: waves,
      p_tent: tent,
      p_wagons: wagons,
    })
    : await admin.rpc("begin_attack", {
      p_attacker: attackerId,
      p_defender: defenderId,
      p_bot: botIdx,
      p_army: b.army,
      p_battle_seed: battleSeed,
      p_front: front,
      p_revenge: revengeOf,
      p_waves: waves,
      p_tent: tent,
      p_wagons: wagons,
    });
  if (error) {
    const code = known(error);
    if (code === "bot_locked") {
      const { data: me, error: meErr } = await admin.from("players").select("bots_beaten")
        .eq("id", attackerId).maybeSingle();
      if (meErr || !me || typeof me.bots_beaten !== "number") {
        console.error("start_attack bots_beaten", meErr?.code ?? "no_player");
        return json({ error: code }, ERRORS[code]!);
      }
      return json({ error: code, bots_beaten: me.bots_beaten }, ERRORS[code]!);
    }
    if (code) {
      return json({ error: code }, ERRORS[code]!);
    }
    console.error("start_attack rpc", error.code);
    return json({ error: "start_failed" }, 500);
  }
  const row = Array.isArray(data) ? data[0] : null;
  if (!row) {
    return json({ error: "start_failed" }, 500);
  }

  // bez kluczy null: klient z has()/filtrami typu nie dostaje fałszywego bot_idx: 0
  const payload: Record<string, unknown> = {
    id: row.attack_id,
    map_seed: row.map_seed,
    battle_seed: row.battle_seed,
  };
  // #691: fale zapisane przy ataku (bez rezerw pól nie ma)
  if (row.front != null) {
    payload.front = row.front;
    payload.squad_limit = row.squad_limit;
  }
  if (row.waves != null) {
    payload.waves = row.waves;
  }
  if (defenderId != null) {
    payload.defender_id = defenderId;
    const { data: prev, error: prevErr } = await admin.rpc("attack_preview", {
      p_attacker: attackerId,
      p_attack: row.attack_id,
    });
    const view = Array.isArray(prev) ? prev[0] : null;
    if (prevErr || !view || !Array.isArray(view.keep)) {
      console.error("start_attack preview", prevErr?.code ?? "no_keep");
      return json({ error: "start_failed" }, 500);
    }
    payload.footprint = view.footprint ?? [];
    payload.keep = view.keep;
    payload.intel = view.intel ?? {};
  } else {
    payload.bot_idx = botIdx;
    if (withPlan) {
      // dane bitwy zatwierdzone na serwerze (#413): z nich telefon i worker liczą tę samą bitwę
      payload.plan = row.plan ?? [];
      payload.techs = row.techs ?? [];
      payload.general = row.general ?? null;
      payload.ruler_perk = row.ruler_perk ?? -1;
      // #107: doktryna zamku atakującego (Rycerska w bitwie, Kupiecka w łupie liczy serwer)
      payload.doctrine = row.doctrine ?? -1;
      // #427 (ADR 0019): straty armii odejmie serwer przy zapisie zamku
      payload.server_losses = row.server_losses === true;
      // #601: strona startu zapisana na serwerze (bez klucza: domyślna)
      if (row.side != null) {
        payload.side = row.side;
      }
      // #872: władca sezonowy atakującego z chwili startu (Wódz w bitwie z botem)
      const rulers = await attackRulers(admin, row.attack_id);
      if (!rulers) {
        return json({ error: "start_failed" }, 500);
      }
      payload.attacker_ruler = rulers.attacker_ruler;
    }
  }
  return json(payload);
});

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
