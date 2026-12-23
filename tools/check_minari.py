"""Wczytuje zbiory zapisane przez gem w oryginalnym Minari i powtarza epizody w Gymnasium-Robotics.

Użycie: MINARI_DATASETS_PATH=katalog python tools/check_minari.py zbiór...
Wymaga pakietów minari[hdf5] i gymnasium-robotics.
"""

import sys

import gymnasium as gym
import gymnasium_robotics
import minari
import numpy as np


def flat(value):
    if isinstance(value, dict):
        return np.concatenate([flat(value[key]) for key in sorted(value)], axis=-1)
    return np.asarray(value, dtype=np.float64)


def check(name):
    dataset = minari.load_dataset(name)
    env = gym.make(dataset.env_spec.id, max_episode_steps=dataset.env_spec.max_episode_steps, **dataset.env_spec.kwargs)
    metadata = list(dataset.storage.get_episode_metadata(range(dataset.total_episodes)))
    error = 0.0
    for episode, described in zip(dataset.iterate_episodes(), metadata):
        recorded = flat(episode.observations)
        observation, _ = env.reset(seed=described["seed"], options=described.get("options"))
        error = max(error, np.abs(flat(observation) - recorded[0]).max())
        for index, action in enumerate(episode.actions):
            observation, reward, *_ = env.step(action)
            error = max(error, np.abs(flat(observation) - recorded[index + 1]).max())
            error = max(error, abs(reward - episode.rewards[index]))
    env.close()
    print(f"{name}: {dataset.total_episodes} epizodów, {dataset.total_steps} kroków, największa różnica {error:.2e}")


if __name__ == "__main__":
    gym.register_envs(gymnasium_robotics)
    for argument in sys.argv[1:]:
        check(argument)
