"""Prepare the Tripo character for Mixamo auto-rigging and Godot.

The source GLB is copied byte-for-byte and never modified.
No armature and no animation are created.

Run:
  blender --background --python prepare_character.py -- --stop orient
  blender --background --python prepare_character.py -- --stop all
"""
from __future__ import annotations

import addon_utils
import hashlib
import json
import math
import os
import shutil
import sys
import traceback

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

SRC = r"C:\Users\dimas\Downloads\tripo_pbr_model_bc5bab8a-5dd1-4db4-a67e-f831692e4707_meshopt.glb"
ROOT = r"D:\game\TTR\characters"
PREVIEW = os.path.join(ROOT, "preview")
LOG_PATH = os.path.join(ROOT, "prepare_log.txt")
REPORT_PATH = os.path.join(ROOT, "optimization_report.json")

ORIGINAL = os.path.join(ROOT, "character_original.glb")
BLEND = os.path.join(ROOT, "character_optimized.blend")
FBX = os.path.join(ROOT, "character_optimized.fbx")
GLB = os.path.join(ROOT, "character_optimized.glb")

TARGET_HEIGHT = 1.8
TARGET_TRIS = 20000
# 0.05 mm on the scaled 1.8 m mesh. Smaller than real edges, large enough
# to weld exact duplicates left by meshopt quantization.
WELD_THRESHOLD = 0.00005
DEGENERATE_THRESHOLD = 1e-8
SMOOTH_ANGLE = math.radians(50)

VIEWS = ("front", "side", "three_quarter", "back")


def argv_after_dd() -> list[str]:
    if "--" in sys.argv:
        return sys.argv[sys.argv.index("--") + 1 :]
    return []


def stop_mode() -> str:
    args = argv_after_dd()
    if "--stop" in args:
        return args[args.index("--stop") + 1]
    return "all"


LOG_FILE = None


def log(message: str) -> None:
    print(message, flush=True)
    if LOG_FILE is not None:
        LOG_FILE.write(message + "\n")
        LOG_FILE.flush()


def sha256(path: str) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def select_only(obj: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def mesh_points(obj: bpy.types.Object) -> np.ndarray:
    mesh = obj.data
    flat = np.empty(len(mesh.vertices) * 3, dtype=np.float32)
    mesh.vertices.foreach_get("co", flat)
    return flat.reshape((-1, 3))


def write_points(obj: bpy.types.Object, points: np.ndarray) -> None:
    flat = np.ascontiguousarray(points.reshape(-1), dtype=np.float32)
    obj.data.vertices.foreach_set("co", flat)
    obj.data.update()


def triangle_count(obj: bpy.types.Object) -> int:
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def mesh_stats(obj: bpy.types.Object, manifold: bool = False) -> dict:
    mesh = obj.data
    mesh.calc_loop_triangles()
    info = {
        "name": obj.name,
        "verts": len(mesh.vertices),
        "edges": len(mesh.edges),
        "polygons": len(mesh.polygons),
        "triangles": len(mesh.loop_triangles),
        "uv_layers": [layer.name for layer in mesh.uv_layers],
        "materials": [slot.name if slot else None for slot in mesh.materials],
        "has_custom_normals": bool(getattr(mesh, "has_custom_normals", False)),
        "dimensions": [round(float(v), 6) for v in obj.dimensions],
        "location": [round(float(v), 6) for v in obj.location],
        "scale": [round(float(v), 6) for v in obj.scale],
    }
    points = mesh_points(obj)
    info["bbox_min"] = points.min(axis=0).tolist()
    info["bbox_max"] = points.max(axis=0).tolist()
    if manifold:
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bm.verts.ensure_lookup_table()
        bm.edges.ensure_lookup_table()
        bm.faces.ensure_lookup_table()
        info["loose_verts"] = sum(1 for vert in bm.verts if not vert.link_faces)
        info["loose_edges"] = sum(1 for edge in bm.edges if not edge.link_faces)
        info["boundary_edges"] = sum(1 for edge in bm.edges if edge.is_boundary)
        info["nonmanifold_edges"] = sum(1 for edge in bm.edges if not edge.is_manifold)
        info["degenerate_faces"] = sum(1 for face in bm.faces if face.calc_area() < 1e-10)
        bm.free()
    return info


def material_report() -> list:
    report = []
    for mat in bpy.data.materials:
        entry = {"name": mat.name, "images": [], "links": []}
        tree = mat.node_tree
        if tree:
            for node in tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    entry["images"].append({
                        "node": node.name,
                        "image": node.image.name,
                        "size": list(node.image.size),
                        "colorspace": node.image.colorspace_settings.name,
                        "packed": bool(node.image.packed_file),
                    })
            principled = next((n for n in tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if principled:
                for socket in principled.inputs:
                    if socket.is_linked:
                        source = socket.links[0].from_node
                        entry["links"].append(f"{source.name}({source.type}) -> {socket.name}")
        report.append(entry)
    return report


def protrusion_sign(values: np.ndarray) -> int:
    median = float(np.median(values))
    positive = float(values.max() - median)
    negative = float(median - values.min())
    return 1 if positive >= negative else -1


def orient_and_scale(obj: bpy.types.Object) -> dict:
    """Face the character toward Blender -Y, arms along X, height 1.8 m, feet on Z=0."""
    points = mesh_points(obj)
    z = points[:, 2]
    zmin = float(z.min())
    height = float(z.max() - zmin)
    x_span = float(points[:, 0].max() - points[:, 0].min())
    y_span = float(points[:, 1].max() - points[:, 1].min())
    if y_span >= x_span:
        arm_index = 1
        face_index = 0
        arm_name = "Y"
    else:
        arm_index = 0
        face_index = 1
        arm_name = "X"

    arm = points[:, arm_index]
    face = points[:, face_index]
    half_arm = float(np.max(np.abs(arm - np.median(arm))))
    chest = (z > zmin + 0.50 * height) & (z < zmin + 0.74 * height)
    torso = chest & (np.abs(arm - np.median(arm)) < half_arm * 0.22)
    if int(torso.sum()) < 200:
        torso = chest & (np.abs(arm - np.median(arm)) < half_arm * 0.35)
    back_sign = protrusion_sign(face[torso])
    face_sign = -back_sign

    if arm_index == 1:
        angle = -math.pi / 2 if face_sign > 0 else math.pi / 2
    else:
        angle = math.pi if face_sign > 0 else 0.0

    notes = {
        "height_before": height,
        "spans_before": [x_span, y_span],
        "arm_axis_before": arm_name,
        "face_sign": int(face_sign),
        "back_sign": int(back_sign),
        "torso_samples": int(torso.sum()),
        "rotation_z_deg": round(math.degrees(angle), 3),
    }
    log(
        f"ORIENT arm={arm_name} face_sign={face_sign} back_sign={back_sign} "
        f"angle={notes['rotation_z_deg']} torso_samples={notes['torso_samples']}"
    )

    select_only(obj)
    if abs(angle) > 1e-8:
        obj.matrix_world = Matrix.Rotation(angle, 4, "Z") @ obj.matrix_world
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)

    points = mesh_points(obj)
    z = points[:, 2]
    height = float(z.max() - z.min())
    scale = TARGET_HEIGHT / height
    obj.scale = (scale, scale, scale)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    points = mesh_points(obj)
    # Verify the back protrudes toward +Y. Flip 180 degrees if the test disagrees.
    z = points[:, 2]
    zmin = float(z.min())
    height = float(z.max() - zmin)
    chest = (z > zmin + 0.50 * height) & (z < zmin + 0.74 * height)
    half_x = float(np.max(np.abs(points[:, 0] - np.median(points[:, 0]))))
    torso = chest & (np.abs(points[:, 0]) < half_x * 0.22)
    if int(torso.sum()) < 200:
        torso = chest
    back_y = protrusion_sign(points[torso, 1])
    notes["back_y_sign_after_rotate"] = int(back_y)
    if back_y < 0:
        log("ORIENT back pointed -Y, applying 180 degree correction")
        obj.matrix_world = Matrix.Rotation(math.pi, 4, "Z") @ obj.matrix_world
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
        points = mesh_points(obj)
        notes["corrected_180"] = True
    else:
        notes["corrected_180"] = False

    center_x = float((points[:, 0].min() + points[:, 0].max()) * 0.5)
    center_y = float((points[:, 1].min() + points[:, 1].max()) * 0.5)
    floor_z = float(points[:, 2].min())
    points[:, 0] -= center_x
    points[:, 1] -= center_y
    points[:, 2] -= floor_z
    write_points(obj, points)
    obj.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    dims = obj.dimensions
    notes["dimensions_after"] = [float(dims.x), float(dims.y), float(dims.z)]
    notes["scale_factor"] = scale
    log(f"SCALED height={dims.z:.4f} width={dims.x:.4f} depth={dims.y:.4f} factor={scale:.4f}")
    if dims.x < dims.y * 1.2:
        raise RuntimeError(f"Arms are not along X after orient: {notes['dimensions_after']}")
    if abs(float(dims.z) - TARGET_HEIGHT) > 0.02:
        raise RuntimeError(f"Height is {dims.z}, expected {TARGET_HEIGHT}")
    return notes


def edit_cleanup(obj: bpy.types.Object, weld: float) -> dict:
    select_only(obj)
    before = len(obj.data.vertices)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=weld)
    bpy.ops.mesh.delete_loose(use_verts=True, use_edges=True, use_faces=False)
    bpy.ops.mesh.dissolve_degenerate(threshold=DEGENERATE_THRESHOLD)
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    after = len(obj.data.vertices)
    removed = before - after
    log(f"CLEANUP weld={weld} verts {before} -> {after} removed {removed}")
    return {"verts_before": before, "verts_after": after, "removed": removed, "weld": weld}


def clear_custom_normals(obj: bpy.types.Object) -> None:
    select_only(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    try:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    except RuntimeError as exc:
        log(f"CLEAR_NORMALS skipped: {exc}")
    bpy.ops.object.mode_set(mode="OBJECT")


def collapse_to(obj: bpy.types.Object, target_tris: int) -> dict:
    current = triangle_count(obj)
    if current <= target_tris:
        log(f"COLLAPSE skipped, already {current} tris")
        return {"before": current, "after": current, "ratio": 1.0, "target": target_tris}
    ratio = target_tris / float(current)
    select_only(obj)
    modifier = obj.modifiers.new("DecimateCollapse", "DECIMATE")
    modifier.decimate_type = "COLLAPSE"
    modifier.ratio = ratio
    modifier.use_collapse_triangulate = True
    modifier.use_symmetry = False
    log(f"COLLAPSE {current} tris, ratio {ratio:.6f}, target {target_tris}")
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    result = triangle_count(obj)
    log(f"COLLAPSE result {result} tris, {len(obj.data.vertices)} verts")
    return {"before": current, "after": result, "ratio": ratio, "target": target_tris}


def smooth_by_angle(obj: bpy.types.Object) -> None:
    select_only(obj)
    bpy.ops.object.shade_smooth_by_angle(angle=SMOOTH_ANGLE, keep_sharp_edges=False)
    log(f"SMOOTH angle={math.degrees(SMOOTH_ANGLE):.1f}")


def fill_pinholes(obj: bpy.types.Object) -> None:
    select_only(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.fill_holes(sides=4)
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    log("FILL holes with 4 or fewer sides")


def island_vertex_ids(obj: bpy.types.Object) -> list[list[int]]:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    visited: set[int] = set()
    islands: list[list[int]] = []
    for vert in bm.verts:
        if vert.index in visited:
            continue
        stack = [vert]
        visited.add(vert.index)
        members = []
        while stack:
            current = stack.pop()
            members.append(current.index)
            for edge in current.link_edges:
                other = edge.other_vert(current)
                if other.index not in visited:
                    visited.add(other.index)
                    stack.append(other)
        islands.append(members)
    bm.free()
    islands.sort(key=len, reverse=True)
    return islands


def delete_tiny_islands(obj: bpy.types.Object, min_verts: int = 12) -> int:
    islands = island_vertex_ids(obj)
    tiny = [island for island in islands if len(island) < min_verts]
    if not tiny:
        return 0
    select_only(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    for island in tiny:
        for index in island:
            obj.data.vertices[index].select = True
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.delete(type="VERT")
    bpy.ops.object.mode_set(mode="OBJECT")
    log(f"DELETED {len(tiny)} tiny islands under {min_verts} verts")
    return len(tiny)


def classify_islands(obj: bpy.types.Object) -> dict:
    """Split protruding disconnected gear off the body. Clothing shells stay."""
    islands = island_vertex_ids(obj)
    summary = [{"verts": len(island)} for island in islands[:12]]
    log(f"ISLANDS count={len(islands)} top={[item['verts'] for item in summary]}")
    result = {
        "count": len(islands),
        "top": summary,
        "separated": False,
        "gear": [],
        "reason": "",
    }
    if len(islands) < 2:
        result["reason"] = "Single connected shell. Gear is fused to the body, so it was not cut."
        return result
    if len(islands) > 12:
        result["reason"] = (
            "More than 12 disconnected shells. Automatic gear separation would be ambiguous, so the mesh stayed in one piece."
        )
        return result

    points = mesh_points(obj)
    largest = islands[0]
    if len(largest) < 0.70 * len(points):
        result["reason"] = "Largest shell is under 70% of the vertices. Parts look like body shells, not detachable gear."
        return result

    body_pts = points[np.array(largest, dtype=np.int32)]
    gear_islands = []
    for island in islands[1:]:
        if len(island) < 200:
            continue
        ids = np.array(island, dtype=np.int32)
        centroid = points[ids].mean(axis=0)
        z = float(centroid[2])
        band = np.abs(body_pts[:, 2] - z) < 0.04
        if int(band.sum()) < 20:
            radius = float(np.percentile(np.sqrt(body_pts[:, 0] ** 2 + body_pts[:, 1] ** 2), 90))
        else:
            radial = np.sqrt(body_pts[band, 0] ** 2 + body_pts[band, 1] ** 2)
            radius = float(np.percentile(radial, 90))
        centroid_r = float(math.hypot(float(centroid[0]), float(centroid[1])))
        if centroid_r > radius + 0.03:
            gear_islands.append((island, centroid.tolist(), centroid_r, radius))

    if not gear_islands:
        result["reason"] = (
            "Disconnected shells sit on the body volume (clothing layers). They stay with the body for Mixamo."
        )
        return result

    # Separate loose parts, then rejoin every shell that is not protruding gear.
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    select_only(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")

    meshes = [item for item in bpy.context.scene.objects if item.type == "MESH"]
    meshes.sort(key=lambda item: len(item.data.vertices), reverse=True)
    body = meshes[0]
    body.name = "Character"
    body.data.name = "Character"
    gear_centroids = [np.array(item[1], dtype=np.float32) for item in gear_islands]
    gear_objects = []
    rejoin = []
    for piece in meshes[1:]:
        centroid = mesh_points(piece).mean(axis=0)
        nearest = min(float(np.abs(centroid - gear_centroid).sum()) for gear_centroid in gear_centroids)
        if nearest < 0.05 and len(piece.data.vertices) >= 200:
            gear_objects.append(piece)
        else:
            rejoin.append(piece)
    if rejoin:
        select_only(body)
        for piece in rejoin:
            piece.select_set(True)
        bpy.ops.object.join()
        body = bpy.context.view_layer.objects.active
        body.name = "Character"
        body.data.name = "Character"

    height = TARGET_HEIGHT
    named = []
    for index, piece in enumerate(gear_objects, start=1):
        centroid = mesh_points(piece).mean(axis=0)
        if centroid[1] > 0.02 and 0.40 * height < centroid[2] < 0.85 * height and abs(float(centroid[0])) < 0.25:
            name = "Gear_Backpack"
        elif 0.30 * height < centroid[2] < 0.65 * height and abs(float(centroid[0])) > 0.05:
            side = "L" if centroid[0] > 0 else "R"
            name = f"Gear_Pouch_{side}"
        else:
            name = f"Gear_Accessory_{index}"
        piece.name = name
        piece.data.name = name
        named.append({
            "name": name,
            "verts": len(piece.data.vertices),
            "triangles": triangle_count(piece),
            "centroid": [round(float(v), 4) for v in centroid],
        })
        log(f"GEAR {name} verts={len(piece.data.vertices)} tris={named[-1]['triangles']}")

    result["separated"] = bool(named)
    result["gear"] = named
    result["reason"] = "Protruding disconnected shells were split into their own objects." if named else result["reason"]
    return result


def detect_joints(points: np.ndarray) -> dict:
    z = points[:, 2]
    x = points[:, 0]
    height = float(z.max() - z.min())
    bins = 56
    edges = np.linspace(float(z.min()), float(z.max()), bins + 1)
    arm_z = height * 0.72
    best_span = -1.0
    for i in range(bins):
        mid = float((edges[i] + edges[i + 1]) * 0.5)
        if mid < height * 0.45 or mid > height * 0.92:
            continue
        mask = (z >= edges[i]) & (z < edges[i + 1])
        if int(mask.sum()) < 30:
            continue
        span = float(x[mask].max() - x[mask].min())
        if span > best_span:
            best_span = span
            arm_z = mid

    xmax = float(np.percentile(np.abs(x), 99.5))
    torso_x = xmax * 0.25
    previous_span = None
    for slab in np.linspace(0.02, xmax, 48):
        mask = np.abs(np.abs(x) - slab) < (xmax / 48)
        if int(mask.sum()) < 15:
            continue
        span = float(z[mask].max() - z[mask].min())
        if previous_span is not None and previous_span > height * 0.45 and span < height * 0.28:
            torso_x = float(slab)
            break
        previous_span = span

    def median_point(mask: np.ndarray) -> list[float]:
        if int(mask.sum()) < 8:
            return [0.0, 0.0, 0.0]
        med = np.median(points[mask], axis=0)
        return [float(med[0]), float(med[1]), float(med[2])]

    hand_mask = x > xmax * 0.90
    hand = median_point(hand_mask)
    shoulder_mask = (np.abs(x - torso_x) < 0.04) & (np.abs(z - arm_z) < 0.06)
    shoulder = median_point(shoulder_mask)
    if shoulder == [0.0, 0.0, 0.0]:
        shoulder = [torso_x, 0.0, arm_z]
    elbow_x = (abs(shoulder[0]) + abs(hand[0])) * 0.5
    elbow_mask = (np.abs(x - elbow_x) < 0.04) & (np.abs(z - arm_z) < 0.06)
    elbow = median_point(elbow_mask)
    if elbow == [0.0, 0.0, 0.0]:
        elbow = [elbow_x, 0.0, arm_z]

    # Pelvis: lowest chest-to-leg slice that still has vertices near the centerline.
    pelvis_z = height * 0.52
    for z0 in np.linspace(height * 0.62, height * 0.40, 24):
        mask = (np.abs(z - z0) < height * 0.015) & (np.abs(x) < torso_x * 1.4)
        if int(mask.sum()) < 20:
            continue
        center = np.abs(x[mask]) <= max(0.025, torso_x * 0.18)
        if int(center.sum()) > 0.12 * int(mask.sum()):
            pelvis_z = float(z0)
            break
    pelvis = [0.0, float(np.median(points[np.abs(z - pelvis_z) < 0.03, 1])) if np.any(np.abs(z - pelvis_z) < 0.03) else 0.0, pelvis_z]

    knee_z = pelvis_z * 0.50
    knee_mask = (np.abs(z - knee_z) < 0.04) & (x > 0.02) & (x < torso_x * 1.15)
    knee = median_point(knee_mask)
    if knee == [0.0, 0.0, 0.0]:
        knee = [torso_x * 0.45, 0.0, knee_z]

    joints = {
        "height": height,
        "arm_z": arm_z,
        "torso_x": torso_x,
        "shoulder_l": shoulder,
        "elbow_l": elbow,
        "hand_l": hand,
        "pelvis": pelvis,
        "knee_l": knee,
    }
    log("JOINTS " + json.dumps({k: ([round(v, 4) for v in val] if isinstance(val, list) else round(val, 4)) for k, val in joints.items()}))
    return joints


def add_joint_groups(obj: bpy.types.Object, joints: dict) -> None:
    """Marker weights only. They are not used to collapse the mesh."""
    points = mesh_points(obj)
    specs = {
        "Shoulder_L": (joints["shoulder_l"], 0.070),
        "Elbow_L": (joints["elbow_l"], 0.055),
        "Hand_L": (joints["hand_l"], 0.070),
        "Pelvis": (joints["pelvis"], 0.090),
        "Knee_L": (joints["knee_l"], 0.060),
    }
    mirrored = {}
    for name, (center, radius) in list(specs.items()):
        if name.endswith("_L"):
            mirrored_center = [-center[0], center[1], center[2]]
            mirrored[name[:-2] + "_R"] = (mirrored_center, radius)
    specs.update(mirrored)
    for name, (center, radius) in specs.items():
        group = obj.vertex_groups.new(name=name)
        center_v = np.array(center, dtype=np.float32)
        dist = np.linalg.norm(points - center_v, axis=1)
        indexes = np.nonzero(dist <= radius)[0]
        if len(indexes) == 0:
            log(f"GROUP {name} empty")
            continue
        group.add([int(index) for index in indexes], 1.0, "REPLACE")
        log(f"GROUP {name} verts={len(indexes)} radius={radius}")


def pick_engine() -> str:
    for name in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "CYCLES"):
        try:
            bpy.context.scene.render.engine = name
            return name
        except TypeError:
            continue
    return bpy.context.scene.render.engine


def setup_studio(scene: bpy.types.Scene) -> tuple[bpy.types.Object, bpy.types.Object]:
    engine = pick_engine()
    log(f"ENGINE {engine}")
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 960
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    if engine == "CYCLES":
        scene.cycles.samples = 32
        scene.cycles.use_denoising = True
    elif hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 16

    world = bpy.data.worlds.new("Studio")
    scene.world = world
    world.use_nodes = True
    background = world.node_tree.nodes.get("Background")
    if background:
        background.inputs[0].default_value = (0.18, 0.19, 0.21, 1.0)
        background.inputs[1].default_value = 1.0

    def add_sun(name: str, rotation: tuple[float, float, float], energy: float) -> None:
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        light = bpy.data.objects.new(name, data)
        scene.collection.objects.link(light)
        light.rotation_euler = rotation

    add_sun("Key", (0.9, 0.0, 0.8), 3.6)
    add_sun("Fill", (1.15, 0.15, -0.7), 1.5)
    add_sun("Rim", (-0.55, 3.1416, 0.0), 2.2)

    camera_data = bpy.data.cameras.new("CompareCam")
    camera_data.type = "ORTHO"
    camera_data.sensor_fit = "VERTICAL"
    camera_data.ortho_scale = 2.25
    camera_data.clip_start = 0.01
    camera_data.clip_end = 50.0
    camera = bpy.data.objects.new("CompareCam", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera

    target = bpy.data.objects.new("LookTarget", None)
    scene.collection.objects.link(target)
    target.location = (0.0, 0.0, 0.90)
    constraint = camera.constraints.new("TRACK_TO")
    constraint.target = target
    constraint.track_axis = "TRACK_NEGATIVE_Z"
    constraint.up_axis = "UP_Y"
    return camera, target


def view_location(name: str) -> Vector:
    distance = 4.2
    if name == "front":
        return Vector((0.0, -distance, 0.90))
    if name == "side":
        return Vector((distance, 0.0, 0.90))
    if name == "back":
        return Vector((0.0, distance, 0.90))
    return Vector((distance * 0.72, -distance * 0.72, 1.15))


def make_wire_material() -> bpy.types.Material:
    material = bpy.data.materials.new("ClayWire")
    material.use_nodes = True
    material.use_backface_culling = True
    tree = material.node_tree
    tree.nodes.clear()
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    mix = tree.nodes.new("ShaderNodeMixShader")
    diffuse = tree.nodes.new("ShaderNodeBsdfDiffuse")
    diffuse.inputs["Color"].default_value = (0.62, 0.66, 0.70, 1.0)
    emission = tree.nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = (0.02, 0.02, 0.025, 1.0)
    emission.inputs["Strength"].default_value = 1.0
    wire = tree.nodes.new("ShaderNodeWireframe")
    wire.use_pixel_size = True
    wire.inputs[0].default_value = 1.05
    tree.links.new(diffuse.outputs[0], mix.inputs[1])
    tree.links.new(emission.outputs[0], mix.inputs[2])
    tree.links.new(wire.outputs[0], mix.inputs[0])
    tree.links.new(mix.outputs[0], output.inputs[0])
    return material


def render_views(camera: bpy.types.Object, prefix: str, views: tuple[str, ...] = VIEWS) -> None:
    scene = bpy.context.scene
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 2.25
    for name in views:
        camera.location = view_location(name)
        scene.render.filepath = os.path.join(PREVIEW, f"{prefix}_{name}.png")
        bpy.ops.render.render(write_still=True)
        log(f"SHOT {scene.render.filepath}")


def render_with_wire(meshes: list[bpy.types.Object], camera: bpy.types.Object, prefix: str, views: tuple[str, ...] = VIEWS) -> None:
    wire = make_wire_material()
    saved = []
    for obj in meshes:
        saved.append((obj, [slot.material for slot in obj.material_slots]))
        if not obj.material_slots:
            obj.data.materials.append(wire)
        else:
            for slot in obj.material_slots:
                slot.material = wire
    try:
        render_views(camera, prefix, views)
    finally:
        for obj, slots in saved:
            for index, material in enumerate(slots):
                if index < len(obj.material_slots):
                    obj.material_slots[index].material = material
        bpy.data.materials.remove(wire)


def render_joint_closeups(camera: bpy.types.Object, target: bpy.types.Object, joints: dict) -> None:
    shots = {
        "shoulder": (joints["shoulder_l"], Vector((0.15, -1.0, 0.35))),
        "elbow": (joints["elbow_l"], Vector((0.2, -1.0, 0.25))),
        "hand": (joints["hand_l"], Vector((0.35, -1.0, 0.45))),
        "pelvis": (joints["pelvis"], Vector((0.15, -1.0, 0.2))),
        "knee": (joints["knee_l"], Vector((0.55, -0.85, 0.25))),
    }
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    wire = make_wire_material()
    saved = []
    for obj in meshes:
        saved.append((obj, [slot.material for slot in obj.material_slots]))
        if not obj.material_slots:
            obj.data.materials.append(wire)
        else:
            for slot in obj.material_slots:
                slot.material = wire
    scene = bpy.context.scene
    camera.data.ortho_scale = 0.46
    try:
        for name, (center, direction) in shots.items():
            point = Vector(center)
            target.location = point
            camera.location = point + direction.normalized() * 2.2
            scene.render.filepath = os.path.join(PREVIEW, f"optimized_wire_{name}.png")
            bpy.ops.render.render(write_still=True)
            log(f"SHOT {scene.render.filepath}")
    finally:
        for obj, slots in saved:
            for index, material in enumerate(slots):
                if index < len(obj.material_slots):
                    obj.material_slots[index].material = material
        bpy.data.materials.remove(wire)
        target.location = (0.0, 0.0, 0.90)
        camera.data.ortho_scale = 2.25


def remove_helpers() -> None:
    keep_types = {"MESH"}
    for obj in list(bpy.context.scene.objects):
        if obj.type not in keep_types:
            bpy.data.objects.remove(obj, do_unlink=True)
    for material in list(bpy.data.materials):
        if material.name == "ClayWire":
            bpy.data.materials.remove(material)


def export_files() -> None:
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]

    bpy.ops.export_scene.gltf(
        filepath=GLB,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_tangents=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
        export_animations=False,
        export_skins=False,
        export_morph=False,
        export_extras=False,
    )
    log(f"EXPORTED {GLB}")

    # Mixamo auto-rig wants one mesh and ignores our marker groups.
    groups = []
    if len(meshes) > 1:
        select_only(meshes[0])
        for obj in meshes[1:]:
            obj.select_set(True)
        bpy.ops.object.join()
        meshes = [bpy.context.view_layer.objects.active]
        meshes[0].name = "Character"
    body = meshes[0]
    groups = list(body.vertex_groups)
    for group in groups:
        body.vertex_groups.remove(group)
    select_only(body)
    bpy.ops.export_scene.fbx(
        filepath=FBX,
        use_selection=True,
        object_types={"MESH"},
        apply_scale_options="FBX_SCALE_ALL",
        apply_unit_scale=True,
        use_space_transform=True,
        bake_space_transform=True,
        axis_forward="-Z",
        axis_up="Y",
        global_scale=1.0,
        use_mesh_modifiers=True,
        mesh_smooth_type="OFF",
        use_tspace=True,
        use_triangles=True,
        add_leaf_bones=False,
        bake_anim=False,
        path_mode="COPY",
        embed_textures=True,
        use_custom_props=False,
    )
    log(f"EXPORTED {FBX}")


def character_meshes() -> list[bpy.types.Object]:
    return [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]


def main() -> None:
    global LOG_FILE
    os.makedirs(PREVIEW, exist_ok=True)
    LOG_FILE = open(LOG_PATH, "w", encoding="utf-8")
    stop = stop_mode()
    log(f"STOP_MODE {stop}")

    source_hash_before = sha256(SRC)
    source_size = os.path.getsize(SRC)
    shutil.copy2(SRC, ORIGINAL)
    copy_hash = sha256(ORIGINAL)
    if copy_hash != source_hash_before:
        raise RuntimeError("Original copy hash mismatch")
    log(f"ORIGINAL_COPY {ORIGINAL} bytes={source_size} sha256={copy_hash}")

    addon_utils.enable("io_scene_gltf2")
    bpy.context.preferences.edit.use_global_undo = False
    bpy.ops.wm.read_factory_settings(use_empty=True)
    log(f"IMPORT {SRC}")
    bpy.ops.import_scene.gltf(filepath=SRC)

    meshes = character_meshes()
    if len(meshes) != 1:
        raise RuntimeError(f"Expected 1 mesh, got {[obj.name for obj in meshes]}")
    obj = meshes[0]
    obj.name = "Character"
    obj.data.name = "Character"
    if obj.animation_data:
        obj.animation_data_clear()

    before = mesh_stats(obj, manifold=True)
    materials = material_report()
    log(
        f"SOURCE verts={before['verts']} polys={before['polygons']} tris={before['triangles']} "
        f"boundary={before['boundary_edges']} degenerate={before['degenerate_faces']}"
    )

    orient = orient_and_scale(obj)
    transformed = {
        "triangles": triangle_count(obj),
        "verts": len(obj.data.vertices),
        "dimensions": [float(v) for v in obj.dimensions],
    }

    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    camera, target = setup_studio(scene)
    original_front = os.path.join(PREVIEW, "original_beauty_front.png")
    if os.path.exists(original_front) and stop == "all":
        log("SKIP original renders, orient pass already wrote them")
    else:
        render_views(camera, "original_beauty", ("front", "side", "three_quarter", "back"))
        render_with_wire(character_meshes(), camera, "original_wire", ("front", "three_quarter"))

    if stop == "orient":
        report = {
            "stopped_after": "orient",
            "source": before,
            "orient": orient,
            "transformed": transformed,
            "materials": materials,
            "original_sha256": copy_hash,
        }
        with open(REPORT_PATH, "w", encoding="utf-8") as handle:
            json.dump(report, handle, indent=2)
        log("ORIENT_DONE")
        return

    cleanup = edit_cleanup(obj, WELD_THRESHOLD)
    clear_custom_normals(obj)
    collapse = collapse_to(obj, TARGET_TRIS)
    # Post-decimate weld is still tiny: it only catches collapses that left
    # coincident vertices, without eating straps or fingers.
    cleanup_after = edit_cleanup(obj, WELD_THRESHOLD)
    removed_islands = delete_tiny_islands(obj, min_verts=12)
    fill_pinholes(obj)
    smooth_by_angle(obj)

    gear = classify_islands(obj)
    body = next(obj for obj in character_meshes() if obj.name == "Character" or obj.type == "MESH")
    # Prefer the object that still carries most of the body.
    body = max(character_meshes(), key=lambda item: len(item.data.vertices))
    if body.name != "Character":
        body.name = "Character"
        body.data.name = "Character"
    joints = detect_joints(mesh_points(body))
    add_joint_groups(body, joints)

    after = []
    total_tris = 0
    total_verts = 0
    for mesh_obj in character_meshes():
        info = mesh_stats(mesh_obj, manifold=True)
        after.append(info)
        total_tris += info["triangles"]
        total_verts += info["verts"]
        log(
            f"FINAL {mesh_obj.name} verts={info['verts']} tris={info['triangles']} "
            f"boundary={info['boundary_edges']} nonmanifold={info['nonmanifold_edges']} "
            f"degenerate={info['degenerate_faces']}"
        )

    # Checkpoint before renders so a shot failure does not throw away the mesh.
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    log(f"CHECKPOINT {BLEND}")

    render_views(camera, "optimized_beauty")
    render_with_wire(character_meshes(), camera, "optimized_wire")
    render_joint_closeups(camera, target, joints)

    remove_helpers()
    try:
        bpy.ops.file.pack_all()
    except RuntimeError as exc:
        log(f"PACK_ALL skipped: {exc}")
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    log(f"SAVED {BLEND}")

    export_files()

    source_hash_after = sha256(SRC)
    report = {
        "source_file": SRC,
        "source_sha256": source_hash_before,
        "source_unchanged": source_hash_before == source_hash_after,
        "original_copy": ORIGINAL,
        "original_sha256": copy_hash,
        "outputs": {
            "blend": BLEND,
            "fbx": FBX,
            "glb": GLB,
        },
        "source": before,
        "orient": orient,
        "cleanup_before_decimate": cleanup,
        "collapse": collapse,
        "cleanup_after_decimate": cleanup_after,
        "tiny_islands_removed": removed_islands,
        "gear": gear,
        "joints": joints,
        "final_objects": after,
        "final_triangles": total_tris,
        "final_vertices": total_verts,
        "transformed_triangles": transformed["triangles"],
        "materials": materials,
        "smooth_angle_deg": math.degrees(SMOOTH_ANGLE),
        "target_triangles": TARGET_TRIS,
        "target_height_m": TARGET_HEIGHT,
        "methods": [
            "Byte-copy of the Tripo GLB before any edit",
            "Orient to Blender -Y forward and X arm axis, then apply rotation",
            "Uniform scale to 1.8 m overall height including hair, feet on Z=0, apply scale",
            "Merge by distance at 0.05 mm, delete loose geometry, dissolve zero-area faces",
            "Quadric edge-collapse decimation with UV preservation, no symmetry lock because the hair is asymmetric",
            "Recalculate outward normals and shade smooth by a 50 degree angle",
            "Fill only holes of 4 sides or fewer",
            "Marker vertex groups on shoulders, elbows, hands, pelvis and knees",
            "No voxel remesh and no QuadriFlow: that would melt the hair spikes and force a texture bake",
        ],
        "retopology": "not_required",
        "skeleton": None,
        "animations": None,
    }
    with open(REPORT_PATH, "w", encoding="utf-8") as handle:
        json.dump(report, handle, indent=2)
    log(f"REPORT {REPORT_PATH}")
    log("PREPARE_DONE")


if __name__ == "__main__":
    try:
        main()
    except Exception:
        traceback.print_exc()
        if LOG_FILE is not None:
            LOG_FILE.write(traceback.format_exc())
            LOG_FILE.flush()
        raise
    finally:
        if LOG_FILE is not None:
            LOG_FILE.close()
