# RbMuJoCoGym_AI

Gem `rbmujocogym_ai` to port biblioteki [Gymnasium-Robotics](https://github.com/Farama-Foundation/Gymnasium-Robotics)
do Ruby: środowiska robotyczne do uczenia ze wzmocnieniem. Symulację liczy MuJoCo przez gem
[rb_mujoco](https://rubygems.org/gems/rb_mujoco), a obserwacje są tensorami
[rbtorch_ai](https://rubygems.org/gems/rbtorch_ai). Python nie jest potrzebny.

Dla tego samego ziarna i tych samych akcji środowiska dają te same przebiegi co Gymnasium-Robotics 1.4.3
([szczegóły](#zgodność-z-gymnasium-robotics)). Kolejne wersje
opisuje [ROADMAP.md](ROADMAP.md).

Naukę zacznij od [35 tutoriali](https://inzlukaszfuszara.github.io/RbMuJoCoGym_AI/) po polsku i po angielsku, od pierwszego
kroku symulacji po uczenie ze wzmocnieniem i ROS 2. Bez internetu otwórz w przeglądarce plik
[docs/index.html](docs/index.html).

## Instalacja

Potrzebujesz Ruby 3.1 lub nowszego oraz bibliotek:

1. MuJoCo 4.2.0 i zmiennej `MUJOCO_LIB`, według
   [instrukcji rb_mujoco](https://github.com/InzLukaszFuszara/RbMuJoCo_AI/blob/main/BUILDING_LINUX.md),
2. LibTorch 2.15.0 i gema rbtorch_ai, według
   [instrukcji rbtorch_ai](https://github.com/InzLukaszFuszara/RbTorch_AI/blob/main/BUILDING_LINUX.md).

Potem zainstaluj gem:

```sh
gem install rbmujocogym_ai
```

| System | Stan |
| --- | --- |
| Ubuntu 24.04 x86_64 i ARM64 | wszystkie testy na Ruby 3.1, 3.2, 3.3, 3.4 i 4.0 |
| Windows x86_64, Ruby 3.1–4.0 z MSVC (`x64-mswin64`) | testy bez obrazu i zbiorów danych |
| macOS | nie działa, bo nie obsługuje go rbtorch_ai |

Gem działa tak samo na każdej wersji Ruby od 3.1 do 4.0. Wyjątkiem jest `rbros2_emulator`, który wymaga Ruby 3.2. Na 3.1
warstwa ROS 2 działa z prawdziwym ROS 2 i gemem rbros2 1.3.2.

Do rysowania obrazu potrzebna jest jedna z bibliotek OpenGL: EGL, GLFW albo OSMesa. Okno na żywo wymaga GLFW i ekranu.
Zbiory danych wymagają biblioteki HDF5 (`apt install libhdf5-dev` albo `brew install hdf5`).

## Pierwsze kroki

```ruby
require 'rbmujocogym_ai'

env = RbMuJoCoGymAI.make('FetchReach-v4')
observation, _info = env.reset(seed: 42)
p observation[:observation].sizes # [10]

loop do
  # Ruch w stronę celu: trzy przesunięcia chwytaka i rozwarcie palców.
  offset = observation[:desired_goal] - observation[:achieved_goal]
  action = [*RbMuJoCoGymAI::Tensors.floats(offset * 10.0), 0.0]
  observation, _reward, terminated, truncated, info = env.step(action)
  break p(info[:is_success]) if terminated || truncated # true
end
env.close
```

Akcja może być tablicą albo tensorem. `RbMuJoCoGymAI.env_ids` podaje wszystkie nazwy środowisk. Opcja
`max_episode_steps: false` wyłącza limit kroków, a pozostałe opcje trafiają do konstruktora środowiska.

## Środowiska

| Rodzina | Nazwy | Zadanie |
| --- | --- | --- |
| Fetch | `FetchReach-v4`, `FetchPush-v4`, `FetchSlide-v4`, `FetchPickAndPlace-v4` | ramię sięga do celu, pcha, ślizga i podnosi klocek |
| Shadow Hand | `HandReach-v3`, `HandManipulateBlock-v1`, `HandManipulateEgg-v1`, `HandManipulatePen-v1` oraz odmiany `Rotate…` i `Full` | dłoń ustawia palce albo obraca przedmiot |
| Shadow Hand z dotykiem | `HandManipulateBlock_BooleanTouchSensors-v1`, `HandManipulateBlock_ContinuousTouchSensors-v1` i podobne | to samo z 92 czujnikami dotyku |
| Labirynty | `PointMaze_UMaze-v3`, `AntMaze_UMaze-v5` oraz `Open`, `Medium`, `Large` z odmianami `Diverse_G` i `Diverse_GR` | kulka albo mrówka dociera do celu |
| Adroit | `AdroitHandDoor-v2`, `AdroitHandHammer-v2`, `AdroitHandPen-v2`, `AdroitHandRelocate-v2` | dłoń otwiera drzwi, wbija gwóźdź, obraca długopis, przenosi piłkę |
| Franka Kitchen | `FrankaKitchen-v1` | ramię wykonuje do siedmiu zadań w kuchni |
| Gymnasium MuJoCo | `Ant-v5`, `HalfCheetah-v5`, `Hopper-v5`, `Humanoid-v5`, `HumanoidStandup-v5`, `Walker2d-v5`, `Swimmer-v5`, `Reacher-v5`, `Pusher-v5`, `InvertedPendulum-v5`, `InvertedDoublePendulum-v5` | robot biegnie, płynie, wstaje, sięga albo utrzymuje równowagę |

Fetch, Shadow Hand i labirynty mają domyślnie nagrodę rzadką, a z dopiskiem `Dense` gęstą (`FetchPushDense-v4`).
Adroit odwrotnie: domyślnie gęstą, a z dopiskiem `Sparse` rzadką (`AdroitHandDoorSparse-v2`).

### Własne środowisko

[TUTORIAL.md](TUTORIAL.md) pokazuje krok po kroku, jak zbudować środowisko z własnego modelu MuJoCo, zarejestrować je
przez `register` i sprawdzić przez `check_env`.

### Cele

Obserwacja środowiska z celem to `Hash` z kluczami `:observation`, `:achieved_goal` i `:desired_goal`. Nagrodę można
policzyć ponownie dla innego celu, także dla całego wsadu naraz:

```ruby
env = RbMuJoCoGymAI.make('FetchPush-v4')
achieved = RbTorchAI.zeros([5, 3])
p env.compute_reward(achieved, achieved + 1.0).sizes # [5]
p env.compute_reward([0.0, 0.0, 0.0], [0.0, 0.0, 0.0]) # 0.0
env.close
```

### Labirynty

W mapie 1 oznacza ścianę, 0 wolne pole, `'r'` miejsce startu, `'g'` cel, a `'c'` jedno i drugie.

```ruby
map = [[1, 1, 1, 1, 1],
       [1, 'r', 0, 'g', 1],
       [1, 1, 1, 1, 1]]
env = RbMuJoCoGymAI.make('PointMaze_UMaze-v3', maze_map: map, continuing_task: false)
env.reset(seed: 0)
observation, = env.reset(options: { reset_cell: [1, 1], goal_cell: [1, 2] })
p observation[:desired_goal].sizes # [2]
env.close
```

### Kuchnia i Adroit

```ruby
kitchen = RbMuJoCoGymAI.make('FrankaKitchen-v1', tasks_to_complete: ['microwave', 'kettle'])
_observation, info = kitchen.reset(seed: 0)
p info[:tasks_to_complete].size # 2
kitchen.close

door = RbMuJoCoGymAI.make('AdroitHandDoor-v2')
door.reset(seed: 0)
state = door.env_state                         # zapis pełnego stanu
door.step([0.0] * 28)
door.reset(options: { initial_state: state })  # powrót do niego
door.close
```

### Wielu agentów

`make_multi_agent` to odpowiednik MaMuJoCo: stawami jednego robota steruje kilku agentów. Interfejs jest taki jak
`ParallelEnv` z PettingZoo, więc obserwacje, akcje, nagrody i końce epizodu to `Hash` z kluczami agentów.

```ruby
env = RbMuJoCoGymAI.make_multi_agent('Ant', '4x2', agent_obsk: 1) # czterech agentów, każdy z jedną nogą
observations, _infos = env.reset(seed: 0)
p observations.keys # [:agent_0, :agent_1, :agent_2, :agent_3]
actions = env.action_spaces.transform_values(&:sample)
_observations, rewards, _terminated, _truncated, _infos = env.step(actions)
p rewards.size # 4
env.close
```

| Robot | Podziały |
| --- | --- |
| `Ant` | `2x4`, `2x4d`, `4x2` |
| `HalfCheetah` | `2x3`, `6x1` |
| `Hopper` | `3x1` |
| `Humanoid`, `HumanoidStandup` | `9\|8` |
| `Walker2d` | `2x3` |
| `Reacher`, `Swimmer` | `2x1` |
| `Pusher` | `3p` |
| `CoupledHalfCheetah` (dwa gepardy połączone ścięgnem) | `1p1` |
| `ManySegmentAnt`, `ManySegmentSwimmer` | liczba agentów x liczba segmentów, np. `10x2` |

`agent_obsk` określa, jak odległe stawy widzi agent: 0 to tylko własne, 1 to także sąsiednie. Bez podziału jeden agent
steruje całym robotem. Własny podział przyjmuje opcja `factorization:` (`Envs::Factorization` z elementami `Envs::Node`).
`state` zwraca pełny stan, a metody `map_…` przeliczają akcje i obserwacje między agentami a całym robotem.

## Wiele kopii naraz

`make_vec` tworzy kilka kopii środowiska i liczy ich kroki razem na wątkach MuJoCo. Wyniki są co do bitu takie same jak
z osobnych środowisk, a wsady mają wymiar środowisk na początku:

```ruby
env = RbMuJoCoGymAI.make_vec('FetchReach-v4', 8)
observations, _infos = env.reset(seed: 0) # ziarna od 0 do 7
p observations[:observation].sizes # [8, 10]
_observations, rewards, _terminated, _truncated, infos = env.step(env.sample_actions)
p [rewards.sizes, infos.size] # [[8], 8]
env.close
```

`threads:` ustala liczbę wątków. Domyślnie jest ich tyle co procesorów, a w małych środowiskach, takich jak `PointMaze`,
w których kopiowanie stanu trwa dłużej niż symulacja, zostaje jeden. `autoreset:` decyduje, co dzieje się po końcu epizodu:

| `autoreset` | Działanie |
| --- | --- |
| `:next_step` (domyślnie) | następny `step` pomija akcję i zwraca początek nowego epizodu z nagrodą 0 |
| `:same_step` | ten sam `step` zwraca początek nowego epizodu, a ostatnia obserwacja jest w `info[:final_observation]` |
| `:disabled` | trzeba wywołać `reset(mask: [...])` dla zakończonych środowisk |

Własne środowisko albo nakładki przyjmuje `RbMuJoCoGymAI::VectorEnv.new(8) { ... }`; blok tworzy jedną kopię.

## Zbiory danych

`require 'rbmujocogym_ai/datasets'` pozwala zapisywać przebiegi i czytać zbiory w formacie
[Minari](https://minari.farama.org) (HDF5), bez Pythona. `Recorder` zapamiętuje epizody, a `replay` powtarza zapisany
epizod w symulacji i podaje największą różnicę względem zapisu:

```ruby
require 'tmpdir'
require 'rbmujocogym_ai/datasets'

recorder = RbMuJoCoGymAI::Datasets::Recorder.new(RbMuJoCoGymAI.make('AdroitHandDoor-v2', max_episode_steps: 20))
recorder.reset(seed: 0)
20.times { recorder.step(recorder.action_space.sample) }
Dir.mktmpdir do |directory|
  dataset = recorder.save('door/losowe-v0', directory: File.join(directory, 'losowe-v0'), algorithm_name: 'losowa')
  p dataset[0].observations.sizes # [21, 39]
  env = dataset.make_env
  p RbMuJoCoGymAI::Datasets.replay(dataset[0], env).match? # true
  env.close
end
recorder.close
```

Bez `directory:` zbiór trafia do katalogu Minari (`~/.minari/datasets` albo `MINARI_DATASETS_PATH`), a
`Datasets.open('door/losowe-v0')` go otwiera. Tak samo otwiera się zbiory pobrane poleceniem
`minari download D4RL/door/human-v2`. Jeśli zbiór powstał w starszej wersji środowiska, podaj nową:
`dataset.make_env(id: 'AdroitHandDoor-v2')`; przebiegi mogą się wtedy różnić.

- Zbiory zapisane w Pythonie dla Adroit, labiryntu i kuchni odtwarzają się w gemie z różnicą poniżej 1e-9, a zbiory
  zapisane przez gem wczytuje Minari 0.6.0 (`tools/check_minari.py`). Sprawdzono też prawdziwe zbiory
  D4RL, po pięć epizodów: `door`, `pen`, `hammer` i `relocate/human-v2`, `pointmaze/umaze-v2` oraz `kitchen/complete-v2`.
  Gem odtwarza je tak samo jak oryginał z MuJoCo 4.2.0. Obaj odbiegają od zapisu, bo zbiory powstały w starszych wersjach:
  dokładnie powtarza się tylko pierwszy epizod labiryntu, a np. w `pen` przebieg szybko staje się inny. Do uczenia offline
  to nie przeszkadza, bo korzysta ono z zapisu. Porównanie robią `tools/replay_dataset.rb` i `tools/replay_dataset.py`.
- Akcje są zapisywane w typie przestrzeni akcji, zwykle `float32`. Akcja podana dokładniej odtwarza się z małą różnicą.
- `info` z `reset` nie ma niektórych wpisów, np. `success` w Adroit. W zbiorze jest wtedy na początku `false` albo NaN.
- W zapisanych zbiorach nie ma klasy środowiska z Pythona, więc zamiast `recover_environment` użyj w Pythonie
  `gym.make(dataset.env_spec.id)`.
- Nie działają zbiory z obrazami JPEG ani w formacie Arrow.

## Obraz

```ruby
require 'tmpdir'

env = RbMuJoCoGymAI.make('FetchPush-v4', render_mode: 'rgb_array', width: 320, height: 240)
env.reset(seed: 0)
image = env.render
p image.sizes # [240, 320, 3]
RbMuJoCoGymAI::Rendering.save_png(image, File.join(Dir.tmpdir, 'fetch.png'))
env.close
```

| `render_mode` | Wynik `render` |
| --- | --- |
| `rgb_array` | tensor `uint8` [wysokość, szerokość, 3] |
| `depth_array` | tensor `float32` [wysokość, szerokość], od 0 (blisko) do 1 (daleko), nieliniowo jak w buforze OpenGL |
| `rgbd_tuple` | tablica z oboma powyższymi |
| `human` | okno, w którym każdy `reset` i `step` rysuje klatkę; wynikiem jest `nil` |

W oknie lewy przycisk myszy obraca kamerę, prawy ją przesuwa, a kółko przybliża. Tab przełącza kamery modelu, a Esc
zamyka okno. Środowisko działa potem dalej, już bez obrazu.

`camera_name:` albo `camera_id:` wybiera kamerę z modelu. `default_camera_config:` zmienia ustawienia kamery swobodnej:
`distance`, `azimuth`, `elevation` i `lookat`, a `trackbodyid: 1` każe jej podążać za ciałem o tym numerze. Znacznik celu
jest rysowany na kopii stanu, więc obraz nie zmienia przebiegu symulacji.

Zmienna `MUJOCO_GL` wybiera bibliotekę: `egl`, `glfw` albo `osmesa` (rysowanie na procesorze). Bez niej gem bierze pierwszą,
która działa. Program może używać albo OSMesa, albo EGL, GLFW i okna, a ich połączenie w jednym procesie zgłasza
`RenderingError`. Wszystkie wywołania `render` jednego środowiska muszą pochodzić z jednego wątku, a zasoby zwalnia `close`.

## Uczenie z RbTorchRL_AI

`RbMuJoCoGymAI::TorchRL.wrap` zamienia środowisko na `EnvBase` z gema
[rbtorchrl_ai](https://rubygems.org/gems/rbtorchrl_ai). `Hindsight` dopisuje do epizodu kopie z celami, które
zostały naprawdę osiągnięte (HER). Gem nie instaluje rbtorchrl_ai, więc dodaj go do swojego `Gemfile`.

```ruby
require 'rbmujocogym_ai/torchrl'

source = RbMuJoCoGymAI.make('FetchReach-v4')
env = RbMuJoCoGymAI::TorchRL.wrap(source, seed: 0)
episode = env.rollout(50)
p episode[:next, :reward].sizes # [50, 1]

hindsight = RbMuJoCoGymAI::TorchRL::Hindsight.new(source, goals_per_step: 4, seed: 0)
p hindsight.call(episode).batch_size # [250]
env.close
```

Środowisko wielu agentów zamienia `wrap_multi_agent`. Agenci o takich samych przestrzeniach tworzą grupę `:agents`,
z której korzystają `MultiAgentMLP` i `MAPPOLoss`, a pozostali mają osobne wpisy:

```ruby
team = RbMuJoCoGymAI::TorchRL.wrap_multi_agent(RbMuJoCoGymAI.make_multi_agent('HalfCheetah', '2x3'), seed: 0)
p team.rollout(5)[:agents, :action].sizes # [5, 2, 3]
team.close
```

`wrap_vector` zamienia wynik `make_vec` na środowisko z `batch_size` [n], a `transitions` epizody ze zbioru danych na
kroki dla bufora i strat uczenia offline:

```ruby
source = RbMuJoCoGymAI.make_vec('PointMaze_UMaze-v3', 4, autoreset: :disabled)
batch = RbMuJoCoGymAI::TorchRL.wrap_vector(source, seed: 0)
p batch.rollout(10, break_when_any_done: false)[:next, :reward].sizes # [4, 10, 1]
batch.close

recorder = RbMuJoCoGymAI::Datasets::Recorder.new(RbMuJoCoGymAI.make('PointMaze_UMaze-v3', max_episode_steps: 5))
recorder.reset(seed: 0)
5.times { recorder.step([1.0, 0.0]) }
p RbMuJoCoGymAI::TorchRL.transitions(recorder.episodes)[:next, :observation].sizes # [5, 4]
recorder.close
```

`from_pixels: true` dodaje do obserwacji obraz `:pixels` [kanały, wysokość, szerokość] w trybie `render_mode`:

```ruby
source = RbMuJoCoGymAI.make('FetchReach-v4', render_mode: 'rgb_array', width: 64, height: 64)
camera = RbMuJoCoGymAI::TorchRL.wrap(source, seed: 0, from_pixels: true)
p camera.rollout(3)[:pixels].sizes # [3, 3, 64, 64]
camera.close
```

Filmy z uczenia nagrywają `PixelRenderTransform` i `VideoRecorder` z rbtorchrl_ai. Działają z `wrap`, `wrap_vector`
(nagrywane jest pierwsze środowisko) i `wrap_multi_agent`:

```ruby
source = RbMuJoCoGymAI.make('FetchReach-v4', render_mode: 'rgb_array', width: 64, height: 48)
recorder = RbTorchRLAI::Record::VideoRecorder.new(nil) # zamiast nil podaj dziennik, np. TensorboardLogger
filmed = RbTorchRLAI::Envs::TransformedEnv.new(RbMuJoCoGymAI::TorchRL.wrap(source, seed: 0),
                                               RbTorchRLAI::Envs::PixelRenderTransform.new, recorder)
filmed.rollout(3)
p recorder.frames.sizes # [4, 48, 64, 3]
filmed.close
```

Stanu MuJoCo nie ma w zapisie uczenia, więc po wznowieniu trenera środowiska zaczynają nowe epizody.

Wyniki jednego przebiegu na jednym wątku CPU (uczenie z obrazu na dwóch, a na zbiorze Adroit na czterech). Inne ziarno albo inny procesor daje trochę inny wynik.

| Przykład | Metoda | Czas | Wynik |
| --- | --- | --- | --- |
| `ruby -Ilib examples/her_fetch_reach.rb` | SAC z HER (RbTorchRL_AI) | 72 s | osiągnięte cele: 0% przed uczeniem, 100% po 20 epizodach |
| `ruby -Ilib examples/ppo_point_maze.rb` | PPO (RbTorchRL_AI) | 180 s | odległość od celu na końcu epizodu: 2,62 m przed uczeniem, 0,09 m po |
| `ruby -Ilib examples/custom_env.rb` | PPO (RbTorchRL_AI) | 21 s | własne środowisko z samouczka: odległość wózka od celu 1,31 m przed uczeniem, 0,00 m po |
| `ruby -Ilib examples/mappo_half_cheetah.rb` | MAPPO (RbTorchRL_AI) | 251 s | dwaj agenci sterujący nogami geparda: suma nagród w epizodzie -15 przed uczeniem, 179 po |
| `ruby -Ilib examples/bc_from_pixels.rb` | naśladowanie nauczyciela, DAgger (RbTorchRL_AI) | 55 s | polityka widzi cel tylko na obrazie z kamery: 0% osiągniętych celów przed uczeniem, 100% po (20 prób) |
| `ruby -Ilib examples/offline_adroit.rb` | klonowanie zachowania i IQL na gotowym zbiorze (RbTorchRL_AI) | 162 s | dłoń Adroit otwiera drzwi w 91% z 96 prób po IQL i w 58% po klonowaniu; w zbiorze udane jest 65% epizodów |
| `ruby -Ilib examples/grpo_fetch_reach.rb` | SFT i GRPO (RbTransformersRL_AI) | 59 s | trzy polecenia modelu językowego przybliżają chwytak średnio o 1,8 cm, przed GRPO oddalały o 2,4 cm; wzorcowe polecenia dają 4,3 cm |

Przykład Adroit sam zbiera dane: szuka ruchu otwierającego drzwi metodą CEM i nagrywa go z zakłóceniami. Od ziarna
(`SEED`) zależy, ile to trwa. Zamiast tego przyjmuje też zbiór Minari:
`ruby -Ilib examples/offline_adroit.rb 4000 D4RL/door/human-v2 AdroitHandDoor-v2`.

Przykład GRPO korzysta z gema [rbtransformersrl_ai](https://rubygems.org/gems/rbtransformersrl_ai), a pozostałe
z [rbtorchrl_ai](https://rubygems.org/gems/rbtorchrl_ai).

## ROS 2 (opcjonalnie)

`require 'rbmujocogym_ai/ros2'` wczytuje węzeł, który udostępnia środowisko programom ROS 2. Potrzebuje gema
[rbros2](https://rubygems.org/gems/rbros2), a z `RBROS2_BACKEND=emulator` gema `rbros2_emulator`, który działa bez
instalacji ROS 2. Bez tego pliku gem nie korzysta z ROS 2 i nie wymaga żadnego z nich.

```rb
require 'rbmujocogym_ai/ros2'

RbROS2.init
server = RbMuJoCoGymAI::Ros2::EnvNode.new(RbMuJoCoGymAI.make('FetchReach-v4'), seed: 0)
RbROS2.spin(server.node)
```

| Nazwa | Typ | Znaczenie |
| --- | --- | --- |
| `~/action` | `std_msgs/msg/Float64MultiArray` | wejście, każda wiadomość to jeden krok |
| `~/observation`, `~/achieved_goal`, `~/desired_goal` | `std_msgs/msg/Float64MultiArray` | wynik kroku, `~/observation` przychodzi na końcu |
| `~/reward` | `std_msgs/msg/Float64` | nagroda |
| `~/terminated`, `~/truncated`, `~/success` | `std_msgs/msg/Bool` | koniec epizodu, limit kroków, sukces |
| `joint_states` | `sensor_msgs/msg/JointState` | położenia i prędkości stawów |
| `~/reset` | usługa `std_srvs/srv/Trigger` | nowy epizod |
| `/clock` | `rosgraph_msgs/msg/Clock` | czas symulacji, z opcją `clock: true` |
| `~/camera/image_raw` | `sensor_msgs/msg/Image` | kolory `rgb8`, z opcją `camera_every:` |
| `~/camera/depth/image_raw` | `sensor_msgs/msg/Image` | odległość w metrach `32FC1`, w trybach `depth_array` i `rgbd_tuple` |
| `~/camera/camera_info` | `sensor_msgs/msg/CameraInfo` | ogniskowa i środek obrazu |

Opcje węzła:

```rb
env = RbMuJoCoGymAI.make('FetchReach-v4', render_mode: 'rgb_array', width: 320, height: 240)
server = RbMuJoCoGymAI::Ros2::EnvNode.new(env, clock: true, camera_every: 5, realtime: 1.0)
```

- `clock: true` publikuje czas symulacji i wstawia go do nagłówków. Czas nie cofa się po `reset`. Inne węzły korzystają
  z niego po ustawieniu parametru `use_sim_time`.
- `camera_every: 5` wysyła obraz co piąty krok, w trybie `render_mode` podanym w `make`.
- `realtime: 1.0` wykonuje kroki w tempie zegara, a wiadomość w `~/action` tylko zmienia akcję. Działa ona do następnej
  wiadomości, a po `reset` jest zerowa. Gdy komputer nie nadąża, kroki nie są nadrabiane. Timer używa zegara węzła, więc
  z `use_sim_time` w `node_options:` może go napędzać `/clock` z innego programu. Razem z `clock: true` tempo wyznacza
  zegar systemowy.

Przykłady z regulatorem w osobnym węźle: `RBROS2_BACKEND=emulator ruby -Ilib examples/ros2_env_node.rb` oraz
`examples/ros2_realtime_camera.rb`, który działa w czasie rzeczywistym i zapisuje obrazy z tematu kamery. Oba działają też
z prawdziwym ROS 2 Jazzy i gemem rbros2 1.3.4, tak samo jak testy węzła (`RBROS2_BACKEND=ros2`).

W programie wywołaj `RbROS2.init` raz. Ponowne wywołanie po `shutdown`, gdy istnieją jeszcze stare węzły, kończy proces
awarią w rbros2.

## Zgodność z Gymnasium-Robotics

Plik `test/fixtures/gymnasium_robotics.json` zawiera wyniki oryginału 1.4.3 z MuJoCo 4.2.0. Testy porównują z nimi
41 środowisk (reset, 25 kroków z nagrodami i drugi reset) oraz 17 podziałów robotów między agentów. Różnice są mniejsze niż 1e-8, a dla jajka w dłoni niż 1e-3,
bo kontakty wzmacniają błędy zaokrągleń. MuJoCo
dla Windows zaokrągla kontakty inaczej, więc CI porównuje tam gem z oryginałem uruchomionym na Windows. Losowanie odtwarza generator NumPy. Plik tworzy
`tools/gymnasium_robotics_reference.py`.

Obrazy też są zgodne: przy rysowaniu przez OSMesa 20 z 22 sprawdzonych środowisk różni się od oryginału najwyżej
pojedynczymi jednostkami koloru. W `AdroitHandDoor-v2` różni się 170 pikseli na nakładających się powierzchniach drzwi, a w
`InvertedDoublePendulum-v5` kamera jest bliżej. Pomniejszone wzorce do testów tworzy `tools/gymnasium_robotics_images.py`.
Na ARM64 Mesa rysuje niektóre sceny trochę inaczej, więc CI porównuje tam obrazy z oryginałem uruchomionym na tej samej
maszynie.

Celowe różnice:

- `info[:is_success]` i `info[:success]` to `true` albo `false`, bo w Ruby liczba 0.0 jest prawdą.
- Krok po końcu epizodu zgłasza `ResetNeededError`.
- W dłoni działają `relative_control` oraz stały cel obrotu, które w oryginale są uszkodzone.
- Nagrody `HandManipulatePen` liczone dla wielu celów naraz są takie jak w repozytorium oryginału. Wydanie 1.4.3 z PyPI
  pomija w nich obrót długopisu wokół własnej osi tylko w jednym wierszu.
- Zapisany stan Adroit przyjmują `env_state=` i `reset(options: { initial_state: ... })`.
- Lista zadań kuchni zachowuje podaną kolejność.
- Kamera `InvertedDoublePendulum-v5` ma ustawienia, które oryginał zapisuje, ale ich nie używa.
- Fetch ma też tryb `depth_array`, którego oryginał nie udostępnia. Kółko myszy przybliża przy obrocie w górę.
- Są tylko najnowsze wersje środowisk, bez starszych opartych na `mujoco_py`.
- W MaMuJoCo poprawione są błędy oryginału: w `CoupledHalfCheetah` agent 0 widział stawy drugiego geparda,
  w `ManySegmentAnt` indeksy stawów były przesunięte, a segmenty niepołączone, w `Pusher` dwa stawy miały tę samą nazwę.
  Plik z wynikami powstał z oryginału z tymi samymi poprawkami.
- `CoupledHalfCheetah` działa z MuJoCo 4.2.0. Oryginał wymaga MuJoCo 3.5.0 lub starszego.
- Agenci `Walker2d` widzą prędkości ograniczone do przedziału od -10 do 10, tak jak w pełnym stanie.
- `action_space.sample` nie odtwarza liczb NumPy dla przestrzeni bez granic i dla `Dict`.

Nazwy opcji są krótsze niż w Pythonie:

| Python | Ruby |
| --- | --- |
| `xml_file` | `model_path` |
| `exclude_current_positions_from_observation` | `exclude_position` |
| `include_cfrc_ext_in_observation` w `Ant` | `include_contact_forces` |
| `include_…_in_observation` w `Humanoid` i `HumanoidStandup` | `details`, lista z `:cinert`, `:cvel`, `:qfrc_actuator`, `:cfrc_ext` |

Pozostałe opcje nagród i stanu początkowego nazywają się tak samo. Nie ma opcji `frame_skip`, `main_body`,
`contact_force_range`, `contact_cost_range`, `impact_cost_range`, `maze_size_scaling` i `maze_height`: obowiązują
wartości domyślne oryginału.

Średni czas kroku w ms: jedno środowisko na jednym wątku oraz 16 kopii, krok wszystkich razem (4 procesory).

| Środowisko | Ruby | Python | 16 osobnych środowisk | `make_vec` z 16 kopiami |
| --- | --- | --- | --- | --- |
| `PointMaze_UMaze-v3` | 0,08 | 0,04 | 1,1 | 1,1 |
| `FetchReach-v4` | 0,61 | 0,71 | 9,8 | 6,6 |
| `HandManipulateBlock-v1` | 0,79 | 1,17 | 13,4 | 7,3 |
| `AntMaze_UMaze-v5` | 0,44 | 0,37 | 7,8 | 5,7 |
| `FrankaKitchen-v1` | 2,8 | nie mierzono | 44,7 | 19,8 |

## Zgodność kolejnych wersji

Od 1.0.0 numery wersji są zgodne z [SemVer](https://semver.org/lang/pl/):

- **1.0.x** poprawia błędy, **1.x.0** dodaje nowe rzeczy, a tylko **2.0.0** może zmienić albo usunąć istniejące.
- Publiczne API to klasy, metody, stałe i opcje widoczne w dokumentacji (`bundle exec rake docs`), pola `info`, nazwy
  środowisk, tematy ROS 2 oraz metody do nadpisania opisane w `MujocoEnv` i `RobotEnv`. Reszta jest oznaczona
  `@private` albo prywatna i może się zmienić w każdej wersji.
- Rzecz przeznaczona do usunięcia najpierw przez co najmniej jedną wersję 1.x wypisuje ostrzeżenie z nazwą następcy.
- Zmiana przebiegu środowiska dla tego samego ziarna oznacza nowy numer w jego nazwie, np. `-v5` zamiast `-v4`. Wyjątkiem
  są poprawki błędów, opisane w [CHANGELOG.md](CHANGELOG.md), i inna wersja MuJoCo.
- Porzucenie wersji Ruby to zmiana 1.x.0, a nie 1.0.x.

## Rozwój

```sh
bundle install
bundle exec rake          # testy i RuboCop
bundle exec rake examples # wszystkie przykłady, około 14 minut
bundle exec rake docs     # dokumentacja klas w tmp/docs
```

Testy obrazu potrzebują OSMesa (`apt install libosmesa6`), a testy okna GLFW i ekranu, np. `xvfb-run -a bundle exec rake`. Testy zbiorów
potrzebują HDF5. Bez nich są pomijane. Okno sprawdza się też na zrzutach ekranu, według [VISUAL.md](VISUAL.md). Spis zasad jest w
[KNOWLEDGE.md](KNOWLEDGE.md), a tutoriale opisuje [tutorials/README.md](tutorials/README.md).

Testy ROS 2 używają emulatora. Z zainstalowanym ROS 2 uruchom je przez `ROS2=1 bundle install`, a potem
`RBROS2_BACKEND=ros2 bundle exec rake test`.

## Licencja

Kod: GPL-3.0-only ([LICENSES/GPL-3.0-only.txt](LICENSES/GPL-3.0-only.txt)). Projekt jest pochodną Gymnasium-Robotics
i Gymnasium na licencji MIT ([Gymnasium-Robotics](LICENSES/Gymnasium-Robotics-MIT.txt),
[Gymnasium](LICENSES/Gymnasium-MIT.txt)). Modele robotów w katalogu `assets` mają własne licencje, opisane w plikach
obok nich, m.in. [assets/LICENSE.md](assets/LICENSE.md) i [assets/mamujoco/LICENSE](assets/mamujoco/LICENSE).
