// Powiadomienia Google Play (Real-time Developer Notifications) przez Pub/Sub push (#893, ADR 0167): sprawdzenie
// tokenu OIDC, którym Pub/Sub podpisuje każde żądanie, i odczyt treści. Bez Deno, więc da się to sprawdzić w Node.

export const CERTS_URL = "https://www.googleapis.com/oauth2/v3/certs";
const ISSUERS = ["https://accounts.google.com", "accounts.google.com"];
// CLOCK_SKEW = 60 s różnicy zegarów
const CLOCK_SKEW = 60;

function decode(part: string): Uint8Array<ArrayBuffer> {
  const bin = atob(part.replace(/-/g, "+").replace(/_/g, "/"));
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) {
    out[i] = bin.charCodeAt(i);
  }
  return out;
}

function decodeJson(part: string): Record<string, unknown> | null {
  const v = JSON.parse(new TextDecoder().decode(decode(part)));
  return typeof v === "object" && v !== null && !Array.isArray(v) ? v : null;
}

/** `kid` z nagłówka JWT; null, gdy to nie jest token RS256. */
export function tokenKeyId(jwt: string): string | null {
  try {
    const parts = jwt.split(".");
    const h = parts.length === 3 ? decodeJson(parts[0]!) : null;
    return h?.alg === "RS256" && typeof h.kid === "string" ? h.kid : null;
  } catch {
    return null;
  }
}

/** Klucze Google (JWKS) zaimportowane do WebCrypto, po `kid`. */
export async function importCerts(body: unknown): Promise<Map<string, CryptoKey>> {
  const keys = new Map<string, CryptoKey>();
  const list = (body as { keys?: unknown } | null)?.keys;
  for (const k of Array.isArray(list) ? list as (JsonWebKey & { kid?: unknown })[] : []) {
    if (typeof k?.kid !== "string" || k.kty !== "RSA") {
      continue;
    }
    try {
      keys.set(k.kid, await crypto.subtle.importKey("jwk", { kty: k.kty, n: k.n, e: k.e, alg: "RS256" },
        { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]));
    } catch {
      // zły klucz pomijamy, reszta działa
    }
  }
  return keys;
}

/** Czy token jest od Google, dla naszego adresu (`audience`) i od naszego konta Pub/Sub (`email`). `now` w sekundach. */
export async function verifyPush(
  jwt: string,
  key: CryptoKey,
  audience: string,
  email: string,
  now: number,
): Promise<boolean> {
  try {
    const [h, p, s] = jwt.split(".") as [string, string, string];
    if (!audience || !email || !(await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, decode(s),
        new TextEncoder().encode(`${h}.${p}`)))) {
      return false;
    }
    const c = decodeJson(p);
    return c !== null && ISSUERS.includes(c.iss as string) && c.aud === audience && c.email === email &&
      c.email_verified === true && typeof c.exp === "number" && c.exp > now - CLOCK_SKEW &&
      typeof c.iat === "number" && c.iat < now + CLOCK_SKEW;
  } catch {
    return false;
  }
}

/** Co zrobić z powiadomieniem: sprawdzić zakup, zapisać zwrot albo nic (test z konsoli, subskrypcja, inny pakiet). */
export type Notice =
  | { kind: "purchase"; product: string; token: string }
  | { kind: "refund"; token: string }
  | { kind: "ignore" };

/** Treść żądania Pub/Sub (`{"message": {"data": base64}}`); null, gdy nie da się jej odczytać. */
export function parseNotice(body: unknown, packageName: string): Notice | null {
  try {
    const data = (body as { message?: { data?: unknown } } | null)?.message?.data;
    const n = typeof data === "string" ? decodeJson(data) : null;
    if (!n) {
      return null;
    }
    if (n.packageName !== packageName) {
      return { kind: "ignore" };
    }
    const bought = n.oneTimeProductNotification as Record<string, unknown> | undefined;
    if (typeof bought?.sku === "string" && typeof bought.purchaseToken === "string") {
      return { kind: "purchase", product: bought.sku, token: bought.purchaseToken };
    }
    // productType: 1 subskrypcja, 2 produkt jednorazowy
    const voided = n.voidedPurchaseNotification as Record<string, unknown> | undefined;
    if (voided?.productType === 2 && typeof voided.purchaseToken === "string") {
      return { kind: "refund", token: voided.purchaseToken };
    }
    return { kind: "ignore" };
  } catch {
    return null;
  }
}
