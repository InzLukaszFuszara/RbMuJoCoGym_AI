# Samouczek: własne środowisko

Zbudujesz środowisko, w którym wózek na szynie dojeżdża do celu. Potem je sprawdzisz, uruchomisz w wielu kopiach,
narysujesz i dodasz cel, który można zmieniać. Potrzebujesz zainstalowanego gema według [README.md](README.md).
Wszystkie fragmenty kodu wykonują testy. Gotowe środowisko razem z uczeniem jest w
[examples/custom_env.rb](examples/custom_env.rb).

## 1. Model

Model MuJoCo opisuje bryły, stawy i siłowniki w XML. Wózek ma jeden staw przesuwny i jeden silnik, a czerwona kula
pokazuje cel:

```ruby
require 'rbmujocogym_ai'

CART = <<~XML
  <mujoco model="cart">
    <option timestep="0.01"/>
    <worldbody>
      <light pos="0 0 3"/>
      <geom name="rail" type="capsule" fromto="-1.2 0 0 1.2 0 0" size="0.02" contype="0" conaffinity="0"/>
      <body name="cart">
        <joint name="slide" type="slide" axis="1 0 0" range="-1 1" limited="true" damping="0.5"/>
        <geom name="box" type="box" size="0.1 0.06 0.05" mass="1" rgba="0.2 0.4 0.8 1"/>
      </body>
      <site name="target" pos="0 0 0.15" size="0.04" rgba="1 0 0 1"/>
    </worldbody>
    <actuator>
      <motor name="motor" joint="slide" gear="5" ctrlrange="-1 1" ctrllimited="true"/>
    </actuator>
  </mujoco>
XML
```

Większy model wygodniej trzymać w pliku. Środowisko przyjmuje wtedy ścieżkę zamiast tekstu.

## 2. Klasa środowiska

`Envs::MujocoEnv` wczytuje model, prowadzi symulację i zwalnia pamięć. Przestrzeń akcji powstaje z `ctrlrange`
siłowników. Twoja klasa uzupełnia trzy metody:

| Metoda | Zadanie |
| --- | --- |
| `advance(action)` | wykonuje krok i zwraca `[nagroda, terminated, truncated, info]` |
| `observation_values` | podaje obserwację jako tablicę liczb |
| `reset_model` (prywatna) | ustawia stan początkowy epizodu |

```ruby
class CartEnv < RbMuJoCoGymAI::Envs::MujocoEnv
  def initialize(control_cost: 0.01)
    @control_cost = control_cost
    @target = 0.0
    # Jeden krok środowiska to cztery kroki symulacji, czyli 0,04 s. Obserwacja ma trzy liczby.
    super(CART, frame_skip: 4, observation_size: 3)
  end

  def advance(action)
    force = action_values(action).first.clamp(-1.0, 1.0)
    simulate([force])
    distance = (simulation.qpos[0] - @target).abs
    [-distance - (@control_cost * force * force), false, false, { distance: distance }]
  end

  def observation_values = [simulation.qpos[0], simulation.qvel[0], @target]

  private

  def reset_model
    @target = np_random.uniform(-0.8, 0.8)
    model.site_pos.row(simulation.id(:site, 'target')).replace([@target, 0.0, 0.15])
    set_state([np_random.uniform(-0.8, 0.8)], [0.0])
  end
end
```

- Losuj tylko przez `np_random`. Dzięki temu `reset(seed: 1)` zawsze daje ten sam epizod.
- `simulate` ustawia siłowniki i wykonuje `frame_skip` kroków, a `set_state` ustawia położenia i prędkości.
- `simulation` daje dostęp do stanu, np. `simulation.body_xpos('cart')` albo `simulation.joint_qpos('slide')`.
- `terminated` oznacza koniec zadania, np. upadek. Limit kroków dodaje `make`, więc tutaj oba są `false`.

## 3. Rejestracja i sprawdzenie

`register` nadaje nazwę, a `check_env` sprawdza przestrzenie, wyniki `reset` i `step` oraz to, czy to samo ziarno daje
ten sam przebieg. Błąd opisuje `InvalidEnvironmentError`.

```ruby
RbMuJoCoGymAI.register('Cart-v0', CartEnv, max_episode_steps: 100)

env = RbMuJoCoGymAI.make('Cart-v0', control_cost: 0.0)
p RbMuJoCoGymAI.check_env(env) # true

observation, info = env.reset(seed: 0)
steps = 0
loop do
  position, velocity, target = RbMuJoCoGymAI::Tensors.floats(observation)
  # Prosty regulator: siła w stronę celu i hamowanie.
  observation, _reward, terminated, truncated, info = env.step([(4.0 * (target - position)) - (2.0 * velocity)])
  steps += 1
  break if terminated || truncated
end
p steps # 100
p info[:distance] < 0.01 # true
env.close
```

Dodatkowe argumenty `make` trafiają do konstruktora, tak jak `control_cost` powyżej.

## 4. Wiele kopii i obraz

Środowisko od razu działa z resztą gema, bez dodatkowego kodu:

```ruby
batch = RbMuJoCoGymAI.make_vec('Cart-v0', 16)
observations, _infos = batch.reset(seed: 0)
p observations.sizes # [16, 3]
batch.close

env = RbMuJoCoGymAI.make('Cart-v0', render_mode: 'rgb_array', width: 320, height: 240)
env.reset(seed: 0)
p env.render.sizes # [240, 320, 3]
env.close
```

Kamerę ustawia stała `CAMERA` w klasie, np. `CAMERA = { distance: 3.0, elevation: -20.0 }.freeze`, albo opcja
`default_camera_config:`.

## 5. Środowisko z celem

Gdy cel ma być osobną częścią obserwacji, np. do uczenia z HER, zacznij od `Envs::RobotEnv`. Klasa liczy nagrodę
z odległości do celu, także dla wsadu, i podaje `info[:is_success]`. Akcja jest zawsze z przedziału od -1 do 1.

| Metoda | Zadanie |
| --- | --- |
| `apply_action(action)` (prywatna) | ustawia siłowniki; `action` to tablica liczb |
| `sample_goal` (prywatna) | losuje cel jako tablicę liczb |
| `achieved_goal` | podaje, co jest osiągnięte teraz; tyle samo liczb co cel |
| `observation_values` | podaje resztę obserwacji |

```ruby
class CartGoalEnv < RbMuJoCoGymAI::Envs::RobotEnv
  def initialize(reward_type: 'sparse', distance_threshold: 0.05)
    super(model_path: CART, action_size: 1, initial_qpos: { 'slide' => 0.0 }, reward_type: reward_type,
          distance_threshold: distance_threshold, substeps: 4)
  end

  def observation_values = [simulation.qpos[0], simulation.qvel[0]]
  def achieved_goal = [simulation.qpos[0]]

  private

  def apply_action(action) = simulation.ctrl.replace(action)
  def sample_goal = [np_random.uniform(-0.8, 0.8)]
end

RbMuJoCoGymAI.register('CartGoal-v0', CartGoalEnv, max_episode_steps: 50)
env = RbMuJoCoGymAI.make('CartGoal-v0')
p RbMuJoCoGymAI.check_env(env) # true
observation, = env.reset(seed: 0)
p observation.keys # [:observation, :achieved_goal, :desired_goal]
p env.compute_reward([0.5], [0.5]) # 0.0
env.close
```

## 6. Uczenie

[examples/custom_env.rb](examples/custom_env.rb) uczy wózek algorytmem PPO z gema
[rbtorchrl_ai](https://rubygems.org/gems/rbtorchrl_ai). Trwa to około 20 s:

```sh
ruby -Ilib examples/custom_env.rb
```

Środowisko z celem uczy się tak samo jak `FetchReach-v4` w
[examples/her_fetch_reach.rb](examples/her_fetch_reach.rb).
