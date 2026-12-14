"""The Hearthfront pickaxe swing: key poses and timing.

Plain Python (no Blender imports) so the timing can be reasoned about alone.
Angles are degrees about the rig's axes (see hf_rig.py):
  X: positive swings a limb forward/up; for torso and head, positive leans back.
  Y: sideways lean. Z: twist; positive turns the right shoulder forward.
'root' is the hip offset (dx, dy, dz) in studs.

One swing lasts Config.Mining.swingInterval (0.375 s, about 2.7 a second).
Within a cycle:
  0.00 ready -> 0.34 top of the wind-up (eases out: quick lift, soft top)
  0.34 -> 0.50 strike (eases in: accelerates into the hit)
  0.50 -> 0.58 impact hold (the pick bites; a tiny settle)
  0.58 -> 0.70 recoil
  0.70 -> 1.00 back to ready
The hit lands about 0.19 s after the click.
"""

CYCLE = 0.375  # keep equal to Config.Mining.swingInterval
TOP_AT, HIT_AT, HOLD_UNTIL, FOLLOW_AT = 0.34, 0.50, 0.58, 0.70

STANCE = {"Left": (-0.05, 0.55, 0.0), "Right": (0.1, -0.45, 0.0)}

IDLE = {
    "root": (0, 0, -0.18),
    "LowerTorso": (0, 0, 4),
    "UpperTorso": (-4, 0, 2),
    "Head": (2, 0, -4),
    "RightUpperArm": (22, -4, 0),
    "RightLowerArm": (40, 0, 0),
    "RightHand": (-12, 0, 0),
    "LeftUpperArm": (12, 4, 0),
    "LeftLowerArm": (25, 0, 0),
    "LeftHand": (0, 0, 0),
}

READY = {
    "root": (0, 0, -0.2),
    "LowerTorso": (0, 0, 0),
    "UpperTorso": (4, 0, -8),
    "Head": (-3, 0, 6),
    "RightUpperArm": (120, -8, 0),
    "RightLowerArm": (55, 0, 0),
    "RightHand": (5, 0, 0),
    "LeftUpperArm": (45, 6, 0),
    "LeftLowerArm": (30, 0, 0),
    "LeftHand": (0, 0, 0),
}

TOP = {
    "root": (0, -0.08, -0.16),
    "LowerTorso": (2, 0, -5),
    "UpperTorso": (12, 0, -15),
    "Head": (-10, 0, 12),
    "RightUpperArm": (170, -4, 0),
    "RightLowerArm": (55, 0, 0),
    "RightHand": (-5, 0, 0),
    "LeftUpperArm": (68, 8, 0),
    "LeftLowerArm": (22, 0, 0),
    "LeftHand": (0, 0, 0),
}

IMPACT = {
    "root": (0, 0.12, -0.34),
    "LowerTorso": (-4, 0, 6),
    "UpperTorso": (-18, 0, 14),
    "Head": (12, 0, -12),
    "RightUpperArm": (84, -4, 0),
    "RightLowerArm": (8, 0, 0),
    "RightHand": (-28, 0, 0),
    "LeftUpperArm": (-12, 6, 0),
    "LeftLowerArm": (55, 0, 0),
    "LeftHand": (0, 0, 0),
}

IMPACT_HOLD = dict(IMPACT)
IMPACT_HOLD.update({
    "root": (0, 0.12, -0.36),
    "UpperTorso": (-19, 0, 14),
    "RightUpperArm": (82, -4, 0),
    "RightHand": (-30, 0, 0),
})

FOLLOW = {
    "root": (0, 0.08, -0.3),
    "LowerTorso": (-2, 0, 4),
    "UpperTorso": (-12, 0, 10),
    "Head": (8, 0, -8),
    "RightUpperArm": (88, -5, 0),
    "RightLowerArm": (12, 0, 0),
    "RightHand": (-24, 0, 0),
    "LeftUpperArm": (5, 6, 0),
    "LeftLowerArm": (45, 0, 0),
    "LeftHand": (0, 0, 0),
}

# During the strike, the body leads and the wrist snaps last (hips, then
# torso, then shoulder, elbow, wrist): a higher power arrives later.
STRIKE_LAG = {
    "root": 1.3,
    "LowerTorso": 1.2,
    "UpperTorso": 1.4,
    "RightUpperArm": 1.8,
    "RightLowerArm": 2.3,
    "RightHand": 3.2,
}


def ease(kind, u, power=None):
    if kind == "out":
        return 1 - (1 - u) ** (power or 3)
    if kind == "in":
        return u ** (power or 2)
    if kind == "inout":
        return u * u * (3 - 2 * u)
    return u


def blend(a, b, u, kind):
    out = {}
    for bone in set(a) | set(b):
        va = a.get(bone, (0, 0, 0))
        vb = b.get(bone, (0, 0, 0))
        w = ease(kind, u, STRIKE_LAG.get(bone) if kind == "in" else None)
        out[bone] = tuple(x + (y - x) * w for x, y in zip(va, vb))
    return out


def sample(keys, t):
    """keys: [(time, pose, ease_into_this_key)], times ascending."""
    if t <= keys[0][0]:
        return dict(keys[0][1])
    for (t0, p0, _), (t1, p1, kind) in zip(keys, keys[1:]):
        if t <= t1:
            return blend(p0, p1, (t - t0) / (t1 - t0), kind)
    return dict(keys[-1][1])


def swings(t0, n, start_pose, end_pose, recover=0.4):
    """n swings in a row starting at t0. Returns (keys, impact_times)."""
    keys = [(t0, start_pose, "linear")]
    impacts = []
    for i in range(n):
        c = t0 + i * CYCLE
        keys += [
            (c + TOP_AT * CYCLE, TOP, "out"),
            (c + HIT_AT * CYCLE, IMPACT, "in"),
            (c + HOLD_UNTIL * CYCLE, IMPACT_HOLD, "linear"),
            (c + FOLLOW_AT * CYCLE, FOLLOW, "out"),
        ]
        impacts.append(c + HIT_AT * CYCLE)
        if i < n - 1:
            keys.append((c + CYCLE, READY, "inout"))
    last = t0 + (n - 1) * CYCLE
    keys.append((last + FOLLOW_AT * CYCLE + recover, end_pose, "inout"))
    return keys, impacts
