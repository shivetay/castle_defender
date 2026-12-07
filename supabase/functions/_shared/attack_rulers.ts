// Władcy sezonowi ataku (#872, ADR 0112): zapisuje ich wyzwalacz `attacks_rulers` przy starcie ataku z wyboru na sezon
// (null: Kasztelan albo atak sprzed #872). Bitwa na telefonie i na workerze liczy się z tych samych władców, więc
// błąd odczytu to błąd odpowiedzi (null), a nie brak władców.
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";

export type AttackRulers = { attacker_ruler: string | null; defender_ruler: string | null };

export async function attackRulers(admin: SupabaseClient, attackId: string): Promise<AttackRulers | null> {
  const { data, error } = await admin.from("attacks").select("attacker_ruler, defender_ruler")
    .eq("id", attackId).maybeSingle();
  if (error || !data) {
    console.error("attack rulers", error?.code ?? "no_row");
    return null;
  }
  return { attacker_ruler: data.attacker_ruler ?? null, defender_ruler: data.defender_ruler ?? null };
}
