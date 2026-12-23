"""Zapisuje wyniki oryginalnego Gymnasium-Robotics, z którymi porównują się testy.

python3 -B tools/gymnasium_robotics_reference.py test/fixtures/gymnasium_robotics.json
"""

import importlib
import json
import sys
from pathlib import Path

import gymnasium
import gymnasium_robotics
import mujoco
import numpy as np
from gymnasium_robotics.utils import rotations

ENVIRONMENTS = [
    "FetchReach-v4", "FetchReachDense-v4", "FetchPush-v4", "FetchPushDense-v4", "FetchSlide-v4",
    "FetchSlideDense-v4", "FetchPickAndPlace-v4", "FetchPickAndPlaceDense-v4",
    "HandReach-v3", "HandReachDense-v3", "HandManipulateBlockRotateZ-v1", "HandManipulateBlockRotateParallelDense-v1",
    "HandManipulateBlockRotateXYZ_BooleanTouchSensors-v1", "HandManipulateBlockDense-v1",
    "HandManipulateEggRotate_ContinuousTouchSensorsDense-v1", "HandManipulateEggFull-v1",
    "HandManipulatePenDense-v1", "HandManipulatePenRotate_BooleanTouchSensorsDense-v1",
    "PointMaze_UMaze-v3", "PointMaze_OpenDense-v3", "PointMaze_Medium_Diverse_G-v3",
    "PointMaze_Large_Diverse_GRDense-v3", "AntMaze_UMazeDense-v5", "AntMaze_Medium_Diverse_GR-v5",
    "AdroitHandDoor-v2", "AdroitHandDoorSparse-v2", "AdroitHandHammer-v2", "AdroitHandPen-v2",
    "AdroitHandRelocate-v2", "FrankaKitchen-v1",
    "Ant-v5", "HalfCheetah-v5", "Hopper-v5", "Humanoid-v5", "HumanoidStandup-v5", "InvertedPendulum-v5",
    "InvertedDoublePendulum-v5", "Pusher-v5", "Reacher-v5", "Swimmer-v5", "Walker2d-v5",
]
# Podział, zasięg obserwacji i zapisywane środowisko.
MULTI_AGENT = [
    ("Ant", "2x4", 1), ("Ant", "2x4d", 0), ("Ant", "4x2", 2), ("HalfCheetah", "2x3", 1), ("HalfCheetah", "6x1", 2),
    ("Hopper", "3x1", 1), ("Humanoid", "9|8", 1), ("HumanoidStandup", "9|8", 0), ("Reacher", "2x1", 1),
    ("Pusher", "3p", 1), ("Swimmer", "2x1", 0), ("Walker2d", "2x3", 1), ("CoupledHalfCheetah", "1p1", 1),
    ("ManySegmentSwimmer", "10x2", 1), ("ManySegmentAnt", "2x3", 1), ("ManySegmentAnt", "3x1", 2),
    ("InvertedPendulum", None, 1),
]
# Błędy MaMuJoCo, które gem też poprawia: agent geparda 0 widział stawy geparda 1, mrówka z segmentów myliła indeksy
# i kopiowała stawy zamiast łączyć segmenty, a dwa stawy ramienia miały tę samą nazwę i przypadkową kolejność.
# Jakobian ścięgna jest w nowym MuJoCo macierzą rzadką, więc oryginał odmawia utworzenia CoupledHalfCheetah.
MAMUJOCO = "gymnasium_robotics.envs.multiagent_mujoco."
FIXES = {
    MAMUJOCO + "obsk": [
        *[(f"{index} - off", f"{index} + off") for index in (-4, -3, -2, -1)],
        ("deepcopy(hip1n)", "hip1n"), ("deepcopy(hip2n)", "hip2n"),
        ('"r_wrist_roll_joint", 0, 0', '"r_shoulder_pan_joint", 0, 0'),
        ('"r_wrist_roll_joint", 1, 1', '"r_shoulder_lift_joint", 1, 1'),
        ('"bthigh0",\n            -6,\n            -6,', '"bthigh0",\n            -15,\n            -15,'),
        *[(f'{name}0", {index}, {index}', f'{name}0", {index - 9}, {index - 9}')
          for name, index in (("bshin", -5), ("bfoot", -4), ("fthigh", -3), ("fshin", -2), ("ffoot", -1))],
        ("data.ten_J[tendon]", "dense_jacobian(data)[tendon]"),
    ],
    MAMUJOCO + "coupled_half_cheetah": [
        ('Version(mujoco.__version__) > Version("3.5.0")', "False"),
        ("self.data.ten_J[0]", "dense_jacobian(self.data)[0]"),
    ],
    MAMUJOCO + "mujoco_multi": [],
}
SEED = 3
STEPS = 25
RECORDED = [1, 5, 25]


def plain(value):
    """Wartości JSON z 13 cyframi znaczącymi."""
    if isinstance(value, dict):
        return {key: plain(item) for key, item in value.items()}
    return [float(f"{item:.13g}") for item in np.asarray(value, dtype=np.float64).ravel()]


def action(step, size):
    return 0.9 * np.sin(0.7 * step + 1.3 * np.arange(size) + 0.5)


def rollout(env_id):
    env = gymnasium.make(env_id).unwrapped
    size = env.action_space.shape[0]
    observation, _ = env.reset(seed=SEED)
    record = {"actions": size, "reset": plain(observation), "steps": {}, "rewards": [], "success": [], "terminated": []}
    for step in range(1, STEPS + 1):
        observation, reward, terminated, _, info = env.step(action(step, size))
        record["terminated"].append(bool(terminated))
        if step in RECORDED:
            record["steps"][step] = plain(observation)
        record["rewards"] += plain(reward)
        record["success"].append(bool(info.get("success", info.get("is_success", False))))
    observation, _ = env.reset()
    record["second_reset"] = plain(observation)
    env.close()
    return record


def dense_jacobian(data):
    model = data.model
    dense = np.zeros((model.ntendon, model.nv))
    for tendon in range(model.ntendon):
        start = model.ten_J_rowadr[tendon]
        row = slice(start, start + model.ten_J_rownnz[tendon])
        dense[tendon, model.ten_J_colind[row]] = data.ten_J[row]
    return dense


def fix_mamujoco():
    for name, fixes in FIXES.items():
        module = importlib.import_module(name)
        source = Path(module.__file__).read_text(encoding="utf-8")
        for old, new in fixes:
            assert old in source, old
            source = source.replace(old, new)
        module.dense_jacobian = dense_jacobian
        exec(compile(source, module.__file__, "exec"), module.__dict__)
    return module


def multi_agent():
    module = fix_mamujoco()
    records = []
    for scenario, agent_conf, agent_obsk in MULTI_AGENT:
        env = module.MultiAgentMujocoEnv(scenario, agent_conf, agent_obsk)
        size = env.single_agent_env.action_space.shape[0]
        observations, _ = env.reset(seed=SEED)
        record = {"scenario": scenario, "agent_conf": agent_conf, "agent_obsk": agent_obsk, "actions": size,
                  "reset": plain(observations), "rewards": []}
        for step in range(1, STEPS + 1):
            actions = env.map_global_action_to_local_actions(action(step, size))
            observations, reward, _, _, _ = env.step(actions)
            record["rewards"] += plain(reward["agent_0"])
        record["last"] = plain(observations)
        record["state"] = plain(env.state())
        records.append(record)
        env.close()
    return records


def rewards():
    """Nagrody dla wsadu celów, liczone ponownie jak w HER."""
    result = {}
    for env_id in ["FetchPushDense-v4", "HandManipulateBlock-v1", "HandManipulatePenDense-v1", "PointMaze_UMazeDense-v3"]:
        env = gymnasium.make(env_id).unwrapped
        size = env.observation_space["achieved_goal"].shape[0]
        generator = np.random.default_rng(0)
        achieved = generator.normal(size=(6, size))
        desired = achieved + generator.normal(size=(6, size)) * np.array([[0.001], [0.01], [0.05], [0.1], [0.5], [1.0]])
        if size == 7:
            for goals in (achieved, desired):
                goals[:, 3:] /= np.linalg.norm(goals[:, 3:], axis=1, keepdims=True)
        result[env_id] = {"size": size, "achieved": plain(achieved), "desired": plain(desired),
                          "reward": plain(env.compute_reward(achieved, desired, {}))}
        env.close()
    return result


def rotation_cases():
    generator = np.random.default_rng(1)
    eulers = np.concatenate([generator.uniform(-3, 3, size=(6, 3)), [[0.3, np.pi / 2, 0.2], [0, 0, 0]]])
    quats = rotations.euler2quat(eulers)
    return {
        "euler": plain(eulers), "euler2mat": plain(rotations.euler2mat(eulers)), "euler2quat": plain(quats),
        "quat2mat": plain(rotations.quat2mat(quats)), "quat2euler": plain(rotations.quat2euler(quats)),
        "mat2quat": plain(rotations.mat2quat(rotations.quat2mat(quats))),
        "quat_mul": plain(rotations.quat_mul(quats, quats[::-1])),
        "quat_rot_vec": plain(rotations.quat_rot_vec(quats[0], np.array([1.0, 2.0, 3.0]))),
        "subtract_euler": plain(rotations.subtract_euler(eulers, eulers[::-1])),
        "parallel": plain(rotations.get_parallel_rotations()),
        "slerp": plain(rotations.quat_slerp(quats[0], quats[1], 0.3)),
    }


def random_cases():
    cases = []
    for seed in [0, 7, 2**40 + 5, 2**140 + 3]:
        generator, _ = gymnasium.utils.seeding.np_random(seed)
        cases.append({
            "seed": seed, "uniform": generator.uniform(-1, 1, size=3).tolist(),
            "integers": [int(generator.integers(size)) for size in (2, 24, 7, 1000, 3)],
            "normal": generator.normal(size=5000)[-20:].tolist(), "last": generator.uniform(),
        })
    return cases


def main():
    gymnasium.register_envs(gymnasium_robotics)
    data = {
        "versions": {"gymnasium_robotics": gymnasium_robotics.__version__, "gymnasium": gymnasium.__version__,
                     "mujoco": mujoco.__version__, "numpy": np.__version__},
        "seed": SEED, "environments": {env_id: rollout(env_id) for env_id in ENVIRONMENTS},
        "multi_agent": multi_agent(), "rewards": rewards(), "rotations": rotation_cases(), "random": random_cases(),
    }
    with open(sys.argv[1], "w", encoding="utf-8") as file:
        json.dump(data, file, separators=(",", ":"))


if __name__ == "__main__":
    main()
