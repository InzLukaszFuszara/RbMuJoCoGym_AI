# language: pl
Funkcja: Tutoriale średnio zaawansowane
  Czytelnik kopiuje kod ze strony, uruchamia go zainstalowanym gemem i dostaje te same wyniki.

  Szablon scenariusza: <tutorial>
    Zakładając że otwieram stronę z tutorialami po polsku
    Kiedy wybieram z listy tutorial "<tutorial>"
    I dopisuję kod każdego kroku do pliku i uruchamiam go, za każdym razem dostając wynik ze strony
    I dopisuję rozwiązanie ćwiczenia
    Wtedy program wypisuje na końcu "<wynik>"

    Przykłady:
      | tutorial                       | wynik                      |
      | Własne środowisko              | The observation from reset |
      | Środowisko z celem             | [0.0, -1.0]                |
      | Wiele kopii naraz              | 400 420                    |
      | Nakładki                       | true                       |
      | Podnieś i przenieś             | true                       |
      | Znajdź drogę w labiryncie      | 16                         |
      | Zmień prawa fizyki             | true                       |
      | Nagraj zbiór danych            | true                       |
      | Kilku agentów w jednym robocie | 3 [8]                      |
      | Uczenie bez gradientu          | 38400                      |
