# language: pl
Funkcja: Tutoriale podstawowe
  Czytelnik kopiuje kod ze strony, uruchamia go zainstalowanym gemem i dostaje te same wyniki.

  Szablon scenariusza: <tutorial>
    Zakładając że otwieram stronę z tutorialami po polsku
    Kiedy wybieram z listy tutorial "<tutorial>"
    I dopisuję kod każdego kroku do pliku i uruchamiam go, za każdym razem dostając wynik ze strony
    I dopisuję rozwiązanie ćwiczenia
    Wtedy program wypisuje na końcu "<wynik>"

    Przykłady:
      | tutorial                        | wynik                                                                                        |
      | Pierwsze środowisko             | 33                                                                                           |
      | Przestrzenie akcji i obserwacji | [17] [348]                                                                                   |
      | Pętla epizodu                   | true                                                                                         |
      | Ziarno i powtarzalność          | 10                                                                                           |
      | Pierwszy regulator              | true                                                                                         |
      | Obserwacja jako tensor          | [3] true                                                                                     |
      | Przegląd robotów                | PointMaze_LargeDense-v3 PointMaze_Large_Diverse_GDense-v3 PointMaze_Large_Diverse_GRDense-v3 |
      | Zobacz robota                   | [200, 200, 3]                                                                                |
      | Ustaw kamerę                    | pendulum_3.png: [360, 480, 3] pendulum_6.png: [360, 480, 3] false                            |
      | Nagroda rzadka i gęsta          | true                                                                                         |
      | Kulka w labiryncie              | 10 / 10                                                                                      |
      | Własny labirynt                 | Unknown maze cells: x                                                                        |
      | Utrzymaj wahadło                | true                                                                                         |
      | Naucz geparda biec              | true                                                                                         |
      | Popchnij klocek                 | 1 / 20                                                                                       |
      | Dłoń Shadow Hand                | [61, 153] 92                                                                                 |
      | Zapisz i przywróć stan          | true                                                                                         |
      | Robot w kuchni                  | 1.0 true                                                                                     |
      | Porównaj polityki               | 20 / 20                                                                                      |
      | Pokaż ruch na jednym obrazie    | [480, 400, 3]                                                                                |
