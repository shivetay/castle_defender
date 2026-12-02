# ADR 0062: Starsze jednostki nadal do szkolenia po odblokowaniu następcy

- **Status:** przyjęty
- **Data:** 2026-12-02
- **Issue:** #663

## Kontekst

[[ADR/0038-ewolucja-jednostek-zastepuje-starsza-w-rekrutacji|ADR 0038]] i [[ADR/0041-kusznik-i-ewolucja-lucznika|ADR 0041]]
wprowadziły ewolucję jako zastąpienie w rekrutacji. Gdy następcę dało się szkolić, stara jednostka dostawała
`Recruitment.Result.EVOLVED` i znikała z listy szkolenia (kafelek „→ Pawężnik”). Dotyczyło to trzech par:
Łucznik → Strzelec z łukiem refleksyjnym (A47), Tarczownik → Pawężnik (A8), Drużynnik w przeszywanicy →
Halabardnik (A23). Blokada działała tylko w kliencie.

Właścicielka chce, żeby starsze jednostki dało się dalej szkolić po odblokowaniu nowszych i po awansie epoki (#663).

## Decyzja

- Stara jednostka z następcą jest do szkolenia na tych samych warunkach co wcześniej: epoka, technologia,
  budynek i towary. Wynik `EVOLVED` i `Recruitment.evolved()` znikają.
- `UnitTypes.EVOLUTIONS` zostaje. Ustala kolejność na liście budynku (następca stoi zaraz za starą jednostką)
  i pary dla przyszłych ścieżek ewolucji (#519). Dom drużyny w epoce III ma 4 kafelki, Strzelnica 3.
- Kafelek starej jednostki nie ma dopisku o następcy. Opis technologii mówi „następca Łucznika” zamiast
  „zastępuje Łucznika”.
- Chłop zostaje tylko na epokę I (`UnitTypes.ERA_I_ONLY`, `ERA_PASSED`). Tę blokadę sprawdza też serwer,
  a jej zdjęcie wymagałoby migracji, więc to osobna decyzja.
- Serwer i Supabase bez zmian: serwer i tak nie odrzucał starszych jednostek.

## Rozważane opcje

- **Zdjąć tylko blokadę ewolucji** (wybrana): zmiana tylko w kliencie, bez migracji.
- **Zdjąć też blokadę Chłopa**: odłożone. Chłop to jednostka startowa, a blokadę egzekwuje serwer.
- **Dopisek „Nowsza: …” na kafelku starej jednostki**: odrzucony, prościej bez niego.

## Konsekwencje

- Lista budynku rośnie z każdą parą ewolucji. Przy kolejnych ścieżkach (#519) trzeba pilnować, ile kafelków
  mieści ekran Wojsko.
- Starszy klient dalej blokuje starsze jednostki, ale to tylko ograniczenie w jego UI.

## Dotknięte notatki

- [[Jednostki]]: Pawężnik i Halabardnik jako następcy obok Tarczownika i Drużynnika.
- [[Klasy jednostek i produkcja]]: zasada ewolucji w rekrutacji.
- [[Drzewko technologiczne]]: opis A47.
- [[Otwarte pytania]]: ustalenie z #663 w sekcji „Ustalone”.
- [[ADR/README|ADR]]: wiersz 0062.
