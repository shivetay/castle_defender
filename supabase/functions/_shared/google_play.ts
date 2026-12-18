// Zakupy Google Play (#893, ADR 0116, ADR 0167): odczyt stanu tokenu i consume w Google Play Developer API oraz
// przyznanie złota w bazie (`purchase_apply`). Wspólne dla `purchase` (telefon z tokenem) i `play_rtdn` (powiadomienie
// Google); kto pierwszy, ten przyznaje, a drugi dostaje `already`.
// Klucz konta serwisowego jest tylko w sekrecie `GOOGLE_PLAY_SA`. Do logów idą same kody: bez tokenów, numerów
// zamówień, odpowiedzi Google i id graczy.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { googleAccessToken, parseServiceAccount, type ServiceAccount } from "./google_auth.ts";

/** Pakiet wydania w Play (debug ma inny i nie kupuje). */
export const PLAY_PACKAGE = "com.shivetay.dunhold";
const SCOPE = "https://www.googleapis.com/auth/androidpublisher";
const API = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${PLAY_PACKAGE}/purchases/products`;
const TIMEOUT_MS = 10_000;

const PRODUCT_RE = /^[a-z0-9][a-z0-9_.]{0,63}$/;
const TOKEN_RE = /^[A-Za-z0-9._-]{10,1500}$/;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function isProductId(v: unknown): v is string {
  return typeof v === "string" && PRODUCT_RE.test(v);
}

export function isPurchaseToken(v: unknown): v is string {
  return typeof v === "string" && TOKEN_RE.test(v);
}

export interface PlayPurchase {
  state: "purchased" | "pending" | "canceled";
  orderId: string | null;
  /** Skrót konta i id zgody, które gra podała Google przed zapłatą. */
  accountId: string | null;
  intentId: string | null;
  consumed: boolean;
  test: boolean;
  purchasedAt: string | null;
}

/** Odpowiedź `purchases.products.get`; null, gdy to nie jest zakup jednej sztuki tego produktu. */
export function parsePurchase(body: unknown, product: string): PlayPurchase | null {
  if (typeof body !== "object" || body === null || Array.isArray(body)) {
    return null;
  }
  const b = body as Record<string, unknown>;
  // purchaseState: 0 zapłacony, 1 odwołany, 2 w toku
  const state = ([0, 1, 2] as unknown[]).includes(b.purchaseState)
    ? (["purchased", "canceled", "pending"] as const)[b.purchaseState as number]!
    : null;
  if (!state || (b.productId !== undefined && b.productId !== product) ||
      (b.quantity !== undefined && b.quantity !== 1)) {
    return null;
  }
  const ms = Number(b.purchaseTimeMillis);
  const intent = b.obfuscatedExternalProfileId;
  return {
    state,
    orderId: typeof b.orderId === "string" && b.orderId !== "" ? b.orderId.slice(0, 100) : null,
    accountId: typeof b.obfuscatedExternalAccountId === "string" ? b.obfuscatedExternalAccountId : null,
    intentId: typeof intent === "string" && UUID_RE.test(intent) ? intent : null,
    consumed: b.consumptionState === 1,
    test: b.purchaseType === 0,
    purchasedAt: Number.isSafeInteger(ms) && ms > 0 ? new Date(ms).toISOString() : null,
  };
}

/** SHA-256 szesnastkowo, jak `private.purchase_account` w bazie. */
export async function sha256Hex(text: string): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)));
  return Array.from(d, (x) => x.toString(16).padStart(2, "0")).join("");
}

export function playAccount(): ServiceAccount | null {
  const sa = parseServiceAccount(Deno.env.get("GOOGLE_PLAY_SA") ?? "");
  if (!sa) {
    console.error("google_play bad_service_account");
  }
  return sa;
}

async function call(sa: ServiceAccount, product: string, token: string, consume: boolean): Promise<Response | null> {
  const { token: bearer, status } = await googleAccessToken(sa, SCOPE);
  if (!bearer) {
    console.error("google_play oauth", status);
    return null;
  }
  const url = `${API}/${encodeURIComponent(product)}/tokens/${encodeURIComponent(token)}${consume ? ":consume" : ""}`;
  return await fetch(url, {
    method: consume ? "POST" : "GET",
    headers: { Authorization: `Bearer ${bearer}` },
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
}

/**
 * Wynik: `status` z `purchase_apply` (granted, already, refunded, pending, canceled, no_consent) albo:
 * - `invalid`: Google nie zna tokenu dla tego produktu,
 * - `wrong_account`: token z innego konta niż `account`,
 * - `retry`: Google albo baza nie odpowiada; trzeba ponowić.
 * `consumed` mówi, czy zakup z przyznanym złotem jest już potwierdzony w Google.
 */
export type Settled = { status: string; gold: number; consumed: boolean };

export async function settlePurchase(
  admin: SupabaseClient,
  sa: ServiceAccount,
  product: string,
  token: string,
  account?: string,
): Promise<Settled> {
  const out = (status: string, gold = 0, consumed = true): Settled => ({ status, gold, consumed });
  try {
    const res = await call(sa, product, token, false);
    if (!res) {
      return out("retry");
    }
    if (!res.ok) {
      await res.body?.cancel();
      // 400, 404, 410: zły albo wygasły token; reszta (uprawnienia konta, limit, awaria) do ponowienia
      if (res.status === 400 || res.status === 404 || res.status === 410) {
        return out("invalid");
      }
      console.error("google_play get", res.status);
      return out("retry");
    }
    const p = parsePurchase(await res.json(), product);
    if (!p) {
      console.error("google_play bad_purchase");
      return out("invalid");
    }
    if (account !== undefined && p.accountId !== account) {
      return out("wrong_account");
    }
    const { data, error } = await admin.rpc("purchase_apply", {
      p_product: product,
      p_token: token,
      p_order: p.orderId,
      p_intent: p.intentId,
      p_account: p.accountId,
      p_state: p.state,
      p_test: p.test,
      p_purchased_at: p.purchasedAt,
    });
    const row = Array.isArray(data) ? data[0] : null;
    if (error || !row) {
      console.error("purchase_apply rpc", error?.code ?? "empty");
      return out("retry");
    }
    const gold = Number(row.gold) || 0;
    if (row.consume !== true) {
      return out(String(row.status), gold);
    }
    return out(String(row.status), gold, await consume(admin, sa, product, token, p.consumed));
  } catch (e) {
    console.error("google_play settle", e instanceof Error ? e.name : "error");
    return out("retry");
  }
}

/** Consume w Google i zapis w bazie. Nieudane ponawia następne żądanie telefonu albo Pub/Sub. */
async function consume(
  admin: SupabaseClient,
  sa: ServiceAccount,
  product: string,
  token: string,
  done: boolean,
): Promise<boolean> {
  try {
    if (!done) {
      const res = await call(sa, product, token, true);
      await res?.body?.cancel();
      if (!res?.ok) {
        console.error("google_play consume", res?.status ?? "oauth");
        return false;
      }
    }
    const { error } = await admin.rpc("purchase_consumed", { p_token: token });
    if (error) {
      console.error("purchase_consumed rpc", error.code);
      return false;
    }
    return true;
  } catch (e) {
    // złoto jest już przyznane: wynik zostaje, ponowi się tylko consume
    console.error("google_play consume", e instanceof Error ? e.name : "error");
    return false;
  }
}
