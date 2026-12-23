# Test wizualny strony z tutorialami

Data: 2026-12-23. Strona `docs/index.html` w Chromium: 960x640, a na telefonie 375x667. Po każdym kroku trzy zrzuty,
po 1, 3 i 6 klatkach. Opisało je AI według [VISUAL.md](../../VISUAL.md). Razem 105 kroków.
Wynik: 0 otwartych ERROR, 1 WARNING, 4 poprawione ERROR i 1 poprawiony WARNING.

## Znalezione i poprawione

| Krok | Kategoria | Opis |
| --- | --- | --- |
| otwarcie tutorialu z przewiniętej strony | ERROR, poprawiony | Nowa strona pojawiała się od środka i dopiero jechała na górę. Bootstrap włącza płynne przewijanie; strona je wyłącza i ustawia się przed narysowaniem. |
| wstecz w przeglądarce | ERROR, poprawiony | Lista jechała przez cały ekran i nie wracała w miejsce, z którego czytelnik wyszedł. Powrót nie rusza już przewinięcia. |
| Enter na „Kopiuj” | ERROR, poprawiony | Przycisk tracił fokus, więc następny Tab zaczynał od początku strony. Zapasowe kopiowanie oddaje teraz fokus. |
| telefon, 375 px | ERROR, poprawiony | Pasek z długą nazwą projektu wystawał 27 px poza ekran. Znalazł to scenariusz Cucumber. |
| instalacja, pierwszy krok | WARNING, poprawiony | „Kopiuj” zasłaniał koniec długiego polecenia. Kod zaczyna się teraz pod przyciskiem. |

Wszystkie części wykonano po poprawkach od nowa. Poniższe opisy dotyczą tego powtórzenia.

## Mysz

![Zrzuty: mysz](mysz.png)

| Kroki | Kategoria | Co widać |
| --- | --- | --- |
| 01–03 start, ruch i klik w puste miejsce | INFO | Lista po polsku. Obraz bez zmian. |
| 04–09 język EN i PL | INFO | Teksty zmieniają się dopiero po puszczeniu przycisku, układ zostaje ten sam. |
| 10–12 przewinięcie i pierwszy tutorial | INFO | Pasek zostaje na górze. Wiersz szarzeje po najechaniu, a mocniej po naciśnięciu. |
| 13 puszczenie | INFO | Tutorial widać od nagłówka już na pierwszym zrzucie. |
| 14–18 Kopiuj | INFO | Przycisk ciemnieje, pokazuje „Skopiowano”, a po 2 s znów „Kopiuj”. |
| 19–23 rozwiązanie ćwiczenia | INFO | Rozwija się płynnie w ciągu kilku klatek, kod i wynik są pod nagłówkiem. |
| 24–28 oznaczenie jako ukończony | INFO | Napis zmienia się na „Oznacz jako nieukończony”. Kolor zmienia się po odsunięciu myszy. |
| 29–31 następny | INFO | Drugi tutorial od góry. |
| 32–35 nazwa projektu | INFO | Lista od góry, przy pierwszym tutorialu zielony znak ukończenia. |
| 36–38 instalacja | INFO | Strona instalacji od góry, „Kopiuj” nie zasłania poleceń. |

## Klawiatura

![Zrzuty: klawiatura](klawiatura.png)

| Kroki | Kategoria | Co widać |
| --- | --- | --- |
| 01–03 start, nieznany klawisz F8 | INFO | Obraz bez zmian. |
| 04–13 Tab przez pasek | INFO | Ramka fokusu przechodzi kolejno przez nazwę, instalację, PL, EN i motyw. |
| 14–17 Enter i spacja na motywie | INFO | Enter włącza ciemny motyw przy naciśnięciu, a spacja jasny przy puszczeniu, jak każdy przycisk w przeglądarce. |
| 18–21 Tab na przycisk i pierwszy tutorial | INFO | Przycisk ciemnieje, wiersz listy dostaje ramkę. |
| 22–23 Enter | INFO | Tutorial od góry. |
| 24, 26 PageDown i End: naciśnięcie | WARNING | Przez kilka klatek przewijania pasek na zrzutach jest niżej niż zwykle, a nad nim jest puste tło. Potem wraca na miejsce. To własna animacja przewijania Chromium; strona nie ma na nią wpływu, więc zostaje. |
| 25, 27 puszczenie | INFO | Strona przewinięta o ekran i na sam koniec, pasek na górze. |
| 28–31 Enter na rozwiązaniu | INFO | Ramka fokusu, potem rozwinięte rozwiązanie. |
| 32–34 Tab do Kopiuj, krótki Enter | INFO | Napis „Skopiowano”, a przycisk zachowuje ramkę fokusu. |
| 35 wstecz | INFO | Lista w tym samym miejscu co przed wejściem do tutorialu. |

## Telefon

![Zrzuty: telefon](telefon.png)

| Kroki | Kategoria | Co widać |
| --- | --- | --- |
| 01–03 start, EN, motyw | INFO | Cały pasek mieści się na ekranie. W pierwszej klatce ciemnego motywu napisy paska jeszcze zmieniają kolor. |
| 04–06 instalacja, lista, tutorial | INFO | Każda strona od góry, tekst nie wychodzi poza ekran. |
| 07 obraz | INFO | Ramię Fetch, czarny klocek i czerwony cel, obraz mieści się w ramce. |
| 08 kod przewinięty w bok | INFO | Przesuwa się tylko kod, przycisk zostaje na miejscu. |
| 09 koniec strony | INFO | Ćwiczenie, przyciski i sąsiednie tutoriale mieszczą się obok siebie. |

## Motyw i obrazy

![Zrzuty: motyw](motyw.png)

| Kroki | Kategoria | Co widać |
| --- | --- | --- |
| 01–04 przełączenie motywu | INFO | Cała strona ciemnieje po puszczeniu przycisku. |
| 05 tutorial 8 | INFO | Pierwszy zrzut jest jeszcze pusty, bo przeglądarka rysuje nową stronę; od drugiego widać tutorial od góry. W pozostałych pięciu tutorialach tego nie ma. |
| 06, 09, 12, 15 obrazy | INFO | Fetch z celem, labirynt z zielonym startem i czerwonym celem, kuchnia, cztery klatki ruchu. Podpisy pasują do obrazów. |
| 08, 11, 14, 17, 19 tutoriale 12, 18, 20, 31 i 35 | INFO | Strony od góry, kod czytelny. Eksperckie mają żółtą ramkę z potrzebnymi gemami. |
| 07, 10, 13, 16, 18, 20 powroty | INFO | Lista od góry, nadal ciemna. |
| 21–23 motyw z powrotem | INFO | Strona znów jasna. |
