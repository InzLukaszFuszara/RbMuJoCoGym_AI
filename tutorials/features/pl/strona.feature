# language: pl
Funkcja: Strona z tutorialami
  Strona działa z pliku na dysku, po polsku i po angielsku.

  Szablon scenariusza: Komplet tutoriali <język>
    Zakładając że otwieram stronę z tutorialami <język>
    Wtedy widzę 20 tutoriali na poziomie "<podstawowy>"
    I widzę 10 tutoriali na poziomie "<średni>"
    I widzę 5 tutoriali na poziomie "<ekspercki>"

    Przykłady:
      | język        | podstawowy | średni               | ekspercki |
      | po polsku    | Podstawowy | Średnio zaawansowany | Ekspercki |
      | po angielsku | Basic      | Intermediate         | Expert    |

  Scenariusz: Zmiana języka zostawia czytelnika w tym samym tutorialu
    Zakładając że otwieram stronę z tutorialami po polsku
    Kiedy wybieram z listy tutorial "Pierwsze środowisko"
    I przełączam język na "EN"
    Wtedy widzę nagłówek "Your first environment"
    Kiedy przełączam język na "PL"
    Wtedy widzę nagłówek "Pierwsze środowisko"

  Scenariusz: Tutorial zaczyna się od góry, a powrót prowadzi w to samo miejsce listy
    Zakładając że otwieram stronę z tutorialami po polsku
    Kiedy wybieram z listy tutorial "Symulacja jako robot ROS 2"
    Wtedy strona jest przewinięta na początek
    Kiedy wracam w przeglądarce
    Wtedy widzę na ekranie tutorial "Symulacja jako robot ROS 2"

  Scenariusz: Strona pamięta ukończone tutoriale
    Zakładając że otwieram stronę z tutorialami po polsku
    Kiedy wybieram z listy tutorial "Pierwsze środowisko"
    I klikam przycisk "Oznacz jako ukończony"
    I otwieram stronę ponownie
    Wtedy postęp poziomu "Podstawowy" to "1 / 20 ukończone"

  Scenariusz: Cały program do pobrania
    Zakładając że otwieram stronę z tutorialami po polsku
    Kiedy wybieram z listy tutorial "Symulacja jako robot ROS 2"
    Wtedy pobrany plik zawiera kod wszystkich kroków

  Scenariusz: Czytanie na telefonie
    Zakładając że otwieram stronę z tutorialami po polsku
    Wtedy każdy tutorial da się przeczytać na telefonie
