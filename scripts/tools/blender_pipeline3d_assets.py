#!/usr/bin/env python3
"""Genera/actualiza los assets 3D del mini-reto (Blender 5.3) con scripting puro."""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--building-output", required=True)
    parser.add_argument("--building-atlas", required=True)
    parser.add_argument("--machine-output", required=True)
    parser.add_argument("--knight-source", required=True)
    parser.add_argument("--mage-source", required=True)
    parser.add_argument("--knight-output", required=True)
    parser.add_argument("--mage-output", required=True)
    parser.add_argument("--marcelino-output", required=True)
    parser.add_argument("--manifest", required=True)
    return parser.parse_args(argv)


def reset_scene() -> None:
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh)
    for material in list(bpy.data.materials):
        bpy.data.materials.remove(material)
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)
    for armature in list(bpy.data.armatures):
        bpy.data.armatures.remove(armature)
    for image in list(bpy.data.images):
        if image.name not in {"Render Result", "Viewer Node"}:
            bpy.data.images.remove(image)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"
    scene.frame_set(0)


def new_collection(name: str) -> bpy.types.Collection:
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    return collection


def move_to_collection(obj: bpy.types.Object, collection: bpy.types.Collection) -> None:
    for current in list(obj.users_collection):
        current.objects.unlink(obj)
    collection.objects.link(obj)


def make_material(name: str, color: tuple[float, float, float, float], roughness: float = 0.7, metallic: float = 0.0) -> bpy.types.Material:
    material = bpy.data.materials.get(name) or bpy.data.materials.new(name=name)
    material.use_nodes = True
    material.diffuse_color = color
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return material


def export_selected(objects: list[bpy.types.Object], output: Path, *, animations: bool = False, apply: bool = True) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    properties = set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())
    kwargs = {
        "filepath": str(output),
        "export_format": "GLB",
        "use_selection": True,
        "export_apply": apply,
        "export_materials": "EXPORT",
        "export_animations": animations,
        "export_yup": True,
        "export_cameras": False,
        "export_lights": False,
    }
    optional = {
        "export_animation_mode": "NLA_TRACKS" if animations else "ACTIONS",
        "export_force_sampling": True,
        "export_nla_strips": True,
        "export_image_format": "AUTO",
        "export_extras": False,
    }
    for key, value in optional.items():
        if key in properties:
            kwargs[key] = value
    bpy.ops.export_scene.gltf(**kwargs)


def atlas_uv(cell: tuple[int, int]) -> tuple[float, float, float, float]:
    col, row = cell
    inset = 0.01
    return (
        col / 4.0 + inset,
        row / 4.0 + inset,
        (col + 1) / 4.0 - inset,
        (row + 1) / 4.0 - inset,
    )


def fill_atlas_cell(pixels: list[float], size: int, cell: tuple[int, int], color: tuple[float, float, float], pattern: str) -> None:
    col, row = cell
    cell_size = size // 4
    start_x = col * cell_size
    start_y = row * cell_size
    r0, g0, b0 = color
    for y in range(cell_size):
        for x in range(cell_size):
            factor = 1.0
            if pattern == "brick" and (y % 14 == 0 or (x + (y // 14 % 2) * 14) % 28 == 0):
                factor = 0.78
            elif pattern == "roof" and (y % 12 == 0 or (x + (y // 12 % 2) * 8) % 16 == 0):
                factor = 0.72
            elif pattern == "wood" and (x % 10 == 0 or (x * 7 + y * 3) % 47 == 0):
                factor = 0.78
            elif pattern == "plaster" and ((x * 13 + y * 7) % 53 == 0):
                factor = 0.90
            elif pattern == "stone" and ((x * 5 + y * 11) % 37 < 2):
                factor = 0.80
            elif pattern == "glass" and ((x + y) % 37 < 3):
                factor = 1.45
            index = ((start_y + y) * size + (start_x + x)) * 4
            pixels[index] = min(1.0, r0 * factor)
            pixels[index + 1] = min(1.0, g0 * factor)
            pixels[index + 2] = min(1.0, b0 * factor)
            pixels[index + 3] = 1.0


def build_atlas(path: Path) -> bpy.types.Image:
    size = 256
    pixels = [0.18, 0.20, 0.22, 1.0] * (size * size)
    cells = {
        (0, 3): ((0.82, 0.74, 0.60), "plaster"),
        (1, 3): ((0.65, 0.42, 0.28), "brick"),
        (2, 3): ((0.58, 0.24, 0.15), "roof"),
        (3, 3): ((0.38, 0.22, 0.11), "wood"),
        (0, 2): ((0.12, 0.25, 0.36), "glass"),
        (1, 2): ((0.86, 0.82, 0.72), "trim"),
        (2, 2): ((0.50, 0.49, 0.45), "stone"),
        (3, 2): ((0.16, 0.22, 0.38), "solid"),
    }
    for cell, (color, pattern) in cells.items():
        fill_atlas_cell(pixels, size, cell, color, pattern)
    image = bpy.data.images.new("atlas_townhall", width=size, height=size, alpha=True)
    image.pixels.foreach_set(pixels)
    path.parent.mkdir(parents=True, exist_ok=True)
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def make_atlas_material(name: str, image: bpy.types.Image) -> bpy.types.Material:
    material = bpy.data.materials.new(name=name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    texture.interpolation = "Closest"
    if bsdf is not None:
        bsdf.inputs["Roughness"].default_value = 0.78
        links.new(texture.outputs["Color"], bsdf.inputs["Base Color"])
    material.diffuse_color = (0.8, 0.7, 0.55, 1.0)
    return material


def make_mesh_object(
    name: str,
    verts: list[tuple[float, float, float]],
    faces: list[tuple[int, ...]],
    face_cells: list[tuple[int, int]],
    location: tuple[float, float, float],
    material: bpy.types.Material,
    collection: bpy.types.Collection,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    mesh.materials.append(material)
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for polygon in mesh.polygons:
        u0, v0, u1, v1 = atlas_uv(face_cells[polygon.index])
        corners = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
        for offset, loop_index in enumerate(polygon.loop_indices):
            uv_layer.data[loop_index].uv = corners[offset % 4]
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = location
    if parent is not None:
        obj.parent = parent
    return obj


def add_box(
    name: str,
    center: tuple[float, float],
    base_z: float,
    size: tuple[float, float, float],
    cell: tuple[int, int],
    material: bpy.types.Material,
    collection: bpy.types.Collection,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    sx, sy, sz = size
    x, y = sx / 2.0, sy / 2.0
    verts = [
        (-x, -y, 0.0), (x, -y, 0.0), (x, y, 0.0), (-x, y, 0.0),
        (-x, -y, sz), (x, -y, sz), (x, y, sz), (-x, y, sz),
    ]
    faces = [
        (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7),
        (4, 5, 6, 7), (3, 2, 1, 0),
    ]
    return make_mesh_object(name, verts, faces, [cell] * len(faces), (center[0], center[1], base_z), material, collection, parent)


def add_centered_box(
    name: str,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    material: bpy.types.Material,
    collection: bpy.types.Collection,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    sx, sy, sz = size
    x, y, z = sx / 2.0, sy / 2.0, sz / 2.0
    verts = [
        (-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
        (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z),
    ]
    faces = [
        (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7),
        (4, 5, 6, 7), (3, 2, 1, 0),
    ]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = center
    if parent is not None:
        obj.parent = parent
    return obj


def add_cylinder_y(
    name: str,
    center: tuple[float, float, float],
    radius: float,
    depth: float,
    material: bpy.types.Material,
    collection: bpy.types.Collection,
    parent: bpy.types.Object | None = None,
    segments: int = 16,
) -> bpy.types.Object:
    verts: list[tuple[float, float, float]] = []
    faces: list[tuple[int, ...]] = []
    half = depth / 2.0
    for side_y in (-half, half):
        for index in range(segments):
            angle = (math.tau * index) / segments
            verts.append((math.cos(angle) * radius, side_y, math.sin(angle) * radius))
    for index in range(segments):
        nxt = (index + 1) % segments
        faces.append((index, nxt, segments + nxt, segments + index))
    faces.append(tuple(reversed(range(segments))))
    faces.append(tuple(range(segments, segments * 2)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.location = center
    if parent is not None:
        obj.parent = parent
    return obj


def build_building(output: Path, atlas_path: Path) -> dict:
    reset_scene()
    collection = new_collection("COL_Pipeline3D_Building")
    image = build_atlas(atlas_path)
    material = make_atlas_material("MAT_Bldg_Townhall_Atlas", image)
    root = bpy.data.objects.new("GEO_Bldg_Modular_TownHall", None)
    collection.objects.link(root)
    objects: list[bpy.types.Object] = [root]

    def add(name: str, center: tuple[float, float], base_z: float, size: tuple[float, float, float], cell: tuple[int, int]) -> None:
        objects.append(add_box(name, center, base_z, size, cell, material, collection, root))

    floor_height = 1.7
    base_height = 0.35
    wall_depth = 0.2
    half_width = 2.7
    half_depth = 1.8
    add("GEO_Modular_Foundation", (0.0, 0.0), 0.0, (5.8, 4.0, base_height), (2, 2))
    bay_width = 1.8
    for level in range(2):
        level_base = base_height + level * floor_height
        for bay in range(3):
            x = -bay_width + bay * bay_width
            add(f"GEO_Modular_Wall_F_L{level + 1}_B{bay + 1}", (x, -half_depth + 0.1), level_base, (bay_width, wall_depth, floor_height), (0, 3))
            add(f"GEO_Modular_Wall_B_L{level + 1}_B{bay + 1}", (x, half_depth - 0.1), level_base, (bay_width, wall_depth, floor_height), (0, 3))
        add(f"GEO_Modular_Wall_Left_L{level + 1}", (-half_width + 0.1, 0.0), level_base, (wall_depth, half_depth * 2.0 - 0.4, floor_height), (0, 3))
        add(f"GEO_Modular_Wall_Right_L{level + 1}", (half_width - 0.1, 0.0), level_base, (wall_depth, half_depth * 2.0 - 0.4, floor_height), (0, 3))

    window_positions = [(-1.8, 0.35), (1.8, 0.35), (-1.8, 2.05), (0.0, 2.05), (1.8, 2.05)]
    for index, (x, base_z) in enumerate(window_positions):
        add(f"GEO_Modular_Window_Frame_F_{index + 1}", (x, -half_depth - 0.03), base_z + 0.05, (1.1, 0.10, 1.25), (1, 2))
        add(f"GEO_Modular_Window_Glass_F_{index + 1}", (x, -half_depth - 0.08), base_z + 0.12, (0.86, 0.10, 1.0), (0, 2))
    add("GEO_Modular_Door_Frame", (0.0, -half_depth - 0.03), base_height, (1.15, 0.12, 1.5), (1, 2))
    add("GEO_Modular_Door", (0.0, -half_depth - 0.09), base_height + 0.06, (0.9, 0.12, 1.34), (3, 3))
    add("GEO_Modular_Window_Left", (-half_width - 0.02, 0.0), 2.4, (0.10, 1.0, 1.0), (0, 2))
    add("GEO_Modular_Window_Right", (half_width + 0.02, 0.0), 2.4, (0.10, 1.0, 1.0), (0, 2))

    roof_base = base_height + floor_height * 2
    roof_length = 2.9
    ridge_height = 1.45
    roof_depth = 4.0
    for index, center_x in enumerate((-1.45, 1.45)):
        x0, x1 = -roof_length / 2.0, roof_length / 2.0
        y0, y1 = -roof_depth / 2.0, roof_depth / 2.0
        verts = [
            (x0, y0, 0.0), (x1, y0, 0.0), (x1, y1, 0.0), (x0, y1, 0.0),
            (x0, 0.0, ridge_height), (x1, 0.0, ridge_height),
        ]
        faces = [
            (0, 1, 5, 4), (2, 3, 4, 5), (0, 4, 3), (1, 2, 5), (3, 2, 1, 0),
        ]
        cells = [(2, 3), (2, 3), (0, 3), (0, 3), (1, 2)]
        objects.append(make_mesh_object(f"GEO_Modular_Roof_{index + 1}", verts, faces, cells, (center_x, 0.0, roof_base), material, collection, root))
    add("GEO_Modular_Chimney", (-1.8, 0.9), roof_base + 0.7, (0.55, 0.55, 1.2), (1, 3))

    manifest = {
        "output": str(output),
        "atlas": str(atlas_path),
        "material": material.name,
        "material_count": 1,
        "module_count": len(objects) - 1,
        "pivot": "root empty at (0,0,0); building base z=0",
        "modular_parts": [obj.name for obj in objects[1:]],
    }
    export_selected(objects, output)
    return manifest


def build_machine(output: Path) -> dict:
    reset_scene()
    collection = new_collection("COL_Pipeline3D_Machine")
    body_mat = make_material("MAT_Car_OfficialBlue", (0.08, 0.14, 0.36, 1.0), 0.35, 0.55)
    glass_mat = make_material("MAT_Car_Glass", (0.06, 0.12, 0.18, 1.0), 0.15, 0.1)
    rubber_mat = make_material("MAT_Car_Rubber", (0.03, 0.03, 0.035, 1.0), 0.9, 0.0)
    beacon_mat = make_material("MAT_Car_Beacon", (0.95, 0.45, 0.05, 1.0), 0.25, 0.0)
    trim_mat = make_material("MAT_Car_Trim", (0.75, 0.75, 0.72, 1.0), 0.35, 0.6)
    root = bpy.data.objects.new("official_car", None)
    collection.objects.link(root)
    objects: list[bpy.types.Object] = [root]

    def add(name: str, center: tuple[float, float, float], size: tuple[float, float, float], material: bpy.types.Material) -> None:
        objects.append(add_centered_box(name, center, size, material, collection, root))

    add("body", (0.0, 0.0, 0.63), (3.4, 1.56, 0.58), body_mat)
    add("cabin", (-0.15, 0.0, 1.15), (1.75, 1.36, 0.52), body_mat)
    add("window_front", (0.73, 0.0, 1.16), (0.06, 1.15, 0.36), glass_mat)
    add("window_back", (-1.03, 0.0, 1.16), (0.06, 1.15, 0.36), glass_mat)
    add("window_left", (-0.15, 0.69, 1.16), (1.35, 0.06, 0.36), glass_mat)
    add("window_right", (-0.15, -0.69, 1.16), (1.35, 0.06, 0.36), glass_mat)
    add("headlight_l", (1.71, 0.48, 0.68), (0.05, 0.30, 0.16), trim_mat)
    add("headlight_r", (1.71, -0.48, 0.68), (0.05, 0.30, 0.16), trim_mat)
    add("beacon", (0.1, 0.0, 1.50), (0.34, 0.22, 0.16), beacon_mat)
    wheel_positions = {
        "wheel_fl": (1.15, 0.82),
        "wheel_fr": (1.15, -0.82),
        "wheel_rl": (-1.15, 0.82),
        "wheel_rr": (-1.15, -0.82),
    }
    for name, (x, y) in wheel_positions.items():
        objects.append(add_cylinder_y(name, (x, y, 0.34), 0.34, 0.22, rubber_mat, collection, root))

    manifest = {
        "output": str(output),
        "root": "official_car",
        "parts": [obj.name for obj in objects[1:]],
        "wheel_nodes": sorted(wheel_positions),
        "animations_in_blender": False,
        "materials": [body_mat.name, glass_mat.name, rubber_mat.name, beacon_mat.name, trim_mat.name],
    }
    export_selected(objects, output, animations=False)
    return manifest


def delete_objects(names: list[str]) -> None:
    for obj in list(bpy.data.objects):
        lower = obj.name.lower()
        if any(token in lower for token in names):
            bpy.data.objects.remove(obj, do_unlink=True)


def evaluated_bounds(mesh_objects: list[bpy.types.Object]) -> tuple[Vector, Vector]:
    depsgraph = bpy.context.evaluated_depsgraph_get()
    minimum = Vector((float("inf"), float("inf"), float("inf")))
    maximum = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in mesh_objects:
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        if mesh is not None:
            matrix = obj.matrix_world
            for vertex in mesh.vertices:
                point = matrix @ vertex.co
                minimum.x = min(minimum.x, point.x)
                minimum.y = min(minimum.y, point.y)
                minimum.z = min(minimum.z, point.z)
                maximum.x = max(maximum.x, point.x)
                maximum.y = max(maximum.y, point.y)
                maximum.z = max(maximum.z, point.z)
            evaluated.to_mesh_clear()
    return minimum, maximum


def process_character(source: Path, output: Path, root_name: str, animation_map: dict[str, str] | None, forbidden_parts: list[str]) -> dict:
    reset_scene()
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(source))
    imported = [obj for obj in bpy.data.objects if obj not in before]
    imported_names = [obj.name for obj in imported]
    delete_objects(forbidden_parts)
    imported = [bpy.data.objects[name] for name in imported_names if name in bpy.data.objects]
    meshes = [obj for obj in imported if obj.type == "MESH"]
    armatures = [obj for obj in imported if obj.type == "ARMATURE"]
    action_names_before = sorted(action.name for action in bpy.data.actions)
    armature_animation = armatures[0].animation_data if armatures else None
    if armature_animation is not None:
        armature_animation.action = None
    if animation_map:
        if armature_animation is not None:
            for track in list(armature_animation.nla_tracks):
                track_actions = [strip.action.name for strip in track.strips if strip.action is not None]
                if not any(name in animation_map for name in track_actions):
                    armature_animation.nla_tracks.remove(track)
        for action in list(bpy.data.actions):
            if action.name not in animation_map:
                bpy.data.actions.remove(action)
                continue
            action.name = animation_map[action.name]
            action.use_fake_user = True
        if armature_animation is not None:
            for track in armature_animation.nla_tracks:
                track_actions = [strip.action.name for strip in track.strips if strip.action is not None]
                if track_actions:
                    track.name = track_actions[0]
    else:
        if armature_animation is not None:
            armatures[0].animation_data_clear()
        for action in list(bpy.data.actions):
            bpy.data.actions.remove(action)

    minimum, maximum = evaluated_bounds(meshes)
    height = max(1e-5, maximum.z - minimum.z)
    scale = 1.75 / height
    center_x = (minimum.x + maximum.x) / 2.0
    center_y = (minimum.y + maximum.y) / 2.0
    root = bpy.data.objects.new(root_name, None)
    collection = new_collection(f"COL_Pipeline3D_{root_name}")
    collection.objects.link(root)
    for obj in imported:
        if obj.parent is None:
            obj.parent = root
            move_to_collection(obj, collection)
    root.scale = (scale, scale, scale)
    root.location = (-center_x * scale, -center_y * scale, -minimum.z * scale)
    bpy.context.view_layer.update()
    new_min, new_max = evaluated_bounds(meshes)

    output.parent.mkdir(parents=True, exist_ok=True)
    objects = [root] + imported
    export_selected(objects, output, animations=bool(animation_map), apply=False)
    return {
        "source": str(source),
        "output": str(output),
        "root": root_name,
        "mesh_objects": sorted(obj.name for obj in meshes),
        "armature_objects": sorted(obj.name for obj in armatures),
        "source_action_count": len(action_names_before),
        "exported_actions": sorted(animation_map.values()) if animation_map else [],
        "bounds_after": {
            "min": [round(new_min.x, 4), round(new_min.y, 4), round(new_min.z, 4)],
            "max": [round(new_max.x, 4), round(new_max.y, 4), round(new_max.z, 4)],
        },
        "scale_factor": round(scale, 6),
    }


def build_marcelino(output: Path) -> dict:
    reset_scene()
    collection = new_collection("COL_Pipeline3D_Marcelino")

    def material(label: str, color: tuple[float, float, float, float], roughness: float = 0.68, metallic: float = 0.0) -> bpy.types.Material:
        return make_material(f"MAT_Marcelino_{label}", color, roughness, metallic)

    mats = {
        "skin": material("Skin", (0.93, 0.69, 0.54, 1.0), 0.62),
        "skin_dark": material("SkinNose", (0.86, 0.56, 0.44, 1.0), 0.64),
        "blush": material("Blush", (0.90, 0.43, 0.38, 1.0), 0.70),
        "suit": material("SuitNavy", (0.055, 0.085, 0.20, 1.0), 0.54),
        "trouser": material("Trouser", (0.035, 0.045, 0.075, 1.0), 0.62),
        "cap": material("CapBlue", (0.11, 0.23, 0.58, 1.0), 0.48),
        "cap_dark": material("CapVisor", (0.025, 0.035, 0.07, 1.0), 0.40),
        "shirt": material("Shirt", (0.94, 0.94, 0.90, 1.0), 0.58),
        "tie": material("TieBlue", (0.08, 0.24, 0.60, 1.0), 0.44),
        "gold": material("Gold", (0.94, 0.70, 0.16, 1.0), 0.30, 0.65),
        "eye_white": material("EyeWhite", (0.97, 0.97, 0.94, 1.0), 0.35),
        "iris": material("IrisBlue", (0.07, 0.24, 0.50, 1.0), 0.32),
        "pupil": material("Pupil", (0.012, 0.012, 0.015, 1.0), 0.30),
        "brow": material("BrowMoustache", (0.20, 0.12, 0.06, 1.0), 0.75),
        "mouth": material("Mouth", (0.48, 0.13, 0.12, 1.0), 0.60),
        "hair": material("HairGrey", (0.50, 0.50, 0.50, 1.0), 0.78),
        "shoe": material("Shoes", (0.025, 0.025, 0.03, 1.0), 0.42),
    }

    root = bpy.data.objects.new("GEO_Char_Marcelino", None)
    collection.objects.link(root)
    armature_data = bpy.data.armatures.new("MarcelinoRigData")
    rig = bpy.data.objects.new("Rig", armature_data)
    collection.objects.link(rig)
    rig.parent = root
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    edit_bones = armature_data.edit_bones

    def bone(name: str, head: tuple[float, float, float], tail: tuple[float, float, float], parent: str | None = None, connect: bool = False) -> None:
        edit_bone = edit_bones.new(name)
        edit_bone.head = head
        edit_bone.tail = tail
        if parent is not None:
            edit_bone.parent = edit_bones[parent]
            edit_bone.use_connect = connect

    bone("root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.12))
    bone("hips", (0.0, 0.0, 0.78), (0.0, 0.0, 0.92), "root")
    bone("spine", (0.0, 0.0, 0.92), (0.0, 0.0, 1.10), "hips", True)
    bone("chest", (0.0, 0.0, 1.10), (0.0, 0.0, 1.30), "spine", True)
    bone("head", (0.0, 0.0, 1.30), (0.0, 0.0, 1.70), "chest", True)
    for side, sign in (("l", 1.0), ("r", -1.0)):
        bone(f"upperarm.{side}", (0.20 * sign, 0.0, 1.20), (0.47 * sign, 0.0, 1.20), "chest")
        bone(f"lowerarm.{side}", (0.47 * sign, 0.0, 1.20), (0.72 * sign, 0.0, 1.20), f"upperarm.{side}", True)
        bone(f"wrist.{side}", (0.72 * sign, 0.0, 1.20), (0.88 * sign, 0.0, 1.20), f"lowerarm.{side}", True)
        bone(f"upperleg.{side}", (0.125 * sign, 0.0, 0.78), (0.125 * sign, 0.0, 0.44), "hips")
        bone(f"lowerleg.{side}", (0.125 * sign, 0.0, 0.44), (0.125 * sign, 0.0, 0.12), f"upperleg.{side}", True)
        bone(f"foot.{side}", (0.125 * sign, 0.0, 0.12), (0.125 * sign, -0.20, 0.06), f"lowerleg.{side}", True)
        bone(f"toes.{side}", (0.125 * sign, -0.20, 0.06), (0.125 * sign, -0.30, 0.04), f"foot.{side}", True)
    bpy.ops.object.mode_set(mode="OBJECT")

    parts: list[bpy.types.Object] = []

    def add_part(name: str, kind: str, location: tuple[float, float, float], scale: tuple[float, float, float], material: bpy.types.Material, bone_name: str, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0), segments: int = 14, rings: int = 8) -> bpy.types.Object:
        bpy.ops.object.select_all(action="DESELECT")
        if kind == "sphere":
            bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=location)
        elif kind == "cube":
            bpy.ops.mesh.primitive_cube_add(size=2.0, location=location)
        elif kind == "cylinder":
            bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=1.0, depth=2.0, location=location)
        else:
            raise ValueError(kind)
        obj = bpy.context.object
        obj.name = name
        obj.scale = scale
        obj.rotation_euler = rotation
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if kind in {"sphere", "cylinder"}:
            bpy.ops.object.shade_smooth()
        obj.data.materials.append(material)
        group = obj.vertex_groups.new(name=bone_name)
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        modifier = obj.modifiers.new("Armature", "ARMATURE")
        modifier.object = rig
        move_to_collection(obj, collection)
        obj.parent = rig
        parts.append(obj)
        return obj

    add_part("GEO_Marcelino_Torso", "sphere", (0.0, -0.01, 1.07), (0.29, 0.20, 0.25), mats["suit"], "chest")
    add_part("GEO_Marcelino_Waist", "sphere", (0.0, -0.01, 0.93), (0.26, 0.185, 0.18), mats["suit"], "spine")
    add_part("GEO_Marcelino_Pelvis", "sphere", (0.0, 0.0, 0.81), (0.24, 0.17, 0.13), mats["trouser"], "hips")
    add_part("GEO_Marcelino_Shirt", "sphere", (0.0, -0.176, 1.13), (0.105, 0.045, 0.17), mats["shirt"], "chest")
    add_part("GEO_Marcelino_Neck", "sphere", (0.0, 0.0, 1.29), (0.095, 0.095, 0.075), mats["skin"], "head")
    add_part("GEO_Marcelino_Tie", "sphere", (0.0, -0.205, 1.08), (0.045, 0.025, 0.155), mats["tie"], "chest")
    add_part("GEO_Marcelino_TieKnot", "sphere", (0.0, -0.20, 1.215), (0.04, 0.03, 0.038), mats["tie"], "chest")
    for index, z in enumerate((1.00, 0.925)):
        add_part(f"GEO_Marcelino_Button_{index + 1}", "sphere", (0.02, -0.202, z), (0.024, 0.018, 0.024), mats["gold"], "chest" if index == 0 else "spine")
    add_part("GEO_Marcelino_LapelL", "cube", (0.075, -0.175, 1.17), (0.05, 0.018, 0.13), mats["suit"], "chest", (0.0, 0.28, 0.0))
    add_part("GEO_Marcelino_LapelR", "cube", (-0.075, -0.175, 1.17), (0.05, 0.018, 0.13), mats["suit"], "chest", (0.0, -0.28, 0.0))

    for side, sign in (("l", 1.0), ("r", -1.0)):
        add_part(f"GEO_Marcelino_UpperArm_{side}", "sphere", (0.39 * sign, 0.0, 1.18), (0.17, 0.115, 0.115), mats["suit"], f"upperarm.{side}")
        add_part(f"GEO_Marcelino_LowerArm_{side}", "sphere", (0.61 * sign, 0.0, 1.18), (0.14, 0.10, 0.10), mats["suit"], f"lowerarm.{side}")
        add_part(f"GEO_Marcelino_Cuff_{side}", "sphere", (0.725 * sign, 0.0, 1.18), (0.055, 0.078, 0.078), mats["shirt"], f"wrist.{side}")
        add_part(f"GEO_Marcelino_Hand_{side}", "sphere", (0.815 * sign, 0.0, 1.18), (0.085, 0.075, 0.075), mats["skin"], f"wrist.{side}")
        add_part(f"GEO_Marcelino_Thigh_{side}", "sphere", (0.125 * sign, 0.0, 0.60), (0.12, 0.13, 0.21), mats["trouser"], f"upperleg.{side}")
        add_part(f"GEO_Marcelino_Shin_{side}", "sphere", (0.125 * sign, 0.0, 0.29), (0.105, 0.115, 0.19), mats["trouser"], f"lowerleg.{side}")
        add_part(f"GEO_Marcelino_Shoe_{side}", "sphere", (0.125 * sign, -0.09, 0.075), (0.11, 0.19, 0.075), mats["shoe"], f"foot.{side}")

    add_part("GEO_Marcelino_Head", "sphere", (0.0, -0.015, 1.47), (0.225, 0.215, 0.215), mats["skin"], "head", segments=20, rings=12)
    for side, sign in (("l", 1.0), ("r", -1.0)):
        add_part(f"GEO_Marcelino_Ear_{side}", "sphere", (0.225 * sign, -0.01, 1.45), (0.055, 0.045, 0.075), mats["skin"], "head")
        add_part(f"GEO_Marcelino_Hair_{side}", "sphere", (0.205 * sign, 0.015, 1.56), (0.045, 0.085, 0.075), mats["hair"], "head")
        add_part(f"GEO_Marcelino_Cheek_{side}", "sphere", (0.115 * sign, -0.188, 1.395), (0.045, 0.025, 0.033), mats["blush"], "head")
        add_part(f"GEO_Marcelino_EyeWhite_{side}", "sphere", (0.085 * sign, -0.205, 1.505), (0.058, 0.045, 0.07), mats["eye_white"], "head")
        add_part(f"GEO_Marcelino_Iris_{side}", "sphere", (0.085 * sign, -0.243, 1.505), (0.031, 0.02, 0.038), mats["iris"], "head")
        add_part(f"GEO_Marcelino_Pupil_{side}", "sphere", (0.085 * sign, -0.257, 1.505), (0.016, 0.012, 0.022), mats["pupil"], "head")
        add_part(f"GEO_Marcelino_Glint_{side}", "sphere", (0.076 * sign, -0.266, 1.522), (0.008, 0.006, 0.009), mats["eye_white"], "head")
        add_part(f"GEO_Marcelino_Brow_{side}", "sphere", (0.085 * sign, -0.222, 1.59), (0.062, 0.022, 0.018), mats["brow"], "head", (0.0, 0.18 * sign, 0.0))
        add_part(f"GEO_Marcelino_Moustache_{side}", "sphere", (0.043 * sign, -0.245, 1.383), (0.068, 0.03, 0.028), mats["brow"], "head", (0.0, 0.22 * sign, 0.0))
    add_part("GEO_Marcelino_HairBack", "sphere", (0.0, 0.115, 1.56), (0.19, 0.11, 0.11), mats["hair"], "head")
    add_part("GEO_Marcelino_Nose", "sphere", (0.0, -0.225, 1.435), (0.052, 0.062, 0.052), mats["skin_dark"], "head")
    add_part("GEO_Marcelino_Mouth", "sphere", (0.0, -0.222, 1.332), (0.078, 0.025, 0.024), mats["mouth"], "head")

    add_part("GEO_Marcelino_CapBand", "cylinder", (0.0, -0.005, 1.61), (0.232, 0.225, 0.045), mats["cap_dark"], "head", segments=24)
    add_part("GEO_Marcelino_CapCrown", "sphere", (0.0, -0.005, 1.68), (0.25, 0.24, 0.105), mats["cap"], "head", segments=20, rings=10)
    add_part("GEO_Marcelino_CapTop", "cylinder", (0.0, -0.005, 1.755), (0.205, 0.195, 0.022), mats["cap"], "head", segments=24)
    add_part("GEO_Marcelino_CapVisor", "sphere", (0.0, -0.205, 1.605), (0.225, 0.15, 0.03), mats["cap_dark"], "head", (-0.12, 0.0, 0.0), segments=20)
    add_part("GEO_Marcelino_CapBadge", "sphere", (0.0, -0.238, 1.655), (0.052, 0.022, 0.058), mats["gold"], "head")
    add_part("GEO_Marcelino_CapBadgeCrest", "sphere", (0.0, -0.254, 1.674), (0.03, 0.015, 0.025), mats["gold"], "head")

    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = "GEO_Marcelino_Body"
    body.data.name = "GEO_Marcelino_Body"
    body.parent = rig
    for modifier in list(body.modifiers):
        if modifier.type != "ARMATURE":
            body.modifiers.remove(modifier)
    if not any(modifier.type == "ARMATURE" for modifier in body.modifiers):
        modifier = body.modifiers.new("Armature", "ARMATURE")
        modifier.object = rig
    minimum, maximum = evaluated_bounds([body])
    output.parent.mkdir(parents=True, exist_ok=True)
    export_selected([root, rig, body], output, animations=False, apply=False)
    return {
        "output": str(output),
        "root": "GEO_Char_Marcelino",
        "armature": "Rig",
        "mesh": "GEO_Marcelino_Body",
        "materials": sorted(material.name for material in mats.values()),
        "bones": ["root", "hips", "spine", "chest", "head", "upperarm.l", "upperarm.r", "lowerarm.l", "lowerarm.r", "wrist.l", "wrist.r", "upperleg.l", "upperleg.r", "lowerleg.l", "lowerleg.r", "foot.l", "foot.r", "toes.l", "toes.r"],
        "bounds": {
            "min": [round(minimum.x, 4), round(minimum.y, 4), round(minimum.z, 4)],
            "max": [round(maximum.x, 4), round(maximum.y, 4), round(maximum.z, 4)],
        },
        "reference": "games/retro_rpg/assets_src/storyboards/sb_town_marcelino_estados_v01.png",
        "animations_in_blender": False,
    }


def main() -> int:
    args = parse_args()
    building_output = Path(args.building_output).resolve()
    atlas_path = Path(args.building_atlas).resolve()
    machine_output = Path(args.machine_output).resolve()
    marcelino_output = Path(args.marcelino_output).resolve()
    manifest_path = Path(args.manifest).resolve()

    manifest = {
        "tool": "blender_pipeline3d_assets",
        "blender": bpy.app.version_string,
        "building": build_building(building_output, atlas_path),
        "machine": build_machine(machine_output),
        "marcelino": build_marcelino(marcelino_output),
        "characters": [],
    }
    manifest["characters"].append(process_character(
        Path(args.knight_source).resolve(),
        Path(args.knight_output).resolve(),
        "GEO_Char_Knight",
        {"Idle": "idle", "Walking_A": "walk", "Interact": "talk"},
        ["sword", "shield", "spellbook", "quiver", "icosphere"],
    ))
    manifest["characters"].append(process_character(
        Path(args.mage_source).resolve(),
        Path(args.mage_output).resolve(),
        "GEO_Char_Mage",
        None,
        ["spellbook", "wand", "staff", "icosphere"],
    ))

    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print("BLENDER_PIPELINE3D_OK " + json.dumps(manifest, ensure_ascii=False))
    return 0


def _run_gui() -> None:
    try:
        if bpy.app.background:
            raise SystemExit(main())
        main()
    except SystemExit:
        raise
    except Exception as exc:  # noqa: BLE001
        print(f"BLENDER_PIPELINE3D_FAIL: {exc}", file=sys.stderr)
        if bpy.app.background:
            raise SystemExit(1) from exc
        try:
            bpy.ops.wm.quit_blender()
        except Exception:  # noqa: BLE001
            pass
    return None


if __name__ == "__main__":
    if bpy.app.background:
        raise SystemExit(main())
    bpy.app.timers.register(_run_gui, first_interval=0.5)
