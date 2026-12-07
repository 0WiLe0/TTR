"""Reimport the exported character files and report what survived."""
import addon_utils
import json
import os

import bmesh
import bpy
from mathutils import Vector

ROOT = r"D:\game\TTR\characters"
BLEND = os.path.join(ROOT, "character_optimized.blend")
FBX = os.path.join(ROOT, "character_optimized.fbx")
GLB = os.path.join(ROOT, "character_optimized.glb")
OUT = os.path.join(ROOT, "verify_report.json")

addon_utils.enable("io_scene_gltf2")


def mesh_summary(label: str) -> dict:
    meshes = [obj for obj in bpy.data.objects if obj.type == "MESH"]
    armatures = [obj.name for obj in bpy.data.objects if obj.type == "ARMATURE"]
    objects = []
    total_tris = 0
    total_verts = 0
    mins = [1e9, 1e9, 1e9]
    maxs = [-1e9, -1e9, -1e9]
    for obj in meshes:
        mesh = obj.data
        mesh.calc_loop_triangles()
        tris = len(mesh.loop_triangles)
        total_tris += tris
        total_verts += len(mesh.vertices)
        world = obj.matrix_world
        for corner in obj.bound_box:
            point = world @ Vector(corner)
            for axis in range(3):
                mins[axis] = min(mins[axis], point[axis])
                maxs[axis] = max(maxs[axis], point[axis])
        objects.append({
            "name": obj.name,
            "verts": len(mesh.vertices),
            "polygons": len(mesh.polygons),
            "triangles": tris,
            "uvs": [layer.name for layer in mesh.uv_layers],
            "materials": [slot.material.name if slot.material else None for slot in obj.material_slots],
            "scale": [round(v, 6) for v in obj.scale],
            "location": [round(v, 6) for v in obj.location],
            "rotation": [round(v, 6) for v in obj.rotation_euler],
            "groups": [group.name for group in obj.vertex_groups],
        })
    images = []
    for image in bpy.data.images:
        images.append({
            "name": image.name,
            "size": list(image.size),
            "colorspace": image.colorspace_settings.name,
            "packed": bool(image.packed_file),
        })
    materials = []
    for mat in bpy.data.materials:
        links = []
        images_used = []
        if mat.node_tree:
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    images_used.append(node.image.name)
            principled = next((node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED"), None)
            if principled:
                for socket in principled.inputs:
                    if socket.is_linked:
                        source = socket.links[0].from_node
                        links.append(f"{source.type}:{source.name}->{socket.name}")
        materials.append({"name": mat.name, "images": images_used, "links": links})
    size = [maxs[i] - mins[i] for i in range(3)] if meshes else [0, 0, 0]
    summary = {
        "label": label,
        "objects": [obj.name + ":" + obj.type for obj in bpy.data.objects],
        "armatures": armatures,
        "meshes": objects,
        "triangles": total_tris,
        "vertices": total_verts,
        "bbox_min": mins if meshes else None,
        "bbox_max": maxs if meshes else None,
        "world_size": size,
        "height_z": size[2] if meshes else None,
        "images": images,
        "materials": materials,
    }
    print("VERIFY", label, "tris", total_tris, "verts", total_verts, "size", [round(v, 4) for v in size], "armatures", armatures, flush=True)
    return summary


def validate_blend() -> dict:
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    obj = next(item for item in bpy.data.objects if item.type == "MESH" and item.name == "Character")
    changed = obj.data.validate(verbose=True, clean_customdata=False)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.edges.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    boundary = [edge for edge in bm.edges if edge.is_boundary]
    nonmanifold = [edge for edge in bm.edges if not edge.is_manifold]
    info = {
        "validate_repaired_something": bool(changed),
        "boundary_edges": len(boundary),
        "nonmanifold_edges": len(nonmanifold),
        "groups": [(group.name, len(group.weight(0) and []) or 0) for group in []],
    }
    # Vertex group sizes.
    sizes = {}
    for group in obj.vertex_groups:
        count = 0
        for vertex in obj.data.vertices:
            try:
                group.weight(vertex.index)
                count += 1
            except RuntimeError:
                pass
        sizes[group.name] = count
    info["group_counts"] = sizes
    bm.free()
    print("VALIDATE", info, flush=True)
    return info


def main() -> None:
    report = {"blend_validate": validate_blend()}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=GLB)
    report["glb"] = mesh_summary("glb")

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=FBX)
    report["fbx"] = mesh_summary("fbx")

    with open(OUT, "w", encoding="utf-8") as handle:
        json.dump(report, handle, indent=2)
    print("WROTE", OUT, flush=True)


if __name__ == "__main__":
    main()
