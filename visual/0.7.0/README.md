# Test wizualny 0.7.0

Data: 2026-12-23. Okno trybu `human`, 480x480, Xvfb z openbox, rysowanie na procesorze (Mesa). Zrzuty opisało AI według
[VISUAL.md](../../VISUAL.md). Wynik: 0 otwartych ERROR, 1 WARNING, 2 poprawione ERROR.

## Znalezione i poprawione

| Krok | Kategoria | Opis |
| --- | --- | --- |
| kółko w górę | ERROR, poprawiony | Robot się oddalał, a miał się przybliżyć. Kierunek był odwrócony. |
| Esc | ERROR, poprawiony | Krótkie naciśnięcie nie zamykało okna, bo klawisz sprawdzany był tylko raz na klatkę. Okno zapamiętuje teraz naciśnięcia między klatkami. |

Obie części z obsługą wykonano po poprawkach od nowa. Poniższe opisy dotyczą tego powtórzenia.

## Mysz

![Zrzuty: mysz](mysz.png)

| Kroki | Kategoria | Co widać |
| --- | --- | --- |
| 01 start | INFO | Cały robot Fetch, stół, czarny klocek i czerwony cel. Trzy zrzuty są takie same. |
| 02–04 ruch bez przycisku, środek okna, naciśnięcie lewego | INFO | Obraz bez zmian. |
| 05 przeciągnięcie lewym w prawo | INFO | Widok obrócił się w poziomie, robota widać z boku. |
| 06–08 puszczenie, powrót na środek, naciśnięcie | INFO | Obraz bez zmian, kamera nie skacze. |
| 09 przeciągnięcie lewym w dół | INFO | Kamera patrzy bardziej z góry, widać blat i głowę robota. |
| 10–12 puszczenie, powrót, naciśnięcie prawego | INFO | Obraz bez zmian. |
| 13 przeciągnięcie prawym w prawo | INFO | Scena przesunęła się w prawo za myszą. |
| 14–16 puszczenie, powrót, naciśnięcie | INFO | Obraz bez zmian. |
| 17 przeciągnięcie prawym w górę | INFO | Scena przesunęła się w górę za myszą. |
| 18 puszczenie | INFO | Obraz bez zmian. |
| 19–20 kółko w górę raz i 5 razy | INFO | Robot jest coraz bliżej, na końcu widać podstawę i klocek. |
| 21–22 kółko w dół raz i 8 razy | INFO | Robot się oddala, na końcu widać go całego. |
| 23 kliknięcie przycisku zamykania | INFO | Okno zniknęło, pulpit jest pusty. |

## Klawiatura

![Zrzuty: klawiatura](klawiatura.png)

| Kroki | Kategoria | Co widać |
| --- | --- | --- |
| 01 start | INFO | Taki sam obraz jak w części z myszą. |
| 02–03 Tab, kamera 0 | INFO | Widok z głowy robota: ramię na zielonym tle. Trzymanie klawisza przełącza kamerę tylko raz. |
| 04–05 Tab, kamera 1 | WARNING | Cały obraz jest ciemnoszary, co wygląda jak błąd. To kamera chwytaka (`gripper_camera_rgb`), którą zasłania jednolita powierzchnia. Jej położenie pochodzi z modelu oryginału, więc zostaje bez zmian. |
| 06–07 Tab, kamera 2 | INFO | Dwie szare powierzchnie z bliska: kamera `lidar` przy podstawie robota patrzy na stół. |
| 08–09 Tab, kamera 3 | INFO | Widok z przodu na stół, chwytak, klocek i cel. |
| 10–13 przeciąganie przy kamerze z modelu | INFO | Obraz bez zmian, bo kamera z modelu jest nieruchoma. |
| 14 dwadzieścia kroków środowiska | INFO | Ramię zbliżyło się do kamery. Zielone linie to znacznik ciała mocap z modelu oryginału. |
| 15–16 nieznany klawisz | INFO | Obraz bez zmian. |
| 17–18 Tab po ostatniej kamerze | INFO | Powrót do kamery swobodnej, ramię jest wyciągnięte po krokach środowiska. |
| 19 zmiana rozmiaru na 600x360 | INFO | Obraz wypełnia nowe okno, a robot zachowuje proporcje. |
| 20 Esc | INFO | Okno zniknęło. |
| 21 kroki po zamknięciu | INFO | Ekran pusty, środowisko działa dalej bez wyjątku. |

## Animacja

Zrzuty w chwilach 0, 1, 2, 3, 4 i 5 s, od lewej.

![Zrzuty: animacja](animacja.png)

| Środowisko | Kategoria | Co widać |
| --- | --- | --- |
| `FetchPush-v4` | INFO | Ramię rusza się płynnie nad stołem i obok niego. Klocek leży na stole, w 3. i 4. sekundzie jest strącony obok stołu, a w 5. wraca, bo zaczął się nowy epizod. Kamera i stół są nieruchome. |
| `HalfCheetah-v5` | INFO | Gepard ma w każdej sekundzie inną pozę, stoi na podłodze, a cień i odbicie zgadzają się z pozą. |
| `PointMaze_UMaze-v3` | INFO | Zielona kulka toczy się korytarzem i nie przechodzi przez ściany. Czerwony cel jest nieruchomy do 3. sekundy, a potem zmienia miejsce, bo zaczął się nowy epizod. |

Tempo według `log.txt`, z przerwami na zrzuty: Fetch 118 klatek ze 125 oczekiwanych, gepard 94 ze 100, kulka 473 z 500.
