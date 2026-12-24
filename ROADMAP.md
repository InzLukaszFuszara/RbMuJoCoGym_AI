# Plan rozwoju

Celem jest wersja 1.0.0 z odpowiednikami wszystkich środowisk
[Gymnasium-Robotics](https://github.com/Farama-Foundation/Gymnasium-Robotics) opartych na aktualnym MuJoCo. Punktem
odniesienia jest Gymnasium-Robotics 1.4.3.

Każda wersja jest gotowa, gdy:

1. nowe środowiska dają te same przebiegi co oryginał w `test/fixtures/gymnasium_robotics.json`,
2. `bundle exec rake` przechodzi, a RuboCop nie zgłasza uwag,
3. co najmniej jeden przykład pokazuje, że w nowej części da się uczyć albo jej używać,
4. README i CHANGELOG opisują zmiany.

| Wersja | Temat | Stan |
| --- | --- | --- |
| [0.1.0](#010--rdzeń-i-fetch) | Rdzeń i Fetch | gotowa |
| [0.2.0](#020--shadow-hand) | Shadow Hand | gotowa |
| [0.3.0](#030--labirynty) | Labirynty | gotowa |
| [0.4.0](#040--adroit-hand) | Adroit Hand | gotowa |
| [0.5.0](#050--franka-kitchen-i-połączenia) | Franka Kitchen i połączenia | gotowa |
| [0.6.0](#060--wielu-agentów) | Wielu agentów (MaMuJoCo) | gotowa |
| [0.7.0](#070--obraz) | Obraz | gotowa |
| [0.8.0](#080--szybkość-i-dane) | Szybkość i dane | gotowa |
| [0.9.0](#090--ros-2-i-platformy) | ROS 2 i platformy | gotowa |
| [1.0.0](#100--stabilne-api) | Stabilne API | wydana |
| [1.0.2](#102--zgodność-z-ruby-31-40) | Zgodność z Ruby 3.1–4.0 | wydana |
| [1.0.3](#103--koniec-programu-bez-close) | Koniec programu bez `close` | gotowa |
| [Tutoriale](#tutoriale) | 35 lekcji po polsku i po angielsku | czekają na publikację |

Wersje od 0.1.0 do 0.5.0 powstały razem i zostaną wydane jako 0.5.0.

## 0.1.0 – rdzeń i Fetch

- [x] `Simulation`: model i dane MuJoCo z gema rb_mujoco, zwalniane przez `close`
- [x] Przestrzenie `Box` i `Dict`, interfejs `GoalEnv`, rejestr i `make`, limit kroków
- [x] Generator liczb zgodny z NumPy (PCG64, rozkład jednostajny, normalny i całkowity)
- [x] Obroty: macierze, kwaterniony i kąty Eulera
- [x] `FetchReach`, `FetchPush`, `FetchSlide`, `FetchPickAndPlace`, nagroda rzadka i gęsta
- [x] Narzędzie zapisujące wyniki oryginału do testów

## 0.2.0 – Shadow Hand

- [x] `HandReach`
- [x] `HandManipulateBlock`, `HandManipulateEgg`, `HandManipulatePen` z odmianami celu
- [x] Czujniki dotyku: `BooleanTouchSensors` i `ContinuousTouchSensors`

## 0.3.0 – labirynty

- [x] `Maze`: mapa zamieniana na model MuJoCo, własne mapy, wybór startu i celu
- [x] `PointMaze` i `AntMaze` na wszystkich mapach oryginału

## 0.4.0 – Adroit Hand

- [x] `AdroitHandDoor`, `AdroitHandHammer`, `AdroitHandPen`, `AdroitHandRelocate`
- [x] Zapis i odtwarzanie pełnego stanu

## 0.5.0 – Franka Kitchen i połączenia

- [x] `FrankaKitchen` z siedmioma zadaniami i szumem robota
- [x] `TorchRL.wrap` i `TorchRL::Hindsight` dla RbTorchRL_AI
- [x] Przykłady: SAC z HER, PPO, GRPO z RbTransformersRL_AI
- [x] Opcjonalny węzeł ROS 2 dla rbros2, sprawdzony na emulatorze

## 0.6.0 – wielu agentów

- [x] Środowiska bazowe z Gymnasium: `Ant`, `HalfCheetah`, `Hopper`, `Humanoid`, `HumanoidStandup`, `Reacher`,
      `Swimmer`, `Pusher`, `Walker2d`, `InvertedPendulum`, `InvertedDoublePendulum`
- [x] Podział stawów między agentów (`obsk`) i obserwacja sąsiadów, także własne podziały
- [x] `ManySegmentSwimmer`, `ManySegmentAnt`, `CoupledHalfCheetah`
- [x] Interfejs równoległy na wzór PettingZoo i grupy agentów w `TorchRL.wrap_multi_agent`
- [x] Przykład: MAPPO z RbTorchRL_AI

## 0.7.0 – obraz

- [x] `render` w trybach `rgb_array` i `depth_array` przez renderer z rb_mujoco
- [x] Znaczniki celu w Fetch, Shadow Hand i labiryntach
- [x] Tryb `human` w oknie jako część opcjonalna
- [x] Testy wizualne okna według [VISUAL.md](VISUAL.md)
- [x] Przykład: uczenie z obrazu

## 0.8.0 – szybkość i dane

- [x] `VectorEnv`: wiele kopii środowiska w jednym wywołaniu, także na kilku wątkach MuJoCo
- [x] Krótszy czas kroku w małych środowiskach, zwłaszcza `PointMaze`
- [x] Zapis przebiegów oraz odtwarzanie zbiorów Minari dla Adroit, labiryntów i kuchni
- [x] Przykład: uczenie offline na zbiorze Adroit

## 0.9.0 – ROS 2 i platformy

- [x] Odtworzenie prawdziwych zbiorów D4RL z serwera Minari
- [x] Testy z prawdziwym ROS 2 Jazzy i gemem rbros2
- [x] Czas symulacji w temacie `/clock` i obraz z kamery w `sensor_msgs/msg/Image`
- [x] Sterowanie w czasie rzeczywistym zegarem węzła
- [x] CI na Linuksie x86_64 i ARM64 oraz na Windows; macOS dopiero, gdy obsłuży go rbtorch_ai

## 1.0.0 – stabilne API

- [x] Przegląd nazw i opcji, zasady zgodności kolejnych wersji
- [x] Dokumentacja wszystkich klas i tutorial tworzenia własnego środowiska
- [x] Wydanie na [rubygems.org](https://rubygems.org/gems/rbmujocogym_ai)

## 1.0.2 – zgodność z Ruby 3.1–4.0

- [x] Testy na Ruby 3.1, 3.2, 3.3, 3.4 i 4.0: Linux x86_64 i ARM64, Windows, ROS 2 Jazzy
- [x] Wszystkie przykłady na każdej z tych wersji
- [x] Czysta instalacja gema na każdej z tych wersji
- [x] Brak ostrzeżeń Ruby w kodzie gema (`ruby -w`)

## 1.0.3 – koniec programu bez `close`

- [x] Program z niezamkniętym `make_vec` kończy się bez awarii
- [x] Nieużywane środowiska z `make_vec` zwalniają swoje wątki
- [x] Proces potomny nie czeka na wątki rodzica

## Tutoriale

Strona nie zmienia gema, więc nie ma numeru wersji.

- [x] 20 lekcji podstawowych, 10 średnio zaawansowanych i 5 eksperckich w React i Bootstrap
- [x] Scenariusze Gherkin/Cucumber, które wykonują każdą lekcję w obu językach
- [ ] Publikacja na GitHub Pages

## Poza zakresem

- Starsze wersje środowisk oparte na `mujoco_py`, których Gymnasium-Robotics też już nie rozwija.
