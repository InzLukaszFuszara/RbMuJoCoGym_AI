# language: pl
Funkcja: Tutoriale eksperckie
  Czytelnik kopiuje kod ze strony, uruchamia go zainstalowanym gemem i dostaje te same wyniki.

  Szablon scenariusza: <tutorial>
    Zakładając że otwieram stronę z tutorialami po polsku
    Kiedy wybieram z listy tutorial "<tutorial>"
    I dopisuję kod każdego kroku do pliku i uruchamiam go, za każdym razem dostając wynik ze strony
    I dopisuję rozwiązanie ćwiczenia
    Wtedy program wypisuje na końcu "<wynik>"

    Przykłady:
      | tutorial                   | wynik  |
      | SAC z HER                  | true   |
      | PPO na własnym środowisku  | true   |
      | Robot                      | true   |
      | Planowanie w symulacji     | 192000 |
      | Symulacja jako robot ROS 2 | true   |
