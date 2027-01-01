# Widok zamku

Zamek z góry pod kątem 3/4 (top-down z widoczną przednią ścianą murów). Tylko ten rzut pokazuje jednocześnie wysokość średniowiecznych wież i gwiaździsty kształt twierdzy bastionowej.

## Siatka i skala
- Mapa 72×72 kratki: teren zamku 64×64 i pas 4 kratek bez zabudowy, na którego krawędzi stoją obozy (#1364, [[ADR/0240-pas-bez-zabudowy-wokol-mapy|ADR 0240]]); kratka 8×8 px; ekran 320×180 px, skalowany całkowicie (4× → 1280×720).
- Poziomy zoomu (szczypanie): 0,5× cały zamek z okolicą, 1× cała twierdza, 2× dzielnica (4× usunięty, #806).
- Wysokość = liczba pikseli „ściany” pod dachem: palisada 4 px, mur kamienny 10 px, donjon 24 px, bastion 6 px (niższy, szerszy).

## Seed mapy
- Każdy gracz dostaje przy pierwszym uruchomieniu własny, losowy seed terenu. Seed nie zmienia się przez całą grę (także przy zmianie epoki) i jest zapisany lokalnie oraz na serwerze (`castles.map_seed`).
- Mapa z seeda przechodzi walidację grywalności (miejsce na Dwór, droga do bramy); jeśli jej nie przejdzie, losujemy kolejny.
- Atakujący odtwarza teren obrońcy z jego seeda, więc oba widoki są identyczne. Seed terenu jest osobny od seeda bitwy. Ticket: #97.

## Warstwy renderowania (od dołu)
1. Teren: wzgórze (4 wysokości trawy z osobnych ramp `Palette.TERRAIN`, plamy 2–3 px i źdźbła, poszarpane pierścienie z cieniem stoku i jasną krawędzią), ścieżki z koleinami i kamykami, rzeka z głębszym środkiem, błotnym brzegiem i trzciną, zaokrąglone narożniki, most z ciemnych desek. Jeden obraz z mapy, ten sam we własnym zamku, w planie ataku i w bitwie ([[ADR/0068-mroczniejsze-podloze-i-siatka-w-trybie-budowy|ADR 0068]]).
   - Nawierzchnia dróg i most według epoki Dworu: I ubita ziemia, II żwir z koleinami, III bruk z kamienia polnego, IV kamienne płyty; most drewniany w epokach I–II, kamienny z balustradą w III–IV. Teren rysuje się od nowa raz przy zmianie epoki, a mapa celu ataku pokazuje drogi w epoce obrońcy ([[ADR/0069-droga-i-most-z-epoka-zamku|ADR 0069]]).
   - Plan (#270, [[ADR/0250-wladcy-pustyni-saladyn-i-al-mansur|ADR 0250]]): zamek Saladyna albo Al-Mansura stoi na pustyni. Piasek w 4 odcieniach zastępuje trawę, woda to oaza, a układ mapy zostaje ten sam. Widzi to także rywal. Tę samą pustynię dostaną de Molay i von Jungingen ([[ADR/0252-wladcy-krzyzowcy-de-molay-i-von-jungingen|ADR 0252]]).
   - Plan (#270, [[ADR/0254-wladcy-japonii-nobunaga-i-ieyasu|ADR 0254]]): u Nobunagi i Ieyasu teren jest zielony, a część drzew to kwitnące wiśnie. Układ mapy zostaje ten sam, zimą jest zwykły śnieg, a rywal widzi to samo.
   - Siatka budowy: krzyżyki na rogach kratek trawy, osobna tekstura nad terenem i pod budynkami, widoczna tylko w trybie budowy (bez bitwy, planu ataku i cudzego zamku) ([[ADR/0068-mroczniejsze-podloze-i-siatka-w-trybie-budowy|ADR 0068]]).
2. Ziemia: wały, fosy, glacis jako gradienty z ditheringiem 2×2.
3. Mury: autotiling 16 wariantów (N/E/S/W), osobno blanki i ściana.
4. Budynki: `draw_building(typ, poziom, stan)` z prymitywów (ściana, dach, okna co 3 px, belki, flaga). Pod budynkami wytwórców (także epok III–IV), stajni, studni, kamieniołomu i młyna leży podwórze z ubitej ziemi, osobną warstwą pod cieniem ([[ADR/0067-czytelne-budynki-z-gory-i-mroczna-paleta|ADR 0067]]).
5. Jednostki: ludziki 3×5 px, kolor tułowia = frakcja, 2 klatki chodu.
6. Efekty: dym, strzały (linia 1 px), kule z cieniem, pył, ogień z cząsteczek.
7. Atmosfera: pora dnia (tint), deszcz, śnieg, mgła o świcie. Zimą (motyw `winter` z panelu admina, #729) śnieg na trawie, lód na wodzie, śnieg na dachach i padający śnieg, chłodniejszy odcień; tylko wizualnie ([[ADR/0143-motywy-sezonowe-z-panelu-admina|ADR 0143]]). Nocą (#850) pochodnie: słaba łuna w schodkach pikseli przy drzwiach budynków, co 4. kratkę muru od strony Dworu i jedno światło na wieży, bramie i strażnicy; osobna warstwa nad nocnym tintem, pełna siła nocą, połowa o zmierzchu i świcie, tylko na własnym zamku (`TorchLights`).

## Proceduralny wygląd bez assetów
- Paleta 12–16 kolorów na epokę: I brązy i zieleń, III szarości wapienia i ciemnoczerwona dachówka (`AGE_III`: trawa, ziemia i cień jak w I–II, wapienna rampa 4 odcienie, dachówka 3, ciemnoczerwony akcent na chorągiewkach; [[ADR/0022-epoka-iii-szkielet-i-przejscie|ADR 0022]]), IV chłodny szary kamień i łupek (`AGE_IV`: trawa, ziemia i cień jak w I–III, szary kamień 4 odcienie, łupek 3, ceglany akcent; [[ADR/0060-epoka-iv-szkielet-i-przejscie|ADR 0060]]), V darń, ceglane kurtyny i jasny piaskowiec (`AGE_V`: trawa, ziemia i cień jak w I–IV, darń 2 odcienie, cegła 3, piaskowiec 2, fioletowy akcent; Dwór V z ceglaną kurtyną i bastionami, pozostałe budynki na 21–25 jak na IV.5; [[ADR/0126-epoka-v-szkielet-i-przejscie|ADR 0126]]), VI ciepły wapień, świeższa darń i łupek z granatem (`AGE_VI`: cegła i piaskowiec z epoki V, granatowy akcent; Cytadela z własnym rysunkiem na każdym poziomie, pozostałe budynki na 26–30 jak na V.5; [[ADR/0182-epoka-vi-szkielet-cytadela-i-krzywa|ADR 0182]]).
- Faktura kamienia: szum z ziarnem `hash(x, y)`, stały dla kratki, bez powtarzalnego wzoru.
- Budynki epoki I w kodzie: rzut z góry w obrysie kratek (nic nie wychodzi na sąsiadów), osobne mroczniejsze rampy `Palette.BUILDING` z chłodnym, prawie czarnym obrysem; dach według rodzaju (gospodarka strzecha, wytwórcy ciemny gont, wojsko ciemne deski, Dwór najjaśniejszy gont czterospadowy z flagą), pas fasady 2 px z drzwiami i oknami w kolorach ognia, szczyt nad drzwiami tylko w domach, własna bryła i rekwizyt każdego warsztatu. Każdy wygląd sprawdza się też nocą (`NIGHT_TINT`) ([[ADR/0067-czytelne-budynki-z-gory-i-mroczna-paleta|ADR 0067]]). W tym samym stylu są budynki MVP epoki I (pole i spichlerz, studnia, kamieniołom, wieża sygnałowa, kopiec, fosa sucha), pole lnu i wał ziemny: trawę na kopcu, wale i polach biorą z rampy podłoża `TERRAIN_GRASS`, a studnia i kamieniołom stoją na podwórzu. Budynki epok II–IV mają osobne mroczniejsze rampy `Palette.BUILDING_AGES`: II ciemny gont i kamień podmurówki, III ciemniejszy wapień bez bieli pod ciemną dachówką (nadal najjaśniejsza epoka), IV zimny kamień pod łupkiem; proporce budynków z `BUILDING_FLAGS` (III przygaszona czerwień), a ramki HUD-u zostają przy `AGE_II`–`AGE_IV` ([[ADR/0071-mroczniejsze-budynki-epok-ii-iv|ADR 0071]]).
- 4 stany zniszczenia: cały, pęknięcia, wyrwa w blankach, gruz.
- Przebudowa widoczna: zamek ewoluuje w miejscu — ciągłość wyglądu i bonusów, bez kasowania postępu ([[Progresja budowy]]).
- Życie w zamku: mieszkańcy, kowal, łopocząca flaga, patrole na murach.

## Tryb „Kronika” (opcjonalnie)
Animacja zmian zamku od grodu do twierdzy na podstawie historii budowy gracza. Dobry materiał do udostępniania i Google Play.

Powiązane: [[Stack technologiczny]], [[Epoki]]
