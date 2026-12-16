# Tłumaczenia

`strings.csv` to tłumaczenia napisów gry na angielski (#64). Godot importuje go do `strings.en.translation`
(plik generowany, poza repozytorium). Gra wczytuje go w `Lang.load_translations` przy starcie, gdy wybrany jest angielski.

- **Klucz to polski tekst** (`Ostrokół,Stockade`), więc po polsku gra pokazuje napis bez zmian, a brak EN też daje polski.
- **Skróty** (kafelki, kolejka) mają klucz z przedrostkiem `skrót:` (`skrót:Kamień,Quarry`), bo skrót PL bywa taki sam
  jak inny napis („Kamień” to też surowiec, *Stone*).
- **Skróty surowców** (Dr, Ka, Ży, Zł) nie są tłumaczone: font rysuje je jako ikony (`PixelFont`).
  Kwoty złota pisz `%d Zł` (ikona), nigdy `zł`, bo wygląda jak prawdziwe złotówki. Dotyczy też kolumny EN.
- **Nazwy z danych gry** pochodzą ze słownika [`docs/slownik/slownik.csv`](../docs/slownik/slownik.csv), który jest arkuszem
  przeglądu (statusy, szerokości). Zmieniając nazwę albo tłumaczenie, zmieniasz oba pliki. Test `test_lang` sprawdza,
  że każda nazwa z danych ma EN, a angielskie skróty mieszczą się na kafelkach i w kolejce.
