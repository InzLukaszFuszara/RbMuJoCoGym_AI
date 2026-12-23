import json, platform
import numpy as np
from gymnasium_robotics.utils import rotations as r
d = json.load(open("test/fixtures/gymnasium_robotics.json"))["rewards"]["HandManipulatePenDense-v1"]
a, b = (np.array(d[k]).reshape(6, 7) for k in ("achieved", "desired"))
print(platform.platform(), np.__version__, a.dtype, r._FLOAT_EPS, r._EPS4)
ea, eb = r.quat2euler(a[:, 3:]), r.quat2euler(b[:, 3:])
print("euler", repr(ea[0]), repr(eb[0]))
ea[:, 2] = eb[:, 2]
q = r.euler2quat(ea)
print("quat", q.dtype, repr(q[0]), "norm-1", np.linalg.norm(q[0]) - 1)
diff = r.quat_mul(q, r.quat_conjugate(b[:, 3:]))
print("w", repr(diff[:, 0]), "norm b - 1", np.linalg.norm(b[0, 3:]) - 1)
angle = 2 * np.arccos(np.clip(diff[:, 0], -1, 1))
print("angle", repr(angle), "przez atan2", repr(2 * np.arctan2(np.linalg.norm(diff[:, 1:], axis=1), np.abs(diff[:, 0]))))
print("pos", repr(np.linalg.norm(a[:, :3] - b[:, :3], axis=1)))
print("reward", d["reward"])
