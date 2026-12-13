# ADR 0153: Prywatność reklam tylko tam, gdzie prawo jej wymaga, i stan zgód UMP przy każdym uruchomieniu

- **Status:** przyjęty
- **Data:** 2026-12-13
- **Issue:** brak

## Kontekst

[[ADR/0074-reklamy-z-nagroda-ssv-i-oferty-z-admina|ADR 0074]] wprowadził reklamy z nagrodą z oknem zgód Google UMP.
Gra pytała UMP o zgody dopiero przy pierwszej reklamie, a w Ustawieniach zawsze był przycisk „Zgody na reklamy”
z formularzem zmiany zgód (#945). Przycisk mylił graczy: był też tam, gdzie prawo go nie wymaga (UMP odpowiadał
wtedy „Zgody nie są tu wymagane”), a komunikaty szły do `hud.message`, czyli na pasek HUD-u pod okienkiem Ustawień,
więc gracz ich nie widział. Wtyczka `DunholdAds` miała już `privacy_options_required()`, ale gra jej nie używała.
Google zaleca odświeżać stan zgód (`requestConsentInfoUpdate`) przy każdym uruchomieniu aplikacji.

## Decyzja

1. Przycisk nazywa się **Prywatność reklam** i ma ikonę tarczy 12×12 z palety, jak inne przyciski Ustawień.
2. Przy każdym uruchomieniu gra na Androidzie odświeża stan zgód UMP (`refresh_consent_info` we wtyczce: samo
   `requestConsentInfoUpdate`) **bez formularza i bez startu Mobile Ads**. Dotyczy to wszystkich graczy z wtyczką
   reklam, także tych, którzy nigdy nie oglądają reklam. Offline zostaje stan zapisany przez UMP na telefonie.
3. Przycisk jest widoczny tylko, gdy UMP mówi `privacyOptionsRequirementStatus == REQUIRED`. Gra ocenia to po
   odświeżeniu przy starcie, po formularzu zgód przy pierwszej reklamie i po formularzu z Ustawień. Bez przycisku
   Podpowiedzi i Zacznij od nowa idą rząd w górę drugiej kolumny, bez dziury.
4. Formularz zgód (pierwsze pytanie) dalej pokazuje się dopiero przy pierwszej reklamie, jak w ADR 0074.
5. Po dotknięciu podpowiedź pod przyciskami Ustawień mówi „Otwieram formularz...”, a kolejne dotknięcia czekają na
   wynik. Wynik też idzie do tej podpowiedzi: po pokazanym i zamkniętym formularzu „Wybór zapisany”, przy błędzie
   kod z `AdNet.ERROR_TEXT`, w trakcie reklamy „Poczekaj na koniec reklamy”. Gra nie twierdzi, że reklam nie będzie,
   bo Google może dalej pokazywać reklamy ograniczone.
6. Nie ma osobnego przycisku „cofnij zgodę”: zmianę i cofnięcie zgody daje formularz Google.

## Rozważane opcje

- **Przycisk tylko przy REQUIRED, stan zgód przy każdym starcie** (wybrana): zgodne z zaleceniem Google, gracz spoza
  EOG nie widzi przycisku bez sensu, a gracz z EOG ma go od pierwszego uruchomienia po pierwszej zgodzie.
- **Przycisk zawsze, tylko lepsze komunikaty**: odrzucona, bo dalej myli graczy, dla których formularz nie istnieje.
- **Stan zgód tylko przy pierwszej reklamie (jak dotąd)**: odrzucona, bo przycisk zależałby od stanu z poprzedniej
  sesji, a UMP pokazuje formularz zmiany zgód dopiero po odświeżeniu w bieżącej sesji.
- **Osobny przycisk „cofnij zgodę”**: odrzucona, formularz Google już to robi.

## Konsekwencje

- **Nowy przepływ danych**: gra łączy się z Google UMP przy każdym uruchomieniu na Androidzie, także u graczy, którzy
  nie oglądają reklam. UMP wysyła do Google dane potrzebne do ustalenia, czy prawo wymaga zgody (m.in. region
  i identyfikatory urządzenia według dokumentacji Google). Polityka prywatności (poza tym repozytorium) powinna to
  opisywać; sprawdza to właścicielka. Mobile Ads startuje dalej dopiero przy reklamie, gdy UMP pozwala.
- W kodzie: `RewardedAds.refresh_privacy`, `privacy_required` i sygnał `privacy_updated`;
  `SettingsPanel.ad_privacy_shown`, `show_ad_privacy_result`; we wtyczce metoda `refresh_consent_info` i sygnał
  `consent_info_updated`. Bez wtyczki (komputer, eksport bez reklam) przycisku nie ma, więc znika podpowiedź
  „Reklamy działają w grze na Androidzie”.
- Do ręcznego testu na telefonie: formularz, ukryty przycisk poza EOG i opublikowany europejski komunikat zgód
  w konsoli AdMob (bez niego UMP nie pokaże formularza ani nie zwróci REQUIRED).

## Dotknięte notatki

- [[Backend PvP]]: stan zgód UMP przy każdym starcie i przycisk Prywatność reklam tylko przy REQUIRED.
