"""Zapisuje pomniejszone obrazy oryginalnych środowisk, z którymi porównują się testy.

MUJOCO_GL=osmesa python3 -B tools/gymnasium_robotics_images.py test/fixtures/images.json
"""

import json
import sys

import gymnasium
import gymnasium_robotics
import numpy as np

IMAGES = [
    ("FetchPush-v4", "rgb_array"), ("Humanoid-v5", "depth_array"), ("HandReach-v3", "rgb_array"),
    ("HandManipulateBlockRotateZ-v1", "rgb_array"), ("HandManipulateEgg_ContinuousTouchSensors-v1", "rgb_array"),
    ("PointMaze_Large-v3", "rgb_array"), ("AntMaze_UMaze-v5", "rgb_array"), ("AdroitHandHammer-v2", "rgb_array"),
    ("FrankaKitchen-v1", "rgb_array"), ("Walker2d-v5", "rgb_array"), ("HalfCheetah-v5", "depth_array"),
    ("Pusher-v5", "rgb_array"),
]
SEED = 3
STEPS = 5
# Każda liczba to średnia z kwadratu o boku 30 pikseli.
BLOCK = 30


def image(env_id, mode):
    env = gymnasium.make(env_id, render_mode=mode)
    env.reset(seed=SEED)
    size = env.action_space.shape[0]
    for step in range(STEPS):
        env.step((0.9 * np.sin(0.7 * step + 1.3 * np.arange(size) + 0.5)).astype(np.float64))
    pixels = np.asarray(env.render(), dtype=np.float64)
    env.close()
    blocks = pixels.reshape(480 // BLOCK, BLOCK, 480 // BLOCK, BLOCK, -1).mean(axis=(1, 3))
    return {"id": env_id, "mode": mode, "blocks": np.round(blocks, 5 if mode == "depth_array" else 1).ravel().tolist()}


def main():
    gymnasium.register_envs(gymnasium_robotics)
    data = {"seed": SEED, "steps": STEPS, "block": BLOCK, "images": [image(*item) for item in IMAGES]}
    with open(sys.argv[1], "w", encoding="utf-8") as file:
        json.dump(data, file, separators=(",", ":"))


if __name__ == "__main__":
    main()
