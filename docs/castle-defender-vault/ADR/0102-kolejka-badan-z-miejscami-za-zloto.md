# ADR 0102: Kolejka badań z miejscami dokupowanymi za złoto

- **Status:** przyjęty
- **Data:** 2026-12-05
- **Issue:** #527

## Kontekst

Naraz trwa jedno badanie i nie ma kolejki czekających (`scripts/world/research.gd`, [[Drzewko technologiczne]]).
Przy grillowaniu #447 właścicielka chciała kolejkę badań z miejscami za złoto, tak jak w kolejce budowy
([[ADR/0042-miejsca-kolejki-budowy-za-zloto|ADR 0042]]). Serwer pilnuje czasu badań kredytem (`research_credit_ms`,
`private.research_head_ms`) przy jednym badaczu, a koszt liczy z opłaconych poziomów (`private.research_spend`,
`private.research_paid_level`: zbadane plus badanie w toku).

## Decyzja

- Kolejka badań jest osobna od kolejki budowy. Badanie nie zajmuje miejsca budowy i odwrotnie.
- Bez zakupu jedno badanie trwa, a 1 czeka. Gracz dokupuje za złoto najwyżej 4 kolejne miejsca czekające, po cenach
  z kolejki budowy: 100, 125, 156, 195 zł, razem 576. Pula miejsc badań jest osobna od puli budowy. Miejsca zostają
  na stałe i przepadają tylko z usunięciem konta. Liczby są TYMCZASOWE.
- Badacz jest jeden: czekające badanie startuje w chwili końca poprzedniego, także gdy gra jest zamknięta.
  Drugie badanie naraz to dalej U10 Kwatermistrzostwo (epoka V), poza tym zakresem.
- Do kolejki trafia tylko technologia, którą dałoby się teraz zacząć, gdyby badacz był wolny: wymagania są
  **już zbadane** (nie w toku ani w kolejce), epoka nie przekracza epoki zamku, stoi budynek badań gałęzi,
  kolejny poziom doktryny mieści się w limicie epoki. Ten sam kod stoi w trwającym badaniu i kolejce najwyżej raz.
  Perków władcy nie dodaje się do kolejki.
- Koszt pobiera się przy dodaniu do kolejki. Koszt doktryny liczy doktryny tej epoki w toku i w kolejce.
  Anulowanie czekającego badania zwraca koszt. U doktryny zwrot to koszt najwyższego opłaconego kroku epoki,
  a pozostałe doktryny tej epoki w kolejce dostają koszt o krok niższy. Trwającego badania nie da się anulować.
- Zapis zamku: `research.queue` (lista kodów w kolejności) i `research.extra_slots` (0–4). Serwer:
  - sprawdza kształt kolejki, limit 1 + `extra_slots` wpisów i reguły z punktu wyżej (`private.castle_research_problem`);
  - liczy opłacony poziom technologii z kolejką (`private.research_paid_level`), więc koszt kolejki wchodzi
    do bilansu zapisu jak koszt badania w toku;
  - zwrot za anulowanie liczy tylko dla kodów, które zniknęły z kolejki bez zbadania, po jednym kroku na kod,
    od najwyższego opłaconego kroku epoki. Usunięcie zbadanej technologii z zapisu nie daje zwrotu;
  - liczy cenę nowych miejsc jako wydatek złota w bilansie zapisu i odejmuje sumę cen kupionych miejsc od górnej
    granicy złota, obok miejsc kolejki budowy;
  - nie zmienia kredytu czasu: czekające badania nie biegną, a `research_need_ms` liczy czas ukończonych.

## Rozważane opcje

- **Osobna kolejka, 1 darmowe miejsce i 4 za złoto** (wybrana): decyzja właścicielki. Gracz od razu widzi kolejkę,
  a ceny i limit są jak w budowie.
- **Wspólna kolejka z budową**: odrzucona przez właścicielkę. Badania mają nie zajmować miejsc budowy.
- **Łańcuchy w kolejce (A4 za trwającym A1)**: odrzucone przez właścicielkę. Do kolejki wchodzą tylko technologie
  z już zbadanymi wymaganiami.
- **Koszt przy starcie z kolejki**: odrzucony. Telefon mógłby nie mieć surowców w chwili startu offline, a serwer
  musiałby śledzić przyszłe wydatki.

## Konsekwencje

- Gra: nowy wydatek złota, a gracz może zaplanować badania na noc.
- Kod: `Research` ma kolejkę, `extra_slots`, `enqueue`, `cancel` i `buy_slot`. `update()` startuje kolejne badanie
  z kolejki. Ekran badań ma przyciski „Do kolejki”, „Anuluj” i „+100 zł”.
- Serwer: migracja `*_research_queue.sql` z testami pgTAP. Starsze zapisy bez pól mają pustą kolejkę i 0 miejsc.
  Migrację wgrywa się PRZED wydaniem klienta: bez niej serwer odrzuci zapis z kolejką (`bad_research`)
  albo przepuści miejsca bez opłaty.
- Dane graczy: lista kodów i jedna liczba w zapisie zamku, kasowane z kontem.

## Dotknięte notatki

- [[Drzewko technologiczne]]: kolejka badań obok jednego badacza.
- [[Ekonomia i złoto]]: wydatek „Dodatkowe miejsca kolejki badań”.
- [[Otwarte pytania]]: ustalenie z #527.
