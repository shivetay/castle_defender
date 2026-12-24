// Nagrody na pokaz (#641, ADR 0108; Skarbiec #832): pole `showcase` z `private.player_showcase` (ranking, karta celu,
// historia obron) i odpowiedź funkcji `showcase`. Funkcje przepuszczają tylko znane klucze z liczbami w zakresie
// i znane rodzaje odznak, więc nic więcej o graczu nie wychodzi. Liga 0 Drewniana..5 Cesarska, sezon od 1,
// epoka 0..AGE_MAX, jednostka dziedzictwa: rodzaj jednostki z UnitTypes, zestaw portretu (#60): id 0..255 (0..5 ligowe),
// ozdoba pod portretem (#60, ADR 0158): id 0..255, bez klucza: bez ozdoby; tytuł gracza (#1292, ADR 0208): id 0..255,
// bez klucza: bez tytułu (stary tytuł ligi to `title_league`); wygląd władcy (#1352): 1..255, bez klucza: pierwszy.

const LEAGUE_KEYS = ["crest_league", "badge_league", "pennant_league", "title_league"] as const;
const BADGE_KINDS = new Set(["pioneer", "pve_top10"]);
// ostatnia epoka gry od 0 (Ages.COUNT - 1)
const AGE_MAX = 5;
const UNIT_MAX = 255;
const LEGACY_MAX = 16;
const PORTRAIT_SET_MAX = 255;
const PORTRAIT_ORNAMENT_MAX = 255;
const PLAYER_TITLE_MAX = 255;
const PORTRAIT_VARIANT_MAX = 255;

export type Showcase = Partial<
  Record<
    | (typeof LEAGUE_KEYS)[number]
    | "crest_season"
    | "badge_age"
    | "portrait_set"
    | "portrait_ornament"
    | "player_title"
    | "portrait_variant",
    number
  >
> & {
  badge_kind?: string;
  legacy?: Record<string, number>;
};

function league(v: unknown): v is number {
  return Number.isInteger(v) && (v as number) >= 0 && (v as number) <= 5;
}

export function cleanShowcase(raw: unknown): Showcase {
  const out: Showcase = {};
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) {
    return out;
  }
  const r = raw as Record<string, unknown>;
  for (const key of LEAGUE_KEYS) {
    const v = r[key];
    if (league(v)) {
      out[key] = v;
    }
  }
  const season = r.crest_season;
  if (Number.isInteger(season) && (season as number) >= 1 && out.crest_league !== undefined) {
    out.crest_season = season as number;
  } else {
    delete out.crest_league;
  }
  // odznaka spoza lig: zamiast badge_league, top 10 PvE z epoką
  if (typeof r.badge_kind === "string" && BADGE_KINDS.has(r.badge_kind) && out.badge_league === undefined) {
    const age = r.badge_age;
    if (r.badge_kind === "pioneer") {
      out.badge_kind = "pioneer";
    } else if (Number.isInteger(age) && (age as number) >= 0 && (age as number) <= AGE_MAX) {
      out.badge_kind = "pve_top10";
      out.badge_age = age as number;
    }
  }
  const legacy = r.legacy;
  if (typeof legacy === "object" && legacy !== null && !Array.isArray(legacy)) {
    const units: Record<string, number> = {};
    for (const [unit, v] of Object.entries(legacy as Record<string, unknown>).slice(0, LEGACY_MAX)) {
      const n = Number(unit);
      if (/^\d+$/.test(unit) && n <= UNIT_MAX && league(v)) {
        units[String(n)] = v;
      }
    }
    if (Object.keys(units).length > 0) {
      out.legacy = units;
    }
  }
  const portrait = r.portrait_set;
  if (Number.isInteger(portrait) && (portrait as number) >= 0 && (portrait as number) <= PORTRAIT_SET_MAX) {
    out.portrait_set = portrait as number;
  }
  const ornament = r.portrait_ornament;
  if (Number.isInteger(ornament) && (ornament as number) >= 0 && (ornament as number) <= PORTRAIT_ORNAMENT_MAX) {
    out.portrait_ornament = ornament as number;
  }
  const playerTitle = r.player_title;
  if (Number.isInteger(playerTitle) && (playerTitle as number) >= 0 && (playerTitle as number) <= PLAYER_TITLE_MAX) {
    out.player_title = playerTitle as number;
  }
  const variant = r.portrait_variant;
  if (Number.isInteger(variant) && (variant as number) >= 1 && (variant as number) <= PORTRAIT_VARIANT_MAX) {
    out.portrait_variant = variant as number;
  }
  return out;
}
