// rulers (#870, #816, ADR 0112; #826, ADR 0115; #1211, ADR 0192; #1351, ADR 0238; #1405, ADR 0250; #1427, ADR 0252; #1451, ADR 0254): władcy gracza i draft nagrody top 4. Id gracza zawsze z tokenu, nigdy
// z treści żądania.
// - `{"action": "state"}` → `ruler_state`: odblokowani władcy (z `usable` w trwającym sezonie), zdobyci unikalni
//   generałowie, trwający sezon, wybór na sezon i draft, w którym gracz jest (rodzaj `ruler` albo `general`, sezon,
//   miejsce, termin, kolejność, warianty, czy rozliczony). Do tego posiadani władcy ze stylem (`vikings`), władca obecnego
//   zamku (`castle`, null: obowiązuje wybór na sezon) i czy gracz jest bez zamku na serwerze (`new_castle`).
// - `{"action": "choose", "ruler": "wodz"}` → `ruler_choose`: wybór władcy na trwający sezon, raz na sezon; władca
//   ze stylem (`jarl`, `konung`, `mieszko`, `jan`, `straznik`, `zegarmistrz`, `alchemik`, `saladyn`, `mansur`, `molay`, `jungingen`, `nobunaga`,
//   `ieyasu`) do nowego zamku,
//   tylko posiadany i tylko bez zamku na serwerze (`castle_running`).
// - `{"action": "prefs", "prefs": ["wodz", "komes"]}` → `ruler_draft_prefs`: kolejność wariantów w drafcie top 4
//   (władcy albo rodzaje unikalnych generałów jako tekst, np. `["15", "12"]`; który rodzaj, wie serwer).
// Przepuszcza tylko znane pola i znane identyfikatory. Bez id gracza w logach.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { clientOutdated } from "../_shared/client_version.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const KEYS: Record<string, Set<string>> = {
  state: new Set(["action"]),
  choose: new Set(["action", "ruler"]),
  prefs: new Set(["action", "prefs"]),
};

const SEASON_RULERS = new Set(["wojewoda", "starosta", "komes", "wodz"]);
const RULERS = new Set(["kasztelan", ...SEASON_RULERS]);
// władcy ze stylem na jeden zamek (private.castle_ruler_ids), poza draftem i wyborem na sezon
const CASTLE_RULERS = new Set(["jarl", "konung", "mieszko", "jan", "straznik", "zegarmistrz", "alchemik",
  "saladyn", "mansur", "molay", "jungingen", "nobunaga", "ieyasu"]);
// unikalni generałowie (private.unique_general_kinds, w grze Generals.UNIQUE)
const UNIQUE_GENERALS = new Set([12, 13, 14, 15]);
// warianty draftu każdego rodzaju nagrody (private.draft_variants)
const DRAFT_VARIANTS: Record<string, Set<string>> = {
  ruler: SEASON_RULERS,
  general: new Set([...UNIQUE_GENERALS].map(String)),
};
const DRAFT_ANY = new Set([...DRAFT_VARIANTS.ruler!, ...DRAFT_VARIANTS.general!]);
const PREFS_MAX = 4;

// błędy z RPC (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  bad_ruler: 400,
  bad_prefs: 400,
  player_not_found: 404,
  not_in_draft: 403,
  ruler_locked: 403,
  no_season: 409,
  ruler_chosen: 409,
  castle_running: 409,
  draft_closed: 409,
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
  const action = typeof b.action === "string" ? b.action : "";
  const allowed = KEYS[action];
  if (!allowed) {
    return json({ error: "bad_action" }, 400);
  }
  if (Object.keys(b).some((k) => !allowed.has(k))) {
    return json({ error: "unknown_field" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }
  const player = userData.user.id;

  if (action === "choose") {
    if (typeof b.ruler !== "string" || !(RULERS.has(b.ruler) || CASTLE_RULERS.has(b.ruler))) {
      return json({ error: "bad_ruler" }, 400);
    }
    const { error } = await admin.rpc("ruler_choose", { p_player: player, p_ruler: b.ruler });
    return error ? failure(action, error) : json({ ruler: b.ruler });
  }

  if (action === "prefs") {
    const prefs = b.prefs;
    if (!Array.isArray(prefs) || prefs.length < 1 || prefs.length > PREFS_MAX ||
      prefs.some((p) => typeof p !== "string" || !DRAFT_ANY.has(p)) || new Set(prefs).size !== prefs.length) {
      return json({ error: "bad_prefs" }, 400);
    }
    const { error } = await admin.rpc("ruler_draft_prefs", { p_player: player, p_prefs: prefs });
    return error ? failure(action, error) : json({ prefs });
  }

  const { data, error } = await admin.rpc("ruler_state", { p_player: player });
  if (error) {
    return failure(action, error);
  }
  const d = obj(data);
  if (d === null) {
    console.error("rulers state", "bad_shape");
    return json({ error: "rulers_failed" }, 500);
  }
  return json({
    now: int(d.now, 0, Number.MAX_SAFE_INTEGER) ?? 0,
    unlocked: cleanUnlocked(d.unlocked),
    generals: cleanGenerals(d.generals),
    season: int(d.season, 1, 100000),
    chosen: typeof d.chosen === "string" && RULERS.has(d.chosen) ? d.chosen : null,
    vikings: variantList(d.vikings, CASTLE_RULERS),
    castle: typeof d.castle === "string" && (d.castle === "kasztelan" || CASTLE_RULERS.has(d.castle)) ? d.castle : null,
    new_castle: d.new_castle === true,
    draft: cleanDraft(d.draft),
  });
});

type Obj = Record<string, unknown>;

function obj(raw: unknown): Obj | null {
  return typeof raw === "object" && raw !== null && !Array.isArray(raw) ? raw as Obj : null;
}

function int(v: unknown, lo: number, hi: number): number | null {
  return Number.isInteger(v) && (v as number) >= lo && (v as number) <= hi ? v as number : null;
}

function variantList(v: unknown, allowed: Set<string>): string[] {
  return Array.isArray(v) ? v.filter((x): x is string => typeof x === "string" && allowed.has(x)) : [];
}

function cleanGenerals(raw: unknown): Obj[] {
  if (!Array.isArray(raw)) {
    return [];
  }
  const out: Obj[] = [];
  for (const item of raw) {
    const g = obj(item);
    const kind = int(g?.kind, 0, 1000);
    const season = int(g?.season, 1, 100000);
    if (kind === null || !UNIQUE_GENERALS.has(kind) || season === null) {
      continue;
    }
    out.push({ kind, season });
  }
  return out;
}

function cleanUnlocked(raw: unknown): Obj[] {
  if (!Array.isArray(raw)) {
    return [];
  }
  const out: Obj[] = [];
  for (const item of raw) {
    const u = obj(item);
    const season = int(u?.season, 1, 100000);
    if (u === null || typeof u.ruler !== "string" || !SEASON_RULERS.has(u.ruler) || season === null) {
      continue;
    }
    out.push({ ruler: u.ruler, season, usable: u.usable === true });
  }
  return out;
}

function cleanDraft(raw: unknown): Obj | null {
  const d = obj(raw);
  const season = int(d?.season, 1, 100000);
  const place = int(d?.place, 1, 100);
  const closesAt = int(d?.closes_at, 0, Number.MAX_SAFE_INTEGER);
  const kind = typeof d?.kind === "string" ? d.kind : "";
  const allowed = DRAFT_VARIANTS[kind];
  if (d === null || allowed === undefined || season === null || place === null || closesAt === null) {
    return null;
  }
  return {
    season,
    kind,
    place,
    closes_at: closesAt,
    resolved: d.resolved === true,
    prefs: variantList(d.prefs, allowed),
    variants: variantList(d.variants, allowed),
  };
}

function failure(action: string, error: { code?: string; message?: string; details?: string }): Response {
  if (error.code === "P0001") {
    const msg = `${error.message ?? ""} ${error.details ?? ""}`;
    for (const code of Object.keys(ERRORS)) {
      if (new RegExp(`\\b${code}\\b`).test(msg)) {
        return json({ error: code }, ERRORS[code]!);
      }
    }
  }
  // sam kod błędu, bez treści żądania (zasada: bez danych graczy w logach)
  console.error("rulers", action, error.code);
  return json({ error: "rulers_failed" }, 500);
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
