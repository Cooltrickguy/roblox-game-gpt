"""Hearthfront character rig for Blender: an R15-shaped blocky miner.

Runs inside Blender's bundled Python (tested with Blender 4.2 LTS).
Units are studs (1 Blender unit = 1 stud).
Axes: +X is the character's right, +Y is forward (the way it faces), +Z is up.

Bones carry Roblox R15 part names so the same rig can later be exported for
Roblox. Every bone is (nearly) vertical at rest and rolled so its local X axis is
world +X. That makes a pose easy to write: an angle about X swings a limb
forward (positive) or back (negative).
"""

import math

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


# ---------------------------------------------------------------- colours

def srgb(hex_str):
    """'#rrggbb' (as seen on screen) to Blender's linear RGBA."""
    h = hex_str.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (out[0], out[1], out[2], 1.0)


PALETTE = {
    "skin": "#f1c9a5",
    "eyes": "#2a1f1a",
    "cheeks": "#e8907f",
    "beanie": "#b8322a",
    "knit": "#f3e6cf",
    "scarf": "#2f7f7a",
    "jacket": "#c4572e",
    "belt": "#3b2a1f",
    "trousers": "#2e3a52",
    "boots": "#5a3a22",
    "wood": "#8a5a33",
    "iron": "#5b6470",
    "copper": "#d0793a",
}


def material(name, hex_str, rough=0.75, metal=0.0, emit=0.0):
    existing = bpy.data.materials.get(name)
    if existing:
        return existing
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = srgb(hex_str)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit > 0:
        bsdf.inputs["Emission Color"].default_value = srgb(hex_str)
        bsdf.inputs["Emission Strength"].default_value = emit
    return m


# ---------------------------------------------------------------- geometry

def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _finish(name, bm, center, mat, bevel, min_half):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = link(bpy.data.objects.new(name, mesh))
    obj.location = Vector(center)
    mesh.materials.append(mat)
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = min(bevel, 0.4 * min_half)
        mod.segments = 2
        mod.limit_method = "ANGLE"
    return obj


def oriented_box(name, center, axes, half, mat, bevel=0.06):
    ax, ay, az = (Vector(a).normalized() for a in axes)
    hx, hy, hz = half
    bm = bmesh.new()
    v = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                v.append(bm.verts.new(ax * (sx * hx) + ay * (sy * hy) + az * (sz * hz)))
    for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        bm.faces.new([v[i] for i in f])
    return _finish(name, bm, center, mat, bevel, min(half))


def box(name, center, size, mat, bevel=0.06):
    axes = ((1, 0, 0), (0, 1, 0), (0, 0, 1))
    return oriented_box(name, center, axes, (size[0] / 2, size[1] / 2, size[2] / 2), mat, bevel)


def spike(name, base_center, direction, length, half_base, side, mat):
    d = Vector(direction).normalized()
    u = Vector(side).normalized()
    w = d.cross(u).normalized()
    bm = bmesh.new()
    base = [bm.verts.new(u * a * half_base + w * b * half_base)
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    apex = bm.verts.new(d * length)
    bm.faces.new(base)
    for i in range(4):
        bm.faces.new((base[i], base[(i + 1) % 4], apex))
    return _finish(name, bm, base_center, mat, 0, half_base)


def cylinder(name, start, end, radius, mat, segments=8):
    s, e = Vector(start), Vector(end)
    d = e - s
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments,
                          radius1=radius, radius2=radius, depth=d.length)
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=rot, verts=bm.verts)
    return _finish(name, bm, (s + e) / 2, mat, 0, radius)


def ball(name, center, radius, mat):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    return _finish(name, bm, center, mat, 0, radius)


# ---------------------------------------------------------------- skeleton

def _bone_table():
    bones = [
        ("HumanoidRootPart", (0, 0, 3.0), (0, 0, 4.0), None),
        ("LowerTorso", (0, 0, 3.0), (0, 0, 3.35), "HumanoidRootPart"),
        ("UpperTorso", (0, 0, 3.35), (0, 0, 4.95), "LowerTorso"),
        ("Head", (0, 0, 4.95), (0, 0, 6.15), "UpperTorso"),
    ]
    for side, sx in (("Right", 1), ("Left", -1)):
        bones += [
            (side + "UpperArm", (1.5 * sx, 0, 4.7), (1.5 * sx, 0, 3.78), "UpperTorso"),
            (side + "LowerArm", (1.5 * sx, 0, 3.78), (1.5 * sx, 0, 2.73), side + "UpperArm"),
            (side + "Hand", (1.5 * sx, 0, 2.73), (1.5 * sx, 0, 2.43), side + "LowerArm"),
            # knees sit a touch forward: leg IK needs a hint of bend at rest
            (side + "UpperLeg", (0.5 * sx, 0, 2.95), (0.5 * sx, 0.06, 1.6), "LowerTorso"),
            (side + "LowerLeg", (0.5 * sx, 0.06, 1.6), (0.5 * sx, 0, 0.3), side + "UpperLeg"),
            (side + "Foot", (0.5 * sx, 0, 0.3), (0.5 * sx, 0, 0.02), side + "LowerLeg"),
        ]
    return bones


BONES = _bone_table()
POINTS_UP = {name: tail[2] > head[2] for name, head, tail, _ in BONES}


def build_armature():
    data = bpy.data.armatures.new("HearthfrontRig")
    arm = link(bpy.data.objects.new("Rig", data))
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for name, head, tail, parent in BONES:
        b = data.edit_bones.new(name)
        b.head = head
        b.tail = tail
        # local Z = -Y for bones pointing up, +Y for bones pointing down,
        # which leaves local X = +X for every bone.
        b.align_roll(Vector((0, -1, 0)) if POINTS_UP[name] else Vector((0, 1, 0)))
        if parent:
            b.parent = made[parent]
            b.use_connect = False
        made[name] = b
    bpy.ops.object.mode_set(mode="OBJECT")
    for b in data.bones:
        x_axis = b.matrix_local.to_3x3().col[0]
        if (x_axis - Vector((1, 0, 0))).length > 1e-3:
            raise RuntimeError("bone %s has X axis %s" % (b.name, tuple(x_axis)))
    arm.show_in_front = False
    data.display_type = "STICK"
    arm.hide_render = True  # the bones themselves never render
    return arm


def parent_to_bone(obj, arm, bone_name):
    world = obj.matrix_world.copy()
    obj.parent = arm
    obj.parent_type = "BONE"
    obj.parent_bone = bone_name
    bpy.context.view_layer.update()
    obj.matrix_world = world


# ---------------------------------------------------------------- posing

def local_euler(bone_name, rx, ry, rz):
    """Angles in degrees about the rig's X (pitch), Y (sideways) and Z (twist)
    axes, turned into the bone's own Euler angles."""
    rx, ry, rz = math.radians(rx), math.radians(ry), math.radians(rz)
    if POINTS_UP[bone_name]:
        return Euler((rx, rz, -ry), "XYZ")
    return Euler((rx, -rz, ry), "XYZ")


def apply_pose(arm, pose, frame=None):
    """pose: {bone: (rx, ry, rz)} plus optional 'root': (dx, dy, dz), the hip
    offset in studs. With frame given, the values are also keyframed."""
    for name, vals in pose.items():
        if name == "root":
            pb = arm.pose.bones["LowerTorso"]
            dx, dy, dz = vals
            pb.location = (dx, dz, -dy)  # LowerTorso points up: local Y = up
            if frame is not None:
                pb.keyframe_insert("location", frame=frame)
            continue
        pb = arm.pose.bones[name]
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = local_euler(name, *vals)
        if frame is not None:
            pb.keyframe_insert("rotation_euler", frame=frame)


def setup_leg_ik(arm, stance):
    """Plant the feet: stance = {'Left': (dx, dy, 0), 'Right': ...} offsets of
    each ankle from rest. Knees bend forward towards a pole in front."""
    for side, sx in (("Right", 1), ("Left", -1)):
        foot_rest = arm.data.bones[side + "Foot"].matrix_local.to_3x3().to_4x4()
        ankle = Vector((0.5 * sx, 0, 0.3)) + Vector(stance[side])
        target = link(bpy.data.objects.new("IK_" + side + "Foot", None))
        target.matrix_world = Matrix.Translation(ankle) @ foot_rest
        pole = link(bpy.data.objects.new("Pole_" + side + "Knee", None))
        pole.location = (0.6 * sx, 5.0, 1.6)
        ik = arm.pose.bones[side + "LowerLeg"].constraints.new("IK")
        ik.target = target
        ik.pole_target = pole
        ik.pole_angle = math.radians(90)
        ik.chain_count = 2
        keep_flat = arm.pose.bones[side + "Foot"].constraints.new("COPY_ROTATION")
        keep_flat.target = target


# ---------------------------------------------------------------- the miner

def build_character(stance):
    """Builds the miner and pickaxe. Returns (armature, pick_tip_empty)."""
    arm = build_armature()
    m = {k: material("HF_" + k, v) for k, v in PALETTE.items()}
    m["iron"] = material("HF_iron_metal", PALETTE["iron"], rough=0.45, metal=0.6)
    m["copper"] = material("HF_copper_metal", PALETTE["copper"], rough=0.4, metal=0.7)

    parts = []  # (object, bone)

    def add(obj, bone):
        parts.append((obj, bone))
        return obj

    # torso, scarf, head
    add(box("LowerTorso", (0, 0, 3.15), (2, 1, 0.4), m["belt"]), "LowerTorso")
    add(box("UpperTorso", (0, 0, 4.15), (2, 1, 1.6), m["jacket"], bevel=0.12), "UpperTorso")
    add(box("Zip", (0, 0.52, 4.1), (0.12, 0.06, 1.3), m["knit"], bevel=0), "UpperTorso")
    add(box("Scarf", (0, 0, 4.98), (1.7, 1.1, 0.32), m["scarf"], bevel=0.1), "UpperTorso")
    add(box("ScarfTail", (-0.45, 0.56, 4.55), (0.35, 0.1, 0.7), m["scarf"], bevel=0.03), "UpperTorso")
    add(box("Head", (0, 0, 5.58), (1.25, 1.15, 1.15), m["skin"], bevel=0.22), "Head")
    for sx in (-1, 1):
        add(box("Eye", (0.25 * sx, 0.58, 5.62), (0.13, 0.06, 0.2), m["eyes"], bevel=0), "Head")
        add(box("Cheek", (0.42 * sx, 0.575, 5.42), (0.2, 0.04, 0.1), m["cheeks"], bevel=0), "Head")
    add(box("Beanie", (0, 0, 6.18), (1.32, 1.22, 0.55), m["beanie"], bevel=0.2), "Head")
    add(box("BeanieBand", (0, 0, 5.95), (1.36, 1.26, 0.18), m["knit"], bevel=0.06), "Head")
    add(ball("Pompom", (0, 0, 6.55), 0.22, m["knit"]), "Head")

    # arms and legs
    for side, sx in (("Right", 1), ("Left", -1)):
        x = 1.5 * sx
        add(box(side + "UpperArm", (x, 0, 4.365), (1, 1, 1.17), m["jacket"], bevel=0.1), side + "UpperArm")
        add(box(side + "LowerArm", (x, 0, 3.255), (0.96, 0.96, 1.05), m["jacket"], bevel=0.1), side + "LowerArm")
        add(box(side + "Cuff", (x, 0, 2.8), (1.0, 1.0, 0.14), m["knit"], bevel=0.04), side + "LowerArm")
        add(box(side + "Mitten", (x, 0, 2.56), (1.0, 1.0, 0.36), m["knit"], bevel=0.1), side + "Hand")
        x = 0.5 * sx
        add(box(side + "UpperLeg", (x, 0, 2.275), (1, 1, 1.35), m["trousers"], bevel=0.06), side + "UpperLeg")
        add(box(side + "LowerLeg", (x, 0, 0.95), (0.98, 0.98, 1.3), m["trousers"], bevel=0.06), side + "LowerLeg")
        add(box(side + "BootCuff", (x, 0, 0.42), (1.06, 1.06, 0.24), m["boots"], bevel=0.05), side + "LowerLeg")
        add(box(side + "Boot", (x, 0.08, 0.17), (1.04, 1.2, 0.34), m["boots"], bevel=0.08), side + "Foot")

    # pickaxe, held in the right mitten; at rest the handle points forward,
    # tipped 15 degrees down
    grip = Vector((1.5, 0, 2.56))
    tilt = math.radians(15)
    along = Vector((0, math.cos(tilt), -math.sin(tilt)))
    up = Vector((0, math.sin(tilt), math.cos(tilt)))
    side_axis = Vector((1, 0, 0))
    add(cylinder("PickHandle", grip - along * 0.5, grip + along * 2.7, 0.13, m["wood"]), "RightHand")
    add(cylinder("PickBand", grip + along * 2.3, grip + along * 2.5, 0.16, m["copper"]), "RightHand")
    head = grip + along * 2.75
    add(oriented_box("PickCollar", head, (side_axis, along, up), (0.24, 0.26, 0.3), m["iron"], bevel=0.05), "RightHand")
    # the spike that leads the swing points opposite to `up`
    add(spike("PickSpike", head - up * 0.25, -up, 1.15, 0.2, side_axis, m["iron"]), "RightHand")
    add(spike("PickBack", head + up * 0.25, up, 0.95, 0.17, side_axis, m["iron"]), "RightHand")
    tip = link(bpy.data.objects.new("PickTip", None))
    tip.location = head - up * (0.25 + 1.15)
    parts.append((tip, "RightHand"))

    bpy.context.view_layer.update()
    for obj, bone in parts:
        parent_to_bone(obj, arm, bone)
    setup_leg_ik(arm, stance)
    return arm, tip
