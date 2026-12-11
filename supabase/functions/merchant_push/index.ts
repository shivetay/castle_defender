// merchant_push (#1013, ADR 0139): push o wozie kupca przy przyjeździe i godzinę przed odjazdem, raz na wizytę.
// Woła go wyłącznie `pg_cron` co minutę (`private.merchant_tick` przez pg_net, tylko gdy push czeka), nie klient.
// Funkcja działa bez weryfikacji JWT (`verify_jwt = false`), a jedynym uwierzytelnieniem jest nagłówek
// `X-Push-Secret` równy sekretowi `PUSH_CRON_SECRET` (ten sam co w `attack_push`). Bez sekretu albo przy złym
// nagłówku: 401 i nic się nie dzieje. Odbiorców w partiach oddaje `merchant_push_due` (urządzenia z włączonym
// przełącznikiem Wóz kupca). Odpowiedź: {"tokens": N, "sent": M}. Do logów tylko kody błędów, bez tokenów urządzeń i id graczy.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { notifyMerchant } from "../_shared/fcm.ts";

// MERCHANT_PUSH_BATCH = 500 (górna granica pilnowana też w merchant_push_due), do 10 partii na wywołanie
const BATCH = 500;
const BATCHES = 10;

/** Porównanie w stałym czasie względem długości oczekiwanego sekretu. */
function sameSecret(given: string, expected: string): boolean {
  const a = new TextEncoder().encode(given);
  const b = new TextEncoder().encode(expected);
  let diff = a.length ^ b.length;
  for (let i = 0; i < b.length; i++) {
    diff |= (a[i] ?? 0) ^ b[i];
  }
  return diff === 0;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }
  const secret = Deno.env.get("PUSH_CRON_SECRET") ?? "";
  // krótki sekret traktujemy jak brak: zgadywanie musi być niewykonalne
  if (secret.length < 32 || !sameSecret(req.headers.get("X-Push-Secret") ?? "", secret)) {
    return json({ error: "unauthorized" }, 401);
  }
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!supabaseUrl || !serviceKey) {
    return json({ error: "misconfigured" }, 500);
  }
  const admin = createClient(supabaseUrl, serviceKey);
  return json(await notifyMerchant(admin, BATCH, BATCHES));
});

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}
