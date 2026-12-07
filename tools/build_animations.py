"""Build gameplay clips on the Mixamo rig and export a Godot-ready GLB.

Bone local axes were measured on this file:
  +X on both arms lowers them, +Z swings the left arm forward and the right arm back.
  +X on both thighs swings the leg forward. Knee flexion is -X.
  +Z flexes the left elbow forward; the right elbow uses -Z.
  +X on hips and spine leans the chest forward.
"""
from __future__ import annotations

import math
import os
import shutil

import bpy
from mathutils import Vector

SRC = r"C:\Users\dimas\Downloads\character_optimized (1).fbx"
ROOT = r"D:\game\TTR\characters"
GLB = os.path.join(ROOT, "character_animated.glb")
RIG_COPY = os.path.join(ROOT, "character_rigged.fbx")
PREVIEW = os.path.join(ROOT, "preview")

HIPS = "mixamorig:Hips"
SPINE = "mixamorig:Spine"
SPINE2 = "mixamorig:Spine2"
L_ARM = "mixamorig:LeftArm"
R_ARM = "mixamorig:RightArm"
L_FORE = "mixamorig:LeftForeArm"
R_FORE = "mixamorig:RightForeArm"
L_UP = "mixamorig:LeftUpLeg"
R_UP = "mixamorig:RightUpLeg"
L_LEG = "mixamorig:LeftLeg"
R_LEG = "mixamorig:RightLeg"
L_FOOT = "mixamorig:LeftFoot"
R_FOOT = "mixamorig:RightFoot"


def log(message: str) -> None:
    print(message, flush=True)


def clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def smooth(t: float) -> float:
    t = clamp(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def mix(a: dict, b: dict, t: float) -> dict:
    out = {"hip": tuple(lerp(a["hip"][i], b["hip"][i], t) for i in range(3)), "rot": {}}
    names = set(a["rot"]) | set(b["rot"])
    for name in names:
        av = a["rot"].get(name, (0.0, 0.0, 0.0))
        bv = b["rot"].get(name, (0.0, 0.0, 0.0))
        out["rot"][name] = tuple(lerp(av[i], bv[i], t) for i in range(3))
    return out


def pose(hip=(0.0, 0.0, 0.0), **rot) -> dict:
    return {"hip": hip, "rot": rot}


def add(*parts) -> dict:
    hip = [0.0, 0.0, 0.0]
    rot: dict[str, list[float]] = {}
    for part in parts:
        for i in range(3):
            hip[i] += part["hip"][i]
        for name, euler in part["rot"].items():
            acc = rot.setdefault(name, [0.0, 0.0, 0.0])
            for i in range(3):
                acc[i] += euler[i]
    return {"hip": tuple(hip), "rot": {name: tuple(value) for name, value in rot.items()}}


def e(x=0.0, y=0.0, z=0.0):
    return (x, y, z)


def arms(down: float, forward: float, elbow: float) -> dict:
    """down > 0 lowers both arms. forward > 0 brings both hands toward the face."""
    return pose(**{
        L_ARM: e(down, 0.0, forward),
        R_ARM: e(down, 0.0, -forward),
        L_FORE: e(0.0, 0.0, elbow),
        R_FORE: e(0.0, 0.0, -elbow),
    })


def legs(left: float, right: float, left_knee: float, right_knee: float, spread: float = 0.0) -> dict:
    """Positive thigh values step forward. Positive knee values are flexion."""
    return pose(**{
        L_UP: e(left, 0.0, spread),
        R_UP: e(right, 0.0, -spread),
        L_LEG: e(-left_knee, 0.0, 0.0),
        R_LEG: e(-right_knee, 0.0, 0.0),
        L_FOOT: e(-0.35 * left + 0.45 * left_knee, 0.0, 0.0),
        R_FOOT: e(-0.35 * right + 0.45 * right_knee, 0.0, 0.0),
    })


def body(lean: float = 0.0, sway: float = 0.0, twist: float = 0.0, hip_y: float = 0.0) -> dict:
    return pose(
        hip=(sway * 0.02, hip_y, lean * 0.01),
        **{
            HIPS: e(lean * 0.35, twist * 0.4, sway),
            SPINE: e(lean * 0.25, twist * 0.25, sway * 0.4),
            SPINE2: e(lean * 0.45, twist, sway * 0.25),
        },
    )


def idle_pose(phase: float) -> dict:
    breath = math.sin(phase * math.pi * 2.0)
    return add(
        body(lean=0.04, hip_y=0.008 * breath),
        arms(1.15, 0.12 + 0.03 * breath, 0.28),
        legs(0.04, 0.04, 0.08, 0.08, 0.04),
    )


def stride_pose(phase: float, amount: float, lift: float) -> dict:
    swing = math.cos(phase * math.pi * 2.0)
    passing = math.sin(phase * math.pi * 2.0)
    left = swing
    right = -swing

    def knee(forward: float) -> float:
        plant = clamp(-forward, 0.0, 1.0)
        return 0.12 + plant * lift

    bob = 0.035 * (1.0 - abs(swing))
    swing_scale = 1.15 if amount > 0.7 else 0.7
    return add(
        body(lean=0.08 if amount < 0.7 else 0.22, sway=-0.06 * swing, twist=0.08 * swing, hip_y=bob),
        arms(0.95 if amount < 0.7 else 0.55, 0.08, 0.32),
        legs(left * amount, right * amount, knee(left), knee(right), 0.03),
        # Same local Z: left +Z is forward, right +Z is back, so one value opposes the arms.
        pose(**{
            L_ARM: e(0.0, 0.0, -0.62 * swing * swing_scale),
            R_ARM: e(0.0, 0.0, -0.62 * swing * swing_scale),
        }),
    )


def walk_pose(phase: float) -> dict:
    return stride_pose(phase, 0.58, 0.85)


def run_pose(phase: float) -> dict:
    swing = math.cos(phase * math.pi * 2.0)
    base = stride_pose(phase, 0.95, 1.25)
    return add(
        base,
        body(lean=0.18, hip_y=0.02 * abs(math.sin(phase * math.pi * 4.0))),
        pose(**{
            L_ARM: e(0.2, 0.0, -0.15 * swing),
            R_ARM: e(0.2, 0.0, -0.15 * swing),
            L_FORE: e(0.0, 0.0, 0.15),
            R_FORE: e(0.0, 0.0, -0.15),
        }),
    )


def fall_pose(phase: float) -> dict:
    wave = math.sin(phase * math.pi * 2.0)
    return add(
        body(lean=0.12 + 0.04 * wave, sway=0.05 * wave, hip_y=0.02),
        arms(0.35, 0.15, 0.2 + 0.05 * wave),
        legs(0.18, 0.18, 0.35, 0.35, 0.12 + 0.03 * wave),
        pose(**{
            L_ARM: e(-0.15 * wave, 0.0, 0.2),
            R_ARM: e(0.15 * wave, 0.0, -0.2),
        }),
    )


def crouch_pose() -> dict:
    return add(
        body(lean=0.45, hip_y=-0.22),
        arms(0.7, 0.55, 0.7),
        legs(1.05, 1.05, 1.35, 1.35, 0.08),
    )


def land_pose(t: float) -> dict:
    if t < 0.28:
        return mix(fall_pose(0.0), crouch_pose(), smooth(t / 0.28))
    return mix(crouch_pose(), idle_pose(0.0), smooth((t - 0.28) / 0.72))


def cable_one(phase: float, left_hand: bool) -> dict:
    wave = math.sin(phase * math.pi * 2.0)
    reach = pose(**{
        L_ARM: e(-0.55, 0.0, 1.15) if left_hand else e(1.05, 0.0, -0.65),
        R_ARM: e(1.05, 0.0, 0.65) if left_hand else e(-0.55, 0.0, -1.15),
        L_FORE: e(0.0, 0.0, 0.18 if left_hand else 0.25),
        R_FORE: e(0.0, 0.0, -0.25 if left_hand else -0.18),
    })
    lead = 0.45 if left_hand else -0.45
    return add(
        body(lean=0.28 + 0.06 * wave, sway=0.12 * lead, twist=0.35 * lead, hip_y=0.03),
        reach,
        legs(0.55 * lead, -0.4 * lead, 0.45, 0.7, 0.05),
    )


def cable_both(phase: float) -> dict:
    wave = math.sin(phase * math.pi * 2.0)
    return add(
        body(lean=0.34 + 0.07 * wave, hip_y=0.04),
        arms(0.15, 1.05, 0.22),
        pose(**{
            L_ARM: e(-0.45, 0.0, 0.15),
            R_ARM: e(-0.45, 0.0, -0.15),
        }),
        legs(-0.15, -0.15, 0.55, 0.55, 0.04),
    )


def cable_flight(phase: float) -> dict:
    wave = math.sin(phase * math.pi * 2.0)
    return add(
        body(lean=0.85 + 0.06 * wave, hip_y=0.05),
        arms(-0.05, 1.25, 0.12),
        pose(**{
            L_ARM: e(-0.25, 0.0, 0.1),
            R_ARM: e(-0.25, 0.0, -0.1),
        }),
        legs(-0.35, -0.35, 0.25, 0.25, 0.02),
    )


def reset_pose(arm: bpy.types.Object) -> None:
    for bone in arm.pose.bones:
        bone.rotation_mode = "XYZ"
        bone.rotation_euler = (0.0, 0.0, 0.0)
        bone.location = (0.0, 0.0, 0.0)


def apply_pose(arm: bpy.types.Object, data: dict) -> None:
    reset_pose(arm)
    for name, euler in data["rot"].items():
        bone = arm.pose.bones[name]
        bone.rotation_euler = euler
    hips = arm.pose.bones[HIPS]
    hips.location = data["hip"]


def key_pose(arm: bpy.types.Object, frame: int) -> None:
    for bone in arm.pose.bones:
        bone.keyframe_insert("rotation_euler", frame=frame)
        if bone.name == HIPS:
            bone.keyframe_insert("location", frame=frame)


def linearize(action: bpy.types.Action) -> None:
    curves = []
    if hasattr(action, "layers"):
        for layer in action.layers:
            for strip in layer.strips:
                bags = []
                if hasattr(strip, "channelbags"):
                    bags.extend(strip.channelbags)
                if hasattr(strip, "channelbag"):
                    try:
                        bag = strip.channelbag()
                    except TypeError:
                        bag = None
                    if bag:
                        bags.append(bag)
                for bag in bags:
                    curves.extend(bag.fcurves)
    if hasattr(action, "fcurves"):
        curves.extend(action.fcurves)
    for curve in curves:
        for point in curve.keyframe_points:
            point.interpolation = "LINEAR"


def new_action(arm: bpy.types.Object, name: str) -> bpy.types.Action:
    action = bpy.data.actions.new(name)
    arm.animation_data.action = action
    if hasattr(action, "slots") and len(action.slots) == 0:
        action.slots.new(arm.id_type, arm.name)
    try:
        if hasattr(arm.animation_data, "action_slot") and len(action.slots) > 0:
            arm.animation_data.action_slot = action.slots[0]
    except (TypeError, AttributeError) as exc:
        log(f"SLOT {name} {exc}")
    return action


def push_nla(arm: bpy.types.Object, action: bpy.types.Action, length: int) -> None:
    track = arm.animation_data.nla_tracks.new()
    track.name = action.name
    strip = track.strips.new(action.name, 1, action)
    strip.frame_start = 1
    strip.frame_end = length
    strip.action_frame_start = 1
    strip.action_frame_end = length
    arm.animation_data.action = None


def build_clip(arm: bpy.types.Object, name: str, length: int, sampler) -> bpy.types.Action:
    action = new_action(arm, name)
    for index in range(length):
        phase = index / float(length) if name != "land" else index / float(length - 1)
        apply_pose(arm, sampler(phase))
        key_pose(arm, index + 1)
    linearize(action)
    action.frame_range = (1, length)
    log(f"CLIP {name} frames={length}")
    return action


def setup_studio() -> tuple[bpy.types.Object, bpy.types.Object]:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 960
    scene.render.resolution_y = 720
    scene.render.fps = 30
    world = bpy.data.worlds.new("Studio")
    scene.world = world
    world.use_nodes = True
    background = world.node_tree.nodes.get("Background")
    if background:
        background.inputs[0].default_value = (0.18, 0.19, 0.21, 1.0)
        background.inputs[1].default_value = 1.0

    def sun(name: str, rotation: tuple[float, float, float], energy: float) -> None:
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        obj = bpy.data.objects.new(name, data)
        scene.collection.objects.link(obj)
        obj.rotation_euler = rotation

    sun("Key", (0.9, 0.0, 0.8), 3.4)
    sun("Fill", (1.15, 0.2, -0.6), 1.4)
    camera_data = bpy.data.cameras.new("Cam")
    camera_data.type = "ORTHO"
    camera_data.sensor_fit = "VERTICAL"
    camera_data.ortho_scale = 2.35
    camera = bpy.data.objects.new("Cam", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    target = bpy.data.objects.new("Target", None)
    scene.collection.objects.link(target)
    target.location = (0.0, 0.0, 0.95)
    constraint = camera.constraints.new("TRACK_TO")
    constraint.target = target
    constraint.track_axis = "TRACK_NEGATIVE_Z"
    constraint.up_axis = "UP_Y"
    return camera, target


def shoot(camera: bpy.types.Object, name: str, view: str) -> None:
    if view == "front":
        camera.location = (0.0, -4.4, 0.95)
    else:
        camera.location = (4.4, 0.0, 0.95)
    path = os.path.join(PREVIEW, f"anim_{name}.png")
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    log(f"SHOT {path}")


def main() -> None:
    os.makedirs(PREVIEW, exist_ok=True)
    shutil.copy2(SRC, RIG_COPY)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=SRC)
    arm = next(obj for obj in bpy.data.objects if obj.type == "ARMATURE")
    mesh = next(obj for obj in bpy.data.objects if obj.type == "MESH")
    bpy.context.view_layer.objects.active = arm
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = None
    for track in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(track)

    camera, _target = setup_studio()
    clips = [
        ("idle", 40, idle_pose, [(8, "front")]),
        ("walk", 30, walk_pose, [(1, "side"), (8, "side"), (16, "front")]),
        ("run", 20, run_pose, [(1, "side"), (6, "front")]),
        ("fall", 32, fall_pose, [(4, "front"), (4, "side")]),
        ("land", 18, land_pose, [(6, "side")]),
        ("cable_left", 32, lambda p: cable_one(p, True), [(4, "front"), (4, "side")]),
        ("cable_right", 32, lambda p: cable_one(p, False), [(4, "front")]),
        ("cable_both", 32, cable_both, [(4, "front"), (4, "side")]),
        ("cable_flight", 32, cable_flight, [(4, "side"), (4, "front")]),
    ]
    for name, length, sampler, shots in clips:
        action = build_clip(arm, name, length, sampler)
        for frame, view in shots:
            bpy.context.scene.frame_set(frame)
            bpy.context.view_layer.update()
            shoot(camera, f"{name}_{view}_{frame}", view)
        push_nla(arm, action, length)
        reset_pose(arm)

    # Drop studio objects so the glTF stays a character.
    for obj in list(bpy.data.objects):
        if obj.type not in {"MESH", "ARMATURE"}:
            bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=GLB,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_skins=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_anim_single_armature=True,
        export_frame_range=False,
        export_cameras=False,
        export_lights=False,
        export_morph=False,
    )
    log(f"EXPORTED {GLB}")


if __name__ == "__main__":
    main()
