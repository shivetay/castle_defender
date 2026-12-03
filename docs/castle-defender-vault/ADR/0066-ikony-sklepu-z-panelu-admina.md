# ADR 0066: Ikony sklepu z zestawu w grze, wybierane w panelu admina

- **Status:** przyjęty
- **Data:** 2026-12-03
- **Issue:** #673

## Kontekst

Sklep w Targu (ADR 0014, ADR 0053) pokazuje na karcie ikonę surowca, wóz przy pakiecie albo klepsydrę
przy skróceniu budowy, a grupy nie mają ikony. Właścicielka chce zestawu klimatycznych ikon (referencja:
ikony surowców w pixel arcie z obrysem i 3–4 tonami) i wybierania ich w panelu admina dla grup i ofert.
Zasada 1 z `CLAUDE.md` zakazuje plików graficznych w grze.

## Decyzja

- Zestaw 10 ikon 12×12 rysowanych w kodzie (`PixelIcons.SHOP_ICONS`, klucze `SHOP_ICON_KEYS`): stos monet,
  sakiewka, worek zboża, skrzynia skarbu, skrzynka, dzban, flakon, tobołek, kłoda drewna, blok kamienia.
  Z referencji tylko technika, kolory z `Palette`.
- Grupa i oferta mają opcjonalną kolumnę `icon text` z CHECK na tę samą listę kluczy (migracja
  `shop_icons`). Null to wygląd jak dotąd. Zapis tylko admin (istniejące polityki RLS), `shop_catalog()`
  zwraca `group_icon` i `icon`.
- Ikona grupy stoi przed nazwą na wstędze, ikona oferty w prawym górnym rogu karty zamiast wozu albo
  klepsydry (przy surowcu ikona surowca przy ilości zostaje).
- Gra pomija nieznany klucz i rysuje ikonę domyślną, więc nowy klucz na serwerze nie psuje starszego
  klienta i `min_code` się nie zmienia.
- Panel admina pokazuje siatkę z podglądem. Wzory i kolory bierze z `tools/shop_icons.json`
  (eksport z `PixelIcons` przez `tools/export_shop_icons.gd`); `tests/test_shop_icons.gd` pilnuje, że
  eksport i CHECK migracji zgadzają się z grą.
- Bez flagi funkcji.

## Konsekwencje

- Nowa ikona to zmiana w trzech miejscach: wzór w `PixelIcons`, nowa migracja z rozszerzonym CHECK
  i nowy eksport skopiowany do panelu admina. Test w grze łapie dwa pierwsze rozjazdy, panel sprawdza
  klucze u siebie.
- Kolejność wdrożenia: migracja `shop_icons`, potem panel admina z wyborem ikony; klient z ikonami może
  wyjść w dowolnej chwili, bo bez kolumn rysuje ikony domyślne.
- Ikony nie są danymi gracza; nic nie trzeba kasować z kontem.

Powiązane: [[ADR/0014-sklep-darmowe-oferty-z-odnowieniem|ADR 0014]], [[ADR/0053-sklep-pakiety-i-skrocenie-budowy|ADR 0053]],
[[ADR/0065-pixel-ui-kit-i-ramki-epok|ADR 0065]], [[Przebudowa UI]]
