# Wiedza o projekcie

Cel i zasady projektu oraz spis dokumentów, które je opisują.

## Cel projektu

Gem `rbmujocogym_ai` to implementacja [Gymnasium-Robotics](https://github.com/Farama-Foundation/Gymnasium-Robotics)
w Ruby. Symulację liczy [rb_mujoco](https://rubygems.org/gems/rb_mujoco), a tensory pochodzą
z [rbtorch_ai](https://rubygems.org/gems/rbtorch_ai).

## ROADMAP.md

[ROADMAP.md](ROADMAP.md) dzieli drogę do wersji 1.0.0 na kolejne wersje gema. Służy do trzech rzeczy:

- **wybór pracy**: następna w kolejności jest pierwsza wersja ze stanem „planowana”,
- **zakres**: lista punktów wersji mówi, co ma się w niej znaleźć, a co należy do późniejszych,
- **stan**: `[x]` i „gotowa” oznaczają rzeczy zrobione i sprawdzone, a nie tylko napisane.

Na początku ROADMAP.md są warunki, które musi spełnić gotowa wersja. Plik zmienia się w tym samym pull requeście co kod:
zrobione punkty są odznaczane, a nowe pomysły trafiają do wersji, do której pasują. Zmiany, które już zaszły, opisuje
[CHANGELOG.md](CHANGELOG.md).

## Zasady projektu

### Zależności

- Gem wymaga tylko `rb_mujoco` i `rbtorch_ai`.
- ROS 2 ([rbros2](https://rubygems.org/gems/rbros2)) jest opcjonalny. Wczytuje go dopiero
  `require 'rbmujocogym_ai/ros2'`, a reszta gema działa bez niego.
- Zbiory danych (`require 'rbmujocogym_ai/datasets'`) korzystają z biblioteki systemowej libhdf5, a nie z kolejnego gema
  ani z Pythona. Reszta gema działa bez niej.
- `rbtorchrl_ai` i `rbtransformersrl_ai` służą do uczenia w przykładach i testach. Nie są zależnościami gema.
  Oba pochodzą z rubygems.org.

### Zgodność z oryginałem

- To samo ziarno i te same akcje dają ten sam przebieg co w Pythonie. Sprawdzają to wzorce w `test/fixtures`, które tworzą
  skrypty z katalogu `tools`. Wzorców nie poprawia się ręcznie.
- Celowe różnice i poprawione błędy oryginału są wymienione w [README.md](README.md).

### Kod i testy

- Każda zmiana ma testy, a `bundle exec rake` przechodzi: testy bez błędów i RuboCop bez uwag.
- Wyjątek od reguły RuboCop trafia do `.rubocop.yml` z komentarzem, dlaczego jest potrzebny.
- Każda wersja ma przykład w katalogu `examples`, który naprawdę uczy albo pokazuje nową część. Wyniki w README pochodzą
  z uruchomienia.
- Interfejs graficzny ma też test wizualny według [VISUAL.md](VISUAL.md).
- Kod działa z każdą wersją Ruby od 3.1 do 4.0 i nie wywołuje ostrzeżeń `ruby -w`. CI sprawdza na każdej z nich testy,
  przykłady (`examples`) i czystą instalację. Nowa wersja Ruby trafia do list w `ci.yml`.
- Komentarze i dokumentacja są po polsku, a komunikaty błędów po angielsku.

### Praca nad zmianami

- Zmiany trafiają do gałęzi `main` przez pull requesty, po jednym na wersję. Scala je właściciel repozytorium.
- Opis pull requesta mówi, co sprawdzono, a czego nie.
- CI uruchamia się tylko ręcznie: Actions > CI > Run workflow. Pole `platform` wybiera Linux x86_64, Linux ARM64, prawdziwy
  ROS 2 Jazzy (`ros2`), przykłady (`examples`), tutoriale (`tutorials`), zbiory D4RL porównywane z oryginałem (`minari`) albo Windows. Maszyny GitHuba mają dostęp do
  packages.ros.org i Hugging Face, którego może nie mieć środowisko programisty.
- Wersja jest gotowa, gdy CI przeszło na wszystkich platformach.
- MuJoCo przy niektórych błędach kończy cały proces, więc brak wiersza `runs` w wyniku testów oznacza przerwanie, a nie
  sukces.

### Publiczne API i dokumentacja

- Zasady zgodności wersji są w [README.md](README.md#zgodność-kolejnych-wersji). Zmiana, która je łamie, wymaga 2.0.0.
- Każda publiczna klasa, metoda i stała ma opis. Rzeczy pomocnicze są prywatne (`private_constant`) albo mają `@private`.
  Sprawdza to test, a dokumentację tworzy `bundle exec rake docs`.
- [Tutoriale](tutorials/README.md) mają po 20, 10 i 5 lekcji na trzech poziomach, każdą po polsku i po angielsku. Źródła są
  w `tutorials`, a zbudowana strona w `docs/index.html`, skąd publikuje ją GitHub Pages (gałąź `main`, katalog `/docs`).
  Po zmianie źródeł zapisz też nowy `docs/index.html`.
- Tutoriale sprawdza Gherkin/Cucumber: scenariusz kopiuje kod ze strony, uruchamia go krok po kroku i porównuje wynik.
  Zmiana API, z którego korzystają, wymaga ich ponownego uruchomienia (platforma `tutorials` w CI).
- Kod z README.md i [TUTORIAL.md](TUTORIAL.md) wykonują testy, razem z porównaniem wyniku.

### Wydanie

1. Numer w `lib/rbmujocogym_ai/version.rb`, opis w CHANGELOG.md, zielone CI na `main`.
2. `gem build rbmujocogym_ai.gemspec` i próba w pustym katalogu gemów.
3. `gem push rbmujocogym_ai-WERSJA.gem`, tag `vWERSJA` i wydanie na GitHubie. Robi to właściciel, bo potrzebne jest konto
   RubyGems z MFA. Opublikowanej wersji nie można podmienić.

## VISUAL.md

[VISUAL.md](VISUAL.md) opisuje, jak testować interfejs graficzny. Przeczytaj go przed zmianą okna, kamery, znaczników,
renderera albo strony z tutorialami. Zawiera:

- kiedy test jest potrzebny,
- obsługę myszą i klawiaturą: sekwencja zrzutów ekranu po każdym pojedynczym kroku,
- animację: zrzut co 1 sekundę przez 5 sekund,
- opis zrzutów przez AI w kategoriach INFO, WARNING i ERROR oraz to, co zrobić po każdej z nich,
- polecenie, które wykonuje test, i miejsce na raporty (`visual/WERSJA/README.md`).

Test wizualny uzupełnia testy automatyczne. Zgodność obrazu z Pythonem i to, że rysowanie nie zmienia symulacji,
sprawdza `test/rendering_test.rb`.
