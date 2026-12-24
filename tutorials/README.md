# Tutoriale RbMuJoCoGym_AI

35 tutoriali po polsku i po angielsku: 20 podstawowych, 10 średnio zaawansowanych i 5 eksperckich.
Czytaj je na [stronie projektu](https://inzlukaszfuszara.github.io/RbMuJoCoGym_AI/) albo otwórz w przeglądarce plik docs/index.html (bez serwera i Node.js).
GitHub Pages publikuje katalog docs z gałęzi main po każdym scaleniu.

35 tutorials in Polish and English: 20 basic, 10 intermediate and 5 expert ones.
Read them on the [project site](https://inzlukaszfuszara.github.io/RbMuJoCoGym_AI/) or open docs/index.html in a browser (no server or Node.js needed).

## Zmiana treści

Każdy tutorial to jeden plik `content/NN-nazwa.yml` z tekstem w obu językach, wspólnym kodem i jego wynikiem (`output`).
Strona (React i Bootstrap) jest w `src`. Potrzebujesz Node.js 22 lub nowszego i zainstalowanego gema.

```sh
npm ci
npm run dev                     # podgląd na żywo
npm run outputs                 # porównaj wyniki programów z polami output
npm run outputs -- --write 03   # zapisz wyniki tutorialu 03, potem przejrzyj je w git diff
npm run build                   # odtwórz docs/index.html; zapisz ten plik w repozytorium
```

Obraz pod krokiem opisuje pole `image`. Plik PNG zapisuje kod kroku, a `--write` kopiuje go do `content/images`.

Nie wypisuj w kodzie wartości zależnych od procesora, liczby wątków lub wersji Ruby: surowych liczb losowych, wyników uczenia
ani całych obiektów Hash. Zamiast nich wypisz wartość zaokrągloną albo wynik porównania z zapasem. Środowisko z `make_vec`
zamykaj przez `at_exit { envs.close }`: w wersjach gema do 1.0.2 program, który skończył się z działającymi wątkami
MuJoCo, czasem kończył się awarią Ruby (3 razy na 150 prób w teście obciążeniowym).

## Testy

Scenariusze Gherkin w `features` otwierają docs/index.html w Chromium i robią to, co czytelnik: wybierają tutorial z listy,
klikają „Kopiuj”, dopisują kod do pliku, uruchamiają go po każdym kroku i porównują wynik ze stroną, a na końcu wykonują
rozwiązanie ćwiczenia. Każdy tutorial przechodzi w obu językach.

```sh
npx playwright install chromium # raz
npm run test:install            # instaluje gem według strony Instalacja w tutorials/.home, trwa kilka minut
npm test                        # buduje stronę i uruchamia pozostałe scenariusze
npm test -- --name 'Pierwsze środowisko'
```

`npm test` używa gema z `tutorials/.home`, a gdy tego katalogu nie ma, gema zainstalowanego w systemie.

Wygląd i obsługę strony sprawdza `scripts/visual.mjs` według [VISUAL.md](../VISUAL.md), a wyniki opisuje
[raport](../visual/tutoriale/README.md). Na Ruby 3.1 ustaw `MISSING_GEMS=rbros2_emulator`, bo emulator wymaga Ruby 3.2.
W CI wszystko to robi platforma `tutorials`.
