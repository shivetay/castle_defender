# Interfejs

Trzy elementy na stałe, reszta ekranu należy do zamku. Orientacja pozioma, telefon trzymany oburącz: prawy kciuk obsługuje przyciski trybów, a lewy zatwierdza albo anuluje podgląd budowy (#661).

| Element | Miejsce | Zawartość |
| --- | --- | --- |
| Pasek surowców | góra, 12 px | ikony 7×7 px z obrysem rysowane kodem + liczby, epoka i rok („III · 1287”) |
| Kolumna przycisków trybów | prawa krawędź, od góry; przyciski 20×20 z ikonami 12×12 w ramce epoki, przyciski trybu budowy w tych samych wierszach (#673) | Buduj (młotek, otwiera panel budowy z budynkami do bieżącej epoki, bez wyższych epok, [[ADR/0052-widocznosc-tresci-do-epoki-gracza\|ADR 0052]]), Badania, Wojsko, Obrona, Kolejka; Oblężenie i Wyprawa są na karcie Strażnicy (#177), w bitwie tylko przewijanie czasu |
| Przycisk Ustawienia | prawy dolny róg, nad paskiem komunikatu (#661) | zębatka, osobno od kolumny trybów; tylko przy oglądaniu zamku |

**Gesty:** przeciągnięcie = kamera (na ekranach Atak i Obrona zjeżdża za dolną krawędź mapy o wysokość dolnego panelu, żeby nie zasłaniał obozu i dołu zamku), szczypanie = zoom, dotknięcie budynku = karta (poziom, ulepsz, przebuduj, rozbierz), przytrzymanie pustej kratki w trybie budowy = podgląd zasięgu. W trybie budowy dotknięcie mapy pokazuje ramkę podglądu, strzałki przesuwają ją o kratkę, a budowę zleca „Buduj” przy lewej krawędzi, nad „Anuluj” (#661) ([[ADR/0040-budowa-przez-podglad-i-potwierdzenie|ADR 0040]]).

**Tarcza ochrony:** dopóki inni gracze nie mogą zaatakować zamku (ochrona nowego gracza albo 8 h po obronie), na prawo od portretu władcy stoi tarcza 14×16 px z jego zestawu portretu, a bez zestawu w barwach epoki; skrzynia Poborcy, dar i oko zwiadu przesuwają się za nią. Dotknięcie otwiera dymek z czasem do końca albo tekstem „Trwa, aż zamek będzie gotowy”, gdy ochrona nie ma stałego końca (#1234).

**Budynki jednego rodzaju:** lupa „Pokaż wszystkie” na karcie budynku (gdy stoi więcej niż jeden) i „Pokaż” w szczegółach panelu Buduj przyciemniają mapę i zostawiają jasne wszystkie budynki rodzaju, w ramce i z poziomem; kamera obejmuje je wszystkie, w razie potrzeby oddalając się do 0,5×. Dotknięcie budynku otwiera jego kartę, a pustego miejsca kończy podświetlenie. Bez elementów linii umocnień (#1224).

**Wygląd:** ramki, przyciski i karty rysuje wspólny zestaw UI z tokenami (karta budynku: panel w ramce, nazwa na wstędze w kolorze proporców epoki, #673); materiał ramki zależy od epoki (I drewno i strzecha, II gont, III wapień i dachówka, IV szary kamień i łupek), a kolory tekstu i statusów są wspólne; ikony z obrysem, 3–4 tonami i światłem z lewej góry; każda widoczna zmiana ma najpierw makietę ([[ADR/0065-pixel-ui-kit-i-ramki-epok|ADR 0065]], skill `pixel-ui-design`). Przebieg zmian i decyzji ekran po ekranie: [[Przebudowa UI]].

**Zasady:** czcionka pikselowa z samymi wielkimi literami 3–5×6 px w linii 8 px, zapisana w skrypcie (#488), cele dotyku min. 48 dp, ekrany zamykane tapnięciem poza nimi.

**Ekrany PvP** (każdy korzysta z tego samego widoku zamku, zmienia się tylko nakładka):

| Ekran | Co robisz |
| --- | --- |
| Ustawienia obrony | widok własnego zamku w trybie edycji: przeciągasz załogę i pułapki, rysujesz strefy patroli, ustawiasz priorytety wież; zadanie oddziału wybiera się z listy jak manewr przy ataku: nazwa i opis, ptaszek przy obecnym (lub domyślnym), niedostępne z kłódką i powodem, potem dotknięcie mapy (#731) |
| Wybór celu | 3 karty przeciwników: portret władcy, imię, nazwa zamku, siła jako przedział, np. „Siła 200-250” (bot z klienta, gracz z serwera; #310, #293, [[ADR/0004-sila-celu-pvp-przedzial-z-serwera\|ADR 0004]]) |
| Zwiad | animacja zwiadowcy, potem mapa z mgłą wojny i odsłoniętym obszarem |
| Skład wyprawy | po „Planuj” na ekranie celów: lista oddziałów (bez garnizonu i zwiadu) do zaznaczenia, z prawej strony kafelka kwadrat pomocnika z listą wyboru ([[ADR/0234-pomocnicy-oddzialow\|ADR 0234]]), licznik oddziałów, ludzi i miejsc ([[ADR/0121-skala-armii-ludzie-na-miejsce\|ADR 0121]]) i żywności względem limitów, Dalej i Wróć ([[ADR/0063-gracz-wybiera-sklad-wyprawy\|ADR 0063]]); zakładki od „Fala 1” do „Fala 4” ([[ADR/0172-cztery-fale-ataku\|ADR 0172]]), bez pustej fali w środku („Fala 2 jest pusta”), na początku wypełniona tylko fala 1, a lista zaczyna się od oddziałów wybranej fali, potem wolne, licznik oddziałów fali i sumy jednostek i żywności ([[ADR/0070-fale-ataku-i-rezerwy\|ADR 0070]]) |
| Planowanie ataku | siatka ze strefami rozstawienia; karta generała w lewym górnym rogu (ramka portretu, siła, zwiad, łup); dolny panel z opisem wybranego oddziału i kafelkami oddziałów ze znacznikiem stanu rozkazu; dotknięcie oddziału otwiera listę manewrów i ich parametry (cel, trasa, start, odwrót); strzałki z grotem i numerem pokazują plan; przy kilku falach zakładki „Fala 1”–„Fala 4” nad panelem, kafelki i numery wybranej fali, strzałki od jej obozu (inne fale przygaszone), a oddział bez własnego rozkazu ma opis „Jak oddział N z fali 1” ([[ADR/0176-rozkazy-kazdej-fali\|ADR 0176]]); Atakuj wyróżniony kolorem epoki (#673) |
| Strona startu | pod kartą generała „Fale 1 i 3: <strona> ▸” (droga u dołu mapy albo strona odsłonięta zwiadem) i „Fale 2 i 4: <strona>/jak 1 i 3 ▸” (tylko strony odsłonięte zwiadem, inna niż fal 1 i 3); bez stron do wyboru i na bocie wyszarzone z notką ([[ADR/0232-strona-startu-dla-obu-grup-fal|ADR 0232]]); bez fali 2 drugi przycisk jest wyszarzony z notką ([[ADR/0171-oboz-ataku-wedlug-fali|ADR 0171]], #1145); znaczniki „Start” i „Start 2” na mapie ([[ADR/0084-wybor-strony-startu-ataku-po-zwiadzie|ADR 0084]], [[ADR/0110-pierwszy-start-bez-zwiadu-drugi-po-zwiadzie|ADR 0110]], #601, #834) |
| Bitwa | widok na żywo bez sterowania, przewijanie czasu ×2 i ×4, Pomiń za złoto: zasłona z pojedynkiem konnych rycerzy, potem wynik ([[ADR/0082-szybka-bitwa-za-zloto\|ADR 0082]]); atak i wyprawę kończy serwer, a po 10 s czekania widać zamek i okno otwiera się samo ([[ADR/0251-pomin-z-wynikiem-z-serwera\|ADR 0251]]) |
| Raport i powtórka | wynik, 3 cele jako skrzyżowane miecze (#580), łup; obrońca może obejrzeć powtórkę i od razu poprawić obronę; historia obron (okno po połączeniu z liczbą ataków, przycisk Historia, czerwona kropka nad Obroną, tarcze zamiast gwiazdek) [[ADR/0003-historia-obron-z-nickiem-i-sila-napastnika\|ADR 0003]]; wiersz z przedziałem siły obrony zamku napastnika („Obr. 200-250”, [[ADR/0004-sila-celu-pvp-przedzial-z-serwera\|ADR 0004]]) |

Powiązane: [[Widok zamku]], [[Koncept gry]]
