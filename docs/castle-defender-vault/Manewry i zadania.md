# Manewry i zadania

Nazwy budynków, jednostek i technologii według [[ADR/0117-staropolskie-nazwy-i-marka-dunholm|ADR 0117]] (#400).

Bitwą nikt nie steruje. Plan ataku i obrona składają się z zapisanych zadań, które oddziały wykonują same.

Kto idzie do ataku, wybiera gracz przed planem na ekranie Skład wyprawy, w limitach oddziałów epoki, miejsc i utrzymania; wybór zostaje w zapisie ([[ADR/0063-gracz-wybiera-sklad-wyprawy|ADR 0063]]). Skład ma najwyżej 4 fale po limit epoki oddziałów ([[ADR/0172-cztery-fale-ataku|ADR 0172]]); fale od 2. to rezerwy, które wchodzą po kolei z punktu startu (po 6 s), gdy oddział z pola zginie albo się wycofa, ([[ADR/0070-fale-ataku-i-rezerwy|ADR 0070]]). Każdy oddział rezerwy może mieć własny rozkaz, a bez niego dziedziczy rozkaz pierwszego oddziału 1. fali tego samego rodzaju (albo klasy, albo domyślny); „Start po X s” rezerwy liczy się od wejścia na pole, a Osłona, Wieża oblężnicza i start po oddziale działają tylko w tej samej fali ([[ADR/0176-rozkazy-kazdej-fali|ADR 0176]]). Po zwiadzie gracz wybiera stronę startu osobno dla fal 1 i 3 i dla fal 2 i 4 ([[ADR/0232-strona-startu-dla-obu-grup-fal|ADR 0232]]). Gdy fale 2 i 4 mają własny obóz, wchodzą z niego, a oddział bez własnego rozkazu idzie prosto na cel, bez trasy 1. fali ([[ADR/0171-oboz-ataku-wedlug-fali|ADR 0171]]).

## Manewry ataku

Kolejność celów atakującego bez rozkazu i w Szturmie frontalnym / Oskrzydleniu bez wskazanego budynku: wróg w zasięgu ciosu → baszta, w której zasięgu stoi (piechota i strzelcy, nie konnica) → wróg w polu widzenia → budynek z zakładki Gospodarka albo Wytwórcy w polu widzenia (piechota i strzelcy, [[ADR/0185-atakujacy-burzy-gospodarke-i-wytworcow|ADR 0185]]; tylko póki jednostka nie zobaczy donżonu i nie minie 98 s bitwy, [[ADR/0197-donzon-przed-gospodarka-i-polowa-bitwy|ADR 0197]], [[ADR/0240-pas-bez-zabudowy-wokol-mapy|ADR 0240]]) → marsz na donżon, a umocnienie na ścieżce burzy po drodze ([[ADR/0094-priorytety-celow-atakujacego|ADR 0094]]). Od 98 s bitwy piechota i strzelcy biją już tylko wroga w zasięgu ciosu i idą na donżon: bez baszt i bez pościgu; oddział z własnym rozkazem najpierw go kończy ([[ADR/0257-donzon-pierwszy-od-98-sekundy|ADR 0257]]).
Parametry każdego manewru: cel, trasa (0–3 punkty), start (od razu / po X s / po zadaniu innego oddziału), odwrót (np. przy 50% strat).
Pod mgłą plan nie zdradza budynków (#1323): dotknięcie każdej zakrytej kratki lądu daje punkt trasy, a koniec strzałki można przeciągnąć na dowolną zakrytą kratkę („Cel: miejsce pod mgłą”). Gdy w bitwie nic tam nie stoi, oddział wybiera cel sam.

| Manewr | Co robi oddział | Od epoki |
| --- | --- | --- |
| Szturm frontalny | idzie najkrótszą drogą na cel; bez wskazanego budynku po drodze burzy basztę, która go ostrzeliwuje (kolejność celów niżej, [[ADR/0094-priorytety-celow-atakujacego\|ADR 0094]]) | I |
| Ostrzał z dystansu | idzie na punkt postoju (na planie obszar 3×3) i ostrzeliwuje cel; linią marszu od postoju rusza tylko bez celu w zasięgu (#314); postój liczy bitwa albo gracz przeciąga go na planie (ręczny postój, [[ADR/0073-reczny-postoj-ostrzalu\|ADR 0073]]); umocnienie na drodze na postój burzy, a po upadku celu od 98 s idzie na donżon ([[ADR/0257-donzon-pierwszy-od-98-sekundy\|ADR 0257]]); na planie zasięg wybranego oddziału z postoju (#730) | I |
| Podpalenie | celuje w drewniane budowle | I |
| Oskrzydlenie | obchodzi zamek bokiem i uderza w wybrany odcinek z flanki | I |
| Szturm z drabinami | wchodzi na mur w wybranym miejscu, omija bramę (piechota; Drabiniarz jako jej pomocnik skraca wspinanie, [[ADR/0234-pomocnicy-oddzialow\|ADR 0234]]) | II |
| Taranowanie bramy | taran pod osłoną piechoty idzie na bramę; Petardier (epoka V, #1262, [[ADR/0217-petardier-petarda-na-brame\|ADR 0217]]) idzie sam i raz wysadza ją petardą | II |
| Osłona | idzie przy wskazanym oddziale tempem wolniejszego; wieże i strzelcy celujący do 2 kratek od osłony biją osłonę (piechota z A21, [[ADR/0030-manewry-i-zadania-epok-ii-iii\|ADR 0030]]; Taran z samym A6, bez A21, [[ADR/0046-inzynieria-i-artyleria-epok-i-iii\|ADR 0046]]; Kot osłania jako pomocnik bez rozkazu, [[ADR/0234-pomocnicy-oddzialow\|ADR 0234]]; Wóz wojenny z samym A25, nie przejmuje strzałów, tylko osłania 4 strzelców obok, [[ADR/0080-woz-bojowy\|ADR 0080]]) | II |
| Fałszywy atak | 15 s walki przy wskazanym odcinku ściąga Rezerwę, potem powrót na start, który liczy się jako wykonanie zadania (A11, [[ADR/0030-manewry-i-zadania-epok-ii-iii\|ADR 0030]]) | III |
| Wieża oblężnicza | piechota lekka i ciężka wskazuje oddział z Wieżą (`escort`); do 6 piechurów jedzie w środku nietrafialnych, reszta obok jak Osłona; Wieża przy murze wysadza 1 piechura na sekundę za mur, a padnięta po drodze wysadza ich do Szturmu z drabinami; fosa zalewowa ją zatrzymuje, chyba że Pontonier postawi most ([[ADR/0235-minier-i-pontonier-mina-i-most\|ADR 0235]]) (A10, TYMCZASOWE, #458, [[ADR/0049-manewry-oblezenia-epoki-iii\|ADR 0049]]) | III |
| Wybicie wyłomu | Perriera, Mangonela i Trebusz (od #626 też Kolubryna i Bombarda, [[ADR/0078-dziala-epoki-iv\|ADR 0078]], od #1089 Działo 12-funtowe, [[ADR/0184-artyleria-epoki-vi-i-bombardowanie\|ADR 0184]]) podchodzą na pełny zasięg od wskazanego odcinka wału, palisady, Pomostu albo bramy i biją tylko go; upadek odcinka to wykonane zadanie, potem zwykły wybór celów (A9, #459, [[ADR/0049-manewry-oblezenia-epoki-iii\|ADR 0049]]) | III |
| Podkop | Górnik kopie pod wskazanym odcinkiem wału, palisady albo Pomostu (bez bramy); po 60 górniko-sekundach odcinek wali się w wyłom; Saper (epoka V, #1261, [[ADR/0214-saper-podkop-bastionu-i-pulapki\|ADR 0214]]) kopie 2× szybciej i jako jedyny podkopie Bastion, po 60 sapero-sekundach; Minier (epoka VI, #1090, [[ADR/0235-minier-i-pontonier-mina-i-most\|ADR 0235]]) wysadza minę 2000 obrażeń pod wskazanym murem, Bastionem albo Kazamatą i ginie (A30, TYMCZASOWE, #460, [[ADR/0049-manewry-oblezenia-epoki-iii\|ADR 0049]]) | III |
| Na machiny | konnica bije najbliższy oddział machin obrońcy (bez Wieży oblężniczej), a bez nich najbliższego obrońcę, do którego dojedzie; budynków nie burzy, bez celu walczy jak Szturm frontalny (A64, #692, [[ADR/0087-konnica-na-machiny\|ADR 0087]]) | II |
| Bombardowanie | tylko Haubica: staje na pełny zasięg od wskazanego budynku za murami i bije go, aż padnie, potem najbliższy następny; cel jest obowiązkowy, a donżonu nie można wskazać (A18, TYMCZASOWE, #1089, [[ADR/0184-artyleria-epoki-vi-i-bombardowanie\|ADR 0184]]) | VI |

Technologia U9 Musztra (epoka V) przyspiesza o 15% marsz oddziałów ataku i ich pracę (kopanie Podkopu, wspinaczkę po drabinie, wysiadanie z Wieży oblężniczej) przy każdym manewrze ([[ADR/0219-musztra-marsz-i-praca-w-manewrach|ADR 0219]]).

Pomocnicy (Dobosz, Drabiniarz, Cyrulik, Cieśla, Kopacz, Kot, Pontonier) nie mają manewru: idą przy swoim oddziale ([[ADR/0234-pomocnicy-oddzialow|ADR 0234]]).

## Zadania obrony

Zadania obrony dostają tylko oddziały, które bronią zamku. Zwiad, Wóz, Kopacz, Żagwiarz, Taran, Kot, artyleria i Wieża oblężnicza nie są na ekranie Obrona i nie stają do bitwy obronnej ([[ADR/0061-jednostki-specjalne-tylko-we-wlasciwym-kontekscie|ADR 0061]]).

| Zadanie | Co robi załoga | Od epoki |
| --- | --- | --- |
| Obrona odcinka | trzyma wskazany fragment muru | I |
| Obrona murów | strzelcy na wale, palisadzie, wieży albo Kopcu; piechota na wale i palisadzie bije tylko wspiętych po drabinie (#399, [[ADR/0017-obrona-murow-strzelcy-i-piechota\|ADR 0017]]) | I |
| Patrol | krąży między punktami | I |
| Priorytet celów wież | np. najpierw taran, artyleria albo najbliższy wróg | I |
| Gaszenie pożarów | robotnicy gaszą ogień wodą ze studni (piechota lekka przy Studni, do 8 kratek, −3 s ognia na sekundę na gaszącego, #35) | I |
| Wypad konnicy | gdy taran dojdzie do bramy, konnica wychodzi i atakuje; przy kilku bramach gracz wskazuje bramę na mapie, jedyną oddział bierze sam (#1205) | II |
| Na machiny | konnica stoi na kratce jak Przed murami, jedzie przez własne bramy na najbliższą machinę atakującego (bez Wieży oblężniczej), a bez machin na najbliższego atakującego; bez wrogów wraca (O30, #692, [[ADR/0087-konnica-na-machiny\|ADR 0087]]) | II |
| Rezerwa | czeka przy donżonie i idzie do najbliższego zagrożenia: wyłomu (pierwszeństwo), wroga na murze albo pod murem; potem wraca (O26, [[ADR/0030-manewry-i-zadania-epok-ii-iii\|ADR 0030]]) | III |
| Odwrót do donżonu | broni posterunku, a po pierwszym wyłomie albo wrogu wewnątrz murów wycofuje się do donżonu i broni go przed zdobyciem (O27, [[ADR/0030-manewry-i-zadania-epok-ii-iii\|ADR 0030]]) | III |
| Naprawy cieśli | Cieśla obrońcy sam, przy każdym zadaniu, naprawia najbliższą uszkodzoną palisadę albo bramę do 6 kratek od miejsca, w którym stoi, 2 HP/s ([[ADR/0046-inzynieria-i-artyleria-epok-i-iii\|ADR 0046]]) | I |
| Kontrminy | Górnik albo Saper stoi na kratce i niszczy najbliższy podkop do 5 kratek od niej w 20 górniko-sekund (Saper 2× szybciej); kopiący dostają 40 obrażeń, a odcinka nie da się już podkopać (O18, #1263, [[ADR/0220-kontrminy-zadanie-obrony\|ADR 0220]]); odcinki poza słuchem pokazuje Kasztelania ([[ADR/0226-kasztelania-zniszczenia-i-podkop\|ADR 0226]]) | V |

Technologia U4 Rogi bojowe (epoka II) przyspiesza załogę o 20% przy Rezerwie, Wypadzie konnicy, Na machiny, Odwrocie do donżonu (od chwili odwrotu) i Gaszeniu pożarów (gdy coś płonie) ([[ADR/0215-rogi-bojowe-szybsza-zaloga|ADR 0215]]).

Powiązane: [[Koncept gry]], [[Jednostki]], [[Interfejs]]
