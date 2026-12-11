# ADR 0142: Samouczek pierwszych 10 minut i pierwsza Wyprawa

- **Status:** przyjęty
- **Data:** 2026-12-11
- **Issue:** #57

## Kontekst

Roadmapa do 1.0 chce, żeby nowy gracz rozumiał grę w 10 minut: budowa, obrona i pierwszy atak na bota
([[Roadmapa do 1.0]]). W grze jest już prowadzenie do 5 fal Oblężenia (`TutorialGoals`, #185) i pulsująca ramka
przy dwóch pierwszych celach (`TutorialHints`, #251). Fakty z kodu:

- Ścieżka do fali 1 to tylko Kwatery i 90 żołnierzy. Pierwszy łańcuch produkcji (A39, Drzewcarz, Toporniki) czekał
  do fali 3, a łańcuch łuczników z bramą i ostrokołem do fali 4. Do pierwszego ataku na bota nic nie prowadziło.
- Stróża (Strażnica, #177) stoi w zamku od startu (`_place_watchtower`). Z jej karty rusza Wyprawa: ekran celów
  (`TargetPicker`, albo lista Kampanii `BotPicker`), Skład wyprawy (`ArmyPicker`) i plan ataku z Atakuj (`AttackPanel`).
- Zdobyte zamki-boty liczy serwer (`players.bots_beaten`, [[ADR/0015-postep-kampanii-botow-na-serwerze|ADR 0015]]).
- Armia z krótkiej ścieżki (90 Chłopów i 60 Toporników) zdobywa 1. zamek-bota w 20 bitwach na 20.

## Decyzja

- Przed falą 1 cele idą w kolejności: Kwatery → 90 żołnierzy → A39 Drzewcarstwo → Drzewcarz → 60 Toporników →
  zadanie obrony (co najmniej jeden oddział armii z zadaniem ustawionym na ekranie Obrona) → Oblężenie, fala 1.
- Zaraz po fali 1 celem jest „Zdobądź 1. zamek (Stróża, Wyprawa)”, spełniony przy `bots_beaten ≥ 1`.
- Reszta celów zostaje przed falami 2–5 w dotychczasowej kolejności (150 żołnierzy, łańcuch łuczników, brama
  i 4 odcinki ostrokołu, 150 Toporników, 120 Łuczników, 90 Oszczepników). Cele przeniesione wyżej z nich znikają.
- Gracz, który zaliczył już falę 1, nie jest cofany do nowych celów: łańcuch Drzewcarza obowiązuje go przed falą 3,
  jak przed tą decyzją, a zadanie obrony go nie dotyczy (review #1017).
- Fale, ich skład, nagrody i balans się nie zmieniają. Cele tylko podpowiadają i niczego nie blokują.
- Pulsująca ramka prowadzi przy Kwaterach, wojsku i całej drodze do ataku: Stróża na mapie → Wyprawa na karcie →
  karta 1. zamku (bez niej Kampania i jego kafelek) → Planuj → Dalej → Atakuj. Łańcuch Drzewcarza i obrona mają
  tylko tekst celu.
- Pierwsza Wyprawa daje zwykły łup z serwera, bez osobnej nagrody.
- Podpowiedzi przy wejściu do każdej epoki nie powstają (decyzja właścicielki).

## Rozważane opcje

- **Krótka ścieżka z obroną przez zadania i Wyprawą po fali 1** (wybrana): w 10 minutach gracz widzi wojsko,
  produkcję, obronę, falę i atak, a stan liczy się z gry, więc nic nie trzeba zapisywać.
- **Obrona jako brama i ostrokół przed falą 1**: odrzucona. Właścicielka chciała, żeby gracz zobaczył ekran Obrona,
  a umocnienia zostają przed falą 4.
- **Wyprawa po fali 2**: odrzucona. Przy krótkiej ścieżce atak zaraz po fali 1 zamyka pierwsze 10 minut.
- **Skrócenie całego samouczka do fali 5**: odrzucone na teraz. Najpierw test na 5 nowych osobach (kryterium #57).
- **Okno z podpowiedzią przy wejściu do epoki**: odrzucone przez właścicielkę.

## Konsekwencje

- Gra: nowy gracz wcześniej stawia Drzewcarza i ustawia obronę, a pierwszy atak na bota robi przed falą 2.
- Kod: `TutorialGoals` dostaje sprawdzenia DEFENCE i BOTS oraz parametry `defense` i `bots_beaten`.
  `TutorialHints` prowadzi przez ekrany Wyprawy, które dostają `hint_target` jak panele budowy i wojska.
  Wiki ma hasło Samouczek.
- Dane graczy i bezpieczeństwo: bez zmian. Nie ma nowych pól ani zapytań; licznik botów jak dotąd potwierdza serwer.
- Dalej: test na 5 nowych osobach bez pomocy (właścicielka). Po nim ewentualne skrócenie dalszej ścieżki osobnym ticketem.

## Dotknięte notatki

- [[Roadmapa do 1.0]]: onboarding bez podpowiedzi epok, z linkiem do tego ADR.
- [[Otwarte pytania]]: pytanie o samouczek przeniesione do „Ustalone”.
