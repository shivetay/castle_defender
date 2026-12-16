// Push przez Firebase Cloud Messaging HTTP v1 (#30, ADR 0012).
//
// Konto serwisowe Firebase (JSON z `project_id`, `client_email`, `private_key`) leży wyłącznie
// w sekrecie Edge Functions `FCM_SERVICE_ACCOUNT`, nigdy w repo ani w kliencie. Bez sekretu wysyłka
// po cichu się nie odbywa (gra działa jak przed #30). Token OAuth (JWT RS256 podpisany WebCrypto,
// wymieniony w oauth2.googleapis.com) trzymamy w pamięci instancji do 5 minut przed wygaśnięciem.
// Do logów idzie tylko kod błędu: bez tokenów urządzeń, treści i id graczy.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
const TOKEN_URL = "https://oauth2.googleapis.com/token";

/** Przerwy przed ponowieniem wysyłki (ms): push jest już oznaczony jako wysłany, więc inny tick go nie powtórzy. */
const RETRY_DELAYS_MS = [1000, 3000];

type ServiceAccount = { project_id: string; client_email: string; private_key: string };

let cachedToken = "";
let cachedUntil = 0;

/** Język pusha z `push_tokens.lang` (ADR 0169). */
export type Lang = "pl" | "en";

/** Język z wiersza bazy; brak albo nieznany: polski. */
export function langOf(value: unknown): Lang {
  return value === "en" ? "en" : "pl";
}

/** Treść pusha o ataku na zamek; `won` jest z perspektywy atakującego. */
export function attackMessage(won: boolean, percent: number, lang: Lang): { title: string; body: string } {
  const p = Math.max(0, Math.min(100, Math.trunc(percent)));
  if (lang === "en") {
    return {
      title: "Your castle was attacked!",
      body: won ? `Keep taken (${p}%)` : `Attack repelled (${p}%)`,
    };
  }
  return {
    title: "Twój zamek został zaatakowany!",
    body: won ? `Donżon zdobyty (${p}%)` : `Atak odparty (${p}%)`,
  };
}

/** Wiadomość FCM v1: wspólny klucz i tag `attack`, więc kolejny atak zastępuje poprzednie powiadomienie. */
export function attackPayload(token: string, won: boolean, percent: number, lang: Lang): Record<string, unknown> {
  const { title, body } = attackMessage(won, percent, lang);
  return {
    message: {
      token,
      notification: { title, body },
      data: { kind: "attack" },
      android: {
        priority: "high",
        collapse_key: "attack",
        notification: { tag: "attack", channel_id: "attacks" },
      },
    },
  };
}

export type MerchantKind = "arrive" | "leave";

/** Treść pusha o wozie kupca (#1013): przy przyjeździe albo godzinę przed odjazdem. */
export function merchantMessage(kind: MerchantKind, lang: Lang): { title: string; body: string } {
  if (lang === "en") {
    return kind === "arrive"
      ? { title: "The merchant's cart has arrived!", body: "Visit the Market: offers last only until it leaves." }
      : { title: "The merchant's cart leaves in an hour", body: "Last chance for the Market offers." };
  }
  return kind === "arrive"
    ? { title: "Wóz kupca przyjechał!", body: "Zajrzyj do Targu: oferty czekają tylko do odjazdu." }
    : { title: "Wóz kupca odjeżdża za godzinę", body: "Ostatnia chwila na oferty w Targu." };
}

/** Wiadomość FCM v1 o wozie: tag `merchant`, więc push przed odjazdem zastępuje ten o przyjeździe. */
export function merchantPayload(token: string, kind: MerchantKind, lang: Lang): Record<string, unknown> {
  const { title, body } = merchantMessage(kind, lang);
  return {
    message: {
      token,
      notification: { title, body },
      data: { kind: "merchant" },
      android: {
        collapse_key: "merchant",
        notification: { tag: "merchant", channel_id: "attacks" },
      },
    },
  };
}

/** Czy odpowiedź FCM oznacza martwy token (urządzenie odinstalowało grę albo token jest zły). */
export function isDeadToken(status: number, body: string): boolean {
  if (status === 404 || body.includes("UNREGISTERED")) {
    return true;
  }
  return status === 400 && body.includes("INVALID_ARGUMENT") && /registration token/i.test(body);
}

function serviceAccount(): ServiceAccount | null {
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT") ?? "";
  if (!raw) {
    return null;
  }
  try {
    const sa = JSON.parse(raw) as Partial<ServiceAccount>;
    if (typeof sa.project_id === "string" && typeof sa.client_email === "string" &&
        typeof sa.private_key === "string") {
      return sa as ServiceAccount;
    }
  } catch {
    // niżej
  }
  console.error("fcm bad_service_account");
  return null;
}

function b64url(bytes: Uint8Array | string): string {
  const bin = typeof bytes === "string" ? bytes : String.fromCharCode(...bytes);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function accessToken(sa: ServiceAccount): Promise<string | null> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && now < cachedUntil - 300) {
    return cachedToken;
  }
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false, ["sign"]);
  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email, scope: FCM_SCOPE, aud: TOKEN_URL, iat: now, exp: now + 3600,
  }));
  const unsigned = `${header}.${claims}`;
  const sig = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)));
  const res = await fetch(TOKEN_URL, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${b64url(sig)}`,
    }),
  });
  if (!res.ok) {
    console.error("fcm oauth", res.status);
    return null;
  }
  const data = await res.json() as { access_token?: string; expires_in?: number };
  if (typeof data.access_token !== "string") {
    return null;
  }
  cachedToken = data.access_token;
  cachedUntil = now + (Number(data.expires_in) || 3600);
  return cachedToken;
}

/**
 * Konto serwisowe z ważnym tokenem OAuth albo null. Wołane przed `*_push_claim` i `*_push_due`, bo one oznaczają push
 * jako wysłany: przy awarii logowania Google push czeka na następny tick, zamiast przepaść.
 */
async function readyAccount(): Promise<ServiceAccount | null> {
  const sa = serviceAccount();
  return sa && await accessToken(sa) ? sa : null;
}

type PushRow = { token: string; won: boolean; percent: number; lang: string };

/** Wiadomość o ataku z wiersza `attack_push_claim` / `attack_push_due`. */
function attackRowPayload(row: PushRow): Record<string, unknown> {
  return attackPayload(row.token, row.won === true, Number(row.percent) || 0, langOf(row.lang));
}

/**
 * Jedna wysyłka do FCM; chwilową awarię (błąd sieci, 5xx) ponawia po `RETRY_DELAYS_MS`. Powtórzony push zastępuje
 * poprzedni (ten sam tag), więc ponowienie nie daje dwóch powiadomień. Po ostatniej próbie błąd sieci rzuca dalej.
 */
async function sendWithRetry(url: string, init: RequestInit): Promise<Response> {
  for (const delay of RETRY_DELAYS_MS) {
    try {
      const res = await fetch(url, init);
      if (res.status < 500) {
        return res;
      }
      await res.body?.cancel();
    } catch {
      // błąd sieci: ponowienie niżej
    }
    await new Promise((resolve) => setTimeout(resolve, delay));
  }
  return await fetch(url, init);
}

/**
 * Wysyła do tokenu każdego wiersza wiadomość z `payload(wiersz)`; martwe tokeny usuwa `push_token_drop`.
 * Błąd sieci przy jednym tokenie nie przerywa pozostałych. Zwraca liczbę udanych wysyłek.
 */
async function sendRows<T extends { token: string }>(
  admin: SupabaseClient,
  sa: ServiceAccount,
  rows: T[],
  payload: (row: T) => Record<string, unknown>,
): Promise<number> {
  if (rows.length === 0) {
    return 0;
  }
  const bearer = await accessToken(sa);
  if (!bearer) {
    return 0;
  }
  const url = `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(sa.project_id)}/messages:send`;
  const sent = await Promise.all(rows.map(async (row): Promise<number> => {
    try {
      const res = await sendWithRetry(url, {
        method: "POST",
        headers: { Authorization: `Bearer ${bearer}`, "Content-Type": "application/json" },
        body: JSON.stringify(payload(row)),
      });
      if (res.ok) {
        await res.body?.cancel();
        return 1;
      }
      const text = await res.text();
      if (isDeadToken(res.status, text)) {
        const { error: dropErr } = await admin.rpc("push_token_drop", { p_token: row.token });
        if (dropErr) {
          console.error("push_token_drop rpc", dropErr.code);
        }
      } else {
        console.error("fcm send", res.status);
      }
    } catch (e) {
      console.error("fcm send", e instanceof Error ? e.name : "error");
    }
    return 0;
  }));
  return sent.reduce((a, b) => a + b, 0);
}

/**
 * Push do obrońcy po zakończonym ataku. `attack_push_claim` oznacza atak jako powiadomiony tylko raz,
 * więc ponowione `finish_attack` nic nie wyśle. Martwe tokeny usuwa `push_token_drop`. Nigdy nie rzuca.
 */
export async function notifyDefender(admin: SupabaseClient, attacker: string, attack: string): Promise<void> {
  try {
    const sa = await readyAccount();
    if (!sa) {
      return;
    }
    const { data, error } = await admin.rpc("attack_push_claim", { p_attacker: attacker, p_attack: attack });
    if (error) {
      console.error("attack_push_claim rpc", error.code);
      return;
    }
    await sendRows(admin, sa, Array.isArray(data) ? data as PushRow[] : [], attackRowPayload);
  } catch (e) {
    console.error("fcm notify", e instanceof Error ? e.name : "error");
  }
}

/**
 * Sweep po wyniku workera (#457, ADR 0029): `attack_push_due` jednorazowo oznacza do `limit` ataków na gracza
 * ze skutkami z ostatnich 6 h i oddaje tokeny ich obrońców. Bez konta serwisowego albo tokenu OAuth nic nie oznacza,
 * żeby push nie przepadł. Zwraca liczbę ataków i udanych wysyłek. Nigdy nie rzuca.
 */
export async function notifyDue(admin: SupabaseClient, limit: number): Promise<{ attacks: number; sent: number }> {
  try {
    const sa = await readyAccount();
    if (!sa) {
      return { attacks: 0, sent: 0 };
    }
    const { data, error } = await admin.rpc("attack_push_due", { p_limit: limit });
    if (error) {
      console.error("attack_push_due rpc", error.code);
      return { attacks: 0, sent: 0 };
    }
    const rows = Array.isArray(data) ? data as (PushRow & { attack_id: string })[] : [];
    const attacks = new Set(rows.map((r) => r.attack_id)).size;
    return { attacks, sent: await sendRows(admin, sa, rows, attackRowPayload) };
  } catch (e) {
    console.error("fcm sweep", e instanceof Error ? e.name : "error");
    return { attacks: 0, sent: 0 };
  }
}

type MerchantRow = { kind: string; token: string; lang: string };

/**
 * Push o wozie kupca (#1013, ADR 0140): partie po `batch` tokenów z `merchant_push_due`, najwyżej `batches` na
 * wywołanie (reszta przy następnym ticku). Bez konta serwisowego albo tokenu OAuth nic nie oznacza, żeby push
 * nie przepadł. Zwraca liczbę tokenów i udanych wysyłek. Nigdy nie rzuca.
 */
export async function notifyMerchant(
  admin: SupabaseClient,
  batch: number,
  batches: number,
): Promise<{ tokens: number; sent: number }> {
  const total = { tokens: 0, sent: 0 };
  try {
    const sa = await readyAccount();
    if (!sa) {
      return total;
    }
    for (let i = 0; i < batches; i++) {
      const { data, error } = await admin.rpc("merchant_push_due", { p_limit: batch });
      if (error) {
        console.error("merchant_push_due rpc", error.code);
        break;
      }
      const rows = Array.isArray(data) ? data as MerchantRow[] : [];
      if (rows.length === 0) {
        break;
      }
      total.tokens += rows.length;
      total.sent += await sendRows(admin, sa, rows,
        (row) => merchantPayload(row.token, row.kind === "leave" ? "leave" : "arrive", langOf(row.lang)));
    }
  } catch (e) {
    console.error("fcm merchant", e instanceof Error ? e.name : "error");
  }
  return total;
}
