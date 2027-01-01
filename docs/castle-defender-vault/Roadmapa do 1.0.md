# Roadmapa do 1.0

Wersja 1.0 to pełna gra na Google Play: wszystkie 6 epok, cała zawartość z tego dokumentu i funkcje, które trzymają graczy dłużej niż tydzień. Drogę od MVP dzielę na 5 wersji testowych, po jednej nowej epoce w każdej.

| Wersja | Nowa epoka | Co dochodzi |
| --- | --- | --- |
| 0.1 MVP | I–II | zakres z planu MVP, zamknięte testy (np. 50–100 osób) |
| 0.2 | III | żelazo z Kopalni rudy dla ciężkich jednostek, jednostki, budynki i technologie epoki III, poziom 3 perków władcy i ich zamiana ([[ADR/0054-perki-wladcy-epoki-iii-i-zamiana|ADR 0054]]), generałowie III, Odwet, Test obrony |
| 0.3 | IV | proch, pierwsza broń palna i artyleria, wszystkie nagrody za reklamy, sezony rankingu |
| 0.4 | V | bastiony, Odlewnia podwaja żelazo, kampania PvE, zadania dzienne, osiągnięcia |
| 0.5 | VI | pełna lista jednostek i technologii, weryfikacja bitew na serwerze (już wydana, [[Stan prac]]), otwarta beta |
| 1.0 | — | premiera: balans, onboarding, wydarzenia tygodniowe, sparingi, angielska wersja, zgodność ze sklepem |

## Co dochodzi do wersji 1.0

| Obszar | Zawartość |
| --- | --- |
| Zawartość | wszystkie epoki I–VI, jednostka w każdej z 5 klas w każdej epoce ([[ADR/0160-epoka-vi-szkielet-przejscie-i-zakres|ADR 0160]]), 131 technologii, 12 generałów z poziomami 1–5, perki władcy z technologii (1 miejsce, linie z poziomami i zamiana), wszystkie manewry i zadania obrony |
| Nowe funkcje PvP | **Odwet:** raz na 24 h możesz zaatakować gracza, który Cię napadł, mimo jego tarczy ([[ADR/0105-odwet\|ADR 0105]]). **Test obrony:** wysyłasz na własny zamek bota z gotowym planem ataku i sprawdzasz obronę bez strat. **Sparing:** bitwa ze znajomym bez łupu i bez utraty rankingu |
| Ranking | sezony po 6 tygodni z przerwą 7–14 dni, start nowego sezonu zeruje zamki (nowy teren); 6 lig (od Drewnianej do Cesarskiej) z Elo i wymogiem aktywności; miękki reset Elo; nagrody dziedzictwa: władcy z perkiem wrodzonym, jednostki dziedzictwa, skrzynia na nowy sezon, odznaki ([[ADR/0095-sezon-zeruje-zamki-nagrody-dziedzictwa\|ADR 0095]]); drabinka nagród lig: herb gracza, trofeum sezonu, darmowy generał, miejsce w kolejce, tytuł, Harcownik od Złotej ([[ADR/0098-drabinka-nagrod-lig\|ADR 0098]]); nagrody za ligę zapisuje serwer przy rozliczeniu, a przy nicku widać herb, odznakę i tytuł z ostatniego sezonu, do czasu Skarbca ([[ADR/0108-nagrody-lig-na-serwerze-i-przy-nicku\|ADR 0108]]); trofeum sezonu stoi na zamku przechodnie, z kolekcji zapisanej na serwerze ([[ADR/0109-trofeum-sezonu-na-zamku\|ADR 0109]]); top 4: Sala chwały, trofeum zwycięzcy i nagroda główna według planu ([[ADR/0100-nagroda-top-4-sala-chwaly\|ADR 0100]]); w grze zakładka „Sezon” na Tablicy, odznaka ligi w panelu władcy i w Rankingu oraz ekran „Nowy sezon” ([[ADR/0111-liga-i-sezon-w-grze\|ADR 0111]]) |
| PvE | kampania z 4 lokacjami (wzgórze, wyspa, zakole rzeki, przełęcz), po 6 oblężeń na lokację, bez państw i nazw historycznych |
| Wydarzenia | tygodniowe: jeden wspólny zamek-bot, który atakują wszyscy, z rankingiem najlepszych planów; weekendowe premie (np. 2× łup) |
| Retencja | zadania dzienne (3 na dzień) i tygodniowe, osiągnięcia (ok. 50), nagroda za codzienne logowanie przez 7 dni (Dar władcy z kołem jarmarcznym, [[ADR/0119-dar-wladcy-nagroda-za-logowanie\|ADR 0119]]) |
| Kosmetyka | sztandary, kolory dachów i murów, wzory tarcz; zdobywane w lidze, osiągnięciach i wydarzeniach, a część także do kupienia za pieniądze ([[ADR/0116-platnosci-google-play-zloto-i-trwale-odblokowania|ADR 0116]]). Najpierw proporzec ligi i zestawy portretu władcy (tarcza i ramka) za ligę; dachy i mury później ([[ADR/0157-kosmetyka-proporzec-ligi-i-zestawy-portretu\|ADR 0157]]). Ozdoby pod portretem (rogi, flagi, trąby) też w v1; wybór zestawu i ozdoby na ekranie „Wygląd władcy”, nie w Skarbcu ([[ADR/0158-wyglad-wladcy-ozdoby-i-katalog-kosmetyki\|ADR 0158]]). Sklep za złoto: 10 zestawów z postrzępionym dołem tarczy i 3 ozdoby, ceny TYMCZASOWE ([[ADR/0159-sklep-kosmetyki-za-zloto\|ADR 0159]]). Za pieniądze: 26 chorągwi, 26 ozdób i 221 flag zamku, w tym zestaw wikingów ([[ADR/0241-dekoracje-za-pieniadze-i-flagi-zamku\|ADR 0241]]) |
| Onboarding | samouczek pierwszych 10 minut (budowa, obrona, pierwszy atak na bota), bez podpowiedzi przy wejściu do epoki ([[ADR/0142-samouczek-pierwszych-10-minut-i-pierwsza-wyprawa\|ADR 0142]]) |
| Balans | statystyki jednostek, koszty i czasy w tabelach Supabase, zmieniane bez aktualizacji aplikacji; telemetria wyników bitew (procent wygranych na jednostkę i manewr) |
| Bezpieczeństwo | weryfikacja każdej bitwy PvP przez Godot headless, limity tempa żądań, zgłaszanie podejrzanych wyników (lista kont z powtarzającymi się niezgodnościami weryfikacji w panelu admina, [[ADR/0122-lista-podejrzanych-kont-z-niezgodnosci-weryfikacji\|ADR 0122]]) |
| Grafika i dźwięk | tryb Kronika, pogoda, animacja przebudowy przy zmianie epoki, proceduralna muzyka i efekty dźwiękowe, paleta dla daltonistów |
| Konto i ustawienia | powiązanie z Google, zapis w chmurze, język PL i EN, głośność, powiadomienia do wyboru |
| Sklep Google Play | polityka prywatności i RODO, zgody na reklamy (Google UMP), klasyfikacja wiekowa, test przedpremierowy, zgłaszanie błędów z gry |

## Po wersji 1.0

- Klany i sojusze: wsparcie posiłkami, wspólne wojny klanów, czat klanowy.
- Państwa i frakcje z własnymi jednostkami i bonusami (świadomie poza 1.0). Wcześniej powstają tylko płatni władcy ze stylem: Jarl i Konung, Mieszko I i Jan III ([[ADR/0238-wladcy-mieszko-i-jan-iii|ADR 0238]]), Saladyn i Al-Mansur ([[ADR/0250-wladcy-pustyni-saladyn-i-al-mansur|ADR 0250]]), de Molay i von Jungingen ([[ADR/0252-wladcy-krzyzowcy-de-molay-i-von-jungingen|ADR 0252]]) oraz Nobunaga i Ieyasu ([[ADR/0254-wladcy-japonii-nobunaga-i-ieyasu|ADR 0254]]): perk oraz wygląd i nazwy istniejących jednostek i budynków ([[ADR/0192-wladcy-wikingowie-jarl-i-konung|ADR 0192]], #270), a testerzy dostają za darmo trzech władców z małym perkiem w zamku ([[ADR/0247-wladcy-testerow|ADR 0247]], #1390).
- Mapa świata z sąsiadami zamiast losowego doboru przeciwnika.
- Turnieje sezonowe i wydarzenia tematyczne.
- Wersja na iOS (Godot eksportuje też na iOS).
- Edytor scenariuszy PvE dla graczy.

Powiązane: [[Plan MVP]], [[Model wydania]], [[Backend PvP]]
