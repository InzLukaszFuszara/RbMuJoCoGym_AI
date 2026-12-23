# Zmiany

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
