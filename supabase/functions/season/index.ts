// season (#640): stan sezonu gracza dla zakładki „Sezon” na Tablicy, odznaki ligi w panelu władcy i ekranu „Nowy sezon”.
// Woła `season_me` z id gracza z tokenu, nigdy z treści żądania. Treść: `{}`.
// Odpowiedź: {"now", "last_settled", "season", "me", "prev", "perks", "cancelled"} (czasy w sekundach Unix); przepuszcza tylko
// znane pola z liczbami w zakresie. Niczego nie zapisuje.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { clientOutdated } from "../_shared/client_version.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const LEAGUE_COUNT = 6;
const CANCELLED_MAX = 1000;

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
  if (typeof body !== "object" || body === null || Array.isArray(body) || Object.keys(body).length > 0) {
    return json({ error: "invalid_body" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }
  const { data, error } = await admin.rpc("season_me", { p_player: userData.user.id });
  if (error || typeof data !== "object" || data === null || Array.isArray(data)) {
    console.error("season rpc", error?.code);
    return json({ error: "season_failed" }, 500);
  }
  const d = data as Record<string, unknown>;
  return json({
    now: int(d.now, 0, Number.MAX_SAFE_INTEGER) ?? 0,
    last_settled: int(d.last_settled, 0, 100000) ?? 0,
    season: cleanSeason(d.season),
    me: cleanMe(d.me),
    prev: cleanPrev(d.prev),
    perks: cleanPerks(d.perks),
    cancelled: cleanCancelled(d.cancelled),
  });
});

type Obj = Record<string, unknown>;

function obj(raw: unknown): Obj | null {
  return typeof raw === "object" && raw !== null && !Array.isArray(raw) ? raw as Obj : null;
}

function int(v: unknown, lo: number, hi: number): number | null {
  return Number.isInteger(v) && (v as number) >= lo && (v as number) <= hi ? v as number : null;
}

function intArray(v: unknown, len: number, lo: number, hi: number): number[] | null {
  if (!Array.isArray(v) || v.length !== len) {
    return null;
  }
  const out = v.map((x) => int(x, lo, hi));
  return out.every((x) => x !== null) ? out as number[] : null;
}

function cleanSeason(raw: unknown): Obj | null {
  const s = obj(raw);
  const number = int(s?.number, 1, 100000);
  const startsAt = int(s?.starts_at, 0, Number.MAX_SAFE_INTEGER);
  const endsAt = int(s?.ends_at, 0, Number.MAX_SAFE_INTEGER);
  const leagueMin = intArray(s?.league_min, LEAGUE_COUNT - 1, 0, 5000);
  if (s === null || number === null || startsAt === null || endsAt === null || leagueMin === null) {
    return null;
  }
  return {
    number,
    starts_at: startsAt,
    ends_at: endsAt,
    running: s.running === true,
    league_min: leagueMin,
    min_attacks: int(s.min_attacks, 0, 1000) ?? 0,
    activity_attacks: int(s.activity_attacks, 0, 100) ?? 0,
    activity_days: int(s.activity_days, 1, 60) ?? 1,
    week_wins: int(s.week_wins, 0, 100) ?? 0,
    chest_mult: intArray(s.chest_mult, LEAGUE_COUNT, 0, 500),
    general_league: int(s.general_league, 0, LEAGUE_COUNT) ?? LEAGUE_COUNT,
    slot_league: int(s.slot_league, 0, LEAGUE_COUNT) ?? LEAGUE_COUNT,
    slot_days: int(s.slot_days, 0, 60) ?? 0,
  };
}

function cleanMe(raw: unknown): Obj | null {
  const m = obj(raw);
  const rating = int(m?.rating, 0, 100000);
  const league = int(m?.league, 0, LEAGUE_COUNT - 1);
  if (m === null || rating === null || league === null) {
    return null;
  }
  return {
    rating,
    league,
    attacks: int(m.attacks, 0, 100000) ?? 0,
    late_attacks: int(m.late_attacks, 0, 100000) ?? 0,
    week: int(m.week, 0, 1000) ?? 0,
    week_wins: int(m.week_wins, 0, 100000) ?? 0,
  };
}

function cleanPrev(raw: unknown): Obj | null {
  const p = obj(raw);
  const season = int(p?.season, 1, 100000);
  const league = int(p?.league, 0, LEAGUE_COUNT - 1);
  if (p === null || season === null || league === null) {
    return null;
  }
  return {
    season,
    league,
    eligible: p.eligible === true,
    attacks: int(p.attacks, 0, 100000) ?? 0,
    demoted: p.demoted === true,
    top_place: int(p.top_place, 1, 100),
  };
}

function cleanPerks(raw: unknown): Obj | null {
  const k = obj(raw);
  const league = int(k?.league, 0, LEAGUE_COUNT - 1);
  if (k === null || league === null) {
    return null;
  }
  return {
    welcome: k.welcome === true,
    league,
    chest_mult: int(k.chest_mult, 0, 500) ?? 0,
    free_general: k.free_general === true,
    extra_slot_until: int(k.extra_slot_until, 0, Number.MAX_SAFE_INTEGER),
  };
}

// Numery anulowanych sezonów: klient pomija je w numerze, który widzi gracz.
function cleanCancelled(raw: unknown): number[] {
  return Array.isArray(raw)
    ? raw.map((x) => int(x, 1, 100000)).filter((x): x is number => x !== null).slice(0, CANCELLED_MAX)
    : [];
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
