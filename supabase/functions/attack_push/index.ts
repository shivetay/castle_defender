// attack_push (#457, ADR 0029): sweep pushy o atakach po wyniku workera, także o porzuconych atakach (ADR 0018).
// Woła go wyłącznie `pg_cron` co minutę (`private.attack_push_tick` przez pg_net), nie klient. Funkcja działa
// bez weryfikacji JWT (`verify_jwt = false`), a jedynym uwierzytelnieniem jest nagłówek `X-Push-Secret` równy
// sekretowi `PUSH_CRON_SECRET`. Bez sekretu albo przy złym nagłówku: 401 i nic się nie dzieje.
// Odbiorców oddaje `attack_push_due` (jeden push na atak, wspólny znacznik `push_sent_at` z `finish_attack`).
// Odpowiedź: {"attacks": N, "sent": M}. Do logów tylko kody błędów, bez tokenów urządzeń i id graczy.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";
import { notifyDue } from "../_shared/fcm.ts";

// PUSH_SWEEP_LIMIT = 100 (górna granica pilnowana też w attack_push_due)
const SWEEP_LIMIT = 100;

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
  return json(await notifyDue(admin, SWEEP_LIMIT));
});

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}
