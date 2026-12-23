"""Zapisuje małe zbiory Minari do test/fixtures/minari.

Użycie: python tools/minari_fixtures.py test/fixtures/minari
Wymaga pakietów minari[create,hdf5] i gymnasium-robotics.
"""

import os
import shutil
import sys
import tempfile

import gymnasium as gym
import gymnasium_robotics

STEPS = 10
DATASETS = {
    "door-v0": ("AdroitHandDoor-v2", False, [None, None]),
    "point-v0": ("PointMaze_UMaze-v3", True, [None, {"reset_cell": [1, 1]}]),
    "kitchen-v0": ("FrankaKitchen-v1", False, [None, None]),
}


def main(output):
    with tempfile.TemporaryDirectory() as root:
        os.environ["MINARI_DATASETS_PATH"] = root
        import minari

        gym.register_envs(gymnasium_robotics)
        for name, (env_id, infos, options) in DATASETS.items():
            env = minari.DataCollector(gym.make(env_id, max_episode_steps=STEPS), record_infos=infos)
            env.action_space.seed(0)
            for seed, reset_options in enumerate(options):
                env.reset(seed=seed, options=reset_options)
                for _ in range(STEPS):
                    env.step(env.action_space.sample())
            env.create_dataset(dataset_id=name, algorithm_name="random")
            env.close()
            shutil.rmtree(os.path.join(output, name), ignore_errors=True)
            shutil.copytree(os.path.join(root, name), os.path.join(output, name))


if __name__ == "__main__":
    main(sys.argv[1])
