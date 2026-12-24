// play_rtdn (#893, ADR 0116, ADR 0167): powiadomienia Google Play o zakupach i zwrotach, wysyłane przez Pub/Sub (push).
// Zakup: ten sam odczyt w Google i to samo `purchase_apply`, co z telefonu, więc złoto, władca (#1217) albo portret (#1357) dochodzi także wtedy,
// gdy gracz zamknął grę zaraz po zapłacie. Zwrot: `purchase_refund` (złota nie zabiera, kupionego władcę i portret tak; 3 zwroty
// w sezonie blokują zakupy).
//
// `verify_jwt = false` (config.toml, wgranie z `--no-verify-jwt`), bo Pub/Sub nie ma tokenu Supabase; funkcja sama
// sprawdza token OIDC Google (podpis, adres, konto). Sekrety: `RTDN_AUDIENCE` (audience z subskrypcji push),
// `RTDN_SERVICE_ACCOUNT` (e-mail konta, którym Pub/Sub podpisuje żądania) i `GOOGLE_PLAY_SA`. Bez nich 500.
// Odpowiedź 200 kończy sprawę, 503 każe Pub/Sub ponowić.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { isProductId, isPurchaseToken, PLAY_PACKAGE, playAccount, settlePurchase } from "../_shared/google_play.ts";
import { CERTS_URL, importCerts, parseNotice, tokenKeyId, verifyPush } from "./rtdn.ts";

// CERTS_TTL_MS = 6 h; nieznany `kid` odświeża klucze najwyżej raz na CERTS_RETRY_MS = 1 min
const CERTS_TTL_MS = 6 * 3600 * 1000;
const CERTS_RETRY_MS = 60 * 1000;
let certs = new Map<string, CryptoKey>();
let certsAt = 0;
let certsTriedAt = 0;

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const audience = Deno.env.get("RTDN_AUDIENCE") ?? "";
  const email = Deno.env.get("RTDN_SERVICE_ACCOUNT") ?? "";
  if (!supabaseUrl || !serviceKey || !audience || !email) {
    console.error("play_rtdn misconfigured");
    return json({ error: "misconfigured" }, 500);
  }
  const auth = req.headers.get("Authorization") ?? "";
  const jwt = auth.startsWith("Bearer ") ? auth.slice(7) : "";
  const kid = tokenKeyId(jwt);
  const key = kid ? await certFor(kid) : null;
  if (!key || !(await verifyPush(jwt, key, audience, email, Math.floor(Date.now() / 1000)))) {
    return json({ error: "unauthorized" }, 401);
  }

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    body = null;
  }
  const notice = parseNotice(body, PLAY_PACKAGE);
  if (!notice) {
    // ponawianie nie naprawi złej treści, więc 200
    console.warn("play_rtdn bad_message");
    return json({ status: "ignored" });
  }
  if (notice.kind === "ignore" || !isPurchaseToken(notice.token)) {
    return json({ status: "ignored" });
  }
  const admin = createClient(supabaseUrl, serviceKey);

  if (notice.kind === "refund") {
    const { data, error } = await admin.rpc("purchase_refund", { p_token: notice.token });
    if (error) {
      console.error("purchase_refund rpc", error.code);
      return json({ error: "try_again" }, 503);
    }
    return json({ status: data });
  }

  if (!isProductId(notice.product)) {
    return json({ status: "ignored" });
  }
  const sa = playAccount();
  if (!sa) {
    return json({ error: "misconfigured" }, 500);
  }
  const r = await settlePurchase(admin, sa, notice.product, notice.token);
  if (r.status === "retry" || !r.consumed) {
    return json({ error: "try_again" }, 503);
  }
  if (r.status === "no_consent" || r.status === "invalid") {
    // sam status: zakup bez zgody serwera, Google zwróci pieniądze po 3 dniach
    console.warn("play_rtdn", r.status);
  }
  return json({ status: r.status });
});

async function certFor(kid: string): Promise<CryptoKey | null> {
  const now = Date.now();
  if ((now - certsAt > CERTS_TTL_MS || !certs.has(kid)) && now - certsTriedAt > CERTS_RETRY_MS) {
    certsTriedAt = now;
    try {
      const res = await fetch(CERTS_URL);
      const fresh = res.ok ? await importCerts(await res.json()) : new Map<string, CryptoKey>();
      if (fresh.size > 0) {
        certs = fresh;
        certsAt = now;
      } else {
        console.error("play_rtdn certs", res.status);
      }
    } catch {
      console.error("play_rtdn certs fetch");
    }
  }
  return certs.get(kid) ?? null;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}
