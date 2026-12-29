class_name ShopPanel
extends Node2D
## Sklep w Targu (#408) na przyciemnionym zamku, w ramkach epoki (#673): „Targ” na wstędze u góry, grupy ofert
## jedna pod drugą, każda jako rząd do 3 kart w ramce epoki z nazwą grupy na wstędze (jedna oferta zajmuje cały rząd,
## dwie po połowie; nazwa oferty, ikona
## surowca, ilość i Odbierz jako główny przycisk w kolorze proporców). Po odbiorze karta odlicza odnowienie („2 h 15 min”), a gdy według telefonu surowiec
## nie zmieści się w magazynie, przycisk jest wyszarzony z napisem „Magazyn pełny” (rozstrzyga i tak serwer).
## Pakiet (#577) ma na wąskiej karcie w rogu ikonę wozu i ilości w jednym wierszu, a „Magazyn pełny”, gdy nie zmieści się choć jeden
## surowiec. Skrócenie budowy ma ikonę klepsydry, a bez zlecenia w toku przycisk „Brak budowy”.
## Reklamy z nagrodą (#33, ADR 0074) to grupy nad zwykłymi ofertami (AdNet, flaga `ads`): przycisk „Obejrzyj 2/6”
## z ikoną odtwarzania i licznikiem doby. Grupa, której limit był wyczerpany przy otwarciu Targu, schodzi pod darmowe;
## kolejność nie zmienia się do zamknięcia Targu. Reklama ma też „Limit na dziś” po wyczerpaniu limitu oferty albo
## łącznego, a przy ×2 bez surowca z panelu admina trzy przyciski wyboru surowca. Nagrodę pokazuje dopiero wynik z serwera (`ad_done`).
## Sklep działa tylko online: bez sieci albo przy błędzie pokazuje „Brak połączenia”. Grupy przewija się
## przeciągnięciem palca, po całej grupie, więc rysunek zostaje w całych pikselach.
## Generał ze sklepu (#599) ma podwójną kartę: portret po prawej, imię z funkcją, premię i przycisk „Kup 150 Zł”; generał,
## który już służy, ma przygaszone „Służy”, a oferty z epoki wyższej niż zamek sklep nie pokazuje (ADR 0052).
## Zakładki kategorii (#860) pod wstęgą „Targ”: Przypięte (pinezka), Surowce, Złoto, Czas (skrócenia budowy), Dekoracje i Generałowie. Kategorię
## liczy klient z typu oferty, a grupa z panelu admina pokazuje w zakładce tylko pasujące oferty, pod tą samą nazwą.
## Pinezka przed nazwą (w lewym górnym rogu karty, a na straganie za półką) przypina ofertę (najwyżej MAX_PINS, zapis w profilu telefonu przez `pins_changed`).
## Pierwsze otwarcie w sesji zaczyna od Przypiętych, gdy jest tam coś z katalogu, a potem Targ pamięta zakładkę.
## Wóz kupca (#268, ADR 0120) to ten sam panel w trybie `merchant`: wstęga „Wóz kupca”, bez zakładek i pinezek,
## w miejscu zakładek „Odjeżdża za 2 h”, jedna grupa ofert wozu. Oferta z ceną ma „Kup 100 Zł”, a kupiona
## w tej wizycie przygaszone „Kupione”. Oferta wozu za reklamę (ADR 0174) ma „Obejrzyj” bez licznika doby, a bez reklam
## (`ads_on`) przygaszone „Niedostępne”. Trzy oferty stoją w dwóch rzędach: pierwsza na całą szerokość, dwie pod nią
## (`merchant_rows`). Po odjeździe lista znika.
## Kosmetyka (#1069, ADR 0159, ADR 0241) w zakładce Dekoracje ma podzakładki z rodzajami, duży podgląd z ceną po lewej
## i kafelki wszystkich elementów po prawej (DecorShop): najpierw za pieniądze, niżej za złoto. Kupiony ma zamiast ceny
## „Załóż”, które otwiera ekran „Wygląd władcy” (nic nie zakłada się samo). Rodzaj bez elementów nie ma podzakładki.
## Kafelki przewija się po rzędzie; kosmetyki nie przypina się pinezką. Cena nie kupuje od razu: okienko potwierdzenia
## z nazwą i „Kupić za 250 Zł?” ma Kup i Anuluj, a dotknięcie poza okienkiem też anuluje (pod spód nic nie przechodzi).
## Jedna albo dwie oferty w rzędzie to stragany: na półce leży stos towaru, większy przy większej ofercie.
## Paczki złota za pieniądze (#894, ADR 0167) są w zakładce Złoto pod darmowymi i za reklamę, bez pinezki, z ceną z Google
## na przycisku. Przed zapłatą większe okienko podaje cenę, koniec sezonu i ile złota gracz już w nim kupił. Limit
## i blokada wyszarzają przycisk; bez konta Google przycisk prosi o logowanie (`login_requested`).
## Władcy za pieniądze (#1217) mają ostatnią zakładkę Władcy, widoczną tylko, gdy serwer ich sprzedaje: kafelki i okno
## z osadą (RulerOfferCard). Kafelek otwiera okno także przy posiadanym władcy, a płaci się dopiero przyciskiem w oknie.

signal closed
signal claim_requested(offer_id: int)
## Reklama dla oferty (#33); `resource` -1: surowiec z oferty albo bez surowca.
signal ad_requested(offer_id: int, resource: int)
## Gracz przypiął albo odpiął ofertę (#860): cała lista do zapisu w profilu.
signal pins_changed(pins: Array[int])
## „Załóż” na kupionej kosmetyce rodzaju `kind` (#1069): ekran „Wygląd władcy”.
signal look_requested(kind: String)
## Gracz zgodził się w okienku na zakup paczki za pieniądze (#894).
signal pay_requested(offer: ShopNet.Offer)
## Paczka wymaga konta Google; po logowaniu main woła `ask_pay`.
signal login_requested(offer: ShopNet.Offer)
## Komunikat o zakupie, który nie mieści się w linii stanu: main pokazuje go w całości w okienku.
signal long_text(text: String)

## CHOICE + surowiec (0..2): wybór surowca ×2 na karcie reklamy; TAB + Tab: zakładka; pin_target(pin_key): pinezka
## karty, zawsze poniżej PIN (także ujemny klucz reklamy); WEAR: „Załóż” na kupionej kosmetyce; SUB + rodzaj:
## podzakładka Dekoracji; TILE + indeks w decor_offers: kafelek kosmetyki.
## CONFIRM_*: okienko potwierdzenia zakupu (Kup, Anuluj, dotknięcie poza nim); PAY - indeks w pay_offers: paczka, kafelek
## władcy albo dekoracja za pieniądze (id z innej tabeli niż reklamy, więc nie idzie przez CARD).
enum Target { NONE = -1, CHOICE = 10, TAB = 20, WEAR = 30, CONFIRM_BUY = 40, CONFIRM_CANCEL = 41, CONFIRM_OUTSIDE = 42, SUB = 50,
		CLOSE = 100, TILE = 200, CARD = 1000, PAY = -100, PIN = -1000 }
enum CardState { READY, COOLDOWN, FULL, BUSY, NO_BUILD, LIMIT, OWNED, BOUGHT, NO_ADS, WEEK_LIMIT, SEASON_LIMIT, BLOCKED, PAYMENT }
## Zakładki Targu (#860) od lewej; w Dekoracjach jest kosmetyka (#1069), a Władcy (#1217) są tylko w czasie sprzedaży.
enum Tab { PINNED, RESOURCES, GOLD, TIME, DECOR, GENERALS, RULERS }

const TITLE := "Targ"
const CLAIM_LABEL := "Odbierz"
const CLOSE_LABEL := "Zamknij"
const NO_BUILD_LABEL := "Brak budowy"
const LIMIT_LABEL := "Limit na dziś"
const NO_ADS_LABEL := "Niedostępne"
const BUY_LABEL := "Kup %d Zł"
const OWNED_LABEL := "Służy"
const MERCHANT_TITLE := "Wóz kupca"
## Kosmetyka (#1069): cena w podglądzie, „Załóż” zamiast ceny i linia po zakupie.
const PRICE_LABEL := "%d Zł"
const CONFIRM_QUESTION := "Kupić za %d Zł?"
const CONFIRM_BUY_LABEL := "Kup"
const CONFIRM_CANCEL_LABEL := "Anuluj"
## Okienko przed reklamą skrócenia z odnowieniem (ADR 0202) albo z wozu kupca, gdy budowie zostało mniej niż daje skrócenie.
const WASTE_LEFT := "Do końca budowy: %s"
const WASTE_LOST := "Reszta skrócenia przepadnie"
## Okienko potwierdzenia: CONFIRM_SIZE na środku listy, dwa przyciski CONFIRM_BUTTON z odstępem 4 px.
const CONFIRM_SIZE := Vector2(200, 50)
const CONFIRM_BUTTON := Vector2(70, 14)
## Okienko zakupu za pieniądze (#894): trzy linie nad przyciskami.
const PAY_SIZE := Vector2(260, 60)
const PAY_QUESTION := "+%d Zł za %s"
const PAY_SEASON := "Złoto przepadnie z końcem sezonu"
const PAY_SEASON_LEFT := "Złoto przepadnie z końcem sezonu: za %s"
const PAY_USED := "Kupione w tym sezonie: %d z %d"
## Okienko zakupu dekoracji za pieniądze (#1069, ADR 0241).
const PAY_DECOR := "Kupić za %s?"
const PAY_FOREVER := "Zostaje na zawsze, w każdym zamku"
const WEEK_LIMIT_LABEL := "Limit tygodnia"
const SEASON_LIMIT_LABEL := "Limit sezonu"
const BLOCKED_LABEL := "Zablokowane"
const PAYMENT_LABEL := "W toku"
const RULER_OWNED_LABEL := "Posiadasz"
const WEAR_LABEL := "Załóż"
const BOUGHT_STATUS := "Kupiono:"
const BOUGHT_LABEL := "Kupione"
## Oferta wozu za reklamę (ADR 0174) po nagrodzie w tej wizycie.
const TAKEN_LABEL := "Odebrane"
const LEAVES := "Odjeżdża za %s"
const LEFT := "Wóz kupca odjechał"
## Ikona Kolejki w PixelIcons.MENU (klepsydra) na karcie skrócenia budowy.
const HOURGLASS_ICON := 4
const LOADING := "Wczytywanie ofert..."
const EMPTY := "Brak ofert, zajrzyj później"
## Napisy zakładek w kolejności Tab; Przypięte ma zamiast napisu pinezkę.
const TAB_LABELS: Array[String] = ["", "Surowce", "Złoto", "Czas", "Dekoracje", "Generałowie", "Władcy"]
const EMPTY_TAB := "Brak ofert w tej kategorii"
const EMPTY_PINNED := "Przypnij ofertę pinezką na karcie"
const PINS_FULL := "Najwyżej %d przypiętych ofert"
const MAX_PINS := 6
## Wstęga „Targ” u góry ekranu (górna krawędź), pod nią rząd zakładek, a pod nim lista (górna krawędź wstęgi
## pierwszej grupy, z miejscem na wysuniętą w dół aktywną zakładkę).
const TITLE_Y := 2
const TAB_Y := TITLE_Y + PixelUi.RIBBON_H + 1
const TAB_H := 14
const TAB_GAP := 2
const PIN_TAB_W := 16
const LIST_TOP := TAB_Y + TAB_H + PixelUi.TAB_JOIN
## Rząd kart grupy: wstęga z nazwą wystaje PixelUi.RIBBON_RISE px nad karty, między grupami GROUP_GAP px.
const CARD_H := 38
const GROUP_GAP := 3
const GROUP_H := PixelUi.RIBBON_RISE + CARD_H + GROUP_GAP
const CARD_W := 94
const CARD_GAP := 4
## Podwójna karta generała ze sklepu (#599); węższa nigdy nie jest.
const GENERAL_W := 2 * CARD_W + CARD_GAP
## Treść karty: od ramki PixelUi.PANEL_BORDER i 1 px światła; nazwa pod wstęgą grupy, ilość pod nazwą.
const CARD_PAD := PixelUi.PANEL_BORDER + 1
const CARD_TEXT_W := CARD_W - 2 * CARD_PAD
const NAME_Y := 7
## Pinezka (#860) przed nazwą oferty: ikona PixelIcons.PIN_SIZE i 2 px odstępu; cel dotyku 12×12 wokół niej.
const PIN_W := PixelIcons.PIN_SIZE + 2
const PIN_HIT := 12
const AMOUNT_Y := 15
## Stragan (szeroka karta, jedna albo dwie w rzędzie): półka z towarem po lewej. Karta na cały rząd (od STALL_FULL_W)
## ma szerszą półkę, tekst na środku wysokości i przycisk z prawej zamiast pod tekstem. Półka na karcie na pół rzędu
## mieści dwie ikony obok siebie, żeby „Przyspieszenie budowy” i pakiet z czterech surowców zmieściły się w wierszu.
const STALL_FULL_W := 200
const SHELF_W := 23
const SHELF_FULL_W := 62
const SHELF_GAP := 3
const STALL_BUTTON := Vector2(92, 16)
const STALL_NAME_Y := 11
## Stos na półce: ikony co PILE_STEP.x px, rzędy co PILE_STEP.y px (trzeci rząd kończy się pod wstęgą grupy), najwyżej
## PILE_MAX sztuk: piramida 3 + 2 + 1, a na wąskiej półce 2 + 2 + 2.
const PILE_STEP := Vector2i(11, 7)
const PILE_MAX := 6
## Progi, od których stos rośnie o sztukę: surowce i złoto.
const PILE_STEPS: Array[int] = [50, 100, 200, 500, 1000]
const PILE_GOLD_STEPS: Array[int] = [10, 25, 50, 150, 400]
## Ikona towaru na półce dla surowca (EconomyConfig.Res, klucz PixelIcons.SHOP_ICON_KEYS).
const PILE_KEYS: Array[String] = ["log", "stone_block", "grain_sack", "coins"]
## Rodzaje ofert z klepsydrą na karcie: skrócenie budowy i ×2 (szerzej niż zakładka Czas).
const HOURGLASS_KINDS: Array[int] = [ShopNet.Kind.BUILD, ShopNet.Kind.BUILD_PERCENT, ShopNet.Kind.BOOST]
## Przycisk na karcie: 86×12 px, ponad minimum 12×12 z CLAUDE.md.
const BUTTON_H := 12
const CLOSE_SIZE := Vector2(76, 14)
## Przeciągnięcie o tyle pikseli przewija o jedną grupę.
const DRAG_STEP := 22

var economy: Economy
## Generałowie zamku i jego epoka (#599): generał ze sklepu, który już służy, i oferty z wyższej epoki.
var generals: Generals
var castle_age := 0
## Wygląd gracza do podglądu kosmetyki (#1069): władca i zestaw na pokazie (-1: bez).
var ruler := Rulers.DEFAULT
var look_set := PortraitSets.NONE
var look_variant := 0
## Kolejka budowy zamku: skrócenie budowy działa tylko przy zleceniu w toku.
var queue: BuildQueue
var groups: Array[ShopNet.Group] = []
## Aktywna zakładka (Tab); zostaje między otwarciami w tej samej sesji gry.
var tab: int = Tab.RESOURCES
## Przypięte oferty (klucze pin_key), z profilu telefonu (main).
var pins: Array[int] = []
## Czy zakładka jest już wybrana w tej sesji (pierwszy katalog albo dotknięcie zakładki).
var _tab_chosen := false
## Oferty za reklamę (#33) pod zwykłymi; null: reklamy niewidoczne (flaga `ads`, brak wtyczki albo sieci).
var ads: AdNet.Catalog
## Paczki za pieniądze (#894); null: niewidoczne. `google_linked`: konto Google, `paying`: klucz (Offer.pay_key) kupowany teraz
## albo czekający na logowanie Google (karta czeka, drugie dotknięcie nic nie robi).
var paid: BillingNet.Catalog
var google_linked := false
var paying := ""
## Sezon do ostrzeżenia w okienku zakupu; null: nieznany.
var season: SeasonState
## Paczka czekająca na zgodę gracza w okienku.
var confirm_pay: ShopNet.Offer
## Karta ×2, na której gracz wybiera surowiec (0: żadna).
var choosing_offer := 0
var loading := false
var offline := false
## Tryb wozu kupca (#268): oferty wozu zamiast Targu, do odjazdu `leaves_at_ms` (zegar `_now_ms`).
var merchant := false
## Czy gra pokazuje teraz reklamy (main: flaga `ads` i wtyczka): oferty wozu za reklamę.
var ads_on := false
var leaves_at_ms := 0
## Oferty za reklamę wyczerpane przy otwarciu Targu (id): ich grupy stoją pod darmowymi. Ustala je pierwszy katalog
## po otwarciu, żeby karty nie zmieniały miejsca po obejrzeniu ostatniej reklamy.
var _spent_ads: Array[int] = []
var _ads_ordered := false
## Linia pod listą: wynik ostatniego odbioru albo błąd.
var status := ""
## Oferta, której odbiór czeka na serwer (0: żadna).
var pending_offer := 0
## Pierwsza widoczna grupa.
var first := 0
var _pressed: int = Target.NONE
## Podzakładka Dekoracji (jak DecorShop.KINDS) i wybrany element na podzakładkę (DecorShop.item_key).
var sub := 0
var _chosen: Dictionary[int, String] = {}
## Część obrazków kafelków powstanie w następnej klatce (DecorShop.draw_tiles).
var _tiles_waiting := false
## Kosmetyka czekająca na potwierdzenie zakupu (id oferty; 0: okienko zamknięte).
var confirm_offer := 0
var _drag := 0.0
var _dragged := false
var _tick_left := 0.0
## Osada w oknie władcy (#1217); powstaje przy pierwszym otwarciu okna.
var _scene: RulerScene


func open(castle_economy: Economy, castle_queue: BuildQueue = null) -> void:
	economy = castle_economy
	queue = castle_queue
	groups = []
	confirm_offer = 0
	confirm_pay = null
	paying = ""
	paid = null
	_leave_empty_rulers()
	ads = null
	_spent_ads = []
	_ads_ordered = false
	choosing_offer = 0
	loading = true
	offline = false
	status = ""
	pending_offer = 0
	first = 0
	merchant = false
	leaves_at_ms = 0
	visible = true
	_pressed = Target.NONE
	queue_redraw()


## Otwiera panel jako wóz kupca (#268): oferty przyjdą w set_merchant.
func open_merchant(castle_economy: Economy, castle_queue: BuildQueue = null) -> void:
	open(castle_economy, castle_queue)
	merchant = true


func close() -> void:
	visible = false
	closed.emit()


## Katalog z serwera (`shop_loaded`); `ok` = false: brak połączenia.
func set_groups(loaded: Array[ShopNet.Group], ok: bool) -> void:
	loading = false
	offline = not ok
	groups = for_age(loaded, castle_age)
	if ok and not _tab_chosen:
		tab = start_tab(groups, pins)
		_tab_chosen = true
	first = clampi(first, 0, _max_first())
	queue_redraw()


## Katalog wozu z serwera (`merchant_loaded`); null: wozu nie ma (odjechał), `ok` = false: brak połączenia.
func set_merchant(visit: ShopNet.Visit, ok: bool) -> void:
	if not merchant:
		return
	loading = false
	offline = not ok
	groups = []
	leaves_at_ms = 0
	if visit != null:
		visit.group.offers = ads_first(visit.group.offers)
		groups = for_age([visit.group] as Array[ShopNet.Group], castle_age)
		leaves_at_ms = visit.leaves_at_ms
	first = 0
	queue_redraw()


## Oferty w kolejności serwera, najpierw te za reklamę (wóz kupca).
static func ads_first(offers: Array[ShopNet.Offer]) -> Array[ShopNet.Offer]:
	var out := offers.filter(func(o: ShopNet.Offer) -> bool: return o.ad)
	out.append_array(offers.filter(func(o: ShopNet.Offer) -> bool: return not o.ad))
	return out


## Oferty za reklamę z serwera (#33); null albo `ok` = false chowa sekcję reklam.
func set_ads(catalog: AdNet.Catalog, ok: bool) -> void:
	ads = catalog if ok else null
	if ads != null and not _ads_ordered:
		_spent_ads = spent_ads(ads, _now_ms())
		_ads_ordered = true
	first = clampi(first, 0, _max_first())
	queue_redraw()


## Paczki za pieniądze z cenami (#894); null chowa je. Otwarte okienko zostaje tylko przy tej samej paczce i cenie.
func set_paid(catalog: BillingNet.Catalog) -> void:
	paid = catalog
	if confirm_pay != null:
		var o := paid.find(confirm_pay.pay_key()) if paid != null else null
		confirm_pay = o if o != null and o.price_text == confirm_pay.price_text and o.amount == confirm_pay.amount else null
	_leave_empty_rulers()
	first = clampi(first, 0, _max_first())
	queue_redraw()


## Czy Targ pokazuje zakładkę Władcy: serwer sprzedaje władcę i jest jego cena.
func rulers_on_sale() -> bool:
	return not merchant and paid != null and not paid.rulers().is_empty()


## Zakładka Władcy zniknęła z katalogiem: Targ wraca do Surowców.
func _leave_empty_rulers() -> void:
	if tab == Tab.RULERS and not rulers_on_sale():
		tab = Tab.RESOURCES


## Okienko zakupu o kluczu `key` (Offer.pay_key; dotknięcie ceny albo powrót z logowania); bez niej albo przy limicie nic.
func ask_pay(key: String) -> void:
	var o := paid.find(key) if paid != null else null
	if o == null or o.price_text.is_empty() or pay_state(o) != CardState.READY:
		return
	confirm_pay = o
	status = ""
	queue_redraw()


## Wynik zakupu (BillingNet.TEXT) albo logowania z Targu: karta już nie czeka. Wóz kupca go nie pokazuje.
func pay_done(text: String) -> void:
	paying = ""
	if not merchant:
		_tell(text)
	queue_redraw()


## Krótki tekst w linii stanu, dłuższy w okienku (long_text).
func _tell(text: String) -> void:
	var fits := PixelFont.text_width(text) <= status_width(_view())
	status = text if fits else ""
	if not fits:
		long_text.emit(text)


## Miejsce na linię stanu na lewo od Zamknij.
static func status_width(view: Vector2) -> int:
	return int(close_rect(view).position.x) - 8


## Wszystkie grupy: reklamy, pod nimi zwykłe, a na końcu paczki za pieniądze.
func all_groups() -> Array[ShopNet.Group]:
	var out: Array[ShopNet.Group] = []
	if ads != null:
		out.append_array(ads.groups)
	out.append_array(groups)
	if paid != null:
		out.append_array(paid.priced_groups())
	return out


## Wszystko za pieniądze po kolei: paczki, władcy i dekoracje (cel dotyku PAY - indeks).
func pay_offers() -> Array[ShopNet.Offer]:
	var out: Array[ShopNet.Offer] = []
	if paid != null:
		for g in paid.groups:
			out.append_array(g.offers)
		out.append_array(paid.decorations)
	return out


## Grupy na liście aktywnej zakładki; wóz kupca bez zakładek, a po odjeździe pusty.
func shown_groups() -> Array[ShopNet.Group]:
	if merchant:
		if departed(_now_ms()):
			return []
		return merchant_rows(groups)
	return spent_below(tab_groups(all_groups(), tab, pins), _spent_ads)


## Rzędy wozu kupca: przy trzech ofertach pierwsza sama w rzędzie, a dwie następne pod nią, w rzędzie bez nazwy (bez wstęgi).
static func merchant_rows(list: Array[ShopNet.Group]) -> Array[ShopNet.Group]:
	var out: Array[ShopNet.Group] = []
	for g in list:
		if g.offers.size() < ShopNet.MAX_OFFERS:
			out.append(g)
			continue
		var top := ShopNet.Group.new()
		top.id = g.id
		top.name = g.name
		top.icon = g.icon
		top.offers = g.offers.slice(0, 1)
		var below := ShopNet.Group.new()
		below.id = g.id
		below.offers = g.offers.slice(1)
		out.append(top)
		out.append(below)
	return out


## Id ofert Targu za reklamę bez wolnego limitu doby (oferty albo łącznego) albo w trakcie odnowienia. Katalog z poprzedniej doby niczego nie
## wyczerpuje: liczniki ruszyły od zera, a nowy katalog jest w drodze.
static func spent_ads(catalog: AdNet.Catalog, now_ms: int) -> Array[int]:
	var out: Array[int] = []
	if catalog.day_ends_ms > 0 and now_ms >= catalog.day_ends_ms:
		return out
	for g in catalog.groups:
		for o in g.offers:
			if catalog.total_used_up() or o.used_today >= o.daily_limit or o.ready_at_ms > now_ms:
				out.append(o.id)
	return out


## Przenosi grupy, w których każda oferta jest reklamą ze `spent`, pod darmowe, ale nad paczki za pieniądze.
static func spent_below(list: Array[ShopNet.Group], spent: Array[int]) -> Array[ShopNet.Group]:
	var out: Array[ShopNet.Group] = []
	var below: Array[ShopNet.Group] = []
	var paid_from := 0
	for g in list:
		if g.offers.all(func(o: ShopNet.Offer) -> bool: return o.ad and spent.has(o.id)):
			below.append(g)
			continue
		out.append(g)
		if g.offers[0].product.is_empty():
			paid_from = out.size()
	return out.slice(0, paid_from) + below + out.slice(paid_from)


## Czy wóz kupca już odjechał (albo nie przyjechał) według zegara `now_ms`.
func departed(now_ms: int) -> bool:
	return merchant and now_ms >= leaves_at_ms


## Napis pustej listy: cały katalog pusty, pusta zakładka Przypięte albo pusta kategoria.
func empty_text() -> String:
	if merchant:
		return Lang.t(LEFT)
	if all_groups().is_empty() and shown_subs().is_empty():
		return Lang.t(EMPTY)
	return Lang.t(EMPTY_PINNED) if tab == Tab.PINNED else Lang.t(EMPTY_TAB)


## Zakładka oferty (#860) z jej typu: władca, generał ze sklepu, kosmetyka w Dekoracjach, złoto, skrócenie budowy
## w Czasie, a reszta (surowce, pakiet, ×2) to Surowce.
static func category(o: ShopNet.Offer) -> int:
	if not o.ruler.is_empty():
		return Tab.RULERS
	if o.kind == ShopNet.Kind.GENERAL:
		return Tab.GENERALS
	if o.kind == ShopNet.Kind.COSMETIC:
		return Tab.DECOR
	if o.kind == ShopNet.Kind.BUILD or o.kind == ShopNet.Kind.BUILD_PERCENT:
		return Tab.TIME
	if o.kind == ShopNet.Kind.RESOURCE and o.resource == EconomyConfig.Res.GOLD:
		return Tab.GOLD
	return Tab.RESOURCES


## Klucz pinezki: id oferty sklepu, a oferty za reklamę z ujemnym id (osobna tabela, id mogą się powtarzać).
static func pin_key(o: ShopNet.Offer) -> int:
	return -o.id if o.ad else o.id


## Cel dotyku pinezki dla klucza `key` (pin_key): PIN - 2·id dla oferty sklepu, PIN - 2·id - 1 dla reklamy, więc
## każdy klucz daje cel poniżej PIN i nie miesza się z CARD ani z innymi celami.
static func pin_target(key: int) -> int:
	return Target.PIN - (2 * key if key > 0 else -2 * key + 1)


## Klucz pinezki z celu dotyku (odwrotność pin_target).
static func pin_from_target(t: int) -> int:
	var n := Target.PIN - t
	return n / 2 if n % 2 == 0 else -(n - 1) / 2


## Grupy zakładki `t` w kolejności `list`: tylko pasujące oferty (Przypięte: klucze z `pins`), pusta grupa znika.
## Grupa z częścią ofert to nowa grupa z tymi samymi ofertami, więc odliczanie po odbiorze widać w każdej zakładce.
static func tab_groups(list: Array[ShopNet.Group], t: int, pin_keys: Array[int]) -> Array[ShopNet.Group]:
	var out: Array[ShopNet.Group] = []
	for g in list:
		var kept: Array[ShopNet.Offer] = []
		for o in g.offers:
			# kosmetyki (siatka Dekoracji nie ma pinezek) ani paczek za pieniądze nie przypina się
			var match_tab := pin_keys.has(pin_key(o)) and o.kind != ShopNet.Kind.COSMETIC and o.product.is_empty() if t == Tab.PINNED \
					else category(o) == t
			if match_tab:
				kept.append(o)
		if kept.size() == g.offers.size():
			out.append(g)
		elif not kept.is_empty():
			var part := ShopNet.Group.new()
			part.id = g.id
			part.name = g.name
			part.icon = g.icon
			part.offers = kept
			out.append(part)
	return out


## Zakładka przy pierwszym otwarciu: Przypięte, gdy jest tam oferta z katalogu, inaczej Surowce.
static func start_tab(list: Array[ShopNet.Group], pin_keys: Array[int]) -> int:
	return Tab.RESOURCES if tab_groups(list, Tab.PINNED, pin_keys).is_empty() else Tab.PINNED


## Serwer przyznał nagrodę za reklamę: linia pod listą pokazuje nagrodę (liczniki doby podnosi
## AdNet.Catalog.note_granted), a oferta wozu kupca jest odebrana w tej wizycie (ADR 0174).
func ad_done(offer_id: int, claim: Dictionary) -> void:
	var o := find_offer(groups, offer_id) if merchant else null
	if o != null:
		o.bought = true
	pending_offer = 0
	choosing_offer = 0
	status = Lang.t("Odebrano:") + " " + ShopNet.reward_text(claim) if not claim.is_empty() else Lang.t("Odebrano nagrodę")
	queue_redraw()


## Reklama bez nagrody (kod z AdNet.ERROR_TEXT).
func ad_failed(error: String) -> void:
	pending_offer = 0
	choosing_offer = 0
	status = AdNet.error_text(error)
	queue_redraw()


## Brak sieci przy otwarciu albo odbiorze.
func show_offline() -> void:
	loading = false
	offline = true
	pending_offer = 0
	queue_redraw()


## Serwer przyjął odbiór: karta odlicza odnowienie od `now_ms`.
func claim_done(claim: Dictionary, now_ms: int) -> void:
	pending_offer = 0
	var o := find_offer(groups, int(claim.get("offer_id", 0)))
	if o != null and o.kind == ShopNet.Kind.COSMETIC:
		# kosmetyka (#1069): raz na zawsze, karta od razu pokazuje „Kupione” i „Załóż”
		o.owned = true
		status = Lang.t(BOUGHT_STATUS) + " " + o.name
		queue_redraw()
		return
	if o != null and merchant:
		o.bought = true
	elif o != null:
		var wait := int(claim.get("wait_ms", 0))
		o.ready_at_ms = now_ms + wait if wait > 0 else 0
	status = Lang.t("Odebrano:") + " " + ShopNet.reward_text(claim)
	queue_redraw()


## Serwer odrzucił odbiór (kod z `shop_claim`).
## Kosmetyka, którą gracz już ma (`already_owned`, np. nadana przez admina), dostaje „Kupione” od razu.
func claim_failed(error: String) -> void:
	var o := find_offer(groups, pending_offer)
	pending_offer = 0
	if error == SupabaseClient.NETWORK_ERROR:
		offline = true
	status = ShopNet.error_text(error)
	if o != null and o.kind == ShopNet.Kind.COSMETIC and error == "already_owned":
		o.owned = true
		status = Lang.t(ShopNet.COSMETIC_OWNED)
	queue_redraw()


## Grupy bez generałów ze sklepu z epoki wyższej niż `age` (ADR 0052); pusta grupa znika.
static func for_age(list: Array[ShopNet.Group], age: int) -> Array[ShopNet.Group]:
	var out: Array[ShopNet.Group] = []
	for g in list:
		var kept: Array[ShopNet.Offer] = []
		for o in g.offers:
			if o.kind != ShopNet.Kind.GENERAL or Generals.KIND_AGE[o.general] <= age:
				kept.append(o)
		if not kept.is_empty():
			g.offers = kept
			out.append(g)
	return out


static func find_offer(list: Array[ShopNet.Group], offer_id: int) -> ShopNet.Offer:
	for g in list:
		for o in g.offers:
			if o.id == offer_id:
				return o
	return null


## Stan karty: czeka na serwer, odnawia się, nie zmieści się w magazynie (według telefonu; pakiet: choć jeden
## surowiec), skrócenie bez zlecenia w toku (`building` = false) albo do odbioru.
static func card_state(o: ShopNet.Offer, now_ms: int, amounts: Array[int], caps: Array[int], pending: int,
		building: bool = true, owned: bool = false) -> int:
	if pending != 0 and o.id == pending:
		return CardState.BUSY
	if o.bought:
		return CardState.BOUGHT
	if o.kind == ShopNet.Kind.GENERAL:
		# generał ze sklepu: raz, bez odnowienia; miejsce i złoto sprawdza main przed zakupem, a rozstrzyga serwer
		return CardState.OWNED if owned else CardState.READY
	if o.kind == ShopNet.Kind.COSMETIC:
		# kosmetyka (#1069): raz na zawsze; złoto sprawdza main przed zakupem, a rozstrzyga serwer
		return CardState.OWNED if o.owned else CardState.READY
	if o.ad and o.ready_at_ms > now_ms:
		# oferta za reklamę z odnowieniem (ADR 0202) czeka na powrót
		return CardState.COOLDOWN
	if o.ad:
		return ad_card_state(o, amounts, caps, building)
	if o.ready_at_ms > now_ms:
		return CardState.COOLDOWN
	if o.kind == ShopNet.Kind.BUILD:
		return CardState.READY if building else CardState.NO_BUILD
	var gains: Array[int] = o.bundle
	if o.kind == ShopNet.Kind.RESOURCE:
		gains = [0, 0, 0, 0] as Array[int]
		gains[clampi(o.resource, 0, 3)] = o.amount
	for res in gains.size():
		if gains[res] > 0 and EconomyConfig.is_capped(res) and res < amounts.size() and res < caps.size() \
				and amounts[res] + gains[res] > caps[res]:
			return CardState.FULL
	return CardState.READY


## Stan karty reklamy (#33): limit doby oferty, skrócenie bez zlecenia w toku albo magazyn bez miejsca na żaden
## surowiec nagrody (serwer przycina ilość do miejsca, więc częściowo pełny magazyn nie blokuje reklamy). Łączny
## limit doby sprawdza `offer_state` z katalogu (AdNet.Catalog.total_used_up).
static func ad_card_state(o: ShopNet.Offer, amounts: Array[int], caps: Array[int], building: bool) -> int:
	if o.daily_limit > 0 and o.used_today >= o.daily_limit:
		return CardState.LIMIT
	match o.kind:
		ShopNet.Kind.BUILD, ShopNet.Kind.BUILD_PERCENT:
			return CardState.READY if building else CardState.NO_BUILD
		ShopNet.Kind.BOOST:
			return CardState.READY
	var gains: Array[int] = o.bundle
	if o.kind == ShopNet.Kind.RESOURCE:
		gains = [0, 0, 0, 0] as Array[int]
		gains[clampi(o.resource, 0, 3)] = o.amount
	for res in gains.size():
		if gains[res] <= 0:
			continue
		if not EconomyConfig.is_capped(res) or res >= amounts.size() or res >= caps.size() or amounts[res] < caps[res]:
			return CardState.READY
	return CardState.FULL


## Stan karty w otwartym panelu: card_state, a gotowa reklama zależy jeszcze od łącznego limitu doby (Targ) albo od
## tego, czy reklamy w ogóle działają (wóz kupca, który jest poza limitami doby).
func offer_state(o: ShopNet.Offer, now_ms: int) -> int:
	if not o.product.is_empty():
		return pay_state(o)
	var st := card_state(o, now_ms, _amounts(), _caps(), pending_offer, _building(), _owned(o))
	if not o.ad or st != CardState.READY:
		return st
	if merchant:
		return st if ads_on else CardState.NO_ADS
	return CardState.LIMIT if ads != null and ads.total_used_up() else st


## Stan paczki (#894), władcy (#1217) albo dekoracji (#1069) za pieniądze według katalogu; rozstrzyga serwer, zanim gracz zapłaci.
func pay_state(o: ShopNet.Offer) -> int:
	if o.pay_key() == paying:
		return CardState.BUSY
	if o.owned:
		return CardState.OWNED
	if paid.blocked:
		return CardState.BLOCKED
	if o.kind == ShopNet.Kind.COSMETIC:
		return CardState.PAYMENT if o.payment_pending else CardState.READY
	if o.weekly_used >= o.weekly_limit:
		return CardState.WEEK_LIMIT
	return CardState.SEASON_LIMIT if paid.season_used + o.amount > paid.season_limit else CardState.READY


## Oferta dla pieczęci reklamy na zamku (#33, ADR 0128): pierwsza oferta pieczęci (`seal`) w kolejności katalogu,
## którą da się odebrać bez wyboru (ad_card_state READY, bez ×2 z surowcem do wyboru). Oferty Targu i łączny limit
## doby jej nie dotyczą; null: nic na dziś albo brak katalogu.
static func quick_ad_offer(catalog: AdNet.Catalog, amounts: Array[int], caps: Array[int], building: bool) -> ShopNet.Offer:
	if catalog == null:
		return null
	for o in catalog.seal_offers:
		if o.kind == ShopNet.Kind.BOOST and o.resource < 0:
			continue
		if ad_card_state(o, amounts, caps, building) == CardState.READY:
			return o
	return null


## Napis przycisku karty w danym stanie.
static func button_label(state: int, o: ShopNet.Offer, now_ms: int) -> String:
	if o.ad and state == CardState.READY:
		if o.daily_limit == 0 or o.cooldown_minutes > 0:
			return Lang.t(AdNet.WATCH_LABEL)
		return "%s %d/%d" % [Lang.t(AdNet.WATCH_LABEL), o.used_today, o.daily_limit]
	if not o.product.is_empty() and state == CardState.READY:
		return o.price_text
	if o.price_gold > 0 and state == CardState.READY:
		return Lang.t(BUY_LABEL) % o.price_gold
	match state:
		CardState.LIMIT:
			return Lang.t(LIMIT_LABEL)
		CardState.WEEK_LIMIT:
			return Lang.t(WEEK_LIMIT_LABEL)
		CardState.SEASON_LIMIT:
			return Lang.t(SEASON_LIMIT_LABEL)
		CardState.BLOCKED:
			return Lang.t(BLOCKED_LABEL)
		CardState.PAYMENT:
			return Lang.t(PAYMENT_LABEL)
		CardState.NO_ADS:
			return Lang.t(NO_ADS_LABEL)
		CardState.COOLDOWN:
			return ShopNet.countdown(o.ready_at_ms - now_ms)
		CardState.FULL:
			return Lang.t(ShopNet.STORAGE_FULL)
		CardState.BUSY:
			return "..."
		CardState.NO_BUILD:
			return Lang.t(NO_BUILD_LABEL)
		CardState.OWNED:
			return Lang.t(OWNED_LABEL if o.ruler.is_empty() else RULER_OWNED_LABEL)
		CardState.BOUGHT:
			return Lang.t(TAKEN_LABEL if o.ad else BOUGHT_LABEL)
	return Lang.t(CLAIM_LABEL)


# --- Układ --------------------------------------------------------------------------------------

static func list_bottom(view: Vector2) -> float:
	return close_rect(view).position.y - 2


static func close_rect(view: Vector2) -> Rect2:
	var bottom := Hud.backdrop_rect(view).end.y
	return Rect2(Vector2(floorf((view.x - CLOSE_SIZE.x) / 2.0), bottom - CLOSE_SIZE.y - 2), CLOSE_SIZE)


## Ile grup mieści się w liście naraz (co najmniej 1); ostatnia grupa nie potrzebuje odstępu pod sobą.
static func visible_groups(view_h: float) -> int:
	var v := Vector2(320, view_h)
	return maxi(1, int((list_bottom(v) - LIST_TOP + GROUP_GAP) / GROUP_H))


## Najdalsza pierwsza grupa przy `count` grupach.
static func max_first(count: int, view_h: float) -> int:
	return maxi(0, count - visible_groups(view_h))


static func cards_left(view: Vector2) -> float:
	return floorf((view.x - row_width()) / 2.0)


static func row_width() -> float:
	return ShopNet.MAX_OFFERS * CARD_W + (ShopNet.MAX_OFFERS - 1) * CARD_GAP


## Rząd kart `row`-tej widocznej grupy (bez wstęgi nad nim).
static func row_rect(view: Vector2, row: int) -> Rect2:
	return Rect2(Vector2(cards_left(view), LIST_TOP + row * GROUP_H + PixelUi.RIBBON_RISE), Vector2(row_width(), CARD_H))


## Karta od miejsca `slot_index` (0..2) w `row`-tej widocznej grupie, na `slots` miejsc.
static func card_rect(view: Vector2, row: int, slot_index: int, slots: int = 1) -> Rect2:
	var r := row_rect(view, row)
	return Rect2(r.position + Vector2(slot_index * (CARD_W + CARD_GAP), 0),
			Vector2(slots * CARD_W + (slots - 1) * CARD_GAP, CARD_H))


## Ile miejsc w rzędzie zajmuje karta: generał ze sklepu (#599) dwa, żeby zmieścić portret i całą premię.
static func offer_slots(o: ShopNet.Offer) -> int:
	return 2 if o.kind == ShopNet.Kind.GENERAL else 1


## Karty ofert grupy po kolei, razem na całą szerokość rzędu: sama karta bierze cały rząd, dwie zwykłe po połowie,
## a pełny rząd ma miejsca po CARD_W. Oferta, która nie mieści się już w rzędzie (ShopNet.MAX_OFFERS miejsc), dostaje
## pusty prostokąt i nie jest rysowana.
static func offer_rects(view: Vector2, row: int, offers: Array[ShopNet.Offer]) -> Array[Rect2]:
	var slots: Array[int] = []
	var used := 0
	var cards := 0
	for o in offers:
		var n := offer_slots(o) if used + offer_slots(o) <= ShopNet.MAX_OFFERS else 0
		slots.append(n)
		used += n
		cards += signi(n)
	var full := row_rect(view, row)
	var wide := floorf((full.size.x - (cards - 1) * CARD_GAP) / maxi(1, cards))
	var out: Array[Rect2] = []
	var slot := 0
	var card := 0
	for n in slots:
		if n == 0:
			out.append(Rect2())
		elif used == ShopNet.MAX_OFFERS:
			out.append(card_rect(view, row, slot, n))
		else:
			out.append(Rect2(full.position + Vector2(card * (wide + CARD_GAP), 0), Vector2(wide, CARD_H)))
		slot += n
		card += signi(n)
	return out


## Przycisk karty: w całej szerokości jej treści, a u generała (`general`) obok portretu, od szerokości przycisku
## zwykłej karty na podwójnej karcie i szerszy o tyle, o ile karta jest rozciągnięta.
static func button_rect(card: Rect2, general: bool = false) -> Rect2:
	if not general and is_stall(card):
		if card.size.x >= STALL_FULL_W:
			return Rect2(card.end.x - CARD_PAD - STALL_BUTTON.x, card.position.y + floorf((CARD_H - STALL_BUTTON.y) / 2.0),
					STALL_BUTTON.x, STALL_BUTTON.y)
		var left := stall_text_rect(card).position.x
		return Rect2(left, card.position.y + CARD_H - CARD_PAD - BUTTON_H + 1, card.end.x - CARD_PAD - left, BUTTON_H)
	var w := CARD_TEXT_W + card.size.x - (GENERAL_W if general else CARD_W)
	return Rect2(card.position + Vector2(CARD_PAD, CARD_H - CARD_PAD - BUTTON_H + 1), Vector2(w, BUTTON_H))


## Czy karta zwykłej oferty jest straganem: szersza niż jedno miejsce w rzędzie. Generał ma swój układ.
static func is_stall(card: Rect2) -> bool:
	return card.size.x > CARD_W


## Półka z towarem po lewej stronie straganu.
static func shelf_rect(card: Rect2) -> Rect2:
	return Rect2(card.position + Vector2(CARD_PAD, CARD_PAD),
			Vector2(SHELF_FULL_W if card.size.x >= STALL_FULL_W else SHELF_W, CARD_H - 2 * CARD_PAD))


## Nazwa i ilość na straganie: obok półki, do ramki albo do przycisku z prawej.
static func stall_text_rect(card: Rect2) -> Rect2:
	var full := card.size.x >= STALL_FULL_W
	var left := shelf_rect(card).end.x + SHELF_GAP
	var right := card.end.x - CARD_PAD - (STALL_BUTTON.x + SHELF_GAP if full else 0.0)
	return Rect2(left, card.position.y + (STALL_NAME_Y if full else NAME_Y), right - left, AMOUNT_Y - NAME_Y + PixelFont.LINE)


## Ile sztuk leży na półce przy `amount` surowca `res`: większa oferta ma większy stos.
static func pile_count(res: int, amount: int) -> int:
	var n := 1
	for step in PILE_GOLD_STEPS if res == EconomyConfig.Res.GOLD else PILE_STEPS:
		n += int(amount >= step)
	return n


## Ikony stosu (indeksy PixelIcons.SHOP_ICONS) od dołu. Ikona z panelu admina zastępuje towar, a pakiet miesza surowce.
static func pile_icons(o: ShopNet.Offer) -> Array[int]:
	var out: Array[int] = []
	match o.kind:
		ShopNet.Kind.RESOURCE:
			out.resize(pile_count(o.resource, o.amount))
			out.fill(_pile_icon(o.resource))
		ShopNet.Kind.BUNDLE:
			var kinds := o.bundle.filter(func(n: int) -> bool: return n > 0).size()
			for res in o.bundle.size():
				if o.bundle[res] > 0:
					@warning_ignore("integer_division")
					for i in mini(pile_count(res, o.bundle[res]), PILE_MAX / kinds):
						out.append(_pile_icon(res))
		ShopNet.Kind.BOOST:
			for res in ShopNet.BOOST_RESOURCES:
				out.append(_pile_icon(o.resource if o.resource >= 0 else res))
		_:
			# skrócenie budowy: materiały na budowę
			out = [_pile_icon(EconomyConfig.Res.STONE), _pile_icon(EconomyConfig.Res.STONE), _pile_icon(EconomyConfig.Res.WOOD)]
	if o.icon >= 0:
		out.fill(o.icon)
	return out


static func _pile_icon(res: int) -> int:
	return PixelIcons.shop_icon_index(PILE_KEYS[res])


## Lewe górne rogi `count` ikon 12×12 ułożonych w stos na półce `shelf`: od dolnego rzędu, każdy na środku. Każdy rząd
## piramidy jest o sztukę krótszy, ale żaden nie jest szerszy od półki.
static func pile_positions(shelf: Rect2, count: int) -> Array[Vector2]:
	@warning_ignore("integer_division")
	var fits := (int(shelf.size.x) - PixelIcons.HUD_MENU_SIZE) / PILE_STEP.x + 1
	var base := 1
	@warning_ignore("integer_division")
	while base * (base + 1) / 2 < count:
		base += 1
	var out: Array[Vector2] = []
	var y := shelf.end.y - PixelUi.SHELF_H - PixelIcons.HUD_MENU_SIZE + 1
	while out.size() < count:
		var n := mini(mini(base, fits), count - out.size())
		var w := (n - 1) * PILE_STEP.x + PixelIcons.HUD_MENU_SIZE
		var x := shelf.position.x + floorf((shelf.size.x - w) / 2.0)
		for i in n:
			out.append(Vector2(x + i * PILE_STEP.x, y))
		y -= PILE_STEP.y
		if base <= fits:
			base -= 1
	return out


## Portret generała ze sklepu (#599): prawy górny róg karty, od ramki.
static func portrait_pos(card: Rect2) -> Vector2:
	return card.position + Vector2(card.size.x - CARD_PAD - PortraitArt.SIZE, CARD_PAD)


## Szerokość tekstu karty generała (szerokiej na `card_w`, obok portretu); nazwa jest o PIN_W węższa, bo stoi za pinezką.
static func general_text_w(card_w: int = GENERAL_W) -> int:
	return card_w - 2 * CARD_PAD - PortraitArt.SIZE - 2


# --- Dekoracje (#1069) -------------------------------------------------------------------------

## Czy lista to siatka kosmetyki (zakładka Dekoracje w Targu).
func grid_mode() -> bool:
	return not merchant and tab == Tab.DECOR


## Władcy na kafelkach zakładki Władcy (#1217, #1357), wszystkie strony po kolei.
func ruler_offers() -> Array[ShopNet.Offer]:
	var out: Array[ShopNet.Offer] = []
	for g in shown_groups():
		out.append_array(g.offers)
	return out


## Władcy na widocznej stronie (`first`).
func ruler_page() -> Array[ShopNet.Offer]:
	return ruler_offers().slice(first * RulerOfferCard.PER_PAGE, (first + 1) * RulerOfferCard.PER_PAGE)


## Elementy podzakładki `s` (jak DecorShop.KINDS): za pieniądze z ceną z Google, a po nich za złoto ze wszystkich grup.
func decor_offers(s: int) -> Array[ShopNet.Offer]:
	var out: Array[ShopNet.Offer] = []
	if paid != null:
		out.append_array(paid.priced_decorations(DecorShop.KINDS[s]))
	for g in groups:
		for o in g.offers:
			if o.cosmetic_kind == DecorShop.KINDS[s]:
				out.append(o)
	return out


## Podzakładki z elementami, po kolei.
func shown_subs() -> Array[int]:
	var out: Array[int] = []
	for s in DecorShop.KINDS.size():
		if not decor_offers(s).is_empty():
			out.append(s)
	return out


## Aktywna podzakładka; gdy jej elementy zniknęły z katalogu, pierwsza z elementami.
func active_sub() -> int:
	var subs := shown_subs()
	return sub if subs.is_empty() or subs.has(sub) else subs[0]


func select_sub(s: int) -> void:
	if s != active_sub():
		first = 0
	sub = s
	queue_redraw()


## Element w podglądzie: wybrany w tej podzakładce, inaczej pierwszy; null bez elementów.
func selected_item() -> ShopNet.Offer:
	var list := decor_offers(active_sub())
	for o in list:
		if DecorShop.item_key(o) == _chosen.get(active_sub(), ""):
			return o
	return list[0] if not list.is_empty() else null


## Stan elementu w podglądzie: za pieniądze z katalogu Google, za złoto jak karta.
func decor_state(o: ShopNet.Offer) -> int:
	return pay_state(o) if o.is_decoration() else card_state(o, _now_ms(), [], [], pending_offer)


## Napis przycisku podglądu: cena, „...” w trakcie zakupu, „Załóż” po zakupie.
static func decor_label(state: int, o: ShopNet.Offer) -> String:
	if state == CardState.OWNED:
		return Lang.t(WEAR_LABEL)
	if state == CardState.READY and not o.is_decoration():
		return Lang.t(PRICE_LABEL) % o.price_gold
	return button_label(state, o, 0)


## Najdalsza pierwsza grupa albo, w siatce, pierwszy rząd, a w zakładce Władcy strona.
func _max_first() -> int:
	if tab == Tab.RULERS and not merchant:
		return maxi(0, ceili(ruler_offers().size() / float(RulerOfferCard.PER_PAGE)) - 1)
	if grid_mode():
		return DecorShop.max_first(_view(), active_sub(), decor_offers(active_sub()).size())
	return max_first(shown_groups().size(), _view().y)


## Ikona oferty z panelu admina (12×12): prawy górny róg karty, od wiersza nazwy.
static func shop_icon_pos(card: Rect2) -> Vector2:
	return card.position + Vector2(card.size.x - CARD_PAD - PixelIcons.HUD_MENU_SIZE, NAME_Y - 1)


## Szerokość nazwy oferty na wąskiej karcie między pinezką a ikoną w rogu (ikona z panelu 12×12, wóz albo
## klepsydra 7×7, przy samym surowcu bez ikony do prawej ramki).
static func name_width(o: ShopNet.Offer) -> int:
	var w := CARD_TEXT_W - PIN_W
	if o.icon >= 0:
		return w - PixelIcons.HUD_MENU_SIZE - 2
	if o.kind != ShopNet.Kind.RESOURCE:
		return w - PixelIcons.MENU_SIZE - 2
	return w


## Początek nazwy oferty od lewej krawędzi karty: za pinezką (#860).
static func name_left() -> int:
	return CARD_PAD + PIN_W


## Pinezka (#860): ikona w wierszu nazwy przy lewej ramce, a na straganie za półką; cel dotyku PIN_HIT×PIN_HIT wokół niej, nad przyciskiem.
static func pin_icon_pos(card: Rect2, general: bool = false) -> Vector2:
	var at := stall_text_rect(card).position if is_stall(card) and not general else card.position + Vector2(CARD_PAD, NAME_Y)
	return at + Vector2(0, PixelFont.icon_top(PixelIcons.PIN_SIZE))


static func pin_rect(card: Rect2, general: bool = false) -> Rect2:
	var icon := pin_icon_pos(card, general)
	return Rect2(icon + Vector2(1 - CARD_PAD, -4), Vector2(PIN_HIT, PIN_HIT))


## Zakładki (#860) w szerokości rzędu kart: wąska Przypięte z pinezką, a za nią kategorie, każda na szerokość napisu
## i równy zapas. Zakładka Władcy tylko z `rulers` (#1217).
static func tab_rects(view: Vector2, rulers: bool = false) -> Array[Rect2]:
	var out: Array[Rect2] = [Rect2(cards_left(view), TAB_Y, PIN_TAB_W, TAB_H)]
	var n := Tab.size() - (1 if rulers else 2)
	var room := int(row_width()) - PIN_TAB_W - n * TAB_GAP
	for i in range(1, n + 1):
		room -= PixelFont.text_width(Lang.t(TAB_LABELS[i]))
	for i in range(1, n + 1):
		@warning_ignore("integer_division")
		var w := PixelFont.text_width(Lang.t(TAB_LABELS[i])) + room / n
		out.append(Rect2(out[i - 1].end.x + TAB_GAP, TAB_Y, w, TAB_H))
	return out


## Wstęga „Targ”: wyśrodkowana u góry ekranu.
static func title_owner(view: Vector2) -> Rect2:
	return Rect2(0, TITLE_Y + PixelUi.RIBBON_RISE, view.x, 0)


## Strzałki przewijania: w górę obok wstęgi „Targ”, w dół obok Zamknij, przy prawym brzegu kart.
static func arrow_up_rect(view: Vector2) -> Rect2:
	return Rect2(Vector2(cards_left(view) + row_width() - 12, TITLE_Y), Vector2(12, PixelUi.RIBBON_H))


static func arrow_down_rect(view: Vector2) -> Rect2:
	var c := close_rect(view)
	return Rect2(Vector2(cards_left(view) + row_width() - 12, c.position.y + 1), Vector2(12, 12))


## Trzy przyciski wyboru surowca ×2 (drewno, kamień, żywność) w szerokości przycisku karty, z odstępem
## 1 px; na zwykłej karcie 28×12.
static func choice_rect(card: Rect2, res: int) -> Rect2:
	var b := button_rect(card)
	var w := floorf((b.size.x - (ShopNet.BOOST_RESOURCES - 1)) / ShopNet.BOOST_RESOURCES)
	return Rect2(b.position + Vector2(res * (w + 1), 0), Vector2(w, b.size.y))


## Cel dotyku: przycisk karty (CARD + id oferty), wybór surowca ×2 (CHOICE + surowiec) albo Zamknij.
func target_at(p: Vector2, view: Vector2) -> int:
	if confirm_pay != null and not confirm_pay.ruler.is_empty():
		if RulerOfferCard.buy_rect(view).has_point(p):
			return Target.CONFIRM_BUY
		if RulerOfferCard.cancel_rect(view).has_point(p):
			return Target.CONFIRM_CANCEL
		return Target.NONE if RulerOfferCard.window_rect(view).has_point(p) else Target.CONFIRM_OUTSIDE
	if confirm_offer != 0 or confirm_pay != null:
		var box := _confirm_size()
		if confirm_buy_rect(view, box).has_point(p):
			return Target.CONFIRM_BUY
		return Target.CONFIRM_CANCEL if confirm_cancel_rect(view, box).has_point(p) else Target.CONFIRM_OUTSIDE
	if close_rect(view).has_point(p):
		return Target.CLOSE
	if loading or offline:
		return Target.NONE
	if not merchant:
		var tabs := tab_rects(view, rulers_on_sale())
		for i in tabs.size():
			if tabs[i].has_point(p):
				return Target.TAB + i
		if tab == Tab.RULERS:
			return _ruler_target(p, view)
	if grid_mode():
		return _grid_target(p, view)
	var list := shown_groups()
	var shown := visible_groups(view.y)
	for row in shown:
		var gi := first + row
		if gi >= list.size():
			break
		var g := list[gi]
		var rects := offer_rects(view, row, g.offers)
		for i in g.offers.size():
			var card := rects[i]
			if card.size.x <= 0:
				continue
			if not g.offers[i].product.is_empty():
				if button_rect(card).has_point(p):
					return Target.PAY - pay_offers().find(g.offers[i])
				continue
			if not merchant and pin_rect(card, g.offers[i].kind == ShopNet.Kind.GENERAL).has_point(p):
				return pin_target(pin_key(g.offers[i]))
			if g.offers[i].id == choosing_offer:
				for res in ShopNet.BOOST_RESOURCES:
					if choice_rect(card, res).has_point(p):
						return Target.CHOICE + res
				continue
			if button_rect(card, g.offers[i].kind == ShopNet.Kind.GENERAL).has_point(p):
				return Target.CARD + g.offers[i].id
	return Target.NONE


## Cel w zakładce Władcy: cały kafelek.
func _ruler_target(p: Vector2, view: Vector2) -> int:
	var list := ruler_page()
	for i in list.size():
		if RulerOfferCard.tile_rect(view, i, list.size()).has_point(p):
			return Target.PAY - pay_offers().find(list[i])
	return Target.NONE


## Cel w Dekoracjach: podzakładka, przycisk podglądu (CARD + id, PAY - indeks albo WEAR po zakupie) albo kafelek.
func _grid_target(p: Vector2, view: Vector2) -> int:
	var subs := shown_subs()
	for i in subs.size():
		if DecorShop.sub_rect(view, i, subs.size()).has_point(p):
			return Target.SUB + subs[i]
	var o := selected_item()
	if o == null:
		return Target.NONE
	if DecorShop.button_rect(view).has_point(p):
		return _decor_button(o)
	var s := active_sub()
	var start := first * DecorShop.cols(view, s)
	for i in range(start, mini(decor_offers(s).size(), start + DecorShop.rows(view, s) * DecorShop.cols(view, s))):
		if DecorShop.tile_rect(view, s, i - start).has_point(p):
			return Target.TILE + i
	return Target.NONE


## Cel przycisku podglądu elementu `o`.
func _decor_button(o: ShopNet.Offer) -> int:
	if o.owned:
		return Target.WEAR
	return Target.PAY - pay_offers().find(o) if o.is_decoration() else Target.CARD + o.id


func activate(t: int) -> void:
	# okienko potwierdzenia: Kup idzie dalej jako przycisk kafelka, wszystko inne tylko je zamyka
	var confirmed := false
	if confirm_pay != null:
		var pack := confirm_pay
		confirm_pay = null
		queue_redraw()
		if t == Target.CONFIRM_BUY:
			_pay_or_explain(pack)
		return
	if confirm_offer != 0:
		var id := confirm_offer
		confirm_offer = 0
		queue_redraw()
		if t != Target.CONFIRM_BUY:
			return
		t = Target.CARD + id
		confirmed = true
	if t == Target.CLOSE:
		close()
		return
	if t >= Target.TAB and t < Target.TAB + Tab.size():
		select_tab(t - Target.TAB)
		return
	if t == Target.WEAR:
		look_requested.emit(DecorShop.KINDS[active_sub()])
		return
	if t >= Target.SUB and t < Target.SUB + DecorShop.KINDS.size():
		select_sub(t - Target.SUB)
		return
	if t >= Target.TILE and t < Target.CARD:
		var list := decor_offers(active_sub())
		if t - Target.TILE < list.size():
			_chosen[active_sub()] = DecorShop.item_key(list[t - Target.TILE])
			queue_redraw()
		return
	if t < Target.PIN:
		toggle_pin(pin_from_target(t))
		return
	if pending_offer != 0 or not paying.is_empty():
		return
	if t <= Target.PAY:
		_tap_pay(Target.PAY - t)
		return
	if t >= Target.CHOICE and t < Target.CHOICE + ShopNet.BOOST_RESOURCES and choosing_offer != 0:
		var id := choosing_offer
		choosing_offer = 0
		pending_offer = id
		status = ""
		queue_redraw()
		ad_requested.emit(id, t - Target.CHOICE)
		return
	if t < Target.CARD:
		return
	var o := find_offer(shown_groups(), t - Target.CARD)
	choosing_offer = 0
	if o == null:
		return
	var st := offer_state(o, _now_ms())
	if st == CardState.OWNED and o.kind == ShopNet.Kind.COSMETIC:
		status = Lang.t(ShopNet.COSMETIC_OWNED)
		queue_redraw()
		return
	if st == CardState.OWNED or st == CardState.BOUGHT:
		status = AdNet.error_text("bought") if o.ad else ShopNet.error_text("already_owned" if st == CardState.OWNED else "bought")
		queue_redraw()
		return
	if st == CardState.NO_ADS:
		status = AdNet.error_text("ads_disabled")
		queue_redraw()
		return
	if st == CardState.LIMIT:
		status = AdNet.error_text("total_limit" if o.used_today < o.daily_limit else "daily_limit")
		queue_redraw()
		return
	if o.ad and st == CardState.READY:
		if not confirmed and wasted_ms(o, _build_left_ms(_now_ms())) > 0:
			confirm_offer = o.id
			status = ""
			queue_redraw()
			return
		if o.kind == ShopNet.Kind.BOOST and o.resource < 0:
			choosing_offer = o.id
			status = Lang.t("Wybierz surowiec")
			queue_redraw()
			return
		pending_offer = o.id
		status = ""
		queue_redraw()
		ad_requested.emit(o.id, -1)
		return
	if st == CardState.FULL or st == CardState.NO_BUILD:
		status = Lang.t(ShopNet.STORAGE_FULL) if st == CardState.FULL else Lang.t(ShopNet.NO_BUILD_TEXT)
		queue_redraw()
		return
	if st != CardState.READY:
		return
	if o.kind == ShopNet.Kind.COSMETIC and not confirmed:
		confirm_offer = o.id
		status = ""
		queue_redraw()
		return
	pending_offer = o.id
	status = ""
	queue_redraw()
	claim_requested.emit(o.id)


## Cena na paczce za pieniądze: logowanie Google, okienko zakupu albo powód, dla którego nie można kupić. Kafelek władcy
## zawsze otwiera okno.
func _tap_pay(i: int) -> void:
	var list := pay_offers()
	if i >= list.size():
		return
	var o := list[i]
	choosing_offer = 0
	status = ""
	if not o.ruler.is_empty() or (pay_state(o) == CardState.READY and google_linked):
		confirm_pay = o
	else:
		_pay_or_explain(o)
	queue_redraw()


## Zapłata za `o` po zgodzie gracza albo logowanie Google; gdy kupić nie można, powód.
func _pay_or_explain(o: ShopNet.Offer) -> void:
	match pay_state(o):
		CardState.OWNED:
			_tell(BillingNet.text("already_owned", o.pay_key()))
		CardState.PAYMENT:
			_tell(BillingNet.text("purchase_pending", o.pay_key()))
		CardState.BLOCKED:
			_tell(BillingNet.text("purchases_blocked"))
		CardState.WEEK_LIMIT:
			_tell(BillingNet.text("weekly_limit"))
		CardState.SEASON_LIMIT:
			_tell(BillingNet.text("season_limit"))
		CardState.READY:
			paying = o.pay_key()
			if google_linked:
				pay_requested.emit(o)
			else:
				login_requested.emit(o)


## Przełącza zakładkę: lista od początku, bez wyboru surowca ×2 (reklama w toku zostaje).
func select_tab(t: int) -> void:
	_tab_chosen = true
	if t == tab:
		return
	tab = t
	first = 0
	choosing_offer = 0
	queue_redraw()


## Przypina albo odpina ofertę o kluczu `key` (pin_key); powyżej MAX_PINS tylko komunikat.
func toggle_pin(key: int) -> void:
	if pins.has(key):
		pins.erase(key)
	elif pins.size() >= MAX_PINS:
		status = Lang.t(PINS_FULL) % MAX_PINS
		queue_redraw()
		return
	else:
		pins.append(key)
	first = clampi(first, 0, _max_first())
	pins_changed.emit(pins)
	queue_redraw()


## Przewinięcie o `steps` grup (dodatnie: w dół listy).
func scroll(steps: int) -> void:
	first = clampi(first + steps, 0, _max_first())

	queue_redraw()


# --- Dotyk -------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var drag := event as InputEventScreenDrag
	if drag != null:
		get_viewport().set_input_as_handled()
		if confirm_offer != 0 or confirm_pay != null:
			return
		_drag += drag.relative.y

		while absf(_drag) >= DRAG_STEP:
			# palec w górę (ujemny ruch) pokazuje dalsze grupy
			scroll(1 if _drag < 0.0 else -1)
			_drag += DRAG_STEP if _drag < 0.0 else -DRAG_STEP
			_dragged = true
			_pressed = Target.NONE
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	get_viewport().set_input_as_handled()
	var t := target_at(touch.position, _view())
	if touch.pressed:
		_pressed = t
		_drag = 0.0
		_dragged = false
		queue_redraw()
		return
	var was := _pressed
	_pressed = Target.NONE
	queue_redraw()
	if not _dragged and was != Target.NONE and t == was:
		SoundFx.click()
		activate(was)


func _process(delta: float) -> void:
	if not visible:
		return
	if confirm_offer != 0 and departed(_now_ms()):
		confirm_offer = 0  # wóz odjechał przy otwartym okienku
		queue_redraw()
	# odliczanie zmienia się co minutę; odświeżenie co sekundę wystarcza
	_tick_left -= delta
	if _tick_left <= 0.0 or _tiles_waiting:
		_tiles_waiting = false
		_tick_left = 1.0
		queue_redraw()


# --- Rysowanie ---------------------------------------------------------------------------------

func _draw() -> void:
	var view := _view()
	PixelUi.screen_backdrop(self, Hud.backdrop_rect(view))
	PixelUi.ribbon(self, title_owner(view), Lang.t(MERCHANT_TITLE if merchant else TITLE), PixelUi.theme_age, true)
	var list := Rect2(0, LIST_TOP, view.x, list_bottom(view) - LIST_TOP)
	if offline:
		PixelFont.draw_centered(self, list, Lang.t(ShopNet.NO_CONNECTION), Palette.ACCENT)
	elif loading:
		PixelFont.draw_centered(self, list, Lang.t(LOADING), Palette.INK)
	else:
		if merchant:
			_draw_leaves(view)
		else:
			_draw_tabs(view)
		if selected_item() == null if grid_mode() else shown_groups().is_empty():
			PixelFont.draw_centered(self, list, empty_text(), Palette.INK)
		elif grid_mode():
			_draw_decor(view)
		elif tab == Tab.RULERS and not merchant:
			_draw_rulers(view)
		else:
			_draw_groups(view)
	if not status.is_empty() and not offline:
		var claimed := status.begins_with(Lang.t("Odebrano:")) or status == Lang.t("Odebrano nagrodę") \
				or status.begins_with(Lang.t(BOUGHT_STATUS))
		var col := Palette.VALID if claimed else Palette.INK if status == Lang.t("Wybierz surowiec") \
				else Palette.ACCENT
		PixelFont.draw_right(self, close_rect(view).position.x - 4, close_rect(view).position.y + 3,
				PixelFont._fit(status, status_width(view)), col)
	Hud.paint_button(self, close_rect(view), Lang.t(CLOSE_LABEL), _pressed == Target.CLOSE, false)
	var o := find_offer(shown_groups(), confirm_offer)
	if confirm_pay != null and not confirm_pay.ruler.is_empty():
		if _scene == null:
			_scene = RulerScene.new()
		RulerOfferCard.draw_window(self, view, confirm_pay, pay_state(confirm_pay), _pressed, _scene)
	elif confirm_pay != null:
		_draw_confirm(view, pay_lines(confirm_pay))
	elif o != null and o.ad:
		_draw_confirm(view, waste_lines(_build_left_ms(_now_ms())), AdNet.WATCH_LABEL)
	elif o != null:
		_draw_confirm(view, confirm_lines(o))


# --- Potwierdzenie zakupu (#1069, #894) --------------------------------------------------------

## Okienko potwierdzenia: na środku listy, w całych pikselach.
static func confirm_rect(view: Vector2, box: Vector2 = CONFIRM_SIZE) -> Rect2:
	var top := LIST_TOP + floorf((list_bottom(view) - LIST_TOP - box.y) / 2.0)
	return Rect2(Vector2(floorf((view.x - box.x) / 2.0), top), box)


## Kup (lewy) i Anuluj (prawy) przy dolnej ramce okienka, wyśrodkowane.
static func confirm_buy_rect(view: Vector2, size: Vector2 = CONFIRM_SIZE) -> Rect2:
	var box := confirm_rect(view, size)
	return Rect2(Vector2(floorf(box.get_center().x) - 2 - CONFIRM_BUTTON.x,
			box.end.y - PixelUi.PANEL_BORDER - 2 - CONFIRM_BUTTON.y), CONFIRM_BUTTON)


static func confirm_cancel_rect(view: Vector2, size: Vector2 = CONFIRM_SIZE) -> Rect2:
	return Rect2(confirm_buy_rect(view, size).position + Vector2(CONFIRM_BUTTON.x + 4, 0), CONFIRM_BUTTON)


## Dwie linie okienka: nazwa elementu i pytanie z ceną.
static func confirm_lines(o: ShopNet.Offer) -> PackedStringArray:
	return PackedStringArray([o.name, Lang.t(CONFIRM_QUESTION) % o.price_gold])


## Ile minut skrócenia przepadnie, gdy budowie zostało `left_ms` (ADR 0202): tylko oferta za reklamę z odnowieniem
## albo z wozu kupca (`daily_limit` 0, raz na wizytę), bo z nią gracz czeka długo na następną szansę. 0: nic nie przepada albo zwykła oferta.
static func wasted_ms(o: ShopNet.Offer, left_ms: int) -> int:
	var rare := o.cooldown_minutes > 0 or o.daily_limit == 0
	if not o.ad or not rare or o.kind != ShopNet.Kind.BUILD:
		return 0
	return maxi(0, o.build_minutes * 60 * 1000 - maxi(0, left_ms))


## Dwie linie okienka przed reklamą skrócenia: ile zostało do końca budowy i że reszta przepadnie.
static func waste_lines(left_ms: int) -> PackedStringArray:
	return PackedStringArray([Lang.t(WASTE_LEFT) % ShopNet.countdown(maxi(1000, left_ms)), Lang.t(WASTE_LOST)])


## Linie okienka zakupu za pieniądze: ilość i cena, los złota z końcem sezonu, ile już kupiono; przy dekoracji nazwa,
## cena i że zostaje na zawsze.
func pay_lines(o: ShopNet.Offer) -> PackedStringArray:
	if o.is_decoration():
		return PackedStringArray([o.name, Lang.t(PAY_DECOR) % o.price_text, Lang.t(PAY_FOREVER)])
	var season_line := Lang.t(PAY_SEASON)
	if season != null:
		var at := season.server_now(Time.get_ticks_msec())
		if season.phase(at) in [SeasonState.Phase.RUNNING, SeasonState.Phase.CLOSING]:
			season_line = Lang.t(PAY_SEASON_LEFT) % season_left(season.seconds_left(at))
	return PackedStringArray([Lang.t(PAY_QUESTION) % [o.amount, o.price_text], season_line,
			Lang.t(PAY_USED) % [paid.season_used, paid.season_limit]])


## „12 dni”, „1 dzień” (pełne dni w dół), a poniżej doby godziny i minuty.
static func season_left(seconds: int) -> String:
	@warning_ignore("integer_division")
	var days := seconds / 86400
	if days == 0:
		return ShopNet.countdown(maxi(1, seconds) * 1000)
	return Lang.t("1 dzień") if days == 1 else Lang.t("%d dni") % days


func _confirm_size() -> Vector2:
	return PAY_SIZE if confirm_pay != null else CONFIRM_SIZE


func _draw_confirm(view: Vector2, lines: PackedStringArray, ok_label: String = CONFIRM_BUY_LABEL) -> void:
	draw_rect(Rect2(Vector2.ZERO, view), Color(Palette.SHADOW, 0.6))
	var size := _confirm_size()
	var box := confirm_rect(view, size)
	var age := PixelUi.theme_age
	PixelUi.panel(self, box, age)
	var text_w := int(box.size.x) - 2 * (PixelUi.PANEL_BORDER + 2)
	for j in lines.size():
		var line := Rect2(box.position.x, box.position.y + PixelUi.PANEL_BORDER + 4 + j * (PixelFont.LINE + 2),
				box.size.x, PixelFont.LINE)
		PixelFont.draw_centered(self, line, PixelFont._fit(lines[j], text_w), Palette.INK if j == 0 else Palette.THATCH[2])
	PixelUi.accent_button(self, confirm_buy_rect(view, size), Lang.t(ok_label), age, _pressed == Target.CONFIRM_BUY)
	Hud.paint_button(self, confirm_cancel_rect(view, size), Lang.t(CONFIRM_CANCEL_LABEL), _pressed == Target.CONFIRM_CANCEL, false)



## Wóz kupca (#268): w rzędzie zakładek czas do odjazdu.
func _draw_leaves(view: Vector2) -> void:
	var left := leaves_at_ms - _now_ms()
	if left > 0:
		PixelFont.draw_centered(self, leaves_rect(view), Lang.t(LEAVES) % ShopNet.countdown(left), Palette.THATCH[2])


## Rząd zakładek: w trybie wozu miejsce na czas do odjazdu.
static func leaves_rect(view: Vector2) -> Rect2:
	return Rect2(cards_left(view), TAB_Y, row_width(), TAB_H)


func _draw_tabs(view: Vector2) -> void:
	var tabs := tab_rects(view, rulers_on_sale())
	for i in tabs.size():
		var active := i == tab
		var pressed := _pressed == Target.TAB + i
		PixelUi.tab(self, tabs[i], Lang.t(TAB_LABELS[i]), PixelUi.theme_age, active, pressed)
		if i == Tab.PINNED:
			var r := tabs[i] if active else Rect2(tabs[i].position + Vector2(0, PixelUi.TAB_DROP),
					tabs[i].size - Vector2(0, PixelUi.TAB_DROP))
			var at := r.position + ((r.size - Vector2(PixelIcons.PIN_SIZE, PixelIcons.PIN_SIZE)) / 2.0).floor()
			PixelIcons.draw_pin(self, at + Vector2(0, 1 if pressed else 0), true)


## Strzałki dalszych grup, rzędów albo stron; listę przesuwa palec.
func _draw_arrows(view: Vector2) -> void:
	if first > 0:
		PixelUi.arrow(self, arrow_up_rect(view), Vector2i.UP, Palette.INK)
	if first < _max_first():
		PixelUi.arrow(self, arrow_down_rect(view), Vector2i.DOWN, Palette.INK)


func _draw_rulers(view: Vector2) -> void:
	var list := ruler_page()
	for i in list.size():
		RulerOfferCard.draw_tile(self, RulerOfferCard.tile_rect(view, i, list.size()), list[i], pay_state(list[i]),
				_pressed == Target.PAY - pay_offers().find(list[i]))
	_draw_arrows(view)


func _draw_groups(view: Vector2) -> void:
	var now := _now_ms()
	var shown := visible_groups(view.y)
	var list := shown_groups()
	for row in shown:
		var gi := first + row
		if gi >= list.size():
			break
		var g := list[gi]
		var rects := offer_rects(view, row, g.offers)
		for i in g.offers.size():
			var o := g.offers[i]
			if rects[i].size.x <= 0:
				continue
			_draw_card(rects[i], o, offer_state(o, now), now)
		if not g.name.is_empty():
			PixelUi.ribbon(self, row_rect(view, row), PixelFont._fit(g.name, CARD_W * 2), PixelUi.theme_age, false, -1, g.icon)
	# strzałki przewijania, gdy są grupy poza widokiem
	if first > 0:
		PixelUi.arrow(self, arrow_up_rect(view), Vector2i.UP, Palette.INK)
	if first < max_first(list.size(), view.y):
		PixelUi.arrow(self, arrow_down_rect(view), Vector2i.DOWN, Palette.INK)


func _draw_card(r: Rect2, o: ShopNet.Offer, state: int, now_ms: int) -> void:
	var general := o.kind == ShopNet.Kind.GENERAL
	var pinned := not merchant and o.product.is_empty()
	PixelUi.panel(self, r, PixelUi.theme_age)
	if pinned:
		PixelIcons.draw_pin(self, pin_icon_pos(r, general), pins.has(pin_key(o)))
	if general:
		_draw_general(r, o, state)
	elif is_stall(r):
		_draw_stall(r, o, pinned)
	else:
		_draw_compact(r, o)
	if o.id == choosing_offer:
		for res in ShopNet.BOOST_RESOURCES:
			var c := choice_rect(r, res)
			Hud.paint_button(self, c, "", _pressed == Target.CHOICE + res, false)
			PixelIcons.draw_resource(self, c.position + ((c.size - Vector2(PixelIcons.RES_SIZE, PixelIcons.RES_SIZE)) / 2.0).floor(), res)
		return
	var button := button_rect(r, general)
	var label := button_label(state, o, now_ms)
	var pressed := _pressed == (Target.CARD + o.id if o.product.is_empty() else Target.PAY - pay_offers().find(o))
	if state == CardState.READY and o.ad:
		PixelUi.watch_button(self, button, label, PixelUi.theme_age, pressed)
	elif state == CardState.READY:
		PixelUi.accent_button(self, button, label, PixelUi.theme_age, pressed)
	else:
		Hud.paint_button(self, button, label, pressed, true)


func _draw_general(r: Rect2, o: ShopNet.Offer, state: int) -> void:
	var text_w := general_text_w(int(r.size.x))
	var lit := state in [CardState.OWNED, CardState.READY, CardState.BUSY]
	draw_texture(PortraitArt.general_texture(o.general), portrait_pos(r), Color.WHITE if lit else Palette.LOCKED[1])
	PixelFont.draw_text(self, r.position + Vector2(name_left(), NAME_Y), PixelFont._fit(o.name, text_w - PIN_W), Palette.INK)
	PixelFont.draw_text(self, r.position + Vector2(CARD_PAD, AMOUNT_Y), PixelFont._fit(Lang.t(Generals.MAIN_PERKS[o.general]), text_w),
			Palette.THATCH[2])


## Wąska karta (trzy w rzędzie): nazwa, ilość i mała ikona w prawym górnym rogu.
func _draw_compact(r: Rect2, o: ShopNet.Offer) -> void:
	var corner := r.position + Vector2(r.size.x - CARD_PAD - PixelIcons.MENU_SIZE, NAME_Y)
	if o.icon >= 0:
		PixelIcons.draw_shop(self, shop_icon_pos(r), o.icon)  # ikona z panelu admina (#673) zamiast ikony typu
	elif o.kind == ShopNet.Kind.BUNDLE:
		PixelIcons.draw_wagon(self, corner)
	elif o.kind in HOURGLASS_KINDS:
		PixelIcons.draw_menu(self, corner, HOURGLASS_ICON)
	_draw_offer_text(o, r.position + Vector2(name_left(), NAME_Y), r.position + Vector2(CARD_PAD, AMOUNT_Y), name_width(o), CARD_TEXT_W)


## Szeroka karta (jedna albo dwie w rzędzie): stos towaru na półce, a obok nazwa i ilość.
func _draw_stall(r: Rect2, o: ShopNet.Offer, pinned: bool) -> void:
	var shelf := shelf_rect(r)
	PixelUi.shelf(self, shelf, PixelUi.theme_age)
	var icons := pile_icons(o)
	var at := pile_positions(shelf, icons.size())
	for i in icons.size():
		PixelIcons.draw_shop(self, at[i] + Vector2(0, PixelIcons.shop_icon_drop(icons[i])), icons[i])
	var text := stall_text_rect(r)
	var indent := PIN_W if pinned else 0
	var row := text.position + Vector2(0, AMOUNT_Y - NAME_Y)
	var row_w := int(text.size.x)
	if o.kind in HOURGLASS_KINDS:
		PixelIcons.draw_menu(self, row + Vector2(0, PixelFont.icon_top(PixelIcons.MENU_SIZE)), HOURGLASS_ICON)
		row.x += PixelIcons.MENU_SIZE + 2
		row_w -= PixelIcons.MENU_SIZE + 2
	_draw_offer_text(o, text.position + Vector2(indent, 0), row, int(text.size.x) - indent, row_w)


## Nazwa i wiersz z ilością. Pakiet w dwóch wierszach zajmuje też miejsce nazwy.
func _draw_offer_text(o: ShopNet.Offer, name_at: Vector2, row: Vector2, name_w: int, row_w: int) -> void:
	if o.kind != ShopNet.Kind.BUNDLE and not o.kind in HOURGLASS_KINDS:
		PixelFont.draw_text(self, name_at, PixelFont._fit(o.name, name_w), Palette.INK)
		PixelIcons.draw_resource(self, row + Vector2(0, PixelFont.icon_top(PixelIcons.RES_SIZE)), o.resource)
		PixelFont.draw_text(self, row + Vector2(PixelIcons.RES_SIZE + 2, 0), "+%d" % o.amount, Palette.THATCH[2])
		return
	var lines := ShopNet.bundle_lines(o.bundle, row_w, name_w) if o.kind == ShopNet.Kind.BUNDLE else PackedStringArray([detail_text(o)])
	var two := lines.size() == 2
	PixelFont.draw_text(self, name_at, PixelFont._fit(lines[0] if two else o.name, name_w), Palette.THATCH[2] if two else Palette.INK)
	PixelFont.draw_text(self, row, PixelFont._fit(lines[-1], row_w), Palette.THATCH[2])


## Dekoracje (#1069): podzakładki, podgląd z przyciskiem, kafelki i strzałki przewijania.
func _draw_decor(view: Vector2) -> void:
	var age := PixelUi.theme_age
	var s := active_sub()
	var subs := shown_subs()
	for i in subs.size():
		PixelUi.framed_button(self, DecorShop.sub_rect(view, i, subs.size()), Lang.t(DecorShop.LABELS[subs[i]]), age,
				subs[i] == s, _pressed == Target.SUB + subs[i])
	var o := selected_item()
	DecorShop.draw_preview(self, view, o, ruler, look_set, look_variant)
	var st := decor_state(o)
	var button := DecorShop.button_rect(view)
	if st in [CardState.READY, CardState.OWNED]:
		PixelUi.accent_button(self, button, decor_label(st, o), age, _pressed == _decor_button(o))
	else:
		Hud.paint_button(self, button, decor_label(st, o), _pressed == _decor_button(o), true)
	_tiles_waiting = DecorShop.draw_tiles(self, view, s, decor_offers(s), first, o, _pressed - Target.TILE)
	_draw_arrows(view)


## Wiersz pod nazwą dla skrócenia i ×2: „-30 min”, „-25% min 15 min”, „×2 Dr 1 h”.
static func detail_text(o: ShopNet.Offer) -> String:
	match o.kind:
		ShopNet.Kind.BUILD_PERCENT:
			return ShopNet.build_percent_text(o.build_percent, o.build_minutes)
		ShopNet.Kind.BOOST:
			return ShopNet.boost_text(o.resource, o.boost_minutes)
	return ShopNet.build_text(o.build_minutes)


func _view() -> Vector2:
	return get_viewport_rect().size if is_inside_tree() else Vector2(320, 180)


func _amounts() -> Array[int]:
	return economy.amounts if economy != null else [] as Array[int]


## Czy w kolejce coś się buduje (bez kolejki, np. w testach: tak; rozstrzyga i tak serwer).
func _building() -> bool:
	return queue == null or not queue.orders.is_empty()


## Ile zostało najdłuższej budowie w toku na zegarze `now_ms` (ms); bez kolejki: bardzo dużo, czyli nic nie przepada.
func _build_left_ms(now_ms: int) -> int:
	if queue == null:
		return 1 << 40
	return queue.longest_left_ms(now_ms)


## Czy generał z oferty już służy w zamku albo czeka w rezerwie (#788).
func _owned(o: ShopNet.Offer) -> bool:
	return o.kind == ShopNet.Kind.GENERAL and generals != null and generals.owns(o.general)


func _caps() -> Array[int]:
	return economy.capacities if economy != null else [] as Array[int]


static func _now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)
