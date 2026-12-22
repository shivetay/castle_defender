# ADR 0221: Generałowie epoki V: Dobromir, Jarosz, Lotar i Wacław

- **Status:** przyjęty
- **Data:** 2026-12-22
- **Issue:** #114

## Kontekst

[[ADR/0201-generalowie-epoki-iv-dwoch-zwyklych-dwoch-ze-sklepu|ADR 0201]] ustalił, że od epoki IV każda epoka ma 2 zwykłych
generałów i 2 ze sklepu, a imiona są słowiańskie albo frankijskie. Plan epoki V z #589 miał 3 zwykłych i 1 ze sklepu, imiona
neutralne (Quen, Rhen, Sarn, Tarn) i dwa bonusy, które nie pasowały do gry: premię do szarży dla Rajtara i Dragona, które nie
szarżują, oraz premię dla „lekkiej jazdy”, której gra nie definiowała.

## Decyzja

Liczby są TYMCZASOWE.

1. **Zwykli** (rekrutacja w Dworze): **Inżynier fortyfikacji** Dobromir (atak i obrona) i **Pułkownik jazdy** Jarosz (atak).
2. **Ze sklepu** za złoto z gry: **Rotmistrz najemny** Lotar (atak) i **Obrońca bastionu** Wacław (obrona). Oferty i cenę
   dodaje właścicielka w panelu admina, migracja ich nie tworzy.
3. **Bonusy:**
   - Inżynier fortyfikacji: Podkop atakującego 30% szybciej, a jako komendant obrony Kontrminy
     ([[ADR/0220-kontrminy-zadanie-obrony|ADR 0220]]) 2× szybciej.
   - Pułkownik jazdy: Husarz, Rajtar i Dragon w ataku +15% obrażeń w jednostki i budynki, także pieszy Dragon.
   - Rotmistrz najemny: Jeździec, Harcownik, Strzelec konny, Rajtar i Dragon na koniu w ataku +20% szybkości.
   - Obrońca bastionu: tylko jako komendant obrony, Bastion i Rawelin +15% wytrzymałości.
4. **Tematy perków** ([[ADR/0178-perki-generalow-wedlug-tematu|ADR 0178]]): Inżynier oblężenie, Pułkownik i Rotmistrz rajd,
   Obrońca bastionu obrona.
5. Rodzaje 20–23 są dopisane na końcu `Generals.Kind`, a katalog serwera dostaje je w migracji `*_generals_age_v.sql`.

Poziomy 4–5 (#1264) i perki epoki V (#1265) mają osobne zmiany.

## Rozważane opcje

- **Obrońca bastionu zwykły, Rotmistrz jedyny w sklepie** (plan z #589): odrzucone, bo łamie regułę 2 + 2. Darmowym obrońcą
  zostaje Inżynier fortyfikacji.
- **Premia Pułkownika tylko w szarży:** odrzucona. Działałaby tylko na Husarza i dublowała Mistrza konnicy.
- **Lekka jazda to cała klasa szybka:** odrzucona. Husarz, Rycerz i Kopijnik to ciężka jazda, a premia na każdą konnicę robiłaby
  z Rotmistrza obowiązkowy zakup.
- **Imiona neutralne z planu:** odrzucone, sprzeczne z ADR 0201.

## Konsekwencje

- Premia do Podkopu mnoży się z Musztrą ([[ADR/0219-musztra-marsz-i-praca-w-manewrach|ADR 0219]]) w jednym procencie, więc
  zaokrąglenie ticków nie gubi części premii.
- Plakietka z imieniem na medalionie ma 42 px, żeby zmieścić Dobromira.
- `sim_version` bierze się z kodu wersji gry. Bitwy bez generałów epoki V liczą się jak dotąd.
- Serwer: zamek epoki IV nie zachowa tych generałów, a sklepowych bez zakupu nie zachowa żaden zamek.

## Dotknięte notatki

- [[Władca i generałowie]]: wiersze epoki V.
- [[Otwarte pytania]]: wpis w „Ustalone”.
