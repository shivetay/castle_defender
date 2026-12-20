# ADR 0196: Śluza i mokry proch

- **Status:** przyjęty
- **Data:** 2026-12-20
- **Issue:** #1273 (uzupełnia [[ADR/0195-premia-fosy-zalewowej-za-poziom|ADR 0195]])

## Kontekst

Przy premii Fosy zalewowej właścicielka odłożyła „mokry proch” do osobnego budynku. Od epoki IV w ataku przybywa strzelców
z prochem, a fosa tylko ich spowalniała. Rysunek A (wrota między przyczółkami) i zasady zatwierdziła 20.12.2026.

## Decyzja

1. **Śluza** to budynek 2×2 epoki IV (poziomy 16–30) po O10, jeden na zamek, stawiany bokiem przy Fosie zalewowej. Koszt
   bazowy 100/120/40, czas bazowy 60 s. Bez nowej technologii.
2. **Mokry proch:** póki Śluza stoi, atakujący z bronią na proch (`BattleConfig.WET_POWDER_UNITS`: Hakownik, Muszkieter,
   Strzelec wyborowy, Hajduk, Fizylier, Woltyżer, Grenadier, Ogniomistrz) nie strzela w fosie zalewowej ani 3,0 s po wyjściu
   na IV.1, o 0,2 s dłużej z każdym poziomem, do 5,8 s na VI.5. Działa na każdą kratkę fosy zalewowej zamku.
3. **Z mokrym prochem walczy wręcz:** kolba zadaje 50% obrażeń strzału na 1 kratkę, szabla Hajduka i bagnet (A17) biją jak
   zawsze, a Hajduk zachowuje salwę. Bez tego strzelec w wodzie pod samym murem stałby bezczynnie do końca bitwy.
4. **Łuki, kusze, broń biała i działa** działają bez zmian.
5. **Kontra:** zburzona Śluza kończy efekt od razu, a kładka Cieśli chroni proch na swojej kratce.
6. Rozebranie fosy nie usuwa Śluzy, tylko nie ma wtedy czego moczyć. Boty na start jej nie mają.

Liczby są tymczasowe.

## Rozważane opcje

- **Osobny budynek** (wybrana): gracz decyduje, czy wydać surowce, a atakujący ma cel do zburzenia.
- **Premia samej fosy**: odrzucona w ADR 0195.
- **Strzelec stoi i czeka, aż proch wyschnie**: odrzucona, bo fosa tuż pod murem zatrzymałaby cały oddział na zawsze.

## Konsekwencje

- **Symulacja:** zmiana bitwy wchodzi z nowym `sim_version` i packiem weryfikacji przed APK
  ([[ADR/0008-wersja-symulacji-ataku-z-klienta|ADR 0008]]). Bitwy bez Śluzy są bez zmian.
- **Serwer:** migracja `sluice` zna koszt, czas, technologię, poziom startowy i limit. Idzie przed wydaniem gry. Położenia przy
  fosie serwer nie sprawdza, bo Śluza gdzie indziej nic nie daje.

## Dotknięte notatki

- [[Budynki/Obrona]]: wiersz Śluzy.
- [[Drzewko technologiczne]]: O10 odblokowuje też Śluzę.
- [[Otwarte pytania]]: decyzja.
