# ADR 0022: Klient czeka na wynik weryfikacji (enforce)

- **Status:** przyjęty
- **Data:** 2026-11-28
- **Issue:** #417

## Kontekst

W `enforce` (`verification_mode` dla PvP, `bot_verification_mode` dla botów, [[ADR/0016-weryfikacja-atakow-na-zamki-boty|ADR 0016]])
`public.end_attack` zwraca status `verifying` i nie daje łupu. Ponowne `finish_attack` zwraca `verifying`, aż wynik workera
zostanie zastosowany. Potem zwraca `finished` z wynikiem serwera i łupem.

Fakty z kodu przed tą decyzją:

- Edge Function `finish_attack` mapuje każdy status inny niż `finished` na `410 attack_expired`. Klient pokazałby
  „Atak trwał za długo: bez łupu”.
- Gdy job skończy się `failed` (3 nieudane próby), `outcome_applied_at` zostaje puste. Ponowne `finish_attack` zwraca wtedy
  `verifying` bez końca.
- Łup już dociera do telefonu: `castle_loot_pending` → `loot_applied` przy następnym zapisie zamku.
- Telefon liczy bota jako pokonanego (`bots_beaten += 1`) od razu po bitwie. W `enforce` serwer robi to dopiero po weryfikacji,
  więc kolejny start na tego bota dostałby `bot_locked`.
- `PendingFinish` blokuje nowy start online. Gdyby trzymał wynik do końca weryfikacji, blokowałby nowe ataki na czas pracy workera.
- Stary klient z nową Edge Function utknąłby na `verifying`. Dlatego `min_code` musi wzrosnąć przed `enforce`
  ([[ADR/0006-wymuszenie-aktualizacji-wersji-klienta|ADR 0006]]).

## Decyzja

1. Edge Function `finish_attack` zwraca dla statusu `verifying` odpowiedź `200 {"status":"verifying","result":…,"loot":null}`.
2. Nowa migracja: `end_attack` dla zakończonego ataku z `verification = 'failed'` i bez zastosowanego wyniku zwraca status `failed`.
   Edge Function zwraca wtedy `200 {"status":"failed"}`. Test pgTAP sprawdza tę ścieżkę. Migrację wgrywa właścicielka na projekt,
   który wskaże za każdym razem.
3. Po bitwie, w czasie `verifying`, okno wyniku pokazuje wynik z telefonu i łup z telefonu jako oczekujący z notatką
   „Kronikarz spisuje bitwę: łup w drodze”.
4. Bot odblokowuje się dopiero po potwierdzeniu serwera. Do tego czasu linia odblokowania brzmi „Negocjujemy warunki kapitulacji...”.
5. Klient odpytuje ponownym, idempotentnym `finish_attack`. Oczekujące ataki trzyma osobny plik „awaiting verification”
   (najwyżej 8 ataków). Ten plik nie blokuje nowych ataków. Próby idą po 5, 10, 20 i 30 s, potem co 60 s, gdy gra jest otwarta.
   Próba jest też przy starcie i po powrocie z tła. Wpis znika po `finished` albo `failed`, a najpóźniej po 24 h.
   Bez push i bez odczytu tabeli `attacks`.
6. Po `finished` klient porównuje wynik z wynikiem z telefonu:
   - zgodny: pasek pokazuje „Kronikarz potwierdził: łup w skarbcu” (przy pierwszej wygranej z botem: „Kapitulacja podpisana: <zamek>”),
     generałowie dostają złoto PvP, bot się odblokowuje;
   - niezgodny (mismatch): okno wyniku otwiera się ponownie z wynikiem i łupem z serwera, z notatką „Kronikarz poprawił przebieg bitwy”.
     Odblokowanie bota idzie za wynikiem serwera.
7. Po `failed` pasek pokazuje „Kronika zaginęła: bez łupu”. Wpis znika, bot się nie odblokowuje i nie ma złota PvP.
8. Kolejność wdrożenia (tylko dokumenty, bez zmiany progu): migracja i Edge Function → wydanie klienta z #417 →
   podniesienie `min_code` do tej wersji (po 48 h, [[ADR/0006-wymuszenie-aktualizacji-wersji-klienta|ADR 0006]]) →
   dopiero potem `enforce`, osobno dla PvP i dla botów.
9. Poza zakresem (#431): atak porzucony rozstrzygany przez serwer, widok obrońcy i push o wyniku weryfikacji. Tryb `shadow` się nie zmienia.

## Rozważane opcje

- **Push zamiast odpytywania**: odrzucony na teraz. Wymaga więcej infrastruktury. Push o wyniku weryfikacji trafia do #431.
- **Odczyt tabeli `attacks` przez REST**: odrzucony. To nowa powierzchnia odczytu i nowe uprawnienia na kolumnach.
- **Trzymanie wyniku w `PendingFinish`**: odrzucone. Blokowałoby nowe ataki na czas pracy workera.
- **Optymistyczne odblokowanie bota z cofnięciem przez `bot_locked`**: odrzucone. Licznik skakałby w górę i w dół.
- **Pokazanie 0 łupu albo samego „Weryfikacja...”**: odrzucone. Właścicielka wybrała wynik z telefonu z łupem w drodze.
- **Odpytywanie ponownym `finish_attack` z limitem** (wybrana): idempotentne, bez nowej infrastruktury, w istniejących limitach.

## Konsekwencje

- Klient z #417 wymaga nowej Edge Function. Najpierw wdrożenie serwera, potem wydanie klienta, a `enforce` dopiero po podniesieniu `min_code`.
- Przybywa wywołań `finish_attack`. Są ograniczone: najwyżej 8 wpisów, co najmniej 60 s odstępu po pierwszej minucie i 24 h
  na wpis. Mieszczą się w istniejących limitach.
- Nowych danych o graczu nie ma. Klient odczytuje tylko odpowiedź `finish_attack`.
- Zmiana w bazie to jedna migracja z testem pgTAP. Stary klient działa dalej, bo nowy status pojawia się tylko przy `verifying` i `failed`.
- Porzucone ataki wciąż nie mają widoku po stronie obrońcy. To zostaje w #431.

## Dotknięte notatki

- [[Backend PvP]]: `finish_attack` zwraca `verifying` i `failed`, klient odpytuje o wynik, bot odblokowuje się po potwierdzeniu serwera.
- [[Serwer]]: klient czeka na wynik w `enforce`, kolejność wdrożenia przed `enforce`.
- [[Otwarte pytania]]: wpis w „Ustalone”.
- `docs/PO-WYDANIU.md`: krok włączenia `enforce` po podniesieniu `min_code`.
