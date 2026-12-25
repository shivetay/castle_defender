// showcase (Skarbiec, #832): kolekcja nagród gracza i wybór, które pokazuje innym. Id gracza zawsze z tokenu, nigdy
// z treści żądania. Obie akcje odpowiadają stanem Skarbca (`cleanState`): herby, odznaki, tytuł, który obowiązuje,
// jednostki dziedzictwa, zestawy portretu i ozdoby pod portretem (#60), tytuły gracza (#1292), wybory i pokaz.
// `{"action": "state"}` → `showcase_state`.
// `{"action": "pick", "slot": ..., ...}` → `showcase_pick`:
// - `{"slot": "crest", "season": 2}`: herb z sezonu; bez `season` herb domyślny (ostatni);
// - `{"slot": "badge", "kind": "league_badge" | "pioneer" | "pve_top10", "season": 1}`: odznaka; bez obu domyślna;
// - `{"slot": "title", "hidden": true}`: ukrycie albo pokazanie tytułu;
// - `{"slot": "pennant", "season": 1}`: wariant proporca jednostki dziedzictwa z sezonu;
// - `{"slot": "portrait", "set": 3}`: zestaw portretu (#60); `{"slot": "portrait", "hidden": true}`: wygląd bez
//   zestawu; bez obu domyślny (zestaw najwyższej ligi);
// - `{"slot": "ornament", "ornament": 1}`: ozdoba pod portretem (#60, ADR 0158); `{"slot": "ornament", "hidden": true}`:
//   bez ozdoby (ozdoba nie ma domyślnej);
// - `{"slot": "player_title", "title": 4}`: tytuł gracza (#1292, ADR 0208); `{"slot": "player_title", "hidden": true}`:
//   bez tytułu (tytuł nie ma domyślnego). Miejsce `title` to dalej ukrycie tytułu ligi (ADR 0108).
// - `{"slot": "ruler_portrait", "portrait": 5}`: portret Mieszka I albo Jana III (#1352, ADR 0238).
// - `{"slot": "castle_flag", "flag": 7}`: flaga zamku (ADR 0241); `{"slot": "castle_flag", "hidden": true}`: bez flagi.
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
  state: new Set(["action"]),
  crest: new Set(["action", "slot", "season"]),
  badge: new Set(["action", "slot", "kind", "season"]),
  title: new Set(["action", "slot", "hidden"]),
  pennant: new Set(["action", "slot", "season"]),
  portrait: new Set(["action", "slot", "set", "hidden"]),
  ornament: new Set(["action", "slot", "ornament", "hidden"]),
  player_title: new Set(["action", "slot", "title", "hidden"]),
  ruler_portrait: new Set(["action", "slot", "portrait"]),
  castle_flag: new Set(["action", "slot", "flag", "hidden"]),
};

const BADGES = new Set(["league_badge", "pioneer", "pve_top10"]);
const SEASON_MAX = 100000;
const UNIT_MAX = 255;
// ostatnia epoka gry od 0 (Ages.COUNT - 1)
const AGE_MAX = 5;
const PORTRAIT_SET_MAX = 255;
const PORTRAIT_ORNAMENT_MAX = 255;
const PLAYER_TITLE_MAX = 255;
const RULER_PORTRAIT_MAX = 255;
const CASTLE_FLAG_MAX = 255;
// najwięcej wierszy na listę: cały zakres id dekoracji (samych flag jest ponad 200)
const LIST_MAX = 256;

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
  if (b.action !== "pick" && b.action !== "state") {
    return json({ error: "bad_action" }, 400);
  }
  const slot = b.action === "state" ? "state" : typeof b.slot === "string" && b.slot !== "state" ? b.slot : "";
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
  const set = b.set === undefined ? null : b.set;
  if (set !== null && int(set, 0, PORTRAIT_SET_MAX) === null) {
    return json({ error: "bad_pick" }, 400);
  }
  const ornament = b.ornament === undefined ? null : b.ornament;
  if (ornament !== null && int(ornament, 0, PORTRAIT_ORNAMENT_MAX) === null) {
    return json({ error: "bad_pick" }, 400);
  }
  const title = b.title === undefined ? null : b.title;
  if (title !== null && int(title, 0, PLAYER_TITLE_MAX) === null) {
    return json({ error: "bad_pick" }, 400);
  }

  const portrait = b.portrait === undefined ? null : b.portrait;
  if (portrait !== null && int(portrait, 0, RULER_PORTRAIT_MAX) === null) {
    return json({ error: "bad_pick" }, 400);
  }

  const flag = b.flag === undefined ? null : b.flag;
  if (flag !== null && int(flag, 0, CASTLE_FLAG_MAX) === null) {
    return json({ error: "bad_pick" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }

  if (slot === "state") {
    const { data, error } = await admin.rpc("showcase_state", { p_player: userData.user.id });
    return error ? failure(slot, error) : json(cleanState(data));
  }

  const { data, error } = await admin.rpc("showcase_pick", {
    p_player: userData.user.id,
    p_slot: slot,
    p_kind: kind,
    p_season: season,
    p_hidden: hidden,
    p_set: set,
    p_ornament: ornament,
    p_title: title,
    p_portrait: portrait,
    p_flag: flag,
  });
  if (error) {
    return failure(slot, error);
  }
  return json(cleanState(data));
});

type Obj = Record<string, unknown>;

function obj(raw: unknown): Obj | null {
  return typeof raw === "object" && raw !== null && !Array.isArray(raw) ? raw as Obj : null;
}

function int(v: unknown, lo: number, hi: number): number | null {
  return Number.isInteger(v) && (v as number) >= lo && (v as number) <= hi ? v as number : null;
}

function list(v: unknown): unknown[] {
  return Array.isArray(v) ? v.slice(0, LIST_MAX) : [];
}

// Stan Skarbca: tylko znane klucze z liczbami w zakresie; zły wpis odpada.
function cleanState(raw: unknown): Obj {
  const d = obj(raw) ?? {};
  const crests: number[][] = [];
  for (const c of list(d.crests)) {
    const season = Array.isArray(c) ? int(c[0], 1, SEASON_MAX) : null;
    const league = Array.isArray(c) ? int(c[1], 0, 5) : null;
    if (season !== null && league !== null) {
      crests.push([season, league]);
    }
  }
  const badges: Obj[] = [];
  for (const item of list(d.badges)) {
    const x = obj(item);
    const season = int(x?.season, 1, SEASON_MAX);
    if (x === null || season === null) {
      continue;
    }
    if (x.kind === "league_badge" && int(x.league, 0, 5) !== null) {
      badges.push({ kind: x.kind, season, league: x.league });
    } else if (x.kind === "pioneer") {
      badges.push({ kind: x.kind, season });
    } else if (x.kind === "pve_top10" && int(x.age, 0, AGE_MAX) !== null) {
      badges.push({ kind: x.kind, season, age: x.age });
    }
  }
  const t = obj(d.title);
  const titleSeason = int(t?.season, 1, SEASON_MAX);
  const titleLeague = int(t?.league, 0, 5);
  const legacy: Obj[] = [];
  for (const item of list(d.legacy)) {
    const x = obj(item);
    const season = int(x?.season, 1, SEASON_MAX);
    const unit = int(x?.unit, 0, UNIT_MAX);
    const league = int(x?.league, 0, 5);
    if (season !== null && unit !== null && league !== null) {
      legacy.push({ season, unit, league });
    }
  }
  const p = obj(d.picks) ?? {};
  const picks: Obj = { title_hidden: p.title_hidden === true };
  const crestPick = int(p.crest_season, 1, SEASON_MAX);
  if (crestPick !== null) {
    picks.crest_season = crestPick;
  }
  const badgeSeason = int(p.badge_season, 1, SEASON_MAX);
  if (typeof p.badge_kind === "string" && BADGES.has(p.badge_kind) && badgeSeason !== null) {
    picks.badge_kind = p.badge_kind;
    picks.badge_season = badgeSeason;
  }
  const portraitPick = int(p.portrait_set, 0, PORTRAIT_SET_MAX);
  if (portraitPick !== null) {
    picks.portrait_set = portraitPick;
  }
  picks.portrait_hidden = p.portrait_hidden === true;
  const ornamentPick = int(p.portrait_ornament, 0, PORTRAIT_ORNAMENT_MAX);
  if (ornamentPick !== null) {
    picks.portrait_ornament = ornamentPick;
  }
  const titlePick = int(p.player_title, 0, PLAYER_TITLE_MAX);
  if (titlePick !== null) {
    picks.player_title = titlePick;
  }
  const flagPick = int(p.castle_flag, 0, CASTLE_FLAG_MAX);
  if (flagPick !== null) {
    picks.castle_flag = flagPick;
  }
  const portraitSets: number[] = [];
  for (const v of list(d.portrait_sets)) {
    const set = int(v, 0, PORTRAIT_SET_MAX);
    if (set !== null) {
      portraitSets.push(set);
    }
  }
  const portraitOrnaments: number[] = [];
  for (const v of list(d.portrait_ornaments)) {
    const ornament = int(v, 0, PORTRAIT_ORNAMENT_MAX);
    if (ornament !== null) {
      portraitOrnaments.push(ornament);
    }
  }
  const playerTitles: number[] = [];
  for (const v of list(d.player_titles)) {
    const t = int(v, 0, PLAYER_TITLE_MAX);
    if (t !== null) {
      playerTitles.push(t);
    }
  }
  const rulerPortraits: number[] = [];
  for (const v of list(d.ruler_portraits)) {
    const portrait = int(v, 0, RULER_PORTRAIT_MAX);
    if (portrait !== null) {
      rulerPortraits.push(portrait);
    }
  }
  const castleFlags = list(d.castle_flags).filter((v) => int(v, 0, CASTLE_FLAG_MAX) !== null);
  const legacyPicks: Record<string, number> = {};
  for (const [unit, season] of Object.entries(obj(d.legacy_picks) ?? {}).slice(0, LIST_MAX)) {
    const s = int(season, 1, SEASON_MAX);
    if (/^\d+$/.test(unit) && Number(unit) <= UNIT_MAX && s !== null) {
      legacyPicks[String(Number(unit))] = s;
    }
  }
  return {
    crests,
    badges,
    title: titleSeason !== null && titleLeague !== null ? { season: titleSeason, league: titleLeague } : null,
    legacy,
    portrait_sets: portraitSets,
    portrait_ornaments: portraitOrnaments,
    player_titles: playerTitles,
    ruler_portraits: rulerPortraits,
    castle_flags: castleFlags,
    picks,
    legacy_picks: legacyPicks,
    showcase: cleanShowcase(d.showcase),
  };
}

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
