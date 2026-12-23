# Zmiany

## 0.5.0

Niewydana na rubygems.org. Pierwsza wersja, obejmuje etapy od 0.1.0 do 0.5.0 z [ROADMAP.md](ROADMAP.md).

- Rdzeń: `RbMuJoCoGymAI.make`, rejestr, `Simulation`, przestrzenie `Box` i `Dict`, `GoalEnv`, limit kroków.
- `Generator`: liczby losowe takie same jak w NumPy.
- Środowiska Fetch, Shadow Hand (także z czujnikami dotyku), PointMaze, AntMaze, Adroit Hand i Franka Kitchen.
- `rbmujocogym_ai/torchrl`: połączenie z rbtorchrl_ai i `Hindsight` (HER).
- `rbmujocogym_ai/ros2`: opcjonalny węzeł ROS 2 dla rbros2 albo rbros2_emulator.
- Przykłady: SAC z HER, PPO w labiryncie, GRPO z modelem językowym, węzeł ROS 2.
- Testy porównują 30 środowisk z oryginalnym Gymnasium-Robotics 1.4.3.
