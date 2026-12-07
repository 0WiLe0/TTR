"""Remove two stacked faces left by decimation and re-export."""
import importlib.util
import os

import bmesh
import bpy
import numpy as np

ROOT = r"D:\game\TTR\characters"
BLEND = os.path.join(ROOT, "character_optimized.blend")
PREVIEW = os.path.join(ROOT, "preview")

spec = importlib.util.spec_from_file_location(
    "prepare_character", r"D:\game\TTR\tools\prepare_character.py"
)
prep = importlib.util.module_from_spec(spec)
spec.loader.exec_module(prep)


def log(message: str) -> None:
    print(message, flush=True)


def remove_duplicate_faces(obj: bpy.types.Object) -> int:
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.faces.ensure_lookup_table()
    seen = {}
    duplicates = []
    for face in bm.faces:
        key = tuple(sorted(vertex.index for vertex in face.verts))
        if key in seen:
            duplicates.append(face)
        else:
            seen[key] = face
    if duplicates:
        bmesh.ops.delete(bm, geom=duplicates, context="FACES")
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    log(f"REMOVED_DUPLICATE_FACES {len(duplicates)}")
    return len(duplicates)


def manifold_counts(obj: bpy.types.Object) -> dict:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    info = {
        "boundary": sum(1 for edge in bm.edges if edge.is_boundary),
        "nonmanifold": sum(1 for edge in bm.edges if not edge.is_manifold),
        "faces": len(bm.faces),
        "verts": len(bm.verts),
    }
    bm.free()
    return info


def place_pelvis_group(obj: bpy.types.Object) -> None:
    """The first automatic marker sat on the chest. Put it on the hip instead."""
    points = prep.mesh_points(obj)
    z = points[:, 2]
    x = points[:, 0]
    height = float(z.max() - z.min())
    crotch = None
    for z0 in np.linspace(height * 0.38, height * 0.62, 48):
        band = np.abs(z - z0) < 0.012
        xs = x[band & (np.abs(x) < 0.22)]
        if xs.size < 20:
            continue
        left = int(np.sum(xs < -0.035))
        right = int(np.sum(xs > 0.035))
        middle = int(np.sum(np.abs(xs) <= 0.02))
        if left > 10 and right > 10 and middle >= 8:
            crotch = float(z0)
            break
    if crotch is None:
        crotch = height * 0.52
    mask = np.abs(points[:, 2] - crotch) < 0.015
    center_y = float(np.median(points[mask, 1])) if int(mask.sum()) else 0.0
    existing = obj.vertex_groups.get("Pelvis")
    if existing:
        obj.vertex_groups.remove(existing)
    group = obj.vertex_groups.new(name="Pelvis")
    center = np.array([0.0, center_y, crotch], dtype=np.float32)
    indexes = np.nonzero(np.linalg.norm(points - center, axis=1) <= 0.11)[0]
    group.add([int(index) for index in indexes], 1.0, "REPLACE")
    log(f"PELVIS z={crotch:.3f} y={center_y:.3f} verts={len(indexes)}")


def main() -> None:
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    obj = next(item for item in bpy.data.objects if item.type == "MESH" and item.name == "Character")
    before = manifold_counts(obj)
    removed = remove_duplicate_faces(obj)
    prep.select_only(obj)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    changed = obj.data.validate(verbose=True, clean_customdata=False)
    after = manifold_counts(obj)
    obj.data.calc_loop_triangles()
    log(f"BEFORE {before}")
    log(f"AFTER {after} tris={len(obj.data.loop_triangles)} validate_changed={changed} removed={removed}")
    place_pelvis_group(obj)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    log(f"SAVED {BLEND}")
    prep.export_files()

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=prep.GLB)
    mesh = next(item for item in bpy.data.objects if item.type == "MESH")
    mesh.data.calc_loop_triangles()
    points = np.empty(len(mesh.data.vertices) * 3, dtype=np.float32)
    mesh.data.vertices.foreach_get("co", points)
    points = points.reshape((-1, 3))
    # glTF import converts Y-up back to Z-up.
    log(
        f"REIMPORT_GLB tris={len(mesh.data.loop_triangles)} "
        f"verts={len(mesh.data.vertices)} "
        f"size={(points.max(0) - points.min(0)).round(4).tolist()} "
        f"armatures={[o.name for o in bpy.data.objects if o.type == 'ARMATURE']}"
    )
    camera, _target = prep.setup_studio(bpy.context.scene)
    camera.location = prep.view_location("front")
    bpy.context.scene.render.filepath = os.path.join(PREVIEW, "reimport_glb_front.png")
    bpy.ops.render.render(write_still=True)
    log(f"SHOT {bpy.context.scene.render.filepath}")


if __name__ == "__main__":
    main()
