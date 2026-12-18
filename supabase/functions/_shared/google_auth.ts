// Konto serwisowe Google w Edge Functions: JSON z sekretu i token OAuth (JWT RS256 podpisany WebCrypto, wymieniony
// w oauth2.googleapis.com). Używa go push (`fcm.ts`, sekret `FCM_SERVICE_ACCOUNT`) i płatności (`google_play.ts`,
// sekret `GOOGLE_PLAY_SA`). Token trzymamy w pamięci instancji do 5 minut przed wygaśnięciem, osobno na konto i zakres.
// Moduł nie loguje i nie zależy od Deno, więc da się go sprawdzić także w Node.

const TOKEN_URL = "https://oauth2.googleapis.com/token";
const TIMEOUT_MS = 10_000;

export type ServiceAccount = { project_id: string; client_email: string; private_key: string };

const cache = new Map<string, { token: string; until: number }>();

/** Konto z treści sekretu; null, gdy JSON jest zły albo brakuje pól. */
export function parseServiceAccount(raw: string): ServiceAccount | null {
  try {
    const sa = JSON.parse(raw) as Partial<ServiceAccount>;
    if (typeof sa.project_id === "string" && typeof sa.client_email === "string" &&
        typeof sa.private_key === "string") {
      return sa as ServiceAccount;
    }
  } catch {
    // zły JSON: null
  }
  return null;
}

function b64url(bytes: Uint8Array | string): string {
  const bin = typeof bytes === "string" ? bytes : String.fromCharCode(...bytes);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/**
 * Token OAuth konta dla zakresu. Przy odmowie Google zwraca `token: null` i kod HTTP do logu; błąd sieci i brak
 * odpowiedzi przez `TIMEOUT_MS` rzuca.
 */
export async function googleAccessToken(
  sa: ServiceAccount,
  scope: string,
): Promise<{ token: string | null; status: number }> {
  const now = Math.floor(Date.now() / 1000);
  const id = `${sa.client_email} ${scope}`;
  const cached = cache.get(id);
  if (cached && now < cached.until - 300) {
    return { token: cached.token, status: 200 };
  }
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false, ["sign"]);
  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = b64url(JSON.stringify({ iss: sa.client_email, scope, aud: TOKEN_URL, iat: now, exp: now + 3600 }));
  const unsigned = `${header}.${claims}`;
  const sig = new Uint8Array(await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)));
  const res = await fetch(TOKEN_URL, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${b64url(sig)}`,
    }),
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  if (!res.ok) {
    await res.body?.cancel();
    return { token: null, status: res.status };
  }
  const data = await res.json() as { access_token?: string; expires_in?: number };
  if (typeof data.access_token !== "string") {
    return { token: null, status: res.status };
  }
  cache.set(id, { token: data.access_token, until: now + (Number(data.expires_in) || 3600) });
  return { token: data.access_token, status: res.status };
}
