# Test wizualny 0.9.0

Data: 2026-12-23. Obraz z tematu `~/camera/image_raw`, 320x240, emulator ROS 2, OSMesa. Sześć obrazów, po jednym na sekundę
symulacji od 0 do 5 s, zapisał `examples/ros2_realtime_camera.rb`. Opisało je AI według [VISUAL.md](../../VISUAL.md).
Wynik: 0 ERROR, 0 WARNING. Okno trybu `human` nie zmieniło się od [0.7.0](../0.7.0/README.md), więc go nie powtarzano.

![Obraz z kamery co sekundę](kamera.png)

| Czas | Kategoria | Co widać |
| --- | --- | --- |
| 0 s | INFO | Cały robot, stół i czerwony cel na blacie, chwytak wisi nad nim. Kolory i kierunek obrazu są poprawne. |
| 1 s | INFO | Chwytak zjechał do celu i go zasłania. Tło i kamera bez zmian. Zielone linie to znacznik ciała mocap z modelu. |
| 2 s | INFO | Nowy epizod: ramię wróciło do pozycji początkowej, celu nie widać za chwytakiem. |
| 3 s | INFO | Chwytak podniósł się do nowego celu, który widać przy palcach. |
| 4 s | INFO | Kolejny epizod: ramię w pozycji początkowej, cel po prawej stronie chwytaka. |
| 5 s | INFO | Chwytak jest przy celu. |

5 s symulacji trwało 5,0 s, a odebrano wszystkie sześć obrazów.
