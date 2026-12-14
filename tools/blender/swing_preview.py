"""Renders the pickaxe swing preview with Blender, headless.

  blender -b -P tools/blender/swing_preview.py -- stills OUT_DIR
      key poses as still images, for checking the poses
  blender -b -P tools/blender/swing_preview.py -- video OUT_DIR
      three clips as PNG frames, plus OUT_DIR/segments.json:
        1. game speed from the player's camera, 4 swings, block pops
        2. one swing in slow motion (x4) from the side
        3. game speed from the side

Turn the frames into a video with tools/blender/make_video.sh.
"""

import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import hf_rig as rig  # noqa: E402
import hf_swing as sw  # noqa: E402

FPS = 60
GRAVITY = 40.0  # studs/s^2 for chips; softer than Roblox's so they hang a moment
SNOW = "#dce8f2"


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if len(argv) != 2 or argv[0] not in ("stills", "video"):
        raise SystemExit("usage: blender -b -P swing_preview.py -- stills|video OUT_DIR")
    return argv[0], os.path.abspath(argv[1])


def setup_scene(mode):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.edit.keyframe_new_interpolation_type = "LINEAR"
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16 if mode == "stills" else 10
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 0
    scene.render.resolution_x = 640 if mode == "stills" else 854
    scene.render.resolution_y = 360 if mode == "stills" else 480
    scene.render.resolution_percentage = 100
    scene.render.use_persistent_data = True
    scene.render.use_motion_blur = mode == "video"
    scene.render.motion_blur_shutter = 0.5
    for owner in (scene.render, scene.cycles):
        if hasattr(owner, "motion_blur_position"):
            owner.motion_blur_position = "END"  # no blur across clip cuts
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except TypeError:
        pass

    world = bpy.data.worlds.new("Dusk")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = rig.srgb("#33476e")
    bg.inputs[1].default_value = 0.7
    return scene


def point_light(name, loc, energy, hex_str, radius=0.5):
    data = bpy.data.lights.new(name, "POINT")
    data.energy = energy
    data.color = rig.srgb(hex_str)[:3]
    data.shadow_soft_size = radius
    obj = rig.link(bpy.data.objects.new(name, data))
    obj.location = loc
    if hasattr(obj, "visible_camera"):
        obj.visible_camera = False
    return obj


def build_environment(face_y):
    snow = rig.material("HF_snow", "#e9f0f7", rough=0.8)
    rig.box("Ground", (0, 0, -0.5), (140, 140, 1), snow, bevel=0)
    for x, y, r in ((-5.5, face_y - 1.4, 1.5), (7.5, face_y - 1.1, 1.3), (-10, -3, 2.0)):
        lump = rig.ball("SnowLump", (x, y, 0), r, snow)
        lump.scale = (1.5, 0.9, 0.45)

    # the frozen face: 6-stud blocks, as in the game
    pack = rig.material("HF_snowpack", SNOW, rough=0.55)
    for ix in range(-3, 4):
        for iz in range(3):
            if (ix, iz) != (0, 0):
                rig.box("Block", (ix * 6, face_y + 3, iz * 6 + 3), (6, 6, 6), pack, bevel=0.15)
    rig.box("BlockBehind", (0, face_y + 9, 3), (6, 6, 6),
            rig.material("HF_blueice", "#8fb7e0", rough=0.35), bevel=0.15)

    # the block being mined pivots on its face, so the face stays under the pick
    target_mat = rig.material("HF_target", SNOW, rough=0.55)
    pivot = rig.link(bpy.data.objects.new("TargetPivot", None))
    pivot.location = (0, face_y, 3)
    target = rig.box("Target", (0, face_y + 3, 3), (6, 6, 6), target_mat, bevel=0.15)
    ore = rig.material("HF_frostcopper", "#d0793a", rough=0.35, metal=0.5)
    studs = [rig.box("Ore", (dx, face_y - 0.05, 3 + dz), (0.55, 0.3, 0.55), ore, bevel=0.08)
             for dx, dz in ((-1.7, 1.3), (-0.4, -1.9), (2.0, -1.2), (-2.1, -0.6), (0.6, 0.2))]
    bpy.context.view_layer.update()
    for child in [target] + studs:
        world = child.matrix_world.copy()
        child.parent = pivot
        child.matrix_world = world

    # a lantern on a post by the face, and the camp fire's glow behind the player
    wood = rig.material("HF_post", "#4a3322")
    rig.box("Post", (-5.2, face_y - 1.0, 3.5), (0.35, 0.35, 7.0), wood, bevel=0.05)
    rig.box("Bracket", (-5.2, face_y - 1.45, 6.7), (0.2, 0.9, 0.2), wood, bevel=0)
    rig.box("Lantern", (-5.2, face_y - 1.85, 6.15), (0.5, 0.5, 0.7),
            rig.material("HF_lanternglow", "#ffa040", emit=2.5), bevel=0.06)
    point_light("LanternLight", (-5.2, face_y - 2.2, 6.0), 450, "#ffb066", radius=0.3)
    point_light("FireGlow", (-5.0, -7.5, 2.0), 3200, "#ff9a4a", radius=1.2)

    moon = bpy.data.lights.new("Moon", "SUN")
    moon.energy = 1.3
    moon.color = rig.srgb("#b9cdf5")[:3]
    moon.angle = math.radians(6)
    moon_obj = rig.link(bpy.data.objects.new("Moon", moon))
    moon_obj.rotation_euler = (math.radians(55), 0, math.radians(200))
    return pivot, target_mat, ore


def camera(name, loc, target, lens=None, vfov=None):
    data = bpy.data.cameras.new(name)
    if vfov:
        data.sensor_fit = "VERTICAL"
        data.angle_y = math.radians(vfov)
    else:
        data.lens = lens
    cam = rig.link(bpy.data.objects.new(name, data))
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return cam


def report(arm, tip, label):
    bpy.context.view_layer.update()
    pb = arm.pose.bones
    mw = arm.matrix_world

    def r(v):
        return tuple(round(c, 2) for c in v)

    print("[pose] %-7s tip %s  knees L%s R%s  ankles L%s R%s" % (
        label, r(tip.matrix_world.translation),
        r(mw @ pb["LeftLowerLeg"].head), r(mw @ pb["RightLowerLeg"].head),
        r(mw @ pb["LeftLowerLeg"].tail), r(mw @ pb["RightLowerLeg"].tail)))


def block_state(t, impacts, pop):
    """(width scale, depth scale, whiten) of the mined block at time t."""
    size, depth_squash, whiten = 1.0, 1.0, 0.0
    hits_to_break = (pop + 1) if pop is not None else 4
    for i, ti in enumerate(impacts):
        if t < ti:
            break
        dt = t - ti
        if i == pop:
            if dt < 0.025:
                k = 1 + 0.12 * dt / 0.025
            elif dt < 0.085:
                k = 1.12 * (1 - (dt - 0.025) / 0.06)
            else:
                k = 0.0
            k = max(k * size, 0.001)
            return k, k, whiten
        size = 1 - 0.035 * (i + 1)
        whiten = 0.4 * (i + 1) / hits_to_break
        depth_squash = 1 - 0.14 * max(0.0, 1 - dt / 0.07)
    return size, size * depth_squash, whiten


def key_block(pivot, target_mat, frame, state):
    size, depth, whiten = state
    pivot.scale = (size, depth, size)
    pivot.keyframe_insert("scale", frame=frame)
    base = rig.srgb(SNOW)
    sock = target_mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"]
    sock.default_value = tuple(b + (1 - b) * whiten for b in base[:3]) + (1.0,)
    sock.keyframe_insert("default_value", frame=frame)


def spawn_chips(seg, ti, origin, count, mats, rng, tag, spread=0.0, speed=1.0):
    f0, sp = seg["f0"], seg["speed"]
    life = 0.5
    first = int(math.floor(f0 + ti * FPS / sp)) - 1
    last = int(math.ceil(f0 + (ti + life) * FPS / sp)) + 1
    for k in range(count):
        mat = mats[k % len(mats)]
        size = rng.uniform(0.18, 0.36)
        start = Vector(origin) + Vector((rng.uniform(-spread, spread), 0, rng.uniform(-spread, spread)))
        chip = rig.box("Chip_%s_%d" % (tag, k), start, (size, size, size), mat, bevel=0)
        vel = Vector((rng.uniform(-3.5, 3.5), rng.uniform(-7.5, -2.5), rng.uniform(2.5, 8.0))) * speed
        spin = Vector([rng.uniform(-14, 14) for _ in range(3)])
        for fr in range(first, last + 1):
            dt = (fr - f0) * sp / FPS - ti
            if dt < 0 or dt > life:
                chip.location = start
                chip.scale = (0.001, 0.001, 0.001)
            else:
                pos = start + vel * dt + Vector((0, 0, -0.5 * GRAVITY * dt * dt))
                pos.z = max(pos.z, size / 2)
                chip.location = pos
                chip.rotation_euler = tuple(spin * dt)
                fade = 1.0 if dt < 0.6 * life else max(0.001, 1 - (dt - 0.6 * life) / (0.4 * life))
                chip.scale = (fade, fade, fade)
            chip.keyframe_insert("location", frame=fr)
            chip.keyframe_insert("rotation_euler", frame=fr)
            chip.keyframe_insert("scale", frame=fr)


def build_segments(game_cam, side_cam):
    def run_of_swings():
        keys, impacts = sw.swings(0.25, 4, sw.IDLE, sw.IDLE)
        keys.insert(0, (0.0, sw.IDLE, "linear"))
        return keys, impacts, keys[-1][0] + 0.35

    g_keys, g_imp, g_end = run_of_swings()
    s_keys, s_imp, s_end = run_of_swings()
    one, one_imp = sw.swings(0.06, 1, sw.READY, sw.READY, recover=0.24 * sw.CYCLE)
    slow_keys = [(0.0, sw.READY, "linear")] + one
    return [
        dict(name="game", cam=game_cam, speed=1.0, keys=g_keys, impacts=g_imp, pop=3,
             end=g_end, label="Game speed - your camera"),
        dict(name="slow", cam=side_cam, speed=0.25, keys=slow_keys, impacts=one_imp, pop=None,
             end=slow_keys[-1][0] + 0.08, label="Slow motion x4"),
        dict(name="side", cam=side_cam, speed=1.0, keys=s_keys, impacts=s_imp, pop=3,
             end=s_end, label="Game speed - side view"),
    ]


def main():
    mode, out = parse_args()
    os.makedirs(out, exist_ok=True)
    scene = setup_scene(mode)
    arm, tip = rig.build_character(sw.STANCE)

    # put the frozen face where the pick lands
    rig.apply_pose(arm, sw.IMPACT)
    bpy.context.view_layer.update()
    tip_at_impact = tip.matrix_world.translation.copy()
    face_y = tip_at_impact.y - 0.25
    print("[setup] pick tip at impact %s, face at y=%.2f" % (tuple(round(c, 2) for c in tip_at_impact), face_y))
    pivot, target_mat, ore_mat = build_environment(face_y)

    game_cam = camera("GameCam", (5.0, -9.5, 9.0), (0.3, 3.0, 4.2), vfov=55)
    side_cam = camera("SideCam", (15.5, 1.4, 4.0), (0.0, 1.6, 3.6), lens=35)

    if mode == "stills":
        shots = [("idle", sw.IDLE, game_cam), ("ready", sw.READY, side_cam),
                 ("top", sw.TOP, side_cam), ("impact", sw.IMPACT, side_cam),
                 ("follow", sw.FOLLOW, side_cam), ("top", sw.TOP, game_cam),
                 ("impact", sw.IMPACT, game_cam)]
        for label, pose, cam in shots:
            rig.apply_pose(arm, pose)
            report(arm, tip, label)
            scene.camera = cam
            scene.render.filepath = os.path.join(out, "%s_%s.png" % (label, cam.name))
            bpy.ops.render.render(write_still=True)
        return

    segs = build_segments(game_cam, side_cam)
    gap = 3  # held frames before each clip, never rendered
    frame = 1
    for seg in segs:
        seg["f0"] = frame + gap
        seg["f1"] = seg["f0"] + int(math.ceil(seg["end"] * FPS / seg["speed"]))
        for fr in range(frame, seg["f1"] + 1):
            t = max(0.0, (fr - seg["f0"]) * seg["speed"] / FPS)
            rig.apply_pose(arm, sw.sample(seg["keys"], t), frame=fr)
            key_block(pivot, target_mat, fr, block_state(t, seg["impacts"], seg["pop"]))
        frame = seg["f1"] + 1

    rng = random.Random(7)
    chip_mat = rig.material("HF_chip", "#eef5fb", rough=0.5)
    for seg in segs:
        for i, ti in enumerate(seg["impacts"]):
            fi = seg["f0"] + ti * FPS / seg["speed"]
            scene.frame_set(int(fi), subframe=fi - int(fi))
            hit = tip.matrix_world.translation.copy()
            hit.y = face_y - 0.15
            tag = "%s%d" % (seg["name"], i)
            if i == seg["pop"]:
                spawn_chips(seg, ti, (0, face_y - 0.2, 3), 22, [chip_mat, chip_mat, chip_mat, ore_mat],
                            rng, tag, spread=2.4, speed=1.25)
            else:
                spawn_chips(seg, ti, hit, 7, [chip_mat], rng, tag)

    info = []
    for seg in segs:
        scene.camera = seg["cam"]
        scene.frame_start, scene.frame_end = seg["f0"], seg["f1"]
        scene.render.filepath = os.path.join(out, "frames", seg["name"] + "_")
        print("[render] %s frames %d-%d" % (seg["name"], seg["f0"], seg["f1"]), flush=True)
        bpy.ops.render.render(animation=True)
        info.append(dict(name=seg["name"], first=seg["f0"], last=seg["f1"], label=seg["label"]))
    with open(os.path.join(out, "segments.json"), "w") as fh:
        json.dump(dict(fps=FPS, segments=info), fh, indent=2)


main()
