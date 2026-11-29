// admin_mail (#411, #422, ADR 0025): poczta władcy od strony panelu admina (`castle_defender_admin`).
// Rolę admina sprawdza serwer: użytkownik z tokenu (Supabase Auth, `auth.getUser`) musi mieć
// `app_metadata.role = 'admin'` (gracz nie zmieni app_metadata). Dopiero wtedy funkcja woła jako service_role:
// - `{"action": "find", "query": "bol"}` → `public.mail_find_players` (nick albo uuid, do 20 wyników);
// - `{"action": "send", "all": false, "recipients": [uuid, ...], "title", "body", "reward": [d, k, ż, z] | null,
//   "days": 30}` → `public.mail_send` (lista 1..50 albo `all: true`), zwraca `{batch_id, delivered, skipped}`;
// - `{"action": "list"}` → `public.mail_batches` (ostatnie 50 wysyłek z licznikami);
// - `{"action": "archive", "batch_id": uuid}` → `public.mail_archive` (wycofanie), zwraca `{archived}`.
// Treść i nagrodę sprawdzają też CHECK-i tabeli (zła wartość: 400 `invalid_mail`). Bez treści wiadomości
// i id graczy w logach.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const KEYS: Record<string, Set<string>> = {
  find: new Set(["action", "query"]),
  send: new Set(["action", "all", "recipients", "title", "body", "reward", "days"]),
  list: new Set(["action"]),
  archive: new Set(["action", "batch_id"]),
};

// Granice z migracji *_mail.sql (CHECK-i i tak rozstrzygają): MAIL_LIST_MAX = 50, tytuł 24, treść 240,
// MAIL_RES_MAX = 5000, MAIL_GOLD_MAX = 500, wygasanie 1..365 dni.
const LIST_MAX = 50;
const TITLE_MAX = 24;
const BODY_MAX = 240;
const RES_MAX = 5000;
const GOLD_MAX = 500;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
// znaki sterujące (CHECK `!~ '[[:cntrl:]]'`)
const CONTROL = /[\u0000-\u001f\u007f-\u009f]/;

// błędy z funkcji mail_* (raise exception ... P0001) → kod HTTP
const ERRORS: Record<string, number> = {
  bad_query: 400,
  bad_recipients: 400,
  bad_expiry: 400,
  not_admin: 403,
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
  // tylko app_metadata (ustawia serwer); user_metadata gracz zmienia sam
  if (userData.user.app_metadata?.role !== "admin") {
    return json({ error: "forbidden" }, 403);
  }
  const adminId = userData.user.id;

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

  const service = createClient(supabaseUrl, serviceKey);

  if (action === "find") {
    if (typeof b.query !== "string" || b.query.trim().length < 2 || b.query.length > 36) {
      return json({ error: "bad_query" }, 400);
    }
    const { data, error } = await service.rpc("mail_find_players", { p_query: b.query });
    return error ? failure("find", error) : json({ players: data ?? [] });
  }

  if (action === "list") {
    const { data, error } = await service.rpc("mail_batches");
    return error ? failure("list", error) : json({ batches: data ?? [] });
  }

  if (action === "archive") {
    if (typeof b.batch_id !== "string" || !UUID.test(b.batch_id)) {
      return json({ error: "bad_batch" }, 400);
    }
    const { data, error } = await service.rpc("mail_archive", { p_batch: b.batch_id });
    return error ? failure("archive", error) : json({ archived: data ?? 0 });
  }

  // send
  const all = b.all === true;
  if (b.all !== undefined && typeof b.all !== "boolean") {
    return json({ error: "bad_recipients" }, 400);
  }
  let recipients: string[] | null = null;
  if (!all) {
    if (!Array.isArray(b.recipients) || b.recipients.length < 1 || b.recipients.length > LIST_MAX ||
      b.recipients.some((r) => typeof r !== "string" || !UUID.test(r))) {
      return json({ error: "bad_recipients" }, 400);
    }
    recipients = b.recipients as string[];
  } else if (b.recipients !== undefined && b.recipients !== null) {
    return json({ error: "bad_recipients" }, 400);
  }
  if (!text(b.title, TITLE_MAX) || !text(b.body, BODY_MAX)) {
    return json({ error: "invalid_mail" }, 400);
  }
  let reward: number[] | null = null;
  if (b.reward !== undefined && b.reward !== null) {
    if (!Array.isArray(b.reward) || b.reward.length !== 4 ||
      b.reward.some((v, i) => !Number.isSafeInteger(v) || v < 0 || v > (i === 3 ? GOLD_MAX : RES_MAX)) ||
      (b.reward as number[]).every((v) => v === 0)) {
      return json({ error: "invalid_reward" }, 400);
    }
    reward = b.reward as number[];
  }
  const days = b.days === undefined ? 30 : b.days;
  if (typeof days !== "number" || !Number.isSafeInteger(days) || days < 1 || days > 365) {
    return json({ error: "bad_expiry" }, 400);
  }

  const { data, error } = await service.rpc("mail_send", {
    p_admin: adminId,
    p_all: all,
    p_recipients: recipients,
    p_title: b.title,
    p_body: b.body,
    p_reward: reward,
    p_days: days,
  });
  if (error) {
    return failure("send", error);
  }
  const row = Array.isArray(data) ? data[0] : null;
  if (!row) {
    return json({ error: "send_failed" }, 500);
  }
  return json({ batch_id: row.batch_id, delivered: row.delivered, skipped: row.skipped });
});

function text(v: unknown, max: number): boolean {
  return typeof v === "string" && v.trim().length >= 1 && [...v].length <= max && !CONTROL.test(v);
}

function failure(action: string, error: { code?: string; message?: string; details?: string }): Response {
  if (error.code === "23514") {
    return json({ error: "invalid_mail" }, 400);
  }
  if (error.code === "P0001") {
    const msg = `${error.message ?? ""} ${error.details ?? ""}`;
    for (const code of Object.keys(ERRORS)) {
      if (new RegExp(`\\b${code}\\b`).test(msg)) {
        return json({ error: code }, ERRORS[code]!);
      }
    }
  }
  // sam kod błędu, bez treści żądania (zasada: bez danych graczy w logach)
  console.error("admin_mail", action, error.code);
  return json({ error: "mail_failed" }, 500);
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}
