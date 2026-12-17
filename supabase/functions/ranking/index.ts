// ranking (#27, #242): tabela rankingu jednej epoki: PvP osobno za atak i za obronę albo PvE (punkty
// za zamki-boty). Id gracza idzie wyłącznie z tokenu, nigdy z treści żądania.
// Treść: {"kind": "attack" | "defense" | "pve" | "hall", "age"?: 0..4}. `age` to epoka z zakładki (ADR 0177, 0 = epoka I),
// bez niej epoka gracza (starsze wersje gry); z `hall` niedozwolone, bo Sala chwały jest wspólna.
// Odpowiedź: {"kind", "age" (z żądania albo null), "rows": [{place, nickname, castle_name, ruler, points, is_me, showcase, league}]}: 20 najlepszych
// z `pvp_ranking` albo `pve_ranking` i własny wiersz gracza, gdy jest niżej (tylko w jego epoce). Bez id innych graczy.
// Sala chwały (#825, `hall_of_fame_list`): {"kind": "hall", "top_reward", "rows": [{season, place, nickname, league,
// deleted, is_me}]}; po usunięciu konta nickname i league to null, a deleted true. Niczego nie zapisuje.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { clientOutdated } from "../_shared/client_version.ts";
import { cleanShowcase } from "../_shared/showcase.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, x-client-version, apikey, content-type",
};

const KINDS = new Set(["attack", "defense", "pve", "hall"]);
// ostatnia epoka gry od 0 (Ages.COUNT - 1)
const MAX_AGE = 5;
// rodzaje nagrody głównej top 4 (`private.top_reward_kinds`)
const TOP_REWARDS = new Set(["ruler"]);
// `hall_of_fame_list`: najwyżej 50 sezonów po 4 miejsca (top_count do 100, więc z zapasem)
const HALL_MAX_ROWS = 5000;
// RANKING_TOP = 20 i własny wiersz
const MAX_ROWS = 21;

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
  if (Object.keys(b).some((k) => k !== "kind" && k !== "age") || typeof b.kind !== "string" || !KINDS.has(b.kind)) {
    return json({ error: "bad_kind" }, 400);
  }
  const age = b.age === undefined ? null : int(b.age, 0, MAX_AGE);
  if (b.age !== undefined && (age === null || b.kind === "hall")) {
    return json({ error: "bad_age" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey);
  if (await clientOutdated(req, admin)) {
    return json({ error: "update_required" }, 426);
  }
  if (b.kind === "hall") {
    const { data, error } = await admin.rpc("hall_of_fame_list", { p_player: userData.user.id });
    const d = data as Record<string, unknown> | null;
    if (error || typeof d !== "object" || d === null || !Array.isArray(d.rows)) {
      console.error("hall rpc", error?.code);
      return json({ error: "ranking_failed" }, 500);
    }
    const rows = d.rows.slice(0, HALL_MAX_ROWS).map((row: Record<string, unknown>) => {
      const deleted = row.deleted === true;
      return {
        season: int(row.season, 1, 1_000_000) ?? 0,
        place: int(row.place, 1, 100) ?? 0,
        nickname: deleted || typeof row.nickname !== "string" ? null : row.nickname,
        league: deleted ? null : int(row.league, 0, 5),
        deleted,
        is_me: row.is_me === true,
      };
    }).filter((row) => row.season > 0 && row.place > 0);
    const topReward = typeof d.top_reward === "string" && TOP_REWARDS.has(d.top_reward) ? d.top_reward : null;
    return json({ kind: "hall", top_reward: topReward, rows });
  }

  const { data, error } = b.kind === "pve"
    ? await admin.rpc("pve_ranking", { p_player: userData.user.id, p_age: age })
    : await admin.rpc("pvp_ranking", { p_player: userData.user.id, p_kind: b.kind, p_age: age });
  if (error || !Array.isArray(data)) {
    console.error("ranking rpc", error?.code);
    return json({ error: "ranking_failed" }, 500);
  }

  const rows = data.slice(0, MAX_ROWS).map((row: Record<string, unknown>) => ({
    place: Number(row.place ?? 0),
    nickname: String(row.nickname ?? ""),
    castle_name: String(row.castle_name ?? ""),
    ruler: String(row.ruler ?? ""),
    points: Number(row.points ?? 0),
    is_me: row.is_me === true,
    // #641: herb, odznaka i tytuł za ligę
    showcase: cleanShowcase(row.showcase),
    // #640: liga bieżąca w trwającym sezonie (0 Drewniana..5 Cesarska), poza nim i w PvE null
    league: Number.isInteger(row.league) && (row.league as number) >= 0 && (row.league as number) <= 5
      ? row.league
      : null,
  }));
  return json({ kind: b.kind, age, rows });
});

function int(v: unknown, min: number, max: number): number | null {
  return Number.isInteger(v) && (v as number) >= min && (v as number) <= max ? v as number : null;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
