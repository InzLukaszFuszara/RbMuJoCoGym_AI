# Wiedza o projekcie

Spis dokumentów z zasadami pracy w tym repozytorium.

## VISUAL.md

[VISUAL.md](VISUAL.md) opisuje, jak testować interfejs graficzny. Przeczytaj go przed zmianą okna, kamery, znaczników
albo renderera. Zawiera:

- kiedy test jest potrzebny,
- obsługę myszą i klawiaturą: sekwencja zrzutów ekranu po każdym pojedynczym kroku,
- animację: zrzut co 1 sekundę przez 5 sekund,
- opis zrzutów przez AI w kategoriach INFO, WARNING i ERROR oraz to, co zrobić po każdej z nich,
- polecenie, które wykonuje test, i miejsce na raporty (`visual/WERSJA/README.md`).

Test wizualny uzupełnia testy automatyczne. Zgodność obrazu z Pythonem i to, że rysowanie nie zmienia symulacji,
sprawdza `test/rendering_test.rb`.
