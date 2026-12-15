// Push przez Firebase Cloud Messaging HTTP v1 (#30, ADR 0012).
//
// Konto serwisowe Firebase (JSON z `project_id`, `client_email`, `private_key`) leży wyłącznie
// w sekrecie Edge Functions `FCM_SERVICE_ACCOUNT`, nigdy w repo ani w kliencie. Bez sekretu wysyłka
// po cichu się nie odbywa (gra działa jak przed #30). Token OAuth (JWT RS256 podpisany WebCrypto,
// wymieniony w oauth2.googleapis.com) trzymamy w pamięci instancji do 5 minut przed wygaśnięciem.
// Do logów idzie tylko kod błędu: bez tokenów urządzeń, treści i id graczy.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { googleAccessToken, parseServiceAccount, type ServiceAccount } from "./google_auth.ts";

const FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";

/** Treść pusha o ataku na zamek; `won` jest z perspektywy atakującego. */
export function attackMessage(won: boolean, percent: number): { title: string; body: string } {
  const p = Math.max(0, Math.min(100, Math.trunc(percent)));
  return {
    title: "Twój zamek został zaatakowany!",
    body: won ? `Donżon zdobyty (${p}%)` : `Obrona odparta (${p}%)`,
  };
}

/** Wiadomość FCM v1: wspólny klucz i tag `attack`, więc kolejny atak zastępuje poprzednie powiadomienie. */
export function attackPayload(token: string, won: boolean, percent: number): Record<string, unknown> {
  const { title, body } = attackMessage(won, percent);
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
export function merchantMessage(kind: MerchantKind): { title: string; body: string } {
  return kind === "arrive"
    ? { title: "Wóz kupca przyjechał!", body: "Zajrzyj do Targu: oferty czekają tylko do odjazdu." }
    : { title: "Wóz kupca odjeżdża za godzinę", body: "Ostatnia chwila na oferty w Targu." };
}

/** Wiadomość FCM v1 o wozie: tag `merchant`, więc push przed odjazdem zastępuje ten o przyjeździe. */
export function merchantPayload(token: string, kind: MerchantKind): Record<string, unknown> {
  const { title, body } = merchantMessage(kind);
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
  const sa = parseServiceAccount(raw);
  if (!sa) {
    console.error("fcm bad_service_account");
  }
  return sa;
}

type PushRow = { token: string; won: boolean; percent: number };

/** Wiadomość o ataku z wiersza `attack_push_claim` / `attack_push_due`. */
function attackRowPayload(row: PushRow): Record<string, unknown> {
  return attackPayload(row.token, row.won === true, Number(row.percent) || 0);
}

/**
 * Wysyła do tokenu każdego wiersza wiadomość z `payload(wiersz)`; martwe tokeny usuwa `push_token_drop`.
 * Zwraca liczbę udanych wysyłek.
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
  const { token: bearer, status } = await googleAccessToken(sa, FCM_SCOPE);
  if (!bearer) {
    console.error("fcm oauth", status);
    return 0;
  }
  const url = `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(sa.project_id)}/messages:send`;
  const sent = await Promise.all(rows.map(async (row): Promise<number> => {
    const res = await fetch(url, {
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
    const sa = serviceAccount();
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
 * ze skutkami z ostatnich 6 h i oddaje tokeny ich obrońców. Bez konta serwisowego nic nie oznacza, żeby push
 * nie przepadł przed ustawieniem sekretu. Zwraca liczbę ataków i udanych wysyłek. Nigdy nie rzuca.
 */
export async function notifyDue(admin: SupabaseClient, limit: number): Promise<{ attacks: number; sent: number }> {
  try {
    const sa = serviceAccount();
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
