# Zasady testów wizualnych

Dotyczą każdego interfejsu graficznego w tym repozytorium. Teraz są nimi okno trybu `human`,
obraz z kamery w ROS 2 i strona z tutorialami. Test polega na zrobieniu
sekwencji zrzutów ekranu i opisaniu ich przez AI w kategoriach INFO, WARNING i ERROR.

## Kiedy testować

Przed każdym pull requestem, który zmienia okno, kamerę, znaczniki, renderer, wygląd modeli albo wygląd
i obsługę strony z tutorialami.

## Obsługa myszą i klawiaturą

1. Po **każdym** kroku użycia myszy lub klawiatury zrób sekwencję trzech zrzutów całego ekranu: po 1, 3 i 6 kolejnych
   klatkach. Sekwencja pokazuje, czy zmiana jest trwała i czy obraz nie miga.
2. Osobnym krokiem jest każde: przesunięcie myszy, naciśnięcie przycisku, przeciągnięcie, puszczenie przycisku, obrót
   kółka, naciśnięcie i puszczenie klawisza, zmiana rozmiaru oraz zamknięcie okna.
3. Sprawdź też działania, które nic nie powinny zmienić: ruch myszy bez przycisku, nieznany klawisz, przeciąganie
   przy kamerze z modelu i kroki środowiska po zamknięciu okna.
4. Klawisz naciśnij także krótko, w czasie krótszym niż jedna klatka.

## Animacja

1. Środowisko ma działać bez przerwy przez 5 sekund, a zrzut powstaje **co 1 sekundę**: w chwilach 0, 1, 2, 3, 4 i 5 s,
   razem sześć zrzutów.
2. Sprawdź co najmniej trzy środowiska z różnych rodzin.
3. Porównaj sąsiednie zrzuty: robot ma się poruszać, kolejne pozy mają do siebie pasować, a tło, znacznik celu
   i kamera mają zmieniać się tylko wtedy, gdy powinny, np. po nowym epizodzie.
4. Porównaj w `log.txt` liczbę klatek z oczekiwaną, czyli 5 s podzielone przez `env.dt`.

Obraz z kamery w ROS 2 sprawdza się tak samo, ale na plikach odebranych z tematu:
`RBROS2_BACKEND=emulator bundle exec ruby -Ilib examples/ros2_realtime_camera.rb 5` zapisuje je w `tmp/ros2_camera`.

## Opis zrzutów

AI ogląda każdą sekwencję i zapisuje dla niej jeden wiersz: krok, kategoria, co widać i czego oczekiwano. Opis powstaje
z obrazu, a liczby z `log.txt` tylko go potwierdzają.

| Kategoria | Znaczenie | Co dalej |
| --- | --- | --- |
| INFO | Obraz jest zgodny z oczekiwaniem. | Nic. |
| WARNING | Interfejs działa, ale coś może mylić lub przeszkadzać. | Opisz w raporcie przyczynę i decyzję. |
| ERROR | Brak reakcji, zła reakcja, błędny lub pusty obraz, wyjątek. | Popraw i powtórz całą część testu. |

Pull request nie może mieć otwartego ERROR. Znaleziony i poprawiony ERROR zostaje w raporcie razem z przyczyną.

## Jak uruchomić

Potrzebne są GLFW, Xvfb, openbox, xdotool i ImageMagick
(`apt install libglfw3 xvfb openbox xdotool imagemagick`).

```sh
xvfb-run -a -s '-screen 0 640x620x24' sh -c \
  'openbox & sleep 1; bundle exec ruby -Ilib tools/visual_window.rb tmp/visual/mysz FetchPush-v4 mysz'
```

Ostatni argument to część testu: `mysz`, `klawiatura` albo `animacja`. Pasek jednej sekwencji ma nazwę kroku, np.
`05_lewy_w_prawo_przesuniety.png`. Animacje mierz pojedynczo, bo inne programy spowalniają okno.

Strona z tutorialami potrzebuje Node.js i Chromium. Części testu to `mysz`, `klawiatura`, `telefon` i `motyw`:

```sh
cd tutorials && npm ci && npx playwright install chromium
node scripts/visual.mjs ../tmp/visual/strona mysz
```

## Raporty

Raport każdej wersji jest w `visual/WERSJA/README.md` razem z arkuszami zrzutów. Okno:
[visual/0.7.0/README.md](visual/0.7.0/README.md), obraz w ROS 2: [visual/0.9.0/README.md](visual/0.9.0/README.md), strona
z tutorialami: [visual/tutoriale/README.md](visual/tutoriale/README.md).
