# Przebudowa UI (#673)

Przebieg przebudowy HUD-u i ekranów w pixel arcie z ramkami zależnymi od epoki: co zmieniało się
w kolejnych krokach, co ustaliła właścicielka i co zostało otwarte. Zasady stoją w
[[ADR/0065-pixel-ui-kit-i-ramki-epok|ADR 0065]] i w [[Interfejs]], a sposób pracy agenta w skillu
`pixel-ui-design` (`.claude/skills/pixel-ui-design/`, wzorce w `patterns.md`).

## Jak pracowaliśmy

- Każdy ekran to osobny krok: grillowanie (runda pytań z rekomendacją), makieta albo prawdziwy zrzut
  z Godota (xvfb, powiększenie ×3), akceptacja właścicielki, dopiero potem testy, pełne sprawdzenie
  i PR.
- Krok, który buduje na poprzednim, odbija od jego gałęzi i ma PR do niej. Stos scala się od góry:
  najpierw najwyższy PR do gałęzi pod nim, na końcu #674 do `main`.
- Uwagi właścicielki ze zrzutów („strzałki są za grube”, brak nazwy jednostki) poprawialiśmy na tej
  samej gałęzi przed PR.

## Stos gałęzi

| PR | Gałąź | Base | Co |
| --- | --- | --- | --- |
| #674 | `docs/skill-pixel-ui-design` | `main` | skill `pixel-ui-design` i ADR 0065 |
| #675 | `refactor/hud-pixel-ui-kit` | #674 | zestaw `PixelUi` i `HudPainter` bez zmian wyglądu |
| #677 | `feat/hud-ramki-epok-i-ikony` | #675 | HUD w ramkach epoki, ikony 12×12, karta budynku ze wstęgą |
| #678 | `feat/panele-i-okienka-w-ramkach-epok` | #677 | panele i okienka: przyciski, wstęgi, tła, okienka bitwy |
| #679 | `feat/panel-budowy-w-ramkach-epok` | #678 | panel budowy: zakładki, kłódka, szczegóły w panelu |
| #680 | `feat/karta-budynku-produkcja` | #678 | karta budynku: co daje, klepsydra przy czasie |
| #682 | `feat/wojsko-w-ramkach-epok` | #680 (z #679) | Wojsko: kłódki, koszt „masz/trzeba” |
| #684 | `feat/technologie-w-ramkach-epok` | #682 | Badania: panele, znaczki stanu w rogach, rząd kosztu |
| #686 | `feat/obrona-w-ramkach-epok` | #684 | Obrona: dolny panel, koszt pułapek |
| #687 | `feat/manewry-w-ramkach-epok` | #686 | Manewry: lista w panelu ze wstęgą, dolny panel Ataku |
| #688 | `feat/mapa-planu-czytelna` | #687 | znaczniki planu na mapie (`PlanMarks`) |
| #693 | `feat/atak-w-ramkach-epok` | #688 | plan ataku: karta generała, Atakuj, stan rozkazów |
| #695 | `feat/wladca-w-ramkach-epok` | `main` | widok władcy jako okienko w ramce epoki (po scaleniu stosu) |
| #696 | `feat/sklep-w-ramkach-epok` | #695 | sklep w Targu: wstęgi, karty w ramkach, Odbierz w kolorze proporców |
| #697 | `feat/ikony-sklepu` | #696 | zestaw 10 ikon sklepu 12×12, kolumny `icon`, ikony grup i ofert ([[ADR/0066-ikony-sklepu-z-panelu-admina\|ADR 0066]]) |
| #698 | `feat/wyprawa-w-ramkach-epok` | #697 | Wyprawa: karty celów, Kampania i przyciski z ikonami |
| #699 | `feat/ustawienia-w-ramkach-epok` | #698 | Ustawienia: okienko z ikonami, flagi języków, potwierdzenia jako okienka |
| #700 | `feat/ranking-w-ramkach-epok` | #699 | Ranking: panel z zakładkami, wiersze w ramkach z tarczą, medale |
| #701 | `feat/raport-w-ramkach-epok` | #700 | Raport bitwy: pasek zniszczeń, kafelki celów, wiersze z ikonami |
| #702 | `feat/pierwsze-uruchomienie-w-ramkach-epok` | #701 | Pierwsze uruchomienie: władcy na kafelkach z herbem, pola w ramkach |
| #703 | `feat/kolejka-w-ramkach-epok` | #702 | Kolejka: lista w panelu z zakładkami, Anuluj w okienku, miejsca kolejki |
| #706 | `feat/wybor-armii-w-ramkach-epok` | #703 | Wybór armii: kafelki oddziałów w 2 kolumnach, limity z ikonami |
| — | `feat/poczta-w-ramkach-epok` | #706 | Poczta: okienko epoki z listem, wiersze w ramkach, Odbierz w kolorze proporców |

## Decyzje po kolei

- **Zestaw i ramki epok** (#674, #675, #677): wszystkie ramki, przyciski, wstęgi i tła z `PixelUi`,
  materiał z `PixelUi.frame_ramp(age)`; najpierw refactor bez zmian wyglądu, potem nowy wygląd.
- **Panele** (#678, #679, #680): tytuł na wstędze w kolorze proporców epoki, okienka bitwy dopasowane
  do tekstu z odstępem od ramki, kłódka dla rzeczy niedostępnych, klepsydra przy czasie.
- **Wojsko** (#682): koszt jako rząd „masz/trzeba” (`RecruitPanel.draw_requirements`), brakujące
  w kolorze akcentu; gdy rząd się nie mieści, towary tracą nazwy. Napisy w przyciskach bez cienia,
  na środku.
- **Badania** (#684): kafelki i podzakładki w ramce panelu, znaczki stanu w rogach kafelka (ptaszek,
  klepsydra, kłódka, gwiazdka) bez nachodzenia na kod, koszt tym samym rzędem co w Wojsku.
  Zbadana technologia z poziomami do zdobycia w tej epoce jest żółta, zielona dopiero na najwyższym poziomie.
- **Obrona** (#686): dolny panel w ramce z opisem i kafelkami, jak w Wojsku; same przyciski kolumny
  w ramkach epoki; dotknięcie panelu poza kafelkami nie idzie do mapy; pułapki z kosztem
  „masz/trzeba”. Wybrany kafelek ma jasny tekst (ciemny znikał na jasnym tle).
- **Manewry** (#687): lista w panelu ze wstęgą „Manewry: n. Jednostka” i rzędy w ramkach, spójnie
  z Obroną; wiersz „Więcej” zamiast licznika stron; dolny panel i kafelek oddziału wspólne dla
  Ataku i Obrony (`AttackPanel.panel_rect`, `draw_squad_tile`).
- **Mapa planu** (#688):
  - trasa ataku to strzałka z grotem i numerem oddziału;
  - patrol to przerywana pętla ze strzałkami kierunku, a punkty patrolu to romby, bo numery myliły
    się z numerami oddziałów;
  - pułapki mają ikony 6×6 w nowym kolorze `Palette.TRAP` (pomarańcz, żeby nie myliły się
    z czerwonym zablokowanym miejscem). To pierwszy z dwóch nowych kolorów, na które pozwala
    ADR 0065;
  - strefy mają przerywaną ramkę;
  - po uwadze „strzałki są za grube” kreska ma 1 px z obrysem, a grot 4 px.
- **Plan ataku** (#693):
  - w lewym górnym rogu stoi karta generała. Ma pustą ramkę portretu (sam portret jeszcze nie
    powstaje), imię, siłę, zwiad i łup z ikonami;
  - Atakuj jest wyróżniony kolorem flagi epoki (`accent_button`) i odsunięty od przycisków
    rozkazu;
  - kafelek oddziału ma znacznik: zielony, gdy rozkaz jest gotowy, czerwony przy problemie;
  - opis wybranego oddziału podaje jednostkę („1. Topornik: Szturm frontalny”).
- **Widok władcy** (po scaleniu stosu): okienko jak pozostałe (`PixelUi.popup`, szerokość
  `InfoPopup`), na wstędze imię władcy w kolorze proporców epoki, portret 2× na tarczy herbowej (`PixelUi.crest`: materiał epoki, pole w kolorze proporców), pod nim
  gracz i zamek oraz perk wrodzony, a perk z badań (nazwa i opis) pod listwą `divider_line`; bez perka
  okienko się skraca. Poczta (lewy) i Zamknij (prawy) stoją w górnych rogach okienka, obok wstęgi (zmiana względem
  #658: ikony w okienku, nie w rogach ekranu); nowa poczta to `alert_dot`.
- **Sklep** (po widoku władcy): ekran na całą mapę zostaje, „Targ” na wstędze u góry, każda grupa to rząd
  do 3 kart w ramce epoki (`panel`) z nazwą grupy na wstędze; Odbierz to `accent_button`, odliczanie,
  „Magazyn pełny” i „Brak budowy” to wyszarzony przycisk, strzałki przewijania z `PixelUi.arrow`. Nadal
  trzy grupy naraz. Potem zestaw 10 ikon sklepu 12×12 w `PixelIcons.SHOP_ICONS` (technika z referencji
  właścicielki, bez kopiowania pikseli): ikona grupy przed nazwą na wstędze, ikona oferty w rogu karty,
  wybierane w panelu admina z podglądem z `tools/shop_icons.json` ([[ADR/0066-ikony-sklepu-z-panelu-admina|ADR 0066]]).

- **Wyprawa** (po sklepie):
  - tytuł na wyśrodkowanej wstędze;
  - karty celów to panele epoki, a wybrana jest jasna z obrysem `INK` i tekstem w `INK` (`PixelUi.panel(..., active)`);
  - portret stoi na małej tarczy herbowej, jak w widoku władcy;
  - stan szukania („Bez sieci: boty”) przeszedł z góry do rzędu Losuj po prawej, bo obok wyśrodkowanej wstęgi się nie mieścił;
  - przyciski: „Nowe” to „Losuj 5” z monetą (`PixelUi.cost_button`, koszt na czerwono, gdy brakuje złota), „Boty” to
    „Kampania” z ikoną mapy (wstęga listy zamków też „Kampania”), a Zwiad (oko), Planuj (tarcza z mieczem) i Wróć
    (strzała z grotem i lotkami, po uwadze „bardziej średniowieczna”) mają ikony
    12×12 `PixelIcons.ACTION` zamiast napisu i dymek z nazwą pod palcem (`PixelUi.action_button`), rozmiar 48×16 bez zmian.
    Ikonę Wróć dostają kolejne ekrany w swoich krokach;
  - Planuj to `accent_button`;
  - siatka 20 zamków-botów i opis zamku są w jednym panelu ze wstęgą, rozdzielone listwą;
  - zakładki epok (`PixelUi.tab`) stoją na prawym rogu panelu. Wyższych epok nadal nie widać (ADR 0052), więc kłódek na zakładkach nie ma;
  - zdobyty zamek ma ptaszek (`PixelUi.mark`), a zablokowany jest ciemny z kłódką.

- **Ustawienia** (po Wyprawie):
  - okienko w ramce epoki (`PixelUi.panel` z wstęgą), Zamknij (X, `PixelUi.close_cross`) w prawym górnym rogu,
    a na podekranach (Powiadomienia, Konto Google, Zgłoś błąd) Wróć jako strzała w lewym;
  - główny ekran ma dwie kolumny przycisków 120×16 z ikoną 12×12 (`PixelIcons.SETTINGS`), a Zacznij od nowa stoi
    osobno na dole drugiej kolumny, z czerwonym napisem;
  - przełączniki mają lampkę zamiast „wł./wył.”, a dźwięk zmienia też ikonę (róg z falami albo z krzyżykiem);
  - Język to flagi PL i EN (`PixelIcons.FLAGS`), wybrana jest w obrysie;
  - Google („G”) i Discord (pad) mają kształt logo w `INK`, bez kolorów marek (tylko paleta);
  - Zacznij od nowa, wyłączenie samouczka i pytanie o inny zamek na koncie Google to okienka nad Ustawieniami.

- **Ranking** (po Ustawieniach):
  - lista w panelu epoki;
  - tytuł („Ranking PvP: Epoka I”) stoi na wstędze przy lewym rogu panelu, bo wyśrodkowana nachodziłaby na zakładki;
  - Atak, Obrona i PvE to zakładki `PixelUi.tab` na prawym rogu panelu, a na dole zostaje tylko Wróć (strzała);
  - wiersz to ramka epoki z portretem na tarczy herbowej, a własny wiersz ma kolor proporców i tekst w `INK`;
  - miejsca 1–3 mają kolory medali (`THATCH[2]`, `STONE[2]`, `WOOD[3]`);
  - przewijanie: strzałki 12×12 z paskiem między nimi, przeciąganie działa jak wcześniej;
  - stan wczytywania i pusty ranking stoją na środku listy;
  - Atak, Obrona i PvE mają przy lewej ramce kolumnę otwartych epok, dziś I–V ([[ADR/0177-ranking-kazdej-epoki|ADR 0177]]): wybrana w kolorze proporców, epoka gracza ze złotym znacznikiem, gdy ogląda inną.

- **Raport bitwy** (po Rankingu, okno wyniku ataku i raport obrony):
  - tytuł na wyśrodkowanej wstędze z mieczem (atak) albo tarczą (obrona), pod nią „Zwycięstwo” złotem albo „Porażka” na czerwono z perspektywy gracza;
  - zniszczenia to pasek w wklęsłej ramce na całą szerokość, wypełniony kolorem proporców (u obrońcy `ACCENT`), z procentem na środku;
  - 3 cele to kafelki obok siebie z mieczem i nazwą: spełniony jasny z ptaszkiem w rogu (u obrońcy czerwonym), brakujący ciemny i przygaszony; zastępują skrzyżowane miecze (#580) i linie „+/-”;
  - pod listwą wiersze: zwiad z okiem, łup z ikonami surowców, polegli (czerwono) i ranni (zielono) w jednym wierszu, odblokowany zamek z mapą Kampanii; puste wiersze znikają i okno się skraca;
  - Dalej i Do obrony to `accent_button`;
  - w epoce I proporzec jest czerwony, więc pasek ataku i obrony ma ten sam kolor; różni je wstęga i linia wyniku.

- **Pierwsze uruchomienie** (po Raporcie, wybór władcy i nazwy):
  - oba ekrany to okienko 240×102 na przyciemnionym zamku, tytuł na wstędze z koroną (`PixelIcons.BATTLE_CROWN`); Wybierz i Zacznij stoją w tym samym miejscu i są `accent_button` (Wybierz bez władcy jest ciemny);
  - władcy na kafelkach w panelu epoki z tarczą herbową i portretem, puste miejsca to ciemne kafelki z kłódką, zaznaczony kafelek jest jasny;
  - pod listwą imię władcy złotem i premie, a przed dotknięciem podpowiedź „Dotknij portretu…” (podtytuł ekranu władcy zniknął);
  - na ekranie nazw pola w wklęsłych ramkach (aktywne ze złotą obwódką i kursorem), obok tarcza z wybranym władcą;
  - linię „Władca: … · zmień” zastąpiło Wróć (strzała) w lewym górnym rogu okienka; błąd walidacji stoi na czerwono nad Zacznij.

- **Karta budynku** (#770, po Pierwszym uruchomieniu):
  - znikają przyciski, które nigdy nie zadziałają: Rozbierz na budynkach unikalnych (Dwór), Ulepsz i Rozbierz na Tablicy (sam Zamknij jak donżon); blokada chwilowa (maks. poziom, brak badania) zostaje wyszarzona z powodem w „Wymaga:”;
  - budynki wojskowe nie mają Szkol, szkolenie idzie przez Wojsko w kolumnie; Dwór zostawia Generałów;
  - Ulepsz (złota strzała nad kamiennym blokiem), Rozbierz (kilof po skosie; Anuluj w budowie to strzała Wróć), Generałowie na Dworze (złota buława hetmańska) i Zamknij (jasne deski zbite na krzyż gwoździem) to ikony 12×12 w przyciskach 20×16, nazwa w dymku po wciśnięciu; Sprawdź, Domknij i przyciski Strażnicy (Oblężenie, Wyprawa, Ranking) zostały z napisami do #758 (niżej);
  - „?” 12×12 w prawym górnym rogu karty budynku, który szkoli jednostki z epoki gracza: okienko `InfoPopup` z łańcuchami ewolucji (ikona, nazwa, strzałka), bez jednostek z późniejszych epok.
  - Ten sam „?” na karcie wytwórcy (#803): okienko „<Wytwórca>: odbiorcy”, czyli jednostki do epoki gracza z ikoną i liczbą sztuk każdego towaru tego wytwórcy w koszcie szkolenia, a pod nimi wytwórcy, którzy biorą jego towary jako półprodukt (sama ikona i nazwa towaru, bez liczby).
  - „?” na karcie każdego budynku z poziomami (#1247): tabela poziomów bieżącej epoki i pierwszego poziomu następnej (`LevelInfo`), obecny na jasnym pasku („teraz”), następny zielony („dalej”). Kolumny to tylko to, co poziom naprawdę zmienia, z premią badań i skupieniem produkcji jak w grze; koszt i czas zostają na karcie. Dwór ma wiersz na epokę. Jednostki (#770) i odbiorcy (#803) są w drugiej zakładce tego okienka. Fosa zalewowa pokazuje premię strzał i kul (#1271).
- **Ikony na wszystkich przyciskach kart** (#758): Oblężenie (drabina pod blankami), Wyprawa (czerwony proporzec), Ranking (złoty puchar), Sprawdź (lupa), Domknij (kłódka) i Kwatera weteranów (hełm z pióropuszem) też są ikonami 12×12 w przyciskach 20×16, nazwa w dymku po wciśnięciu; karta nie ma już przycisków z napisem (Sklep nie stoi na żadnej karcie). Szerokość karty bez zmian (`CARD_MIN_W`).
  - Przełącznik **Podpowiedzi** w Ustawieniach (ikona dymku, nad Zacznij od nowa): wyłącza dymki z nazwą pod każdym przyciskiem z ikoną (karty, kolumna HUD, Atak); domyślnie włączony, ustawienie telefonu w profilu (`tooltips`, zostaje po utracie konta).
- **Wiki** (#803, z Ustawień): ekran `WikiPanel` jak Tablica, zakładki Jednostki, Budynki, Klasy, Towary, Generałowie; hasła liczone z danych gry przez `WikiText`, wszystkie epoki (późniejsze przygaszone), hasła jednostek bez liczb: epoka, gdzie się szkoli, ciąg produkcyjny (towar, wytwórca, z czego), kogo bije i kto kontruje.
- **Zwiady** (z karty Stanicy zwiadu, przycisk z okiem): ekran `ScoutPanel` na układzie Statystyk, u góry zwiad w drodze (cel, zwiadowcy, czas powrotu, pasek), pod nim raporty od najnowszego. Zwiad w drodze poza budynkiem pokazuje dalej tylko Wyprawa. Po powrocie zwiadu oko staje przy portrecie (za skrzynią Poborcy i darem) i otwiera `ScoutNotice`: cel, wynik, Atakuj (od razu Skład wyprawy na ten zamek) i Odrzuć (oko gaśnie, raport zostaje w Zwiadach). Start bitwy zużywa raport na ten cel (gracz i zamek-bot): znika ze Zwiadów, a karta celu wraca do „Bez zwiadu”. Dane o graczu serwer odsłania w planie 24 h od końca zwiadu, potem okno mówi, że plan pokaże mgłę, a karta celu i plan piszą „Bez zwiadu”. Dotknięcie obok okna tylko je zamyka.
- **Tytuł ekranu Wojsko**: ikona rycerza zamiast słowa „Wojsko” przy liczebności i miecz zamiast „Siła” przy sile armii; ikony 7×7 w tekście (`PixelFont.MARKS`), bez tłumaczeń.
- **Kolejka** (po Pierwszym uruchomieniu):
  - lista w panelu epoki pod zakładkami Budynki, Jednostki i Badania (`PixelUi.tab`), liczba zleceń w czerwonej plakietce za nazwą;
  - zlecenie to ramka epoki: trwające jasne z paskiem postępu 2 px w kolorze proporców, czekające ciemne z klepsydrą przed czasem;
  - Anuluj to czerwony krzyżyk 16×12 przy wierszu; otwiera okienko z pytaniem, zwrotem kosztu z ikonami i Tak/Nie (zamiast drugiego dotknięcia i komunikatu w pasku);
  - grupy szkolenia mają złoty nagłówek z listwą;
  - Badania (#1243) pokazują trwające badanie z paskiem i czekające z klepsydrą; dotknięcie wiersza otwiera ekran Badania na tej technologii, a anulowanie i zakup miejsc są tylko tam; w stopce księga i kwadraciki miejsc;
  - w stopce młotek i kwadraciki miejsc kolejki (zajęte złote, wolne ciemne), zakup miejsca to cena z monetą, np. „+156” (bez „+1”, bo „+1 156” czytało się jak 1156 złota; cena czerwona, gdy brakuje złota), na Jednostkach miecz i stan armii; Reklama (#33) stoi na lewo od zakupu;
  - Zamknij to strzała Wróć, Dalej zastąpiły strzałki z paskiem przewijania; pusta zakładka ma napis i Buduj/Wojsko/Badania na środku panelu.
- **Wybór armii** (Skład wyprawy, po Kolejce; na `main` połączony z 4 falami z ADR 0172):
  - panel epoki ze wstęgą „Skład wyprawy” i mieczem przy lewym rogu, na prawo od niej zakładki „Fala 1 2/5” do „Fala 4” (`PixelUi.tab`);
  - oddziały to kafelki w 2 kolumnach: kwadrat z numerem fali, ikona klasy, nazwa (skrót, gdy się nie mieści), „×10” i kolejność wejścia „1.”; z aktywnej fali jasny z zielonym numerem (zamiast ptaszka), wolny ciemny z pustym kwadratem, z innej fali ciemny i przygaszony;
  - pod panelem suma wszystkich fal z ikonami (miecz: ludzie, ikona Wojska: miejsca, jabłko: żywność), pełny limit na czerwono; limit oddziałów pokazują zakładki;
  - Dalej to `accent_button` (ciemny, gdy któraś fala w środku albo pierwsza jest pusta), Wróć to strzała; strony „1/2” zastąpiły strzałki z paskiem, przewijanie o rząd;
  - komunikat o przekroczonym limicie zostaje w pasku na dole.
- **Poczta** (na koniec stosu):
  - okienko epoki na przyciemnionym zamku (jak Ustawienia), wyśrodkowana wstęga „Poczta” z listem z czerwoną pieczęcią (`BATTLE_LETTER`);
  - wiersze w ramkach: nowa jasna z czerwoną kropką, z nagrodą do odebrania jasna z monetą i złotym „Nagroda”, przeczytana ciemna, odebrana ciemna z zielonym ptaszkiem; zwój przed tytułem zniknął;
  - otwarta wiadomość: tytuł na wstędze, treść, pod listwą nagroda z ikonami i „⧗ czas”, wynik odbioru nad przyciskiem;
  - Zamknij to krzyżyk w prawym rogu, Wróć strzała w lewym, Odbierz `accent_button` na środku dołu (po odebraniu ciemny „Odebrane”), a na liście „Draft władców” w tym miejscu Kolejność (#871);
  - przeciąganie zostaje, doszły strzałki z paskiem jak w Kolejce; wczytywanie, brak sieci (na czerwono) i pusta skrzynka jako tekst na środku.
- **Stragany w Targu**: karta na cały rząd albo na pół rzędu ma po lewej półkę ze stosem towaru (ikony 12×12, 1–6 sztuk, więcej przy większej ofercie), obok nazwę i ilość. Karta na cały rząd ma przycisk 92×16 z prawej zamiast paska na całą szerokość. Ikona z panelu admina zastępuje towar, pakiet miesza swoje surowce, skrócenie budowy i ×2 zachowują klepsydrę. Trzy oferty w rzędzie i generałowie bez zmian. Tak samo wóz kupca.
- **Reklamy na górze Targu** (19.12.2026): grupy ofert za reklamę stoją w każdej zakładce nad darmowymi, a ich przycisk ma złotą ikonę odtwarzania przed „Obejrzyj 2/6”. Grupa z wyczerpanym limitem przy otwarciu Targu schodzi pod darmowe; kolejność nie zmienia się do zamknięcia Targu, żeby karty nie skakały pod palcem. W rzędzie wozu kupca oferty za reklamę też są pierwsze.
- **Okrzyki generała** (02.01.2027): w ataku dymek w ramce epoki z ogonkiem (`PixelUi.speech_bubble`) pod medalionem generała i pod ostatnim wierszem oddziałów, 3 s przy każdym tempie. Start, 98. sekunda (donżon) i odwrót, po dwa teksty przypisane na stałe do generała, bez dźwięku. Obrona i powtórki bez okrzyków.

## Otwarte

- Portret generała w karcie Ataku (miejsce 24×32 czeka).
- Glify fontu: brak „Ń” w `PixelFont`.
- Do sprawdzenia na telefonie: czytelność kreski 1 px przy oddaleniu 0,5×, trafianie w kartę
  generała i w kafelki dolnego panelu.
- Pozostałe ekrany spoza stosu (np. Raport) przechodzą na zestaw w osobnych krokach,
  według skilla `pixel-ui-design`.

Powiązane: [[Interfejs]], [[ADR/0065-pixel-ui-kit-i-ramki-epok|ADR 0065]]
