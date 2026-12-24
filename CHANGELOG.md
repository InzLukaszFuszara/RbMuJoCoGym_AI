# Zmiany

## Bez numeru wersji

Zmiany w repozytorium, gem pozostaje ten sam.

- [35 tutoriali](https://inzlukaszfuszara.github.io/RbMuJoCoGym_AI/) po polsku i po angielsku: 20 podstawowych,
  10 średnio zaawansowanych i 5 eksperckich. Strona jest w `docs`, jej źródła w [tutorials](tutorials/README.md).
- CI ma zadanie `tutorials`: instaluje gem według strony i wykonuje każdy tutorial.

## 1.0.3

- Program, który nie zamknął środowiska z `make_vec`, nie kończy się już awarią Ruby. Wątki MuJoCo zatrzymują się
  przed usunięciem biblioteki z pamięci. Wcześniej awaria zdarzała się rzadko, głównie na obciążonym komputerze.
- Nieużywane środowisko z `make_vec` zwalnia wątki i pamięć zestawu symulacji także bez `close`.
- `close` w procesie potomnym (`fork`) nie czeka już bez końca na wątki, które ma tylko proces nadrzędny.

## 1.0.2

- Sprawdzona zgodność z każdą wersją Ruby od 3.1 do 4.0: testy na Linuksie, Windows i z ROS 2, wszystkie przykłady oraz
  czysta instalacja.
- `ruby -w` nie zgłasza już ostrzeżeń o zmianie definicji metod przy pierwszym kroku symulacji.
- Przykład MAPPO uczy się na każdym procesorze. Wcześniej na części z nich nie osiągał celu, niezależnie od wersji Ruby.

## 1.0.1

Poprawki połączenia z rbtorchrl_ai (`require 'rbmujocogym_ai/torchrl'`). Działają z rbtorchrl_ai 1.0.0.

- Środowiska z `wrap_vector` i `wrap_multi_agent` można wznowić z zapisanego uczenia: tak jak w `wrap` zaczynają nowe
  epizody. Wcześniej pierwszy krok po wczytaniu zgłaszał `ResetNeededError`.
- `PixelRenderTransform` i `VideoRecorder` działają ze wszystkimi trzema rodzajami środowisk, gdy `render_mode` to
  `rgb_array` albo `rgbd_tuple`. Wcześniej zgłaszały `NotImplementedError`.
- `wrap_vector(...).to('cuda')` i `wrap_multi_agent(...).to('cuda')` zwracają wszystkie wyniki na wybranym urządzeniu.
  Sprawdzono to na urządzeniu `meta`, bez karty graficznej.
- Nowe ziarno w `wrap_vector` nie przerywa trwających epizodów. Wcześniej po częściowym resecie obserwacje nie
  zgadzały się ze stanem symulacji.
- `with_batch_size`, z którego korzystają planery, zgłasza dla tych środowisk czytelny `NotImplementedError`.

## 1.0.0

Pierwsza wersja na rubygems.org.

- Stabilne API: README opisuje, co jest publiczne i jak zmieniają się kolejne wersje. Stałe i klasy pomocnicze są
  prywatne.
- `check_env` sprawdza własne środowisko, a [TUTORIAL.md](TUTORIAL.md) pokazuje, jak je zbudować.
- Model można podać jako tekst XML zamiast ścieżki.
- Wszystkie środowiska mają `model`, `data`, `simulation`, `dt`, `frame_skip` i `render_mode`. Wcześniej w labiryntach
  i kuchni brakowało niektórych.
- Nieznany `reward_type` zgłasza wszędzie ten sam `ArgumentError`.
- `RbMuJoCoGymAI.spec(id)` zwraca opis zarejestrowanego środowiska.
- Dokumentacja wszystkich klas i metod: `bundle exec rake docs`.
- Przykład `examples/custom_env.rb`: własne środowisko i PPO.

## 0.9.0

Niewydana na rubygems.org.

- Węzeł ROS 2 publikuje czas symulacji w `/clock` (`clock: true`) oraz obraz, głębię i `CameraInfo` (`camera_every:`).
- `realtime:` wykonuje kroki w tempie zegara węzła, niezależnie od wiadomości z akcjami.
- Przykład `examples/ros2_realtime_camera.rb` i `tools/replay_dataset.rb` do sprawdzania zbiorów Minari.
- CI sprawdza Linux x86_64 i ARM64, Windows z Ruby MSVC, prawdziwy ROS 2 Jazzy i zbiory D4RL z serwera Minari.
- Poprawka: OSMesa działa także bez zmiennej `MUJOCO_GL`, gdy nie ma EGL ani ekranu. Wcześniej MuJoCo kończył program.
- Poprawka: użycie OSMesa razem z EGL, GLFW albo oknem w jednym procesie zgłasza `RenderingError`, a nie kończy programu.
- Przykłady i testy korzystają z gema rbtorchrl_ai 1.0 z rubygems.org zamiast z repozytorium.

## 0.8.0

Niewydana na rubygems.org.

- `make_vec` i `VectorEnv`: wiele kopii środowiska w jednym wywołaniu, liczonych razem na wątkach MuJoCo, z trzema
  sposobami rozpoczynania nowych epizodów.
- `require 'rbmujocogym_ai/datasets'`: zapis przebiegów (`Recorder`), odczyt i odtwarzanie zbiorów Minari w HDF5 bez
  Pythona. Wymaga biblioteki systemowej libhdf5.
- `TorchRL.wrap_vector` i `TorchRL.transitions`: wsad środowisk i dane do uczenia offline.
- Krótszy czas kroku: `PointMaze` około dwa razy, Fetch i `AntMaze` o około jedną trzecią.
- `env.spec` zawiera opcje i limit kroków podane w `make`, a Adroit przyjmuje też `initial_state_dict`, jak oryginał.
- Przykład `examples/offline_adroit.rb`: dłoń uczy się otwierać drzwi z gotowego zbioru.

## 0.7.0

Niewydana na rubygems.org.

- `render` w trybach `rgb_array`, `depth_array`, `rgbd_tuple` i `human` dla wszystkich środowisk, także wielu agentów.
- Kamery takie jak w oryginale, kamery z modelu (`camera_id`, `camera_name`) i kamera podążająca za robotem.
- Znaczniki celu w Fetch, Shadow Hand i labiryntach oraz kolory czujników dotyku.
- `Wrappers::PixelObservation` i `TorchRL.wrap(env, from_pixels: true)`: obraz w obserwacji.
- `Rendering.save_png`: zapis obrazu do pliku.
- Przykład `examples/bc_from_pixels.rb`: uczenie z obrazu.
- [VISUAL.md](VISUAL.md): zasady testów wizualnych okna, [KNOWLEDGE.md](KNOWLEDGE.md): cel i zasady projektu.

## 0.6.0

Niewydana na rubygems.org.

- `make_multi_agent`: odpowiednik MaMuJoCo, w którym stawami robota steruje kilku agentów, z własnymi podziałami.
- `ManySegmentAnt`, `ManySegmentSwimmer` i `CoupledHalfCheetah`, który działa z MuJoCo 4.2.0.
- 11 środowisk Gymnasium MuJoCo v5, m.in. `HalfCheetah-v5` i `Humanoid-v5`.
- `TorchRL.wrap_multi_agent`: grupy agentów dla rbtorchrl_ai, przykład `examples/mappo_half_cheetah.rb`.
- Przykład GRPO korzysta z gema rbtransformersrl_ai 1.1 z rubygems.org.
- `AntEnv` ma nowe opcje `healthy_z_range` i `include_contact_forces`.

## 0.5.0

Niewydana na rubygems.org. Pierwsza wersja, obejmuje etapy od 0.1.0 do 0.5.0 z [ROADMAP.md](ROADMAP.md).

- Rdzeń: `RbMuJoCoGymAI.make`, rejestr, `Simulation`, przestrzenie `Box` i `Dict`, `GoalEnv`, limit kroków.
- `Generator`: liczby losowe takie same jak w NumPy.
- Środowiska Fetch, Shadow Hand (także z czujnikami dotyku), PointMaze, AntMaze, Adroit Hand i Franka Kitchen.
- `rbmujocogym_ai/torchrl`: połączenie z rbtorchrl_ai i `Hindsight` (HER).
- `rbmujocogym_ai/ros2`: opcjonalny węzeł ROS 2 dla rbros2 albo rbros2_emulator.
- Przykłady: SAC z HER, PPO w labiryncie, GRPO z modelem językowym, węzeł ROS 2.
- Testy porównują 30 środowisk z oryginalnym Gymnasium-Robotics 1.4.3.
