// Weryfikacja wywołań AdMob Server-Side Verification (SSV) dla reklam z nagrodą (#33, ADR 0073).
//
// AdMob woła callback GET-em. Podpisana treść to cały query string przed `&signature=`; `signature` i `key_id`
// są zawsze ostatnie. Podpis to ECDSA P-256 z SHA-256 w formacie DER, zakodowany base64url. Klucze publiczne
// Google są pod VERIFIER_KEYS_URL (`{"keys": [{"keyId": n, "base64": "<SPKI>"}]}`).
// Moduł nie zależy od Deno, więc da się go sprawdzić także w Node (WebCrypto).

export const VERIFIER_KEYS_URL = "https://www.gstatic.com/admob/reward/verifier-keys.json";

export interface SsvCallback {
  /** Podpisana treść: query string przed `&signature=`. */
  message: string;
  /** Podpis DER zdekodowany z base64url. */
  signature: Uint8Array<ArrayBuffer>;
  keyId: string;
  params: URLSearchParams;
}

/** Rozbiera query string callbacku (bez `?`). Zwraca null, gdy brak podpisu albo klucza. */
export function parseSsv(query: string): SsvCallback | null {
  const q = query.startsWith("?") ? query.slice(1) : query;
  const at = q.indexOf("&signature=");
  if (at <= 0) {
    return null;
  }
  const params = new URLSearchParams(q);
  const sig = params.get("signature");
  const keyId = params.get("key_id");
  if (!sig || !keyId || !/^[0-9]{1,20}$/.test(keyId)) {
    return null;
  }
  const signature = base64UrlDecode(sig);
  if (!signature) {
    return null;
  }
  return { message: q.slice(0, at), signature, keyId, params };
}

/** base64 albo base64url bez dopełnienia; null przy złych znakach. */
export function base64UrlDecode(text: string): Uint8Array<ArrayBuffer> | null {
  if (!/^[A-Za-z0-9_\-+/]*={0,2}$/.test(text)) {
    return null;
  }
  let s = text.replace(/-/g, "+").replace(/_/g, "/").replace(/=+$/, "");
  while (s.length % 4 !== 0) {
    s += "=";
  }
  try {
    const bin = atob(s);
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) {
      out[i] = bin.charCodeAt(i);
    }
    return out;
  } catch {
    return null;
  }
}

/** Podpis ECDSA DER (SEQUENCE z dwiema liczbami INTEGER) → surowe r||s po 32 bajty, jak chce WebCrypto. */
export function derToRaw(der: Uint8Array): Uint8Array<ArrayBuffer> | null {
  let i = 0;
  if (der[i++] !== 0x30) {
    return null;
  }
  let len = der[i++];
  if (len === 0x81) {
    len = der[i++];
  } else if (len > 0x80) {
    return null;
  }
  if (len !== der.length - i) {
    return null;
  }
  const out = new Uint8Array(64);
  for (let part = 0; part < 2; part++) {
    if (der[i++] !== 0x02) {
      return null;
    }
    let n = der[i++];
    if (n === undefined || n < 1 || i + n > der.length) {
      return null;
    }
    // zera wiodące (znak liczby) odpadają; liczba dłuższa niż 32 bajty to błąd
    while (n > 32 && der[i] === 0) {
      i++;
      n--;
    }
    if (n > 32) {
      return null;
    }
    out.set(der.subarray(i, i + n), part * 32 + (32 - n));
    i += n;
  }
  return i === der.length ? out : null;
}

/** Klucze z odpowiedzi VERIFIER_KEYS_URL zaimportowane do WebCrypto, po `keyId`. */
export async function importKeys(body: unknown): Promise<Map<string, CryptoKey>> {
  const keys = new Map<string, CryptoKey>();
  const list = (body as { keys?: unknown })?.keys;
  if (!Array.isArray(list)) {
    return keys;
  }
  for (const k of list) {
    const id = (k as { keyId?: unknown })?.keyId;
    const b64 = (k as { base64?: unknown })?.base64;
    if ((typeof id !== "number" && typeof id !== "string") || typeof b64 !== "string") {
      continue;
    }
    const spki = base64UrlDecode(b64);
    if (!spki) {
      continue;
    }
    try {
      const key = await crypto.subtle.importKey("spki", spki, { name: "ECDSA", namedCurve: "P-256" }, false, ["verify"]);
      keys.set(String(id), key);
    } catch {
      // zły klucz pomijamy, reszta działa
    }
  }
  return keys;
}

/** Czy podpis callbacku pasuje do klucza. */
export async function verifySsv(cb: SsvCallback, key: CryptoKey): Promise<boolean> {
  const raw = derToRaw(cb.signature);
  if (!raw) {
    return false;
  }
  return await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, key, raw, new TextEncoder().encode(cb.message));
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Pola nagrody z callbacku: id gracza (`user_id`), nonce (`custom_data`) i transakcja; null, gdy ich brak. */
export function rewardFields(params: URLSearchParams): { player: string; nonce: string; transaction: string } | null {
  const player = params.get("user_id") ?? "";
  const nonce = params.get("custom_data") ?? "";
  const transaction = params.get("transaction_id") ?? "";
  if (!UUID.test(player) || !UUID.test(nonce) || transaction.length < 1 || transaction.length > 128) {
    return null;
  }
  return { player: player.toLowerCase(), nonce: nonce.toLowerCase(), transaction };
}
