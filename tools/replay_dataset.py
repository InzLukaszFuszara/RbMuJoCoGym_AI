"""Powtarza epizody zbioru Minari w oryginale, czyli Gymnasium-Robotics, i porównuje różnice z wynikiem gema.

Użycie: python tools/replay_dataset.py zbiór środowisko wynik
Wynik to plik z tym, co wypisał tools/replay_dataset.rb. Gem ma się różnić od zapisu tak samo jak oryginał.
Wymaga pakietów minari[hdf5,hf], gymnasium-robotics i mujoco w wersji używanej przez gem.
"""

import re
import sys

import gymnasium as gym
import gymnasium_robotics
import minari
import numpy as np


def flat(value):
    if isinstance(value, dict):
        return np.concatenate([flat(value[key]) for key in sorted(value)], axis=-1)
    return np.asarray(value, dtype=np.float64)


def replay(env, episode, described):
    recorded = flat(episode.observations)
    observation, _ = env.reset(seed=described.get("seed"), options=described.get("options"))
    initial = state = np.abs(flat(observation) - recorded[0]).max()
    reward_error = 0.0
    for index, action in enumerate(episode.actions):
        observation, reward, terminated, truncated, _ = env.step(action)
        state = max(state, np.abs(flat(observation) - recorded[index + 1]).max())
        reward_error = max(reward_error, abs(reward - episode.rewards[index]))
        if terminated or truncated:
            break
    return index + 1, initial, state, reward_error


if __name__ == "__main__":
    name, env_id, path = sys.argv[1:]
    with open(path, encoding="utf-8") as file:
        lines = [line for line in file if re.match(r"Epizod \d+: \d+ z", line)]
    results = [[float(number) for number in re.findall(r"\d+(?:\.\d+e[+-]\d+)?", line)] for line in lines]
    gym.register_envs(gymnasium_robotics)
    dataset = minari.load_dataset(name)
    env = gym.make(env_id, max_episode_steps=dataset.env_spec.max_episode_steps, **dataset.env_spec.kwargs)
    metadata = dataset.storage.get_episode_metadata(range(len(results)))
    same = bool(results)
    for (number, steps, _, *ruby), episode, described in zip(results, dataset.iterate_episodes(), metadata):
        original_steps, *original = replay(env, episode, described)
        # Liczby gema mają dwie cyfry znaczące.
        equal = steps == original_steps and np.allclose(ruby, original, rtol=0.06, atol=1e-9)
        same = same and equal
        print(f"Epizod {number:.0f} w oryginale: {original_steps} kroków, różnice", *(f"{error:.1e}" for error in original),
              "tak samo" if equal else "INACZEJ NIŻ GEM")
    env.close()
    sys.exit(0 if same else 1)
