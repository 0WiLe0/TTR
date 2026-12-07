"""Read-only inspection of the Tripo GLB. Does not modify the source file."""
import addon_utils
import json
import os
import sys

import bmesh
import bpy
from mathutils import Vector

SRC = r"C:\Users\dimas\Downloads\tripo_pbr_model_bc5bab8a-5dd1-4db4-a67e-f831692e4707_meshopt.glb"
OUT = r"D:\game\TTR\characters\_preview"
REPORT = os.path.join(OUT, "inspect_report.json")

os.makedirs(OUT, exist_ok=True)
addon_utils.enable("io_scene_gltf2")

bpy.ops.wm.read_factory_settings(use_empty=True)
print("IMPORT_START", SRC)
result = bpy.ops.import_scene.gltf(filepath=SRC)
print("IMPORT_RESULT", result)

objects = []
for obj in bpy.data.objects:
    info = {
        "name": obj.name,
        "type": obj.type,
        "parent": obj.parent.name if obj.parent else None,
        "location": [round(v, 6) for v in obj.location],
        "rotation_euler": [round(v, 6) for v in obj.rotation_euler],
        "rotation_mode": obj.rotation_mode,
        "scale": [round(v, 6) for v in obj.scale],
        "dimensions": [round(v, 6) for v in obj.dimensions],
        "hide": obj.hide_get(),
    }
    if obj.type == "MESH":
        me = obj.data
        me.calc_loop_triangles()
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        bm.edges.ensure_lookup_table()
        bm.faces.ensure_lookup_table()
        loose_verts = sum(1 for v in bm.verts if not v.link_faces)
        loose_edges = sum(1 for e in bm.edges if not e.link_faces)
        boundary = sum(1 for e in bm.edges if e.is_boundary)
        nonmanifold_edges = sum(1 for e in bm.edges if not e.is_manifold)
        nonmanifold_verts = sum(1 for v in bm.verts if not v.is_manifold)
        areas = [f.calc_area() for f in bm.faces]
        degenerate = sum(1 for a in areas if a < 1e-10)
        zero_edges = sum(1 for e in bm.edges if e.calc_length() < 1e-8)
        info.update({
            "verts": len(me.vertices),
            "edges": len(me.edges),
            "polygons": len(me.polygons),
            "triangles": len(me.loop_triangles),
            "loose_verts": loose_verts,
            "loose_edges": loose_edges,
            "boundary_edges": boundary,
            "nonmanifold_edges": nonmanifold_edges,
            "nonmanifold_verts": nonmanifold_verts,
            "degenerate_faces": degenerate,
            "zero_length_edges": zero_edges,
            "uv_layers": [uv.name for uv in me.uv_layers],
            "vertex_colors": [a.name for a in me.color_attributes],
            "materials": [s.name if s else None for s in me.materials],
            "has_custom_normals": bool(me.has_custom_normals),
        })
        # World-space bbox of this mesh.
        mw = obj.matrix_world
        xs, ys, zs = [], [], []
        for corner in obj.bound_box:
            w = mw @ Vector(corner)
            xs.append(w.x)
            ys.append(w.y)
            zs.append(w.z)
        info["world_bbox_min"] = [min(xs), min(ys), min(zs)]
        info["world_bbox_max"] = [max(xs), max(ys), max(zs)]
        info["world_size"] = [max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)]
        bm.free()
    objects.append(info)

materials = []
for mat in bpy.data.materials:
    entry = {"name": mat.name, "use_nodes": mat.use_nodes, "images": []}
    if mat.use_nodes and mat.node_tree:
        for node in mat.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image:
                img = node.image
                entry["images"].append({
                    "node": node.name,
                    "image": img.name,
                    "size": list(img.size),
                    "colorspace": img.colorspace_settings.name,
                    "filepath": img.filepath,
                    "packed": bool(img.packed_file),
                })
    materials.append(entry)

images = []
for img in bpy.data.images:
    images.append({
        "name": img.name,
        "size": list(img.size),
        "channels": img.channels,
        "depth": img.depth,
        "colorspace": img.colorspace_settings.name,
        "packed": bool(img.packed_file),
        "source": img.source,
    })

armatures = [o.name for o in bpy.data.objects if o.type == "ARMATURE"]
meshes = [o for o in objects if o["type"] == "MESH"]
total_tris = sum(o.get("triangles", 0) for o in meshes)
total_verts = sum(o.get("verts", 0) for o in meshes)
total_polys = sum(o.get("polygons", 0) for o in meshes)

# Combined world bbox.
mins = [1e9, 1e9, 1e9]
maxs = [-1e9, -1e9, -1e9]
for o in meshes:
    for i in range(3):
        mins[i] = min(mins[i], o["world_bbox_min"][i])
        maxs[i] = max(maxs[i], o["world_bbox_max"][i])

report = {
    "import_result": list(result),
    "scene_unit": bpy.context.scene.unit_settings.system,
    "unit_scale": bpy.context.scene.unit_settings.scale_length,
    "object_count": len(bpy.data.objects),
    "mesh_count": len(meshes),
    "armatures": armatures,
    "total_verts": total_verts,
    "total_polygons": total_polys,
    "total_triangles": total_tris,
    "world_bbox_min": mins,
    "world_bbox_max": maxs,
    "world_size": [maxs[i] - mins[i] for i in range(3)],
    "objects": objects,
    "materials": materials,
    "images": images,
    "collections": [c.name for c in bpy.data.collections],
}

with open(REPORT, "w", encoding="utf-8") as f:
    json.dump(report, f, indent=2, ensure_ascii=False)
print("REPORT", REPORT)
print("TOTAL_VERTS", total_verts)
print("TOTAL_POLYS", total_polys)
print("TOTAL_TRIS", total_tris)
print("WORLD_SIZE", report["world_size"])
print("OBJECTS", [(o["name"], o["type"], o.get("triangles")) for o in objects])

# Screenshots of the untouched import.
def pick_engine():
    for name in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            bpy.context.scene.render.engine = name
            return name
        except TypeError:
            continue
    return bpy.context.scene.render.engine

engine = pick_engine()
print("ENGINE", engine)
scene = bpy.context.scene
scene.render.resolution_x = 1280
scene.render.resolution_y = 960
scene.render.resolution_percentage = 100
scene.render.film_transparent = False
if engine == "CYCLES":
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
else:
    # Keep EEVEE fast and stable in background.
    if hasattr(scene, "eevee"):
        ee = scene.eevee
        if hasattr(ee, "taa_render_samples"):
            ee.taa_render_samples = 16

world = bpy.data.worlds.new("InspectWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs[0].default_value = (0.16, 0.17, 0.19, 1.0)
    bg.inputs[1].default_value = 0.8

# Lights.
def add_light(name, type_, loc, energy, rot):
    data = bpy.data.lights.new(name, type_)
    data.energy = energy
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    return obj

center = Vector(((mins[0] + maxs[0]) / 2, (mins[1] + maxs[1]) / 2, (mins[2] + maxs[2]) / 2))
size = max(report["world_size"])
height = report["world_size"][2]
dist = max(size * 2.2, 2.0)

add_light("Key", "SUN", center + Vector((2, -2, 4)), 3.5, (0.9, 0.0, 0.8))
add_light("Fill", "SUN", center + Vector((-2, -1, 2)), 1.4, (1.1, 0.2, -0.6))
add_light("Rim", "SUN", center + Vector((0, 3, 2)), 2.0, (-0.6, 3.14, 0))

cam_data = bpy.data.cameras.new("Cam")
cam_data.lens = 50
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam

views = {
    "front": (center + Vector((0, -dist, height * 0.05)), (1.5708, 0, 0)),
    "side": (center + Vector((dist, 0, height * 0.05)), (1.5708, 0, 1.5708)),
    "three_quarter": (center + Vector((dist * 0.72, -dist * 0.72, height * 0.25)), (1.25, 0, 0.78)),
    "back": (center + Vector((0, dist, height * 0.05)), (1.5708, 0, 3.1416)),
}

# Aim cameras at the body center using a track constraint so framing stays honest.
target = bpy.data.objects.new("LookTarget", None)
scene.collection.objects.link(target)
target.location = center

for name, (loc, _rot) in views.items():
    cam.location = loc
    # Clear old constraints.
    cam.constraints.clear()
    con = cam.constraints.new("TRACK_TO")
    con.target = target
    con.track_axis = "TRACK_NEGATIVE_Z"
    con.up_axis = "UP_Y"
    scene.render.filepath = os.path.join(OUT, f"original_{name}.png")
    bpy.ops.render.render(write_still=True)
    print("SHOT", scene.render.filepath)

# Clay + wireframe pass, same cameras, materials swapped then restored.
saved_slots = []
clay = bpy.data.materials.new("ClayWire")
clay.use_nodes = True
nt = clay.node_tree
nt.nodes.clear()
out = nt.nodes.new("ShaderNodeOutputMaterial")
mix = nt.nodes.new("ShaderNodeMixShader")
diff = nt.nodes.new("ShaderNodeBsdfDiffuse")
diff.inputs["Color"].default_value = (0.55, 0.58, 0.62, 1.0)
emit = nt.nodes.new("ShaderNodeEmission")
emit.inputs["Color"].default_value = (0.05, 0.05, 0.05, 1.0)
emit.inputs["Strength"].default_value = 1.0
wire = nt.nodes.new("ShaderNodeWireframe")
wire.use_pixel_size = True
wire.inputs[0].default_value = 0.7
nt.links.new(diff.outputs[0], mix.inputs[1])
nt.links.new(emit.outputs[0], mix.inputs[2])
nt.links.new(wire.outputs[0], mix.inputs[0])
nt.links.new(mix.outputs[0], out.inputs[0])

for obj in bpy.data.objects:
    if obj.type != "MESH":
        continue
    saved_slots.append((obj, [s.material for s in obj.material_slots]))
    if not obj.material_slots:
        obj.data.materials.append(clay)
    else:
        for slot in obj.material_slots:
            slot.material = clay

for name, (loc, _rot) in (("front", views["front"]), ("three_quarter", views["three_quarter"])):
    cam.location = loc
    scene.render.filepath = os.path.join(OUT, f"original_wire_{name}.png")
    bpy.ops.render.render(write_still=True)
    print("SHOT", scene.render.filepath)

for obj, slots in saved_slots:
    for i, mat in enumerate(slots):
        if i < len(obj.material_slots):
            obj.material_slots[i].material = mat

print("INSPECT_DONE")
