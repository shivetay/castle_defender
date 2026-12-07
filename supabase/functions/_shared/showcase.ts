// Nagrody za ligę na pokaz (#641, ADR 0108): pole `showcase` z `private.player_showcase` (ranking, karta celu,
// historia obron). Funkcje przepuszczają tylko znane klucze z liczbami w zakresie, więc nic więcej o graczu nie wychodzi.
// Liga 0 Drewniana..5 Cesarska, sezon od 1.

const LEAGUE_KEYS = ["crest_league", "badge_league", "pennant_league", "title_league"] as const;

export type Showcase = Partial<Record<(typeof LEAGUE_KEYS)[number] | "crest_season", number>>;

export function cleanShowcase(raw: unknown): Showcase {
  const out: Showcase = {};
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) {
    return out;
  }
  const r = raw as Record<string, unknown>;
  for (const key of LEAGUE_KEYS) {
    const v = r[key];
    if (Number.isInteger(v) && (v as number) >= 0 && (v as number) <= 5) {
      out[key] = v as number;
    }
  }
  const season = r.crest_season;
  if (Number.isInteger(season) && (season as number) >= 1 && out.crest_league !== undefined) {
    out.crest_season = season as number;
  } else {
    delete out.crest_league;
  }
  return out;
}
