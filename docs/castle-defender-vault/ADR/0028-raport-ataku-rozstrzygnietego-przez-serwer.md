# ADR 0028: Raport o ataku rozstrzygniętym przez serwer

- **Status:** przyjęty
- **Data:** 2026-11-29
- **Issue:** #431

## Kontekst

Po [[ADR/0018-porzucony-atak-rozstrzyga-serwer|ADR 0018]] porzucony atak z zatwierdzonym planem rozstrzyga worker, a po
[[ADR/0023-klient-czeka-na-wynik-weryfikacji|ADR 0023]] klient w `enforce` czeka na wynik. Gracz nadal nie dostaje o tym
komunikatu. Fakty z kodu przed tą decyzją:

- Dziś `finish_attack` zwraca `410 attack_expired` dla porzuconego ataku. Łup i straty dochodzą przez `loot_applied` i
  `army_applied`, ale telefon nie mówi graczowi, skąd się wzięły.
- `bots_beaten` wyrównuje się dopiero przy `bot_locked`, a złoto PvP generałów przy porzuconym ataku nie wchodzi.
- Push do obrońcy idzie tylko z `finish_attack` po zapisaniu wyniku, więc porzucony atak nigdy nie daje pusha
  (osobny ticket: #457, nadrzędny #419).
- Worker (Python, rola `verifier`) nie ma FCM. `pg_cron` jest, `pg_net` nie.
- Obrońca w `enforce` widzi w historii obron i w okienku „Zaatakowano Cię N×” atak, którego wynik serwer jeszcze nie
  zapisał, więc może zobaczyć niezweryfikowany wynik z cudzego telefonu.

## Decyzja

1. **Zakres:** ten ADR obejmuje porzucony atak rozstrzygnięty przez serwer, widoczny u atakującego, i widok obrońcy w
   `enforce`. Push o wyniku weryfikacji idzie do osobnego sub-issue w #419 (#457). PR domykający #431 go nie zawiera.
2. **Odpytywanie zamiast pusha:** telefon zapisuje atak z zatwierdzonym planem (PvP po `launch_attack`, bot po
   `start_attack` z planem) do istniejącego pliku „awaiting verification” (`VerifyWait`, `user://attack_verify.json`,
   [[ADR/0023-klient-czeka-na-wynik-weryfikacji|ADR 0023]]) już przed bitwą. Wpis znika albo zamienia się, gdy bitwa się
   skończy i wynik trafia do `PendingFinish`. Przy starcie gry i po powrocie z tła telefon odpytuje `finish_attack` w trybie
   „tylko stan”: `{"attack_id"}` bez wyniku. Serwer zwraca `verifying` (atak w toku albo w kolejce workera), `finished`
   (wynik i łup serwera), `failed` albo `abandoned` (tryb `off`). Bez nowych tabel i kolumn, bez nowych danych o graczu.
   Działa tylko na tym samym telefonie.
3. **`finished`:** atakujący widzi okno wyniku z wynikiem i łupem z serwera i notatką „Kronikarz dokończył bitwę pod Twoją
   nieobecność”. Bot odblokowuje się według wyniku serwera, a generałowie dostają złoto PvP tak jak przy zwykłym `finished`.
4. **`failed` i `abandoned`:** `failed` daje pasek „Kronika zaginęła: bez łupu” (jak w ADR 0023). `abandoned` (tryb `off`)
   daje pasek „Bitwa przerwana: bez łupu”. Wpis znika. Limity ADR 0023 bez zmian: 8 wpisów, 24 h.
5. **Tryby:** raport o porzuconym ataku działa w `shadow` i `enforce`, wszędzie tam, gdzie
   [[ADR/0018-porzucony-atak-rozstrzyga-serwer|ADR 0018]] rozstrzyga porzucenie. Zwykły atak w `shadow` zostaje bez zmian.
6. **Obrońca w `enforce`:** atak znika z historii obron (`public.defense_history`) i z okienka „Zaatakowano Cię N×”, dopóki
   skutki nie wejdą (`outcome_applied_at is not null`). Pojawia się z wynikiem serwera. Wariant z dopiskiem „Kronikarz spisuje
   bitwę” odrzucony: pokazałby niezweryfikowany wynik z cudzego telefonu.
7. **Bez flagi z panelu admina** ([[ADR/0021-flagi-z-panelu-admina|ADR 0021]]). Jedna migracja (tryb stanu w `end_attack`
   albo nowa funkcja oraz filtr w `defense_history`) z testami pgTAP w `supabase/tests/database`, zmiana Edge Function
   `finish_attack` i zmiana klienta. Migrację i Edge Function wgrywa właścicielka na projekt, który wskaże. Kolejność:
   serwer, potem klient.

## Rozważane opcje

- **Odpytywanie z zapisanym planem w `VerifyWait`** (wybrana): bez nowej powierzchni odczytu i bez nowych danych, działa
  offline do momentu powrotu, korzysta z istniejącego pliku i limitów ADR 0023.
- **(b) Nowa Edge Function raportów i kolumna `report_seen_at`**: odrzucona. To nowa powierzchnia odczytu i nowa kolumna
  o zachowaniu gracza.
- **(c) Lista w poczcie władcy** (nadawca systemowy w `mail_messages`): odrzucona. Miesza pocztę admina z raportami
  i zmienia sens poczty z [[ADR/0025-poczta-wladcy|ADR 0025]].
- **Obrońca widzi atak z dopiskiem „Kronikarz spisuje bitwę”**: odrzucona. Wyciek niezweryfikowanego wyniku z cudzego telefonu.
- **Push do atakującego o wyniku w tym ADR**: odłożony do #457. Wymaga FCM po stronie workera albo Edge Function, a to osobna
  decyzja o sekretach.

## Konsekwencje

- Porzucony atak ma w grze uczciwy komunikat, a obrońca nie widzi wyniku, którego serwer jeszcze nie zatwierdził.
- Obrońca nie dostaje pusha o porzuconym ataku, dopóki nie wejdzie #457.
- Przybywa jednego trybu odpowiedzi `finish_attack` (`stan`), a Edge Function dostaje nową gałąź. Stary klient dostaje
  `verifying` i `failed` tak jak dziś, a `abandoned` pojawia się tylko przy trybie `off`.
- Zmiana w bazie to jedna migracja z testami pgTAP: `defense_history` nie pokazuje ataku z `outcome_applied_at is null`
  także w `shadow`, jeśli worker go jeszcze nie rozliczył. Migrację wgrywa właścicielka.
- Nowych danych o graczu nie ma. Odczyt to tylko odpowiedź `finish_attack`, a klient trzyma wpisy w pliku na telefonie.
- Limity ADR 0023 pilnują liczby odpytań (8 wpisów, 24 h).

## Dotknięte notatki

- [[Backend PvP]]: `finish_attack` w trybie „tylko stan”, raport porzuconego ataku, filtr historii obron w `enforce`.
- [[Serwer]]: kolejność wdrożenia (serwer przed klientem) i wpis o raporcie w sekcji verifiera.
- [[Otwarte pytania]]: wpis w „Ustalone”.
