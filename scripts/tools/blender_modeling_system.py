#!/usr/bin/env python3
"""Generador procedural de assets 3D por fases (Blender 5.3) para Real Politics.

Fase 1 (`--phase simple`): lote de props mid-poly caricaturizados desde el
storyboard `sb_props_simple_mercado_v01.png`.
Fase 2 (`--phase complex`): ensamblajes estáticos; incluye el puesto de mercado
del storyboard `sb_props_market_stall_v01.png`, la mesa de tasca y la estantería
del storyboard `sb_props_tasca_muebles_v01.png`.
Fase 3 (`--phase buildings`): edificio modular `eurotown` con atlas compartido
de 512 px (12 celdas), tres niveles de detalle LOD0/LOD1/LOD2 y gabletes
laterales cerrados; referencia `sb_bldg_euro_townhouse_v01.png`.
Fase 4 (`--phase sculptures`): busto de alcalde y obelisco memorial procedurales;
referencia `sb_sculpt_civic_monuments_v01.png`.
Fase 5 (`--phase machines`): furgoneta de reparto (`wheel_*`, `beacon`) y bomba
de agua (`flywheel`) con cuerpo estático fusionado y piezas móviles separadas
con pivotes; referencia `sb_prop_civic_van_pump_v01.png`. Sin armature/keyframes.
Fase 6 (`--phase characters`): Nieves con rig humanoid KayKit de 19 huesos,
pivote en pies y sin keyframes en Blender; referencia `sb_char_nieves_v01.png`.
Exporta un GLB por prop/LOD, actualiza un manifiesto con hashes y genera una
captura de revisión.

Uso dentro de Blender:
  blender --background --factory-startup --python-exit-code 1 \
    --python scripts/tools/blender_modeling_system.py -- --phase simple
  blender --background --factory-startup --python-exit-code 1 \
    --python scripts/tools/blender_modeling_system.py -- --phase complex
  blender --background --factory-startup --python-exit-code 1 \
    --python scripts/tools/blender_modeling_system.py -- --phase buildings
  blender --background --factory-startup --python-exit-code 1 \
    --python scripts/tools/blender_modeling_system.py -- --phase sculptures
  blender --background --factory-startup --python-exit-code 1 \
    --python scripts/tools/blender_modeling_system.py -- --phase machines
  blender --background --factory-startup --python-exit-code 1 \
    --python scripts/tools/blender_modeling_system.py -- --phase characters
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import sys
import time
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
TOOLS = Path(__file__).resolve().parent
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import blender_pipeline3d_assets as base  # noqa: E402

PROJECT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics"
ASSETS_SRC = ROOT / "games" / "retro_rpg" / "assets_src"
STORYBOARDS = ASSETS_SRC / "storyboards"
PIPELINE3D = ASSETS_SRC / "pipeline3d"
DEFAULT_MODELS = PROJECT / "assets" / "models"
DEFAULT_MANIFEST = PIPELINE3D / "modeling_manifest.json"
DEFAULT_PREVIEW = ROOT / "builds" / "reviews" / "modeling_simple_preview.png"
STORYBOARD_FILE = "sb_props_simple_mercado_v01.png"
COMPLEX_STORYBOARD_FILE = "sb_props_market_stall_v01.png"
FURNITURE_STORYBOARD_FILE = "sb_props_tasca_muebles_v01.png"
BUILDING_STORYBOARD_FILE = "sb_bldg_euro_townhouse_v01.png"
SCULPTURE_STORYBOARD_FILE = "sb_sculpt_civic_monuments_v01.png"
MACHINE_STORYBOARD_FILE = "sb_prop_civic_van_pump_v01.png"
CHARACTER_STORYBOARD_FILE = "sb_char_nieves_v01.png"
ROQUE_STORYBOARD_FILE = "sb_char_roque_v01.png"
PROTAGONIST_STORYBOARD_FILE = "sb_char_protagonist_v01.png"
STREET_STORYBOARD_FILE = "sb_props_street_nav_v01.png"
EURO_ATLAS_PATH = PROJECT / "assets" / "textures" / "tex_bldg_eurotown_atlas_512.png"
STREET_ATLAS_PATH = PROJECT / "assets" / "textures" / "tex_props_street_atlas_512.png"
STAGE = "simple"
COMPLEX_STAGE = "complex"
BUILDING_STAGE = "buildings"
SCULPTURE_STAGE = "sculptures"
MACHINE_STAGE = "machines"
CHARACTER_STAGE = "characters"
ROQUE_STAGE = "character_roque"
PROTAGONIST_STAGE = "character_protagonist"
STREET_STAGE = "street"


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--phase", choices=["simple", "complex", "buildings", "sculptures", "machines", "characters", "character_roque", "character_protagonist", "street"], default="simple")
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_MODELS)
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    parser.add_argument("--preview", type=Path, default=DEFAULT_PREVIEW)
    parser.add_argument("--skip-preview", action="store_true")
    return parser.parse_args(argv)


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def material(name: str, color: tuple[float, float, float, float], roughness: float, metallic: float = 0.0) -> bpy.types.Material:
    mat = base.make_material(name, color, roughness=roughness, metallic=metallic)
    mat.diffuse_color = color
    return mat


def apply_bevel(obj: bpy.types.Object, width: float, segments: int = 2) -> None:
    if width <= 0.0:
        return
    modifier = obj.modifiers.new("Bevel", "BEVEL")
    modifier.width = width
    modifier.segments = segments
    modifier.limit_method = "ANGLE"
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    obj.select_set(False)


def finish_part(obj: bpy.types.Object, name: str, mat: bpy.types.Material, collection: bpy.types.Collection, parent: bpy.types.Object, bevel: float = 0.012) -> bpy.types.Object:
    obj.name = name
    obj.data.name = name
    obj.data.materials.append(mat)
    apply_bevel(obj, bevel)
    for current in list(obj.users_collection):
        current.objects.unlink(obj)
    collection.objects.link(obj)
    obj.parent = parent
    return obj


def add_box(name: str, size: tuple[float, float, float], location: tuple[float, float, float], mat: bpy.types.Material, collection: bpy.types.Collection, parent: bpy.types.Object, *, bevel: float = 0.012, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish_part(obj, name, mat, collection, parent, bevel)


def add_cylinder(name: str, radius: float, depth: float, location: tuple[float, float, float], mat: bpy.types.Material, collection: bpy.types.Collection, parent: bpy.types.Object, *, vertices: int = 16, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0), bevel: float = 0.008) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=location, rotation=rotation)
    obj = bpy.context.active_object
    return finish_part(obj, name, mat, collection, parent, bevel)


def add_cone(name: str, radius1: float, radius2: float, depth: float, location: tuple[float, float, float], mat: bpy.types.Material, collection: bpy.types.Collection, parent: bpy.types.Object, *, vertices: int = 16, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0), bevel: float = 0.0) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=radius1, radius2=radius2, depth=depth, location=location, rotation=rotation)
    obj = bpy.context.active_object
    return finish_part(obj, name, mat, collection, parent, bevel)


def add_torus(name: str, major_radius: float, minor_radius: float, location: tuple[float, float, float], mat: bpy.types.Material, collection: bpy.types.Collection, parent: bpy.types.Object, *, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0), major_segments: int = 20, minor_segments: int = 8) -> bpy.types.Object:
    bpy.ops.mesh.primitive_torus_add(major_radius=major_radius, minor_radius=minor_radius, major_segments=major_segments, minor_segments=minor_segments, location=location, rotation=rotation)
    obj = bpy.context.active_object
    return finish_part(obj, name, mat, collection, parent, 0.0)


def add_uv_sphere(name: str, radius: float, location: tuple[float, float, float], mat: bpy.types.Material, collection: bpy.types.Collection, parent: bpy.types.Object, *, scale: tuple[float, float, float] = (1.0, 1.0, 1.0), segments: int = 16, ring_count: int = 8) -> bpy.types.Object:
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=ring_count, radius=radius, location=location)
    obj = bpy.context.active_object
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj = finish_part(obj, name, mat, collection, parent, 0.0)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


def new_prop_root(name: str, collection: bpy.types.Collection) -> bpy.types.Object:
    root = bpy.data.objects.new(name, None)
    root.empty_display_type = "PLAIN_AXES"
    root.empty_display_size = 0.15
    collection.objects.link(root)
    return root


def mesh_bounds(objects: list[bpy.types.Object]) -> tuple[tuple[float, float, float], tuple[float, float, float]]:
    points: list[Vector] = []
    for obj in objects:
        if obj.type != "MESH":
            continue
        points.extend(obj.matrix_world @ vertex.co for vertex in obj.data.vertices)
    if not points:
        return (0.0, 0.0, 0.0), (0.0, 0.0, 0.0)
    lo = Vector((min(p.x for p in points), min(p.y for p in points), min(p.z for p in points)))
    hi = Vector((max(p.x for p in points), max(p.y for p in points), max(p.z for p in points)))
    return (round(lo.x, 4), round(lo.y, 4), round(lo.z, 4)), (round(hi.x, 4), round(hi.y, 4), round(hi.z, 4))


def triangle_count(objects: list[bpy.types.Object]) -> int:
    total = 0
    for obj in objects:
        if obj.type != "MESH":
            continue
        obj.data.calc_loop_triangles()
        total += len(obj.data.loop_triangles)
    return total


def merge_static_parts(name: str, parts: list[bpy.types.Object]) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    merged = bpy.context.active_object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    merged.name = name
    merged.data.name = name
    merged.select_set(False)
    return merged


def join_into(active: bpy.types.Object, others: list[bpy.types.Object], name: str) -> bpy.types.Object:
    bpy.ops.object.select_all(action="DESELECT")
    active.select_set(True)
    for obj in others:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = active
    bpy.ops.object.join()
    active.name = name
    active.data.name = name
    active.select_set(False)
    return active


def set_origin_to_world(obj: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    obj.select_set(False)


def build_crate(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_Crate", collection)
    parts: list[bpy.types.Object] = []
    wood, dark, metal = mats["wood"], mats["wood_dark"], mats["metal"]
    parts.append(add_box("GEO_Crate_Base", (0.56, 0.48, 0.035), (0.0, 0.0, 0.0175), wood, collection, root))
    for ix, x in enumerate((-0.255, 0.255)):
        for iy, y in enumerate((-0.205, 0.205)):
            parts.append(add_box(f"GEO_Crate_Post_{ix + 1}{iy + 1}", (0.065, 0.065, 0.43), (x, y, 0.25), dark, collection, root))
    for iy, y in enumerate((-0.215, 0.215)):
        for iz, z in enumerate((0.15, 0.34)):
            parts.append(add_box(f"GEO_Crate_FrontBack_{iy + 1}_{iz + 1}", (0.47, 0.04, 0.11), (0.0, y, z), wood, collection, root))
    for ix, x in enumerate((-0.26, 0.26)):
        for iz, z in enumerate((0.15, 0.34)):
            parts.append(add_box(f"GEO_Crate_Side_{ix + 1}_{iz + 1}", (0.04, 0.42, 0.11), (x, 0.0, z), wood, collection, root))
    for iy, y in enumerate((-0.235, 0.235)):
        parts.append(add_box(f"GEO_Crate_RailFB_{iy + 1}", (0.56, 0.055, 0.065), (0.0, y, 0.445), dark, collection, root))
    for ix, x in enumerate((-0.28, 0.28)):
        parts.append(add_box(f"GEO_Crate_RailSide_{ix + 1}", (0.055, 0.47, 0.065), (x, 0.0, 0.445), dark, collection, root))
    for iy, y in enumerate((-0.242, 0.242)):
        for ix, x in enumerate((-0.20, 0.20)):
            parts.append(add_box(f"GEO_Crate_NailFB_{iy + 1}_{ix + 1}", (0.026, 0.018, 0.026), (x, y, 0.445), metal, collection, root, bevel=0.004))
    return root, parts


def build_bottle(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_BottleGreen", collection)
    parts: list[bpy.types.Object] = []
    glass, cork = mats["glass_green"], mats["cork"]
    parts.append(add_cylinder("GEO_Bottle_Body", 0.082, 0.27, (0.0, 0.0, 0.135), glass, collection, root, vertices=20, bevel=0.012))
    parts.append(add_cone("GEO_Bottle_Shoulder", 0.082, 0.036, 0.09, (0.0, 0.0, 0.315), glass, collection, root, vertices=20))
    parts.append(add_cylinder("GEO_Bottle_Neck", 0.035, 0.10, (0.0, 0.0, 0.41), glass, collection, root, vertices=16, bevel=0.006))
    parts.append(add_torus("GEO_Bottle_Lip", 0.035, 0.008, (0.0, 0.0, 0.46), glass, collection, root, major_segments=20, minor_segments=6))
    parts.append(add_cylinder("GEO_Bottle_Cork", 0.026, 0.036, (0.0, 0.0, 0.476), cork, collection, root, vertices=12, bevel=0.004))
    return root, parts


def build_lantern(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_Lantern", collection)
    parts: list[bpy.types.Object] = []
    metal, dark, glow = mats["metal"], mats["metal_dark"], mats["lantern_glow"]
    parts.append(add_cylinder("GEO_Lantern_Base", 0.125, 0.05, (0.0, 0.0, 0.025), metal, collection, root, vertices=20, bevel=0.014))
    parts.append(add_cylinder("GEO_Lantern_Tank", 0.105, 0.095, (0.0, 0.0, 0.0975), dark, collection, root, vertices=20, bevel=0.01))
    parts.append(add_cylinder("GEO_Lantern_Glow", 0.078, 0.17, (0.0, 0.0, 0.23), glow, collection, root, vertices=20, bevel=0.012))
    parts.append(add_cylinder("GEO_Lantern_Cap", 0.095, 0.045, (0.0, 0.0, 0.3375), metal, collection, root, vertices=20, bevel=0.01))
    parts.append(add_cylinder("GEO_Lantern_Chimney", 0.057, 0.045, (0.0, 0.0, 0.3825), dark, collection, root, vertices=16, bevel=0.008))
    for iz, z in enumerate((0.155, 0.305)):
        parts.append(add_torus(f"GEO_Lantern_Ring_{iz + 1}", 0.084, 0.011, (0.0, 0.0, z), metal, collection, root, major_segments=20, minor_segments=8))
    for index, (x, y) in enumerate(((0.074, 0.0), (-0.074, 0.0), (0.0, 0.074), (0.0, -0.074))):
        parts.append(add_box(f"GEO_Lantern_Bar_{index + 1}", (0.016, 0.016, 0.16), (x, y, 0.23), metal, collection, root, bevel=0.004))
    parts.append(add_torus("GEO_Lantern_HandleTop", 0.112, 0.012, (0.0, 0.0, 0.445), metal, collection, root, rotation=(math.radians(90.0), 0.0, 0.0), major_segments=24, minor_segments=8))
    parts.append(add_torus("GEO_Lantern_HandleSide", 0.075, 0.013, (0.135, 0.0, 0.20), metal, collection, root, rotation=(0.0, math.radians(90.0), 0.0), major_segments=20, minor_segments=8))
    return root, parts


def build_signpost(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_Signpost", collection)
    parts: list[bpy.types.Object] = []
    wood, dark, metal = mats["wood"], mats["wood_dark"], mats["metal"]
    parts.append(add_box("GEO_Signpost_Post", (0.09, 0.09, 1.32), (0.0, 0.03, 0.66), dark, collection, root, bevel=0.014))
    parts.append(add_box("GEO_Signpost_Board", (0.86, 0.07, 0.49), (0.0, -0.035, 0.98), wood, collection, root, bevel=0.02))
    for ix, x in enumerate((-0.29, 0.29)):
        parts.append(add_box(f"GEO_Signpost_Nail_{ix + 1}", (0.032, 0.02, 0.032), (x, -0.077, 1.14 if ix == 0 else 0.82), metal, collection, root, bevel=0.005))
    return root, parts


def build_stool(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_Stool", collection)
    parts: list[bpy.types.Object] = []
    wood, dark = mats["wood"], mats["wood_dark"]
    for index, x in enumerate((-0.105, 0.105)):
        parts.append(add_box(f"GEO_Stool_Seat_{index + 1}", (0.20, 0.37, 0.075), (x, 0.0, 0.4125), wood, collection, root, bevel=0.018))
    for ix, x in enumerate((-0.15, 0.15)):
        for iy, y in enumerate((-0.12, 0.12)):
            parts.append(add_cone(f"GEO_Stool_Leg_{ix + 1}{iy + 1}", 0.030, 0.045, 0.385, (x, y, 0.1925), dark, collection, root, vertices=4, rotation=(0.0, 0.0, math.radians(45.0)), bevel=0.005))
    for iy, y in enumerate((-0.13, 0.13)):
        parts.append(add_box(f"GEO_Stool_StretcherFB_{iy + 1}", (0.26, 0.035, 0.05), (0.0, y, 0.17), wood, collection, root, bevel=0.009))
    for ix, x in enumerate((-0.16, 0.16)):
        parts.append(add_box(f"GEO_Stool_StretcherSide_{ix + 1}", (0.035, 0.22, 0.05), (x, 0.0, 0.20), wood, collection, root, bevel=0.009))
    return root, parts


PROPS = {
    "crate": ("msh_prop_crate_lod00.glb", "GEO_Prop_Crate", build_crate),
    "bottle_green": ("msh_prop_bottle_green_lod00.glb", "GEO_Prop_BottleGreen", build_bottle),
    "lantern": ("msh_prop_lantern_lod00.glb", "GEO_Prop_Lantern", build_lantern),
    "signpost": ("msh_prop_signpost_lod00.glb", "GEO_Prop_Signpost", build_signpost),
    "stool": ("msh_prop_stool_lod00.glb", "GEO_Prop_Stool", build_stool),
}


def build_materials() -> dict[str, bpy.types.Material]:
    return {
        "wood": material("MAT_Prop_Wood_Warm", (0.32, 0.105, 0.03, 1.0), 0.78),
        "wood_dark": material("MAT_Prop_Wood_Dark", (0.14, 0.04, 0.012, 1.0), 0.82),
        "metal": material("MAT_Prop_Metal", (0.10, 0.11, 0.12, 1.0), 0.36, 0.85),
        "metal_dark": material("MAT_Prop_Metal_Dark", (0.035, 0.04, 0.045, 1.0), 0.32, 0.85),
        "glass_green": material("MAT_Prop_Glass_Green", (0.055, 0.24, 0.055, 1.0), 0.18),
        "lantern_glow": material("MAT_Prop_Lantern_Glow", (0.90, 0.52, 0.16, 1.0), 0.22),
        "cork": material("MAT_Prop_Cork", (0.30, 0.16, 0.06, 1.0), 0.86),
    }


def setup_preview(collection: bpy.types.Collection) -> None:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x = 1400
    scene.render.resolution_y = 620
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.film_transparent = False
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.display.shading.cavity_type = "WORLD"
    scene.display.shading.show_specular_highlight = True
    scene.display.shading.background_type = "VIEWPORT"
    scene.display.shading.background_color = (0.64, 0.66, 0.69)
    scene.display.render_aa = "8"
    floor_mat = material("MAT_Preview_Floor", (0.52, 0.53, 0.55, 1.0), 0.9)
    bpy.ops.mesh.primitive_plane_add(size=18.0, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.name = "PREVIEW_Floor"
    floor.data.materials.append(floor_mat)
    for current in list(floor.users_collection):
        current.objects.unlink(floor)
    collection.objects.link(floor)
    bpy.ops.object.camera_add(location=(0.0, -7.0, 2.45))
    camera = bpy.context.active_object
    camera.name = "PREVIEW_Camera"
    target = Vector((0.0, 0.0, 0.42))
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 6.35
    scene.camera = camera


def render_preview(path: Path) -> bool:
    path.parent.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.filepath = str(path)
    try:
        bpy.ops.render.render(write_still=True)
        return path.is_file()
    except Exception as exc:  # noqa: BLE001
        print(f"PREVIEW_RENDER_FAILED {type(exc).__name__}: {exc}")
        return False


def write_phase_manifest(manifest_path: Path, stage: str, manifest: dict) -> None:
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    existing: dict = {}
    if manifest_path.is_file():
        try:
            existing = json.loads(manifest_path.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            existing = {}
    merged = dict(existing) if isinstance(existing, dict) else {}
    merged.update(manifest)
    merged["phases"] = dict(merged.get("phases") or {})
    merged["phases"][stage] = {"manifest": manifest, "updated_at": manifest["generated_at"]}
    manifest_path.write_text(json.dumps(merged, ensure_ascii=False, indent=2), encoding="utf-8")


def build_simple(output_dir: Path, manifest_path: Path, preview_path: Path, skip_preview: bool) -> dict:
    base.reset_scene()
    collection = base.new_collection("COL_Modeling_Simple")
    mats = build_materials()
    entries: list[dict] = []
    preview_positions = [(-2.5, 0.0), (-1.25, 0.0), (0.0, 0.0), (1.25, 0.0), (2.5, 0.0)]
    for index, (key, (filename, root_name, builder)) in enumerate(PROPS.items()):
        root, source_parts = builder(mats, collection)
        # Asegurar que el pivote/raíz está en el suelo y en el origen antes de exportar.
        root.location = (0.0, 0.0, 0.0)
        bpy.context.view_layer.update()
        low, high = mesh_bounds(source_parts)
        triangles = triangle_count(source_parts)
        source_names = [obj.name for obj in source_parts]
        materials = sorted({mat.name for obj in source_parts for mat in obj.data.materials if mat is not None})
        merged = merge_static_parts(f"{root_name}_Mesh", source_parts)
        parts = [merged]
        objects = [root, *parts]
        output = output_dir / filename
        base.export_selected(objects, output)
        if not output.is_file() or output.stat().st_size == 0:
            raise RuntimeError(f"No se generó {output}")
        entries.append({
            "name": root_name,
            "file": filename,
            "phase": STAGE,
            "output": str(output.relative_to(ROOT)).replace("\\", "/"),
            "sha256": sha256_file(output),
            "bytes": output.stat().st_size,
            "triangles": triangles,
            "mesh_parts": len(parts),
            "source_parts": source_names,
            "materials": materials,
            "bounds_min": low,
            "bounds_max": high,
            "pivot": "root empty at (0,0,0); base z=0",
            "root": root_name,
            "parts": [obj.name for obj in parts],
            "reference": f"games/retro_rpg/assets_src/storyboards/{STORYBOARD_FILE}",
            "license": "Procedural asset generated by this repository; no third-party model",
            "generator": "scripts/tools/blender_modeling_system.py",
        })
        # Separar para la captura de revisión (se hace después de exportar).
        root.location = (preview_positions[index][0], preview_positions[index][1], 0.0)
        bpy.context.view_layer.update()

    preview_ok = False
    if not skip_preview:
        setup_preview(collection)
        preview_ok = render_preview(preview_path)

    manifest = {
        "tool": "blender_modeling_system",
        "phase": STAGE,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "blender_version": bpy.app.version_string,
        "storyboard": f"games/retro_rpg/assets_src/storyboards/{STORYBOARD_FILE}",
        "style": "mid-poly caricaturizado, low/mid-poly; pivote base z=0; 1 m = 1 unidad",
        "preview": str(preview_path.relative_to(ROOT)).replace("\\", "/") if preview_ok else None,
        "props": entries,
    }
    write_phase_manifest(manifest_path, STAGE, manifest)
    return {"manifest": manifest, "entries": entries, "preview_ok": preview_ok}


def build_market_stall(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_MarketStall", collection)
    parts: list[bpy.types.Object] = []
    wood, dark, metal = mats["wood"], mats["wood_dark"], mats["metal"]
    red, cream = mats["canvas_red"], mats["canvas_cream"]
    parts.append(add_box("GEO_Stall_Base", (2.0, 0.66, 0.10), (0.0, 0.0, 0.05), dark, collection, root))
    parts.append(add_box("GEO_Stall_CounterTop", (2.16, 0.84, 0.07), (0.0, 0.0, 0.875), wood, collection, root, bevel=0.022))
    for index, z in enumerate((0.17, 0.34, 0.51, 0.68, 0.81)):
        parts.append(add_box(f"GEO_Stall_FrontSlat_{index + 1}", (1.82, 0.045, 0.13), (0.0, -0.335, z), wood, collection, root))
    for index, z in enumerate((0.27, 0.62)):
        parts.append(add_box(f"GEO_Stall_BackPanel_{index + 1}", (1.82, 0.045, 0.30), (0.0, 0.335, z), dark, collection, root))
    for index, x in enumerate((-0.94, 0.94)):
        parts.append(add_box(f"GEO_Stall_SidePanel_{index + 1}", (0.045, 0.63, 0.72), (x, 0.0, 0.48), wood, collection, root))
    for index_x, x in enumerate((-1.02, 1.02)):
        for index_y, y in enumerate((-0.37, 0.37)):
            parts.append(add_box(f"GEO_Stall_Post_{index_x + 1}{index_y + 1}", (0.085, 0.085, 2.18), (x, y, 1.09), dark, collection, root, bevel=0.014))
    parts.append(add_box("GEO_Stall_Sign", (0.78, 0.055, 0.40), (0.0, -0.385, 0.54), wood, collection, root, bevel=0.016))
    for index_x, x in enumerate((-0.30, 0.30)):
        for index_z, z in enumerate((0.39, 0.69)):
            parts.append(add_box(f"GEO_Stall_SignNail_{index_x + 1}{index_z + 1}", (0.032, 0.025, 0.032), (x, -0.418, z), metal, collection, root, bevel=0.004))
    for index, x in enumerate((-1.085, 1.085)):
        parts.append(add_box(f"GEO_Stall_SideRail_{index + 1}", (0.055, 0.66, 0.06), (x, 0.0, 1.08), dark, collection, root))
    slope = math.radians(25.5)
    slope_depth = 0.91
    panel_width = 2.34 / 6.0
    for side_index, (y, rotation) in enumerate(((-0.39, slope), (0.39, -slope))):
        for index in range(6):
            x = -2.34 / 2.0 + panel_width * (index + 0.5)
            color = red if index % 2 == 0 else cream
            parts.append(add_box(
                f"GEO_Stall_Awning_{side_index + 1}_{index + 1}",
                (panel_width, slope_depth, 0.045),
                (x, y, 2.245),
                color,
                collection,
                root,
                bevel=0.012,
                rotation=(rotation, 0.0, 0.0),
            ))
    parts.append(add_box("GEO_Stall_AwningFrontBar", (2.34, 0.055, 0.06), (0.0, -0.77, 2.04), dark, collection, root, bevel=0.010))
    parts.append(add_box("GEO_Stall_AwningBackBar", (2.34, 0.055, 0.06), (0.0, 0.77, 2.04), dark, collection, root, bevel=0.010))
    parts.append(add_box("GEO_Stall_Ridge", (2.36, 0.06, 0.05), (0.0, 0.0, 2.46), dark, collection, root, bevel=0.010))
    return root, parts


def build_cafe_table(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_CafeTable", collection)
    parts: list[bpy.types.Object] = []
    wood, dark, metal = mats["wood"], mats["wood_dark"], mats["metal"]
    parts.append(add_cylinder("GEO_CafeTable_Top", 0.42, 0.055, (0.0, 0.0, 0.7625), wood, collection, root, vertices=24, bevel=0.025))
    parts.append(add_cylinder("GEO_CafeTable_Base", 0.22, 0.045, (0.0, 0.0, 0.0225), metal, collection, root, vertices=20, bevel=0.015))
    parts.append(add_cylinder("GEO_CafeTable_BaseStep", 0.16, 0.06, (0.0, 0.0, 0.075), dark, collection, root, vertices=20, bevel=0.012))
    parts.append(add_cone("GEO_CafeTable_PedestalLower", 0.095, 0.060, 0.16, (0.0, 0.0, 0.18), metal, collection, root, vertices=16))
    parts.append(add_cylinder("GEO_CafeTable_PedestalStem", 0.055, 0.26, (0.0, 0.0, 0.39), metal, collection, root, vertices=16, bevel=0.01))
    parts.append(add_torus("GEO_CafeTable_PedestalRing1", 0.07, 0.018, (0.0, 0.0, 0.47), metal, collection, root, major_segments=20, minor_segments=6))
    parts.append(add_cone("GEO_CafeTable_PedestalUpper", 0.055, 0.085, 0.17, (0.0, 0.0, 0.625), metal, collection, root, vertices=16))
    parts.append(add_torus("GEO_CafeTable_PedestalRing2", 0.095, 0.015, (0.0, 0.0, 0.70), metal, collection, root, major_segments=20, minor_segments=6))
    parts.append(add_cylinder("GEO_CafeTable_PedestalCapital", 0.11, 0.04, (0.0, 0.0, 0.72), metal, collection, root, vertices=16, bevel=0.01))
    return root, parts


def build_shelf(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_Shelf", collection)
    parts: list[bpy.types.Object] = []
    wood, dark, metal = mats["wood"], mats["wood_dark"], mats["metal"]
    parts.append(add_box("GEO_Shelf_Plinth", (0.98, 0.38, 0.12), (0.0, 0.0, 0.06), dark, collection, root, bevel=0.018))
    for index, x in enumerate((-0.42, 0.42)):
        parts.append(add_box(f"GEO_Shelf_Side_{index + 1}", (0.06, 0.34, 1.68), (x, 0.0, 0.96), wood, collection, root, bevel=0.012))
    parts.append(add_box("GEO_Shelf_Back", (0.82, 0.03, 1.66), (0.0, 0.155, 0.96), dark, collection, root, bevel=0.006))
    parts.append(add_box("GEO_Shelf_Bottom", (0.82, 0.30, 0.045), (0.0, 0.0, 0.155), dark, collection, root, bevel=0.010))
    for index, z in enumerate((0.60, 1.04, 1.48)):
        parts.append(add_box(f"GEO_Shelf_Board_{index + 1}", (0.82, 0.30, 0.04), (0.0, 0.0, z), wood, collection, root, bevel=0.010))
    parts.append(add_box("GEO_Shelf_TopBoard", (0.90, 0.36, 0.06), (0.0, 0.0, 1.83), wood, collection, root, bevel=0.014))
    parts.append(add_box("GEO_Shelf_Crown", (0.98, 0.40, 0.05), (0.0, 0.0, 1.875), dark, collection, root, bevel=0.014))
    for index, z in enumerate((0.155, 0.60, 1.04, 1.48)):
        parts.append(add_box(f"GEO_Shelf_FrontTrim_{index + 1}", (0.82, 0.035, 0.045), (0.0, -0.165, z), dark, collection, root, bevel=0.006))
    for index_x, x in enumerate((-0.42, 0.42)):
        for index_z, z in enumerate((0.42, 1.62)):
            parts.append(add_box(f"GEO_Shelf_Nail_{index_x + 1}{index_z + 1}", (0.028, 0.018, 0.028), (x, -0.176, z), metal, collection, root, bevel=0.004))
    return root, parts


BOX_FACES = [
    (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7),
    (4, 5, 6, 7), (3, 2, 1, 0),
]


def atlas_box(name: str, size: tuple[float, float, float], center: tuple[float, float, float], cell: tuple[int, int], material: bpy.types.Material, collection: bpy.types.Collection, parent: bpy.types.Object, *, bevel: float = 0.01, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> bpy.types.Object:
    sx, sy, sz = size
    x, y, z = sx / 2.0, sy / 2.0, sz / 2.0
    verts = [
        (-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z),
        (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z),
    ]
    obj = base.make_mesh_object(name, verts, BOX_FACES, [cell] * len(BOX_FACES), center, material, collection, parent)
    if rotation != (0.0, 0.0, 0.0):
        obj.rotation_euler = rotation
    apply_bevel(obj, bevel)
    return obj


def build_eurotown_atlas(path: Path) -> bpy.types.Image:
    size = 512
    pixels = [0.18, 0.20, 0.22, 1.0] * (size * size)
    cells = {
        (0, 3): ((0.84, 0.78, 0.62), "plaster"),
        (1, 3): ((0.72, 0.60, 0.42), "plaster"),
        (2, 3): ((0.62, 0.30, 0.19), "brick"),
        (3, 3): ((0.72, 0.69, 0.62), "stone"),
        (0, 2): ((0.62, 0.24, 0.12), "roof"),
        (1, 2): ((0.36, 0.14, 0.08), "roof"),
        (2, 2): ((0.30, 0.16, 0.07), "wood"),
        (3, 2): ((0.16, 0.09, 0.04), "wood"),
        (0, 1): ((0.07, 0.14, 0.22), "glass"),
        (1, 1): ((0.88, 0.84, 0.74), "trim"),
        (2, 1): ((0.08, 0.09, 0.10), "solid"),
        (3, 1): ((0.50, 0.50, 0.48), "stone"),
    }
    for cell, (color, pattern) in cells.items():
        base.fill_atlas_cell(pixels, size, cell, color, pattern)
    image = bpy.data.images.new("atlas_eurotown", width=size, height=size, alpha=True)
    image.pixels.foreach_set(pixels)
    path.parent.mkdir(parents=True, exist_ok=True)
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def atlas_prism(name: str, sides: int, radius_bottom: float, radius_top: float, height: float, center: tuple[float, float, float], side_cell: tuple[int, int], cap_cell: tuple[int, int], material: bpy.types.Material, collection: bpy.types.Collection, parent: bpy.types.Object, *, bottom_cell: tuple[int, int] | None = None, rotation_z: float = 0.0) -> bpy.types.Object:
    verts: list[tuple[float, float, float]] = []
    for radius, z in ((radius_bottom, 0.0), (radius_top, height)):
        for index in range(sides):
            angle = rotation_z + (math.tau * index / sides)
            verts.append((math.cos(angle) * radius, math.sin(angle) * radius, z))
    faces: list[tuple[int, ...]] = []
    cells: list[tuple[int, int]] = []
    for index in range(sides):
        nxt = (index + 1) % sides
        faces.append((index, nxt, sides + nxt, sides + index))
        cells.append(side_cell)
    faces.append(tuple(reversed(range(sides))))
    cells.append(bottom_cell if bottom_cell is not None else cap_cell)
    faces.append(tuple(range(sides, 2 * sides)))
    cells.append(cap_cell)
    return base.make_mesh_object(name, verts, faces, cells, center, material, collection, parent)


def build_street_atlas(path: Path) -> bpy.types.Image:
    size = 512
    pixels = [0.18, 0.20, 0.22, 1.0] * (size * size)
    cells = {
        (0, 3): ((0.58, 0.56, 0.50), "stone"),
        (1, 3): ((0.30, 0.29, 0.26), "stone"),
        (2, 3): ((0.42, 0.20, 0.075), "wood"),
        (3, 3): ((0.17, 0.075, 0.025), "wood"),
        (0, 2): ((0.055, 0.06, 0.065), "solid"),
        (1, 2): ((0.18, 0.36, 0.075), "plaster"),
        (2, 2): ((0.07, 0.19, 0.04), "plaster"),
        (3, 2): ((0.05, 0.19, 0.27), "glass"),
        (0, 1): ((0.95, 0.62, 0.22), "glass"),
        (1, 1): ((0.82, 0.79, 0.69), "stone"),
        (2, 1): ((0.22, 0.15, 0.075), "stone"),
        (3, 1): ((0.12, 0.28, 0.055), "plaster"),
    }
    for cell, (color, pattern) in cells.items():
        base.fill_atlas_cell(pixels, size, cell, color, pattern)
    image = bpy.data.images.new("atlas_props_street", width=size, height=size, alpha=True)
    image.pixels.foreach_set(pixels)
    path.parent.mkdir(parents=True, exist_ok=True)
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    image.pack()
    return image


def build_euro_townhouse(detail: int, atlas_material: bpy.types.Material, collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Bldg_EuroTownhouse", collection)
    parts: list[bpy.types.Object] = []
    plaster = (0, 3)
    ochre = (1, 3)
    brick = (2, 3)
    trim = (3, 3)
    roof_cell = (0, 2)
    ridge_cell = (1, 2)
    wood = (2, 2)
    wood_dark = (3, 2)
    glass = (0, 1)
    window_trim = (1, 1)
    iron = (2, 1)
    stone = (3, 1)
    full = detail == 0
    mid = detail <= 1

    def box(name: str, size: tuple[float, float, float], center: tuple[float, float, float], cell: tuple[int, int], *, bevel: float = 0.01, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> bpy.types.Object:
        part = atlas_box(name, size, center, cell, atlas_material, collection, root, bevel=bevel, rotation=rotation)
        parts.append(part)
        return part

    box("GEO_Bldg_Plinth", (5.0, 3.4, 0.25), (0.0, 0.0, 0.125), stone, bevel=0.02)
    box("GEO_Module_Wall_Ground", (4.8, 3.2, 2.4), (0.0, 0.0, 1.45), brick, bevel=0.015)
    box("GEO_Module_Wall_Upper", (4.8, 3.2, 2.5), (0.0, 0.0, 3.90), plaster, bevel=0.015)
    box("GEO_Module_Band_Floor", (4.92, 3.32, 0.12), (0.0, 0.0, 2.65), trim, bevel=0.008)
    box("GEO_Module_Cornice", (5.05, 3.45, 0.16), (0.0, 0.0, 5.20), trim, bevel=0.012)
    for side_index, x_outer in enumerate((-2.40, 2.40)):
        x_inner = x_outer - 0.04 if x_outer > 0.0 else x_outer + 0.04
        gable_verts = [
            (x_outer, -1.60, 5.15), (x_outer, 1.60, 5.15), (x_outer, 0.0, 6.95),
            (x_inner, -1.60, 5.15), (x_inner, 1.60, 5.15), (x_inner, 0.0, 6.95),
        ]
        gable_faces = [(0, 1, 2), (5, 4, 3)]
        gable = base.make_mesh_object(f"GEO_Module_Gable_{side_index + 1}", gable_verts, gable_faces, [plaster, plaster], (0.0, 0.0, 0.0), atlas_material, collection, root)
        parts.append(gable)

    roof_angle = math.atan2(1.78, 1.95)
    for side_index, (y, rotation) in enumerate(((-0.975, roof_angle), (0.975, -roof_angle))):
        box(f"GEO_Module_Roof_{side_index + 1}", (5.15, 2.68, 0.10), (0.0, y, 6.16), roof_cell, bevel=0.015, rotation=(rotation, 0.0, 0.0))
    box("GEO_Module_Ridge", (5.25, 0.18, 0.12), (0.0, 0.0, 7.05), ridge_cell, bevel=0.012)
    box("GEO_Module_Chimney", (0.48, 0.48, 1.3), (1.45, 0.45, 7.15), brick, bevel=0.012)
    box("GEO_Module_ChimneyCap", (0.62, 0.62, 0.09), (1.45, 0.45, 7.84), ridge_cell, bevel=0.012)

    if detail <= 2:
        if full or mid:
            for side_index, x in enumerate((-0.58, 0.58)):
                box(f"GEO_Module_DoorFrame_{side_index + 1}", (0.12, 0.12, 2.05), (x, -1.67, 1.375), stone, bevel=0.008)
            box("GEO_Module_DoorFrameTop", (1.36, 0.12, 0.14), (0.0, -1.67, 2.40), stone, bevel=0.008)
            box("GEO_Module_Door", (1.0, 0.08, 1.9), (0.0, -1.65, 1.35), wood, bevel=0.012)
            if full:
                for index, z in enumerate((0.84, 1.72)):
                    box(f"GEO_Module_DoorPanel_{index + 1}", (0.34, 0.03, 0.70), (-0.24 if index == 0 else 0.24, -1.70, z), wood_dark, bevel=0.008)
            box("GEO_Module_DoorKnob", (0.06, 0.06, 0.06), (0.34, -1.72, 1.30), iron, bevel=0.012)
            box("GEO_Module_DoorStep", (1.45, 0.40, 0.09), (0.0, -1.80, 0.295), stone, bevel=0.012)
        else:
            box("GEO_Module_Door", (1.0, 0.06, 1.9), (0.0, -1.62, 1.35), wood, bevel=0.008)

    ground_window_x = (-1.55, 1.55)
    for index, x in enumerate(ground_window_x):
        if full or mid:
            box(f"GEO_Module_ShopWindow_{index + 1}_Glass", (1.0, 0.05, 1.25), (x, -1.63, 1.42), glass, bevel=0.006)
            box(f"GEO_Module_ShopWindow_{index + 1}_Sill", (1.16, 0.12, 0.10), (x, -1.70, 0.78), stone, bevel=0.008)
            box(f"GEO_Module_ShopWindow_{index + 1}_Lintel", (1.16, 0.10, 0.10), (x, -1.68, 2.08), stone, bevel=0.008)
            for side_index, dx in enumerate((-0.54, 0.54)):
                box(f"GEO_Module_ShopWindow_{index + 1}_Jamb_{side_index + 1}", (0.08, 0.08, 1.25), (x + dx, -1.66, 1.42), window_trim, bevel=0.006)
            if full:
                box(f"GEO_Module_ShopWindow_{index + 1}_MullionV", (0.045, 0.05, 1.22), (x, -1.66, 1.42), window_trim, bevel=0.004)
                box(f"GEO_Module_ShopWindow_{index + 1}_MullionH", (0.98, 0.05, 0.045), (x, -1.66, 1.42), window_trim, bevel=0.004)
        else:
            box(f"GEO_Module_ShopWindow_{index + 1}_Glass", (1.0, 0.04, 1.25), (x, -1.61, 1.42), glass, bevel=0.004)

    upper_window_x = (-1.55, 0.0, 1.55)
    for index, x in enumerate(upper_window_x):
        if full or mid:
            box(f"GEO_Module_UpperWindow_{index + 1}_Glass", (0.85, 0.05, 1.35), (x, -1.63, 3.98), glass, bevel=0.006)
            box(f"GEO_Module_UpperWindow_{index + 1}_Sill", (1.05, 0.14, 0.10), (x, -1.71, 3.27), stone, bevel=0.008)
            box(f"GEO_Module_UpperWindow_{index + 1}_Lintel", (1.05, 0.10, 0.10), (x, -1.68, 4.69), window_trim, bevel=0.008)
            for side_index, dx in enumerate((-0.47, 0.47)):
                box(f"GEO_Module_UpperWindow_{index + 1}_Jamb_{side_index + 1}", (0.08, 0.08, 1.35), (x + dx, -1.66, 3.98), window_trim, bevel=0.006)
            if full:
                box(f"GEO_Module_UpperWindow_{index + 1}_MullionV", (0.045, 0.05, 1.30), (x, -1.66, 3.98), window_trim, bevel=0.004)
                box(f"GEO_Module_UpperWindow_{index + 1}_MullionH", (0.84, 0.05, 0.04), (x, -1.66, 3.98), window_trim, bevel=0.004)
        else:
            box(f"GEO_Module_UpperWindow_{index + 1}_Glass", (0.85, 0.04, 1.35), (x, -1.61, 3.98), glass, bevel=0.004)

    if full:
        for index, x in enumerate((-1.55, 1.55)):
            for side_index, dx in enumerate((-0.56, 0.56)):
                box(f"GEO_Module_Shutter_{index + 1}_{side_index + 1}", (0.28, 0.06, 1.35), (x + dx, -1.70, 3.98), wood, bevel=0.008)

    if full or mid:
        box("GEO_Module_Balcony_Floor", (1.65, 0.70, 0.10), (0.0, -1.95, 2.78), trim, bevel=0.012)
        if full:
            for index, x in enumerate((-0.55, 0.55)):
                box(f"GEO_Module_Balcony_Corbel_{index + 1}", (0.14, 0.50, 0.16), (x, -1.82, 2.66), wood_dark, bevel=0.01)
            box("GEO_Module_Balcony_RailTop", (1.55, 0.05, 0.05), (0.0, -2.25, 3.62), iron, bevel=0.006)
            box("GEO_Module_Balcony_RailBottom", (1.55, 0.04, 0.04), (0.0, -2.25, 2.90), iron, bevel=0.005)
            for index in range(7):
                x = -0.675 + index * 0.225
                box(f"GEO_Module_Balcony_Bar_{index + 1}", (0.035, 0.04, 0.72), (x, -2.25, 3.24), iron, bevel=0.004)
            for side_index, x in enumerate((-0.775, 0.775)):
                box(f"GEO_Module_Balcony_SideTop_{side_index + 1}", (0.04, 0.63, 0.05), (x, -1.94, 3.62), iron, bevel=0.006)
                box(f"GEO_Module_Balcony_SidePost_{side_index + 1}", (0.035, 0.04, 0.72), (x, -1.64, 3.24), iron, bevel=0.004)
        else:
            box("GEO_Module_Balcony_RailTop", (1.55, 0.05, 0.05), (0.0, -2.25, 3.62), iron, bevel=0.006)

    if mid:
        box("GEO_Module_Dormer_Body", (1.05, 0.90, 0.75), (-1.0, -1.0, 6.05), plaster, bevel=0.012)
        box("GEO_Module_Dormer_Window", (0.55, 0.05, 0.55), (-1.0, -1.48, 6.10), glass, bevel=0.006)
        if full:
            box("GEO_Module_Dormer_FrameTop", (0.65, 0.06, 0.07), (-1.0, -1.50, 6.38), window_trim, bevel=0.006)
            box("GEO_Module_Dormer_FrameBottom", (0.65, 0.06, 0.07), (-1.0, -1.50, 5.82), window_trim, bevel=0.006)
            for index, x in enumerate((-1.32, -0.68)):
                box(f"GEO_Module_Dormer_FrameSide_{index + 1}", (0.07, 0.06, 0.58), (x, -1.50, 6.10), window_trim, bevel=0.006)
        gable_verts = [
            (-1.525, -1.455, 6.425), (-0.475, -1.455, 6.425), (-1.0, -1.455, 6.75),
            (-1.525, -0.56, 6.425), (-0.475, -0.56, 6.425), (-1.0, -0.56, 6.75),
        ]
        gable_faces = [(0, 1, 2), (5, 4, 3)]
        gable = base.make_mesh_object("GEO_Module_Dormer_Gable", gable_verts, gable_faces, [plaster, plaster], (0.0, 0.0, 0.0), atlas_material, collection, root)
        parts.append(gable)
        for side_index, (x, rotation) in enumerate(((-1.30, -math.radians(36.9)), (-0.70, math.radians(36.9)))):
            box(f"GEO_Module_Dormer_Roof_{side_index + 1}", (0.70, 0.98, 0.07), (x, -1.0, 6.55), roof_cell, bevel=0.01, rotation=(0.0, rotation, 0.0))

    if full or mid:
        for index, y in enumerate((-0.75, 0.75)):
            box(f"GEO_Module_SideWindow_{index + 1}_Glass", (0.05, 0.72, 1.25), (2.43, y, 3.98), glass, bevel=0.006)
            box(f"GEO_Module_SideWindow_{index + 1}_Sill", (0.14, 0.88, 0.10), (2.47, y, 3.30), stone, bevel=0.008)
            box(f"GEO_Module_SideWindow_{index + 1}_Top", (0.10, 0.88, 0.10), (2.46, y, 4.66), window_trim, bevel=0.008)

    return root, parts


def build_bust_mayor(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Sculpt_BustMayor", collection)
    parts: list[bpy.types.Object] = []
    stone, stone_dark = mats["stone"], mats["stone_dark"]
    bronze, bronze_dark, gold = mats["bronze"], mats["bronze_dark"], mats["gold"]
    parts.append(add_box("GEO_Bust_Base", (0.84, 0.84, 0.14), (0.0, 0.0, 0.07), stone_dark, collection, root, bevel=0.014))
    parts.append(add_box("GEO_Bust_BaseStep", (0.70, 0.70, 0.10), (0.0, 0.0, 0.19), stone, collection, root, bevel=0.012))
    parts.append(add_box("GEO_Bust_Pedestal", (0.54, 0.54, 0.80), (0.0, 0.0, 0.64), stone, collection, root, bevel=0.012))
    for index_x, x in enumerate((-0.24, 0.24)):
        for index_y, y in enumerate((-0.24, 0.24)):
            parts.append(add_box(f"GEO_Bust_Pilaster_{index_x + 1}{index_y + 1}", (0.07, 0.07, 0.78), (x, y, 0.64), stone_dark, collection, root, bevel=0.008))
    parts.append(add_box("GEO_Bust_Cap", (0.70, 0.70, 0.10), (0.0, 0.0, 1.09), stone, collection, root, bevel=0.014))
    parts.append(add_box("GEO_Bust_Top", (0.60, 0.60, 0.06), (0.0, 0.0, 1.17), stone_dark, collection, root, bevel=0.010))
    parts.append(add_box("GEO_Bust_FrontPanel", (0.32, 0.03, 0.54), (0.0, -0.286, 0.64), stone_dark, collection, root, bevel=0.008))
    for index_z, z in enumerate((0.78, 0.50)):
        parts.append(add_torus(f"GEO_Bust_Scroll_{index_z + 1}", 0.075, 0.018, (0.0, -0.310, z), stone, collection, root, rotation=(math.radians(90.0), 0.0, 0.0), major_segments=18, minor_segments=6))
    parts.append(add_cylinder("GEO_Bust_Socle", 0.26, 0.08, (0.0, 0.0, 1.24), bronze, collection, root, vertices=20, bevel=0.012))
    parts.append(add_uv_sphere("GEO_Bust_Chest", 0.34, (0.0, 0.0, 1.47), bronze, collection, root, scale=(1.0, 0.55, 0.62)))
    parts.append(add_cone("GEO_Bust_Collar", 0.17, 0.11, 0.13, (0.0, 0.0, 1.69), bronze, collection, root, vertices=16, bevel=0.008))
    parts.append(add_cylinder("GEO_Bust_Neck", 0.075, 0.17, (0.0, 0.0, 1.77), bronze, collection, root, vertices=14, bevel=0.010))
    parts.append(add_box("GEO_Bust_Tie", (0.06, 0.035, 0.22), (0.0, -0.172, 1.52), bronze_dark, collection, root, bevel=0.006))
    parts.append(add_cylinder("GEO_Bust_Medal", 0.052, 0.028, (0.10, -0.196, 1.50), gold, collection, root, vertices=16, rotation=(math.radians(90.0), 0.0, 0.0), bevel=0.005))
    parts.append(add_uv_sphere("GEO_Bust_Head", 0.17, (0.0, 0.0, 1.92), bronze, collection, root, scale=(0.95, 0.92, 1.08), segments=20, ring_count=10))
    for index, x in enumerate((-0.16, 0.16)):
        parts.append(add_uv_sphere(f"GEO_Bust_Ear_{index + 1}", 0.040, (x, 0.0, 1.92), bronze, collection, root, scale=(0.55, 0.80, 1.0), segments=12, ring_count=6))
    parts.append(add_uv_sphere("GEO_Bust_Nose", 0.052, (0.0, -0.158, 1.90), bronze, collection, root, scale=(0.85, 1.20, 0.95), segments=14, ring_count=7))
    for index, x in enumerate((-0.07, 0.07)):
        parts.append(add_uv_sphere(f"GEO_Bust_Brow_{index + 1}", 0.045, (x, -0.145, 1.988), bronze, collection, root, scale=(1.25, 0.55, 0.45), segments=12, ring_count=6))
        parts.append(add_uv_sphere(f"GEO_Bust_Eye_{index + 1}", 0.026, (x * 0.88, -0.148, 1.952), bronze_dark, collection, root, scale=(1.0, 0.55, 0.68), segments=10, ring_count=5))
        parts.append(add_uv_sphere(f"GEO_Bust_Moustache_{index + 1}", 0.062, (x * 0.93, -0.158, 1.842), bronze, collection, root, scale=(1.35, 0.55, 0.50), segments=12, ring_count=6))
    parts.append(add_uv_sphere("GEO_Bust_Hair", 0.18, (0.0, 0.02, 2.035), bronze, collection, root, scale=(1.0, 0.93, 0.55), segments=18, ring_count=9))
    return root, parts


def build_obelisk_memorial(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Sculpt_ObeliskMemorial", collection)
    parts: list[bpy.types.Object] = []
    stone, stone_dark, bronze, bronze_dark = mats["stone"], mats["stone_dark"], mats["bronze"], mats["bronze_dark"]
    parts.append(add_box("GEO_Obelisk_StepBottom", (1.15, 1.15, 0.16), (0.0, 0.0, 0.08), stone_dark, collection, root, bevel=0.016))
    parts.append(add_box("GEO_Obelisk_StepMiddle", (0.95, 0.95, 0.16), (0.0, 0.0, 0.24), stone, collection, root, bevel=0.014))
    parts.append(add_box("GEO_Obelisk_StepTop", (0.75, 0.75, 0.18), (0.0, 0.0, 0.41), stone_dark, collection, root, bevel=0.014))
    parts.append(add_box("GEO_Obelisk_Pedestal", (0.62, 0.62, 0.45), (0.0, 0.0, 0.725), stone, collection, root, bevel=0.014))
    parts.append(add_box("GEO_Obelisk_PedestalCap", (0.72, 0.72, 0.08), (0.0, 0.0, 0.99), stone_dark, collection, root, bevel=0.012))
    parts.append(add_box("GEO_Obelisk_Plaque", (0.42, 0.035, 0.25), (0.0, -0.326, 0.725), bronze, collection, root, bevel=0.008))
    parts.append(add_torus("GEO_Obelisk_Wreath", 0.125, 0.022, (0.0, -0.352, 0.725), bronze_dark, collection, root, rotation=(math.radians(90.0), 0.0, 0.0), major_segments=20, minor_segments=6))
    parts.append(add_box("GEO_Obelisk_ShaftBase", (0.52, 0.52, 0.07), (0.0, 0.0, 1.065), stone_dark, collection, root, bevel=0.010))
    parts.append(add_cone("GEO_Obelisk_Shaft", 0.22, 0.11, 2.70, (0.0, 0.0, 2.45), stone, collection, root, vertices=4, rotation=(0.0, 0.0, math.radians(45.0)), bevel=0.025))
    parts.append(add_cone("GEO_Obelisk_Pyramidion", 0.13, 0.0, 0.36, (0.0, 0.0, 3.98), bronze, collection, root, vertices=4, rotation=(0.0, 0.0, math.radians(45.0)), bevel=0.012))
    return root, parts


def build_wheel(name: str, center: tuple[float, float, float], mats: dict[str, bpy.types.Material], collection: bpy.types.Collection, root: bpy.types.Object) -> bpy.types.Object:
    tire = add_cylinder(f"{name}_tire", 0.33, 0.20, center, mats["tire"], collection, root, vertices=20, rotation=(math.radians(90.0), 0.0, 0.0), bevel=0.022)
    hub = add_cylinder(f"{name}_hub", 0.10, 0.22, center, mats["metal"], collection, root, vertices=16, rotation=(math.radians(90.0), 0.0, 0.0), bevel=0.010)
    spokes = []
    for index in range(3):
        angle = index * math.pi / 3.0
        spokes.append(add_box(f"{name}_spoke_{index + 1}", (0.56, 0.035, 0.045), center, mats["metal"], collection, root, rotation=(0.0, angle, 0.0), bevel=0.006))
    return join_into(tire, [hub, *spokes], name)


def build_delivery_van(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object], dict[str, bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_DeliveryVan", collection)
    body_parts: list[bpy.types.Object] = []
    moving: dict[str, bpy.types.Object] = {}
    cream, green = mats["van_cream"], mats["van_green"]
    glass, trim, metal_dark = mats["van_glass"], mats["van_trim"], mats["metal_dark"]

    def add(name: str, size: tuple[float, float, float], center: tuple[float, float, float], mat: bpy.types.Material, *, bevel: float = 0.03, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> None:
        body_parts.append(add_box(name, size, center, mat, collection, root, bevel=bevel, rotation=rotation))

    add("GEO_Van_Chassis", (3.30, 1.55, 0.42), (0.0, 0.0, 0.63), green)
    add("GEO_Van_CargoBox", (2.10, 1.58, 1.08), (-0.55, 0.0, 1.38), cream)
    add("GEO_Van_Cab", (1.10, 1.50, 0.85), (1.00, 0.0, 1.265), cream)
    add("GEO_Van_Hood", (0.42, 1.46, 0.32), (1.38, 0.0, 0.98), cream, bevel=0.04)
    add("GEO_Van_Windshield", (0.05, 1.25, 0.55), (1.565, 0.0, 1.42), glass, bevel=0.012)
    for index, y in enumerate((-0.762, 0.762)):
        add(f"GEO_Van_SideWindow_{index + 1}", (0.80, 0.04, 0.45), (0.95, y, 1.42), glass, bevel=0.010)
        add(f"GEO_Van_MirrorArm_{index + 1}", (0.12, 0.12, 0.04), (1.30, y + (0.07 if y > 0 else -0.07), 1.47), green, bevel=0.008)
        add(f"GEO_Van_Mirror_{index + 1}", (0.08, 0.16, 0.12), (1.30, y + (0.14 if y > 0 else -0.14), 1.46), metal_dark, bevel=0.010)
    add("GEO_Van_Grille", (0.05, 0.80, 0.22), (1.605, 0.0, 0.88), metal_dark, bevel=0.010)
    for index, y in enumerate((-0.52, 0.52)):
        add(f"GEO_Van_Headlight_{index + 1}", (0.05, 0.25, 0.15), (1.615, y, 0.88), trim, bevel=0.010)
    add("GEO_Van_FrontBumper", (0.14, 1.62, 0.20), (1.675, 0.0, 0.50), metal_dark, bevel=0.020)
    add("GEO_Van_RearBumper", (0.12, 1.62, 0.16), (-1.675, 0.0, 0.48), metal_dark, bevel=0.018)
    for index, y in enumerate((-0.39, 0.39)):
        add(f"GEO_Van_RearDoor_{index + 1}", (0.04, 0.72, 1.00), (-1.605, y, 1.36), cream, bevel=0.012)
        add(f"GEO_Van_RearLight_{index + 1}", (0.04, 0.12, 0.24), (-1.635, y + (0.42 if y > 0 else -0.42), 1.05), glass, bevel=0.008)
    add("GEO_Van_RearSeam", (0.045, 0.04, 0.98), (-1.625, 0.0, 1.36), green, bevel=0.006)
    for index, y in enumerate((-0.16, 0.16)):
        add(f"GEO_Van_RearHandle_{index + 1}", (0.04, 0.10, 0.05), (-1.635, y, 1.24), metal_dark, bevel=0.006)
    for index, y in enumerate((-0.80, 0.80)):
        add(f"GEO_Van_Stripe_{index + 1}", (2.85, 0.04, 0.15), (0.0, y, 0.86), green, bevel=0.008)
    add("GEO_Van_BeaconBase", (0.26, 0.26, 0.05), (0.55, 0.0, 1.945), metal_dark, bevel=0.012)

    beacon_lens = add_cylinder("beacon_lens", 0.10, 0.14, (0.55, 0.0, 2.02), mats["beacon"], collection, root, vertices=16, bevel=0.012)
    beacon_marker = add_box("beacon_marker", (0.12, 0.045, 0.06), (0.61, 0.0, 2.02), mats["beacon"], collection, root, bevel=0.008)
    moving["beacon"] = join_into(beacon_lens, [beacon_marker], "beacon")

    wheel_positions = {
        "wheel_fl": (1.05, 0.82, 0.33),
        "wheel_fr": (1.05, -0.82, 0.33),
        "wheel_rl": (-1.05, 0.82, 0.33),
        "wheel_rr": (-1.05, -0.82, 0.33),
    }
    for name, center in wheel_positions.items():
        moving[name] = build_wheel(name, center, mats, collection, root)
    return root, body_parts, moving


def build_civic_pump(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object], dict[str, bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_CivicPump", collection)
    body_parts: list[bpy.types.Object] = []
    moving: dict[str, bpy.types.Object] = {}
    iron, bronze, stone, stone_dark = mats["pump_iron"], mats["pump_bronze"], mats["pump_stone"], mats["stone_dark"]

    def add(name: str, size: tuple[float, float, float], center: tuple[float, float, float], mat: bpy.types.Material, *, bevel: float = 0.02, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> None:
        body_parts.append(add_box(name, size, center, mat, collection, root, bevel=bevel, rotation=rotation))

    body_parts.append(add_cylinder("GEO_Pump_BaseStone", 0.42, 0.16, (0.0, 0.0, 0.08), stone, collection, root, vertices=20, bevel=0.018))
    body_parts.append(add_cylinder("GEO_Pump_BaseStoneStep", 0.36, 0.12, (0.0, 0.0, 0.22), stone_dark, collection, root, vertices=20, bevel=0.016))
    body_parts.append(add_torus("GEO_Pump_BaseRing", 0.37, 0.028, (0.0, 0.0, 0.16), stone_dark, collection, root, major_segments=24, minor_segments=6))
    body_parts.append(add_cylinder("GEO_Pump_IronFoot", 0.25, 0.18, (0.0, 0.0, 0.37), iron, collection, root, vertices=20, bevel=0.018))
    body_parts.append(add_torus("GEO_Pump_FootRing", 0.26, 0.026, (0.0, 0.0, 0.46), bronze, collection, root, major_segments=24, minor_segments=6))
    body_parts.append(add_cylinder("GEO_Pump_Body", 0.16, 1.00, (0.0, 0.0, 0.98), iron, collection, root, vertices=18, bevel=0.018))
    body_parts.append(add_torus("GEO_Pump_BodyRing", 0.18, 0.025, (0.0, 0.0, 1.16), bronze, collection, root, major_segments=22, minor_segments=6))
    body_parts.append(add_cylinder("GEO_Pump_Collar", 0.20, 0.08, (0.0, 0.0, 1.50), bronze, collection, root, vertices=18, bevel=0.014))
    body_parts.append(add_uv_sphere("GEO_Pump_Top", 0.19, (0.0, 0.0, 1.55), iron, collection, root, scale=(1.0, 1.0, 0.55), segments=18, ring_count=8))
    body_parts.append(add_cylinder("GEO_Pump_Spout", 0.055, 0.42, (0.30, 0.0, 1.12), iron, collection, root, vertices=14, rotation=(0.0, math.radians(90.0), 0.0), bevel=0.008))
    body_parts.append(add_torus("GEO_Pump_SpoutLip", 0.062, 0.018, (0.51, 0.0, 1.12), bronze, collection, root, rotation=(0.0, math.radians(90.0), 0.0), major_segments=18, minor_segments=6))
    body_parts.append(add_cylinder("GEO_Pump_SidePlug", 0.06, 0.05, (0.0, -0.185, 1.04), bronze, collection, root, vertices=14, rotation=(math.radians(90.0), 0.0, 0.0), bevel=0.008))
    body_parts.append(add_cylinder("GEO_Pump_Axle", 0.045, 0.34, (0.0, -0.28, 1.06), bronze, collection, root, vertices=14, rotation=(math.radians(90.0), 0.0, 0.0), bevel=0.008))

    flywheel_center = (0.0, -0.34, 1.06)
    rim = add_torus("flywheel_rim", 0.36, 0.035, flywheel_center, iron, collection, root, rotation=(math.radians(90.0), 0.0, 0.0), major_segments=28, minor_segments=8)
    hub = add_cylinder("flywheel_hub", 0.075, 0.12, flywheel_center, bronze, collection, root, vertices=16, rotation=(math.radians(90.0), 0.0, 0.0), bevel=0.010)
    flywheel_parts = [hub]
    for index in range(4):
        angle = index * math.pi / 4.0
        flywheel_parts.append(add_box(f"flywheel_spoke_{index + 1}", (0.70, 0.04, 0.045), flywheel_center, iron, collection, root, rotation=(0.0, angle, 0.0), bevel=0.006))
    flywheel_parts.append(add_cylinder("flywheel_crank_arm", 0.035, 0.16, (0.0, -0.43, 1.40), bronze, collection, root, vertices=12, rotation=(math.radians(90.0), 0.0, 0.0), bevel=0.006))
    flywheel_parts.append(add_uv_sphere("flywheel_crank_knob", 0.052, (0.0, -0.52, 1.40), mats["pump_handle"], collection, root, scale=(1.0, 0.85, 1.0), segments=14, ring_count=7))
    moving["flywheel"] = join_into(rim, flywheel_parts, "flywheel")
    return root, body_parts, moving


def render_single_preview(collection: bpy.types.Collection, preview_path: Path, target: Vector, size: float, color_type: str = "MATERIAL") -> bool:
    setup_preview(collection)
    scene = bpy.context.scene
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 900
    scene.display.shading.color_type = color_type
    camera = bpy.data.objects.get("PREVIEW_Camera")
    if camera is not None:
        camera.location = target + Vector((3.0, -4.0, 3.0))
        camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.data.ortho_scale = size
    return render_preview(preview_path)


def build_complex(output_dir: Path, manifest_path: Path, preview_path: Path, skip_preview: bool) -> dict:
    base.reset_scene()
    collection = base.new_collection("COL_Modeling_Complex")
    mats = build_materials()
    mats["canvas_red"] = material("MAT_Prop_Canvas_Red", (0.48, 0.015, 0.012, 1.0), 0.86)
    mats["canvas_cream"] = material("MAT_Prop_Canvas_Cream", (0.78, 0.70, 0.52, 1.0), 0.88)
    entries: list[dict] = []
    complex_assets = (
        ("msh_prop_market_stall_lod00.glb", "GEO_Prop_MarketStall", build_market_stall, COMPLEX_STORYBOARD_FILE, (-1.25, 0.0, -0.15)),
        ("msh_prop_cafe_table_lod00.glb", "GEO_Prop_CafeTable", build_cafe_table, FURNITURE_STORYBOARD_FILE, (0.55, 0.0, 0.55)),
        ("msh_prop_shelf_lod00.glb", "GEO_Prop_Shelf", build_shelf, FURNITURE_STORYBOARD_FILE, (1.55, 0.0, -0.20)),
    )
    for filename, root_name, builder, reference, preview_position in complex_assets:
        root, source_parts = builder(mats, collection)
        root.location = (0.0, 0.0, 0.0)
        bpy.context.view_layer.update()
        low, high = mesh_bounds(source_parts)
        triangles = triangle_count(source_parts)
        source_names = [obj.name for obj in source_parts]
        materials = sorted({mat.name for obj in source_parts for mat in obj.data.materials if mat is not None})
        merged = merge_static_parts(f"{root_name}_Mesh", source_parts)
        parts = [merged]
        output = output_dir / filename
        base.export_selected([root, *parts], output)
        if not output.is_file() or output.stat().st_size == 0:
            raise RuntimeError(f"No se generó {output}")
        entries.append({
            "name": root_name,
            "file": filename,
            "phase": COMPLEX_STAGE,
            "output": str(output.relative_to(ROOT)).replace("\\", "/"),
            "sha256": sha256_file(output),
            "bytes": output.stat().st_size,
            "triangles": triangles,
            "mesh_parts": len(parts),
            "source_parts": source_names,
            "materials": materials,
            "bounds_min": low,
            "bounds_max": high,
            "pivot": "root empty at (0,0,0); base z=0",
            "root": root_name,
            "parts": [obj.name for obj in parts],
            "reference": f"games/retro_rpg/assets_src/storyboards/{reference}",
            "license": "Procedural asset generated by this repository; no third-party model",
            "generator": "scripts/tools/blender_modeling_system.py",
        })
        root.location = preview_position
        bpy.context.view_layer.update()

    preview_ok = False
    if not skip_preview and entries:
        preview_ok = render_single_preview(collection, preview_path, Vector((0.0, 0.0, 1.05)), 6.8)

    manifest = {
        "tool": "blender_modeling_system",
        "phase": COMPLEX_STAGE,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "blender_version": bpy.app.version_string,
        "storyboards": sorted({entry["reference"] for entry in entries}),
        "style": "mid-poly caricaturizado; ensamblajes estáticos fusionados; pivote base z=0; 1 m = 1 unidad",
        "preview": str(preview_path.relative_to(ROOT)).replace("\\", "/") if preview_ok else None,
        "props": entries,
    }
    write_phase_manifest(manifest_path, COMPLEX_STAGE, manifest)
    return {"manifest": manifest, "entries": entries, "preview_ok": preview_ok}


def build_buildings(output_dir: Path, manifest_path: Path, preview_path: Path, skip_preview: bool) -> dict:
    entries: list[dict] = []
    collection = None
    for detail in (2, 1, 0):
        base.reset_scene()
        collection = base.new_collection(f"COL_Modeling_EuroTown_LOD{detail}")
        image = build_eurotown_atlas(EURO_ATLAS_PATH)
        atlas_material = base.make_atlas_material("MAT_Bldg_EuroTown_Atlas", image)
        root, source_parts = build_euro_townhouse(detail, atlas_material, collection)
        root.location = (0.0, 0.0, 0.0)
        bpy.context.view_layer.update()
        low, high = mesh_bounds(source_parts)
        triangles = triangle_count(source_parts)
        source_names = [obj.name for obj in source_parts]
        materials = sorted({mat.name for obj in source_parts for mat in obj.data.materials if mat is not None})
        merged = merge_static_parts("GEO_Bldg_EuroTownhouse_Mesh", source_parts)
        parts = [merged]
        filename = f"msh_bldg_euro_townhouse_lod{detail:02d}.glb"
        output = output_dir / filename
        base.export_selected([root, *parts], output)
        if not output.is_file() or output.stat().st_size == 0:
            raise RuntimeError(f"No se generó {output}")
        entries.append({
            "name": "GEO_Bldg_EuroTownhouse",
            "file": filename,
            "phase": BUILDING_STAGE,
            "typology": "eurotown",
            "lod": detail,
            "output": str(output.relative_to(ROOT)).replace("\\", "/"),
            "sha256": sha256_file(output),
            "bytes": output.stat().st_size,
            "triangles": triangles,
            "mesh_parts": len(parts),
            "source_parts": source_names,
            "materials": materials,
            "atlas": str(EURO_ATLAS_PATH.relative_to(ROOT)).replace("\\", "/"),
            "bounds_min": low,
            "bounds_max": high,
            "pivot": "root empty at (0,0,0); base z=0",
            "root": "GEO_Bldg_EuroTownhouse",
            "parts": [obj.name for obj in parts],
            "reference": f"games/retro_rpg/assets_src/storyboards/{BUILDING_STORYBOARD_FILE}",
            "license": "Procedural asset generated by this repository; no third-party model",
            "generator": "scripts/tools/blender_modeling_system.py",
        })
    entries.sort(key=lambda entry: entry["lod"])

    preview_ok = False
    if not skip_preview and collection is not None:
        preview_ok = render_single_preview(collection, preview_path, Vector((0.0, 0.0, 3.8)), 9.0, "TEXTURE")

    manifest = {
        "tool": "blender_modeling_system",
        "phase": BUILDING_STAGE,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "blender_version": bpy.app.version_string,
        "storyboards": [f"games/retro_rpg/assets_src/storyboards/{BUILDING_STORYBOARD_FILE}"],
        "typology": "eurotown",
        "atlas": str(EURO_ATLAS_PATH.relative_to(ROOT)).replace("\\", "/"),
        "atlas_size": 512,
        "material": "MAT_Bldg_EuroTown_Atlas",
        "lod_count": len(entries),
        "style": "mid-poly caricaturizado; edificio modular de 3 calles x 2 plantas + ático; atlas compartido; pivote base z=0; 1 m = 1 unidad",
        "preview": str(preview_path.relative_to(ROOT)).replace("\\", "/") if preview_ok else None,
        "props": entries,
    }
    write_phase_manifest(manifest_path, BUILDING_STAGE, manifest)
    return {"manifest": manifest, "entries": entries, "preview_ok": preview_ok}


def build_sculptures(output_dir: Path, manifest_path: Path, preview_path: Path, skip_preview: bool) -> dict:
    base.reset_scene()
    collection = base.new_collection("COL_Modeling_Sculptures")
    mats = build_materials()
    mats["stone"] = material("MAT_Sculpt_Stone", (0.30, 0.29, 0.27, 1.0), 0.90)
    mats["stone_dark"] = material("MAT_Sculpt_Stone_Dark", (0.13, 0.13, 0.12, 1.0), 0.92)
    mats["bronze"] = material("MAT_Sculpt_Bronze", (0.12, 0.065, 0.022, 1.0), 0.46, 0.80)
    mats["bronze_dark"] = material("MAT_Sculpt_Bronze_Dark", (0.04, 0.02, 0.007, 1.0), 0.52, 0.75)
    mats["gold"] = material("MAT_Sculpt_Gold", (0.42, 0.27, 0.06, 1.0), 0.32, 0.90)
    entries: list[dict] = []
    sculpture_assets = (
        ("msh_sculpt_bust_mayor_lod00.glb", "GEO_Sculpt_BustMayor", build_bust_mayor, (-0.75, 0.0, 0.0)),
        ("msh_sculpt_obelisk_memorial_lod00.glb", "GEO_Sculpt_ObeliskMemorial", build_obelisk_memorial, (0.75, 0.0, 0.0)),
    )
    for filename, root_name, builder, preview_position in sculpture_assets:
        root, source_parts = builder(mats, collection)
        root.location = (0.0, 0.0, 0.0)
        bpy.context.view_layer.update()
        low, high = mesh_bounds(source_parts)
        triangles = triangle_count(source_parts)
        source_names = [obj.name for obj in source_parts]
        materials = sorted({mat.name for obj in source_parts for mat in obj.data.materials if mat is not None})
        merged = merge_static_parts(f"{root_name}_Mesh", source_parts)
        parts = [merged]
        output = output_dir / filename
        base.export_selected([root, *parts], output)
        if not output.is_file() or output.stat().st_size == 0:
            raise RuntimeError(f"No se generó {output}")
        entries.append({
            "name": root_name,
            "file": filename,
            "phase": SCULPTURE_STAGE,
            "output": str(output.relative_to(ROOT)).replace("\\", "/"),
            "sha256": sha256_file(output),
            "bytes": output.stat().st_size,
            "triangles": triangles,
            "mesh_parts": len(parts),
            "source_parts": source_names,
            "materials": materials,
            "bounds_min": low,
            "bounds_max": high,
            "pivot": "root empty at (0,0,0); base z=0",
            "root": root_name,
            "parts": [obj.name for obj in parts],
            "reference": f"games/retro_rpg/assets_src/storyboards/{SCULPTURE_STORYBOARD_FILE}",
            "license": "Procedural asset generated by this repository; no third-party model",
            "generator": "scripts/tools/blender_modeling_system.py",
        })
        root.location = preview_position
        bpy.context.view_layer.update()

    preview_ok = False
    if not skip_preview and entries:
        preview_ok = render_single_preview(collection, preview_path, Vector((0.0, 0.0, 2.0)), 5.8)

    manifest = {
        "tool": "blender_modeling_system",
        "phase": SCULPTURE_STAGE,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "blender_version": bpy.app.version_string,
        "storyboards": [f"games/retro_rpg/assets_src/storyboards/{SCULPTURE_STORYBOARD_FILE}"],
        "style": "mid-poly caricaturizado; escultura/monumento estático fusionado; pivote base z=0; 1 m = 1 unidad",
        "preview": str(preview_path.relative_to(ROOT)).replace("\\", "/") if preview_ok else None,
        "props": entries,
    }
    write_phase_manifest(manifest_path, SCULPTURE_STAGE, manifest)
    return {"manifest": manifest, "entries": entries, "preview_ok": preview_ok}


def build_character_nieves(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = bpy.data.objects.new("GEO_Char_Nieves", None)
    collection.objects.link(root)
    armature_data = bpy.data.armatures.new("NievesRigData")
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

    def add_part(name: str, kind: str, location: tuple[float, float, float], scale: tuple[float, float, float], mat: bpy.types.Material, bone_name: str, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0), segments: int = 14, rings: int = 8) -> bpy.types.Object:
        bpy.ops.object.select_all(action="DESELECT")
        if kind == "sphere":
            bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=location)
        elif kind == "cube":
            bpy.ops.mesh.primitive_cube_add(size=2.0, location=location)
        elif kind == "cylinder":
            bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=1.0, depth=2.0, location=location)
        elif kind == "cone":
            bpy.ops.mesh.primitive_cone_add(vertices=segments, radius1=1.0, radius2=0.68, depth=2.0, location=location)
        elif kind == "torus":
            bpy.ops.mesh.primitive_torus_add(major_radius=1.0, minor_radius=0.16, major_segments=segments, minor_segments=rings, location=location)
        else:
            raise ValueError(kind)
        obj = bpy.context.object
        obj.name = name
        obj.scale = scale
        obj.rotation_euler = rotation
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if kind != "cube":
            bpy.ops.object.shade_smooth()
        obj.data.materials.append(mat)
        group = obj.vertex_groups.new(name=bone_name)
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        modifier = obj.modifiers.new("Armature", "ARMATURE")
        modifier.object = rig
        base.move_to_collection(obj, collection)
        obj.parent = rig
        parts.append(obj)
        return obj

    add_part("GEO_Nieves_CardiganTorso", "sphere", (0.0, -0.005, 1.09), (0.245, 0.18, 0.25), mats["nieves_cardigan"], "chest")
    add_part("GEO_Nieves_CardiganWaist", "sphere", (0.0, -0.005, 0.965), (0.225, 0.165, 0.16), mats["nieves_cardigan"], "spine")
    add_part("GEO_Nieves_BlouseFront", "sphere", (0.0, -0.168, 1.12), (0.105, 0.04, 0.19), mats["nieves_blouse"], "chest")
    add_part("GEO_Nieves_CollarL", "cube", (0.06, -0.165, 1.25), (0.06, 0.025, 0.035), mats["nieves_blouse"], "chest", (0.0, 0.35, 0.0))
    add_part("GEO_Nieves_CollarR", "cube", (-0.06, -0.165, 1.25), (0.06, 0.025, 0.035), mats["nieves_blouse"], "chest", (0.0, -0.35, 0.0))
    for index, z in enumerate((1.02, 0.94, 0.86)):
        add_part(f"GEO_Nieves_CardiganButton_{index + 1}", "sphere", (0.075, -0.188 if index == 0 else -0.18, z), (0.02, 0.015, 0.02), mats["nieves_button"], "chest" if index == 0 else "spine")
    add_part("GEO_Nieves_Skirt", "cone", (0.0, 0.0, 0.68), (0.255, 0.19, 0.29), mats["nieves_skirt"], "hips", segments=20)
    add_part("GEO_Nieves_Neck", "sphere", (0.0, 0.0, 1.29), (0.085, 0.085, 0.07), mats["nieves_skin"], "head")
    for side, sign in (("l", 1.0), ("r", -1.0)):
        add_part(f"GEO_Nieves_UpperArm_{side}", "sphere", (0.39 * sign, 0.0, 1.19), (0.155, 0.105, 0.10), mats["nieves_cardigan"], f"upperarm.{side}")
        add_part(f"GEO_Nieves_LowerArm_{side}", "sphere", (0.61 * sign, 0.0, 1.19), (0.13, 0.09, 0.09), mats["nieves_cardigan"], f"lowerarm.{side}")
        add_part(f"GEO_Nieves_Cuff_{side}", "sphere", (0.73 * sign, 0.0, 1.19), (0.05, 0.075, 0.075), mats["nieves_blouse"], f"wrist.{side}")
        add_part(f"GEO_Nieves_Hand_{side}", "sphere", (0.82 * sign, 0.0, 1.19), (0.075, 0.065, 0.065), mats["nieves_skin"], f"wrist.{side}")
        add_part(f"GEO_Nieves_Thigh_{side}", "sphere", (0.105 * sign, 0.0, 0.58), (0.095, 0.10, 0.20), mats["nieves_skin"], f"upperleg.{side}")
        add_part(f"GEO_Nieves_Shin_{side}", "sphere", (0.105 * sign, 0.0, 0.27), (0.07, 0.075, 0.18), mats["nieves_skin"], f"lowerleg.{side}")
        add_part(f"GEO_Nieves_Shoe_{side}", "sphere", (0.105 * sign, -0.06, 0.055), (0.07, 0.135, 0.055), mats["nieves_shoe"], f"foot.{side}")
    add_part("GEO_Nieves_Head", "sphere", (0.0, -0.015, 1.47), (0.205, 0.195, 0.205), mats["nieves_skin"], "head", segments=20, rings=12)
    add_part("GEO_Nieves_HairBack", "sphere", (0.0, 0.045, 1.50), (0.215, 0.205, 0.20), mats["nieves_hair"], "head", segments=18, rings=10)
    add_part("GEO_Nieves_HairTop", "sphere", (0.0, -0.02, 1.585), (0.205, 0.19, 0.10), mats["nieves_hair"], "head")
    add_part("GEO_Nieves_HairBun", "sphere", (0.02, 0.18, 1.685), (0.10, 0.10, 0.09), mats["nieves_hair"], "head")
    for side, sign in (("l", 1.0), ("r", -1.0)):
        add_part(f"GEO_Nieves_HairSide_{side}", "sphere", (0.16 * sign, -0.08, 1.555), (0.055, 0.10, 0.10), mats["nieves_hair"], "head")
        add_part(f"GEO_Nieves_Ear_{side}", "sphere", (0.205 * sign, -0.005, 1.45), (0.05, 0.04, 0.07), mats["nieves_skin"], "head")
        add_part(f"GEO_Nieves_Earring_{side}", "sphere", (0.225 * sign, -0.015, 1.385), (0.028, 0.02, 0.038), mats["nieves_gold"], "head")
        add_part(f"GEO_Nieves_Cheek_{side}", "sphere", (0.11 * sign, -0.175, 1.40), (0.04, 0.022, 0.03), mats["nieves_blush"], "head")
        add_part(f"GEO_Nieves_EyeWhite_{side}", "sphere", (0.082 * sign, -0.195, 1.505), (0.055, 0.042, 0.062), mats["nieves_eye_white"], "head")
        add_part(f"GEO_Nieves_Iris_{side}", "sphere", (0.082 * sign, -0.232, 1.505), (0.028, 0.018, 0.034), mats["nieves_iris"], "head")
        add_part(f"GEO_Nieves_Pupil_{side}", "sphere", (0.082 * sign, -0.245, 1.505), (0.014, 0.01, 0.02), mats["nieves_pupil"], "head")
        add_part(f"GEO_Nieves_Glint_{side}", "sphere", (0.074 * sign, -0.253, 1.521), (0.007, 0.005, 0.008), mats["nieves_eye_white"], "head")
        add_part(f"GEO_Nieves_Brow_{side}", "sphere", (0.082 * sign, -0.215, 1.585), (0.06, 0.02, 0.018), mats["nieves_brow"], "head", (0.0, 0.20 * sign, 0.0))
        add_part(f"GEO_Nieves_GlassesRim_{side}", "torus", (0.082 * sign, -0.234, 1.505), (0.062, 0.062, 0.062), mats["nieves_gold"], "head", (math.radians(90.0), 0.0, 0.0), segments=18, rings=8)
        add_part(f"GEO_Nieves_GlassesTemple_{side}", "cube", (0.165 * sign, -0.165, 1.505), (0.008, 0.075, 0.008), mats["nieves_gold"], "head")
    add_part("GEO_Nieves_GlassesBridge", "cube", (0.0, -0.238, 1.51), (0.03, 0.012, 0.01), mats["nieves_gold"], "head")
    add_part("GEO_Nieves_Nose", "sphere", (0.0, -0.212, 1.44), (0.048, 0.058, 0.05), mats["nieves_skin_dark"], "head")
    add_part("GEO_Nieves_Mouth", "sphere", (0.0, -0.205, 1.345), (0.06, 0.018, 0.018), mats["nieves_lips"], "head")
    add_part("GEO_Nieves_HairFringe", "sphere", (0.0, -0.155, 1.61), (0.16, 0.08, 0.055), mats["nieves_hair"], "head", (math.radians(-12.0), 0.0, 0.0))

    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = "GEO_Nieves_Body"
    body.data.name = "GEO_Nieves_Body"
    body.parent = rig
    for modifier in list(body.modifiers):
        if modifier.type != "ARMATURE":
            body.modifiers.remove(modifier)
    if not any(modifier.type == "ARMATURE" for modifier in body.modifiers):
        modifier = body.modifiers.new("Armature", "ARMATURE")
        modifier.object = rig
    return root, [rig, body]


def build_machines(output_dir: Path, manifest_path: Path, preview_path: Path, skip_preview: bool) -> dict:
    base.reset_scene()
    collection = base.new_collection("COL_Modeling_Machines")
    mats = build_materials()
    mats["van_cream"] = material("MAT_Van_Cream", (0.58, 0.52, 0.36, 1.0), 0.52)
    mats["van_green"] = material("MAT_Van_Green", (0.035, 0.12, 0.065, 1.0), 0.52)
    mats["van_glass"] = material("MAT_Van_Glass", (0.04, 0.08, 0.12, 1.0), 0.16)
    mats["van_trim"] = material("MAT_Van_Trim", (0.62, 0.61, 0.57, 1.0), 0.34, 0.35)
    mats["tire"] = material("MAT_Van_Tire", (0.015, 0.015, 0.018, 1.0), 0.92)
    mats["beacon"] = material("MAT_Van_Beacon", (0.90, 0.30, 0.025, 1.0), 0.25)
    mats["pump_iron"] = material("MAT_Pump_Iron", (0.10, 0.085, 0.065, 1.0), 0.50, 0.65)
    mats["pump_bronze"] = material("MAT_Pump_Bronze", (0.22, 0.12, 0.05, 1.0), 0.42, 0.75)
    mats["pump_stone"] = material("MAT_Pump_Stone", (0.30, 0.29, 0.27, 1.0), 0.90)
    mats["stone_dark"] = material("MAT_Pump_Stone_Dark", (0.13, 0.13, 0.12, 1.0), 0.92)
    mats["pump_handle"] = material("MAT_Pump_Handle", (0.32, 0.075, 0.035, 1.0), 0.55)
    entries: list[dict] = []
    machine_assets = (
        ("msh_prop_delivery_van_lod00.glb", "GEO_Prop_DeliveryVan", "GEO_Van_Body", "vehicle", build_delivery_van, (-0.65, 0.0, 0.0)),
        ("msh_prop_civic_pump_lod00.glb", "GEO_Prop_CivicPump", "GEO_Pump_Body", "machine", build_civic_pump, (2.20, 0.0, 0.45)),
    )
    for filename, root_name, body_name, kind, builder, preview_position in machine_assets:
        root, body_parts, moving = builder(mats, collection)
        root.location = (0.0, 0.0, 0.0)
        bpy.context.view_layer.update()
        all_parts = [*body_parts, *moving.values()]
        low, high = mesh_bounds(all_parts)
        triangles = triangle_count(all_parts)
        source_names = [obj.name for obj in body_parts]
        materials = sorted({mat.name for obj in all_parts for mat in obj.data.materials if mat is not None})
        pivots = {
            name: [round(value, 4) for value in obj.matrix_world.translation]
            for name, obj in moving.items()
        }
        body_mesh = join_into(body_parts[0], body_parts[1:], body_name)
        set_origin_to_world(body_mesh)
        objects = [root, body_mesh, *moving.values()]
        output = output_dir / filename
        base.export_selected(objects, output)
        if not output.is_file() or output.stat().st_size == 0:
            raise RuntimeError(f"No se generó {output}")
        entries.append({
            "name": root_name,
            "file": filename,
            "phase": MACHINE_STAGE,
            "kind": kind,
            "output": str(output.relative_to(ROOT)).replace("\\", "/"),
            "sha256": sha256_file(output),
            "bytes": output.stat().st_size,
            "triangles": triangles,
            "mesh_parts": len(objects) - 1,
            "body_mesh": body_mesh.name,
            "source_parts": source_names,
            "moving_parts": sorted(moving.keys()),
            "pivots": pivots,
            "animations_in_blender": False,
            "materials": materials,
            "bounds_min": low,
            "bounds_max": high,
            "pivot": "root empty at (0,0,0); base z=0; piezas móviles con origen en su eje de giro",
            "root": root_name,
            "parts": [obj.name for obj in objects[1:]],
            "reference": f"games/retro_rpg/assets_src/storyboards/{MACHINE_STORYBOARD_FILE}",
            "license": "Procedural asset generated by this repository; no third-party model",
            "generator": "scripts/tools/blender_modeling_system.py",
        })
        root.location = preview_position
        bpy.context.view_layer.update()

    preview_ok = False
    if not skip_preview and entries:
        preview_ok = render_single_preview(collection, preview_path, Vector((0.25, 0.0, 1.0)), 7.0)

    manifest = {
        "tool": "blender_modeling_system",
        "phase": MACHINE_STAGE,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "blender_version": bpy.app.version_string,
        "storyboards": [f"games/retro_rpg/assets_src/storyboards/{MACHINE_STORYBOARD_FILE}"],
        "style": "mid-poly caricaturizado; cuerpo estático fusionado + piezas móviles separadas con pivotes; sin armature/keyframes; 1 m = 1 unidad",
        "preview": str(preview_path.relative_to(ROOT)).replace("\\", "/") if preview_ok else None,
        "props": entries,
    }
    write_phase_manifest(manifest_path, MACHINE_STAGE, manifest)
    return {"manifest": manifest, "entries": entries, "preview_ok": preview_ok}


def build_character_roque(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = bpy.data.objects.new("GEO_Char_Roque", None)
    collection.objects.link(root)
    armature_data = bpy.data.armatures.new("RoqueRigData")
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

    def add_part(name: str, kind: str, location: tuple[float, float, float], scale: tuple[float, float, float], mat: bpy.types.Material, bone_name: str, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0), segments: int = 14, rings: int = 8) -> bpy.types.Object:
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
        if kind != "cube":
            bpy.ops.object.shade_smooth()
        obj.data.materials.append(mat)
        group = obj.vertex_groups.new(name=bone_name)
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        modifier = obj.modifiers.new("Armature", "ARMATURE")
        modifier.object = rig
        base.move_to_collection(obj, collection)
        obj.parent = rig
        parts.append(obj)
        return obj

    add_part("GEO_Roque_Torso", "sphere", (0.0, -0.02, 1.07), (0.31, 0.235, 0.29), mats["roque_waistcoat"], "chest")
    add_part("GEO_Roque_Belly", "sphere", (0.0, -0.04, 0.91), (0.275, 0.22, 0.19), mats["roque_waistcoat"], "spine")
    add_part("GEO_Roque_ShirtFront", "sphere", (0.0, -0.235, 1.15), (0.105, 0.035, 0.19), mats["roque_shirt"], "chest")
    add_part("GEO_Roque_CollarL", "cube", (0.065, -0.19, 1.29), (0.055, 0.028, 0.038), mats["roque_shirt"], "chest", (0.0, 0.35, 0.0))
    add_part("GEO_Roque_CollarR", "cube", (-0.065, -0.19, 1.29), (0.055, 0.028, 0.038), mats["roque_shirt"], "chest", (0.0, -0.35, 0.0))
    for index, z in enumerate((1.08, 1.00, 0.92)):
        add_part(f"GEO_Roque_Button_{index + 1}", "sphere", (0.045, -0.268 if index == 0 else -0.255, z), (0.022, 0.015, 0.022), mats["roque_button"], "chest" if index == 0 else "spine")
    add_part("GEO_Roque_Neckerchief", "sphere", (0.0, -0.185, 1.30), (0.125, 0.045, 0.055), mats["roque_red"], "chest")
    add_part("GEO_Roque_NeckerchiefTail", "cube", (0.05, -0.235, 1.215), (0.045, 0.022, 0.09), mats["roque_red"], "chest", (0.0, -0.25, 0.15))
    add_part("GEO_Roque_Apron", "sphere", (0.0, -0.225, 0.86), (0.235, 0.045, 0.33), mats["roque_apron"], "spine")
    add_part("GEO_Roque_ApronPocket", "cube", (0.0, -0.27, 0.83), (0.13, 0.018, 0.075), mats["roque_apron_dark"], "spine")
    add_part("GEO_Roque_ApronTie", "sphere", (0.0, -0.23, 1.05), (0.245, 0.02, 0.03), mats["roque_apron_dark"], "spine")
    add_part("GEO_Roque_Hips", "sphere", (0.0, 0.0, 0.77), (0.24, 0.19, 0.14), mats["roque_trousers"], "hips")
    add_part("GEO_Roque_Neck", "sphere", (0.0, 0.0, 1.31), (0.10, 0.095, 0.08), mats["roque_skin"], "head")
    for side, sign in (("l", 1.0), ("r", -1.0)):
        add_part(f"GEO_Roque_UpperArm_{side}", "sphere", (0.39 * sign, 0.0, 1.19), (0.17, 0.115, 0.115), mats["roque_shirt"], f"upperarm.{side}")
        add_part(f"GEO_Roque_SleeveRoll_{side}", "sphere", (0.51 * sign, 0.0, 1.19), (0.09, 0.115, 0.115), mats["roque_shirt"], f"lowerarm.{side}")
        add_part(f"GEO_Roque_LowerArm_{side}", "sphere", (0.64 * sign, 0.0, 1.19), (0.14, 0.095, 0.095), mats["roque_skin"], f"lowerarm.{side}")
        add_part(f"GEO_Roque_Hand_{side}", "sphere", (0.82 * sign, 0.0, 1.19), (0.085, 0.075, 0.07), mats["roque_skin"], f"wrist.{side}")
        add_part(f"GEO_Roque_Thigh_{side}", "sphere", (0.11 * sign, 0.0, 0.59), (0.115, 0.115, 0.21), mats["roque_trousers"], f"upperleg.{side}")
        add_part(f"GEO_Roque_Shin_{side}", "sphere", (0.11 * sign, 0.0, 0.27), (0.085, 0.085, 0.19), mats["roque_trousers"], f"lowerleg.{side}")
        add_part(f"GEO_Roque_Shoe_{side}", "sphere", (0.11 * sign, -0.06, 0.055), (0.075, 0.145, 0.055), mats["roque_shoe"], f"foot.{side}")
    add_part("GEO_Roque_Head", "sphere", (0.0, -0.02, 1.50), (0.215, 0.205, 0.205), mats["roque_skin"], "head", segments=20, rings=12)
    add_part("GEO_Roque_HairBack", "sphere", (0.0, 0.055, 1.55), (0.22, 0.19, 0.17), mats["roque_hair"], "head", segments=18, rings=10)
    add_part("GEO_Roque_HairTop", "sphere", (0.0, -0.015, 1.615), (0.21, 0.19, 0.13), mats["roque_hair"], "head")
    add_part("GEO_Roque_HairSideL", "sphere", (0.17, -0.03, 1.52), (0.065, 0.12, 0.10), mats["roque_hair"], "head")
    add_part("GEO_Roque_HairSideR", "sphere", (-0.17, -0.03, 1.52), (0.065, 0.12, 0.10), mats["roque_hair"], "head")
    for side, sign in (("l", 1.0), ("r", -1.0)):
        add_part(f"GEO_Roque_Ear_{side}", "sphere", (0.215 * sign, -0.01, 1.48), (0.052, 0.042, 0.07), mats["roque_skin"], "head")
        add_part(f"GEO_Roque_Cheek_{side}", "sphere", (0.115 * sign, -0.18, 1.43), (0.048, 0.028, 0.035), mats["roque_blush"], "head")
        add_part(f"GEO_Roque_EyeWhite_{side}", "sphere", (0.082 * sign, -0.20, 1.535), (0.055, 0.042, 0.062), mats["roque_eye_white"], "head")
        add_part(f"GEO_Roque_Iris_{side}", "sphere", (0.082 * sign, -0.236, 1.535), (0.028, 0.018, 0.034), mats["roque_iris"], "head")
        add_part(f"GEO_Roque_Pupil_{side}", "sphere", (0.082 * sign, -0.25, 1.535), (0.014, 0.01, 0.02), mats["roque_pupil"], "head")
        add_part(f"GEO_Roque_Glint_{side}", "sphere", (0.074 * sign, -0.258, 1.551), (0.007, 0.005, 0.008), mats["roque_eye_white"], "head")
        add_part(f"GEO_Roque_Brow_{side}", "sphere", (0.082 * sign, -0.22, 1.61), (0.07, 0.025, 0.024), mats["roque_brow"], "head", (0.0, 0.22 * sign, 0.0))
        add_part(f"GEO_Roque_Moustache_{side}", "sphere", (0.065 * sign, -0.238, 1.43), (0.09, 0.04, 0.038), mats["roque_hair"], "head", (0.0, 0.18 * sign, 0.0))
    add_part("GEO_Roque_Nose", "sphere", (0.0, -0.232, 1.475), (0.062, 0.072, 0.062), mats["roque_skin_dark"], "head")
    add_part("GEO_Roque_Mouth", "sphere", (0.0, -0.208, 1.375), (0.07, 0.02, 0.02), mats["roque_lips"], "head")

    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = "GEO_Roque_Body"
    body.data.name = "GEO_Roque_Body"
    body.parent = rig
    for modifier in list(body.modifiers):
        if modifier.type != "ARMATURE":
            body.modifiers.remove(modifier)
    if not any(modifier.type == "ARMATURE" for modifier in body.modifiers):
        modifier = body.modifiers.new("Armature", "ARMATURE")
        modifier.object = rig
    return root, [rig, body]


def build_roque(output_dir: Path, manifest_path: Path, preview_path: Path, skip_preview: bool) -> dict:
    base.reset_scene()
    collection = base.new_collection("COL_Modeling_Roque")
    mats = build_materials()
    mats["roque_skin"] = material("MAT_Roque_Skin", (0.84, 0.58, 0.43, 1.0), 0.62)
    mats["roque_skin_dark"] = material("MAT_Roque_Skin_Dark", (0.76, 0.46, 0.34, 1.0), 0.64)
    mats["roque_blush"] = material("MAT_Roque_Blush", (0.80, 0.36, 0.30, 1.0), 0.70)
    mats["roque_hair"] = material("MAT_Roque_Hair", (0.34, 0.32, 0.29, 1.0), 0.62)
    mats["roque_shirt"] = material("MAT_Roque_Shirt", (0.88, 0.85, 0.76, 1.0), 0.60)
    mats["roque_waistcoat"] = material("MAT_Roque_Waistcoat", (0.12, 0.065, 0.035, 1.0), 0.66)
    mats["roque_red"] = material("MAT_Roque_Neckerchief", (0.55, 0.055, 0.035, 1.0), 0.62)
    mats["roque_apron"] = material("MAT_Roque_Apron", (0.62, 0.53, 0.37, 1.0), 0.82)
    mats["roque_apron_dark"] = material("MAT_Roque_Apron_Dark", (0.42, 0.34, 0.23, 1.0), 0.84)
    mats["roque_trousers"] = material("MAT_Roque_Trousers", (0.055, 0.06, 0.075, 1.0), 0.68)
    mats["roque_shoe"] = material("MAT_Roque_Shoe", (0.10, 0.05, 0.025, 1.0), 0.44)
    mats["roque_button"] = material("MAT_Roque_Button", (0.58, 0.48, 0.27, 1.0), 0.34, 0.55)
    mats["roque_eye_white"] = material("MAT_Roque_Eye_White", (0.96, 0.95, 0.91, 1.0), 0.35)
    mats["roque_iris"] = material("MAT_Roque_Iris", (0.22, 0.14, 0.065, 1.0), 0.32)
    mats["roque_pupil"] = material("MAT_Roque_Pupil", (0.012, 0.012, 0.015, 1.0), 0.30)
    mats["roque_brow"] = material("MAT_Roque_Brow", (0.28, 0.26, 0.23, 1.0), 0.75)
    mats["roque_lips"] = material("MAT_Roque_Lips", (0.48, 0.18, 0.15, 1.0), 0.55)
    root, char_objects = build_character_roque(mats, collection)
    rig, body = char_objects[0], char_objects[1]
    root.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()
    low, high = mesh_bounds([body])
    triangles = triangle_count([body])
    mats_used = sorted({mat.name for mat in body.data.materials if mat is not None})
    bones = ["root", "hips", "spine", "chest", "head"]
    for side in ("l", "r"):
        bones.extend([
            f"upperarm.{side}", f"lowerarm.{side}", f"wrist.{side}",
            f"upperleg.{side}", f"lowerleg.{side}", f"foot.{side}", f"toes.{side}",
        ])
    filename = "msh_char_roque_lod00.glb"
    output = output_dir / filename
    base.export_selected([root, rig, body], output, animations=False, apply=False)
    if not output.is_file() or output.stat().st_size == 0:
        raise RuntimeError(f"No se generó {output}")
    entry = {
        "name": "GEO_Char_Roque",
        "file": filename,
        "phase": ROQUE_STAGE,
        "output": str(output.relative_to(ROOT)).replace("\\", "/"),
        "sha256": sha256_file(output),
        "bytes": output.stat().st_size,
        "triangles": triangles,
        "mesh_parts": 1,
        "source_parts": [body.name],
        "materials": mats_used,
        "bounds_min": low,
        "bounds_max": high,
        "pivot": "root empty at (0,0,0); pies en z=0; huesos KayKit",
        "root": "GEO_Char_Roque",
        "armature": "Rig",
        "body_mesh": "GEO_Roque_Body",
        "bones": bones,
        "animations_in_blender": False,
        "retarget_bone_map": "res://assets/rigs/res_rig_kaykit_humanoid.tres",
        "shared_animation_library": "res://assets/animations/res_anim_humanoid_core.tres",
        "parts": [rig.name, body.name],
        "reference": f"games/retro_rpg/assets_src/storyboards/{ROQUE_STORYBOARD_FILE}",
        "license": "Procedural asset generated by this repository; no third-party model",
        "generator": "scripts/tools/blender_modeling_system.py",
    }
    entries = [entry]
    preview_ok = False
    if not skip_preview:
        preview_ok = render_single_preview(collection, preview_path, Vector((0.0, 0.0, 0.95)), 2.45)
    manifest = {
        "tool": "blender_modeling_system",
        "phase": ROQUE_STAGE,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "blender_version": bpy.app.version_string,
        "storyboards": [f"games/retro_rpg/assets_src/storyboards/{ROQUE_STORYBOARD_FILE}"],
        "style": "mid-poly caricaturizado; rig humanoid KayKit (19 huesos), pivote en pies, SIN keyframes en Blender; animación compartida por librería",
        "preview": str(preview_path.relative_to(ROOT)).replace("\\", "/") if preview_ok else None,
        "props": entries,
    }
    write_phase_manifest(manifest_path, ROQUE_STAGE, manifest)
    return {"manifest": manifest, "entries": entries, "preview_ok": preview_ok}


def build_character_protagonist(mats: dict[str, bpy.types.Material], collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = bpy.data.objects.new("GEO_Char_Protagonist", None)
    collection.objects.link(root)
    armature_data = bpy.data.armatures.new("ProtagonistRigData")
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

    def add_part(name: str, kind: str, location: tuple[float, float, float], scale: tuple[float, float, float], mat: bpy.types.Material, bone_name: str, rotation: tuple[float, float, float] = (0.0, 0.0, 0.0), segments: int = 14, rings: int = 8) -> bpy.types.Object:
        bpy.ops.object.select_all(action="DESELECT")
        if kind == "sphere":
            bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=location)
        elif kind == "cube":
            bpy.ops.mesh.primitive_cube_add(size=2.0, location=location)
        else:
            raise ValueError(kind)
        obj = bpy.context.object
        obj.name = name
        obj.scale = scale
        obj.rotation_euler = rotation
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        if kind != "cube":
            bpy.ops.object.shade_smooth()
        obj.data.materials.append(mat)
        group = obj.vertex_groups.new(name=bone_name)
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        modifier = obj.modifiers.new("Armature", "ARMATURE")
        modifier.object = rig
        base.move_to_collection(obj, collection)
        obj.parent = rig
        parts.append(obj)
        return obj

    add_part("GEO_Protagonist_CoatTorso", "sphere", (0.0, -0.01, 1.08), (0.255, 0.19, 0.27), mats["protagonist_coat"], "chest")
    add_part("GEO_Protagonist_CoatWaist", "sphere", (0.0, 0.0, 0.91), (0.235, 0.18, 0.18), mats["protagonist_coat"], "spine")
    add_part("GEO_Protagonist_ShirtFront", "sphere", (0.0, -0.185, 1.15), (0.095, 0.035, 0.19), mats["protagonist_shirt"], "chest")
    add_part("GEO_Protagonist_LapelL", "cube", (0.095, -0.185, 1.20), (0.045, 0.03, 0.16), mats["protagonist_coat_dark"], "chest", (0.0, 0.25, 0.0))
    add_part("GEO_Protagonist_LapelR", "cube", (-0.095, -0.185, 1.20), (0.045, 0.03, 0.16), mats["protagonist_coat_dark"], "chest", (0.0, -0.25, 0.0))
    add_part("GEO_Protagonist_Belt", "sphere", (0.0, -0.185, 0.99), (0.18, 0.035, 0.035), mats["protagonist_coat_dark"], "spine")
    add_part("GEO_Protagonist_Buckle", "cube", (0.0, -0.225, 0.99), (0.035, 0.012, 0.03), mats["protagonist_metal"], "spine")
    add_part("GEO_Protagonist_CoatSkirt", "sphere", (0.0, 0.0, 0.79), (0.25, 0.19, 0.20), mats["protagonist_coat"], "hips")
    for index, x in enumerate((-0.11, 0.11)):
        add_part(f"GEO_Protagonist_CoatPanel_{index + 1}", "cube", (x, -0.19, 0.72), (0.095, 0.035, 0.19), mats["protagonist_coat"], "hips")
    add_part("GEO_Protagonist_Neck", "sphere", (0.0, 0.0, 1.30), (0.085, 0.085, 0.075), mats["protagonist_skin"], "head")
    for side, sign in (("l", 1.0), ("r", -1.0)):
        add_part(f"GEO_Protagonist_CoatSleeve_{side}", "sphere", (0.38 * sign, 0.0, 1.19), (0.16, 0.11, 0.11), mats["protagonist_coat"], f"upperarm.{side}")
        add_part(f"GEO_Protagonist_CoatCuff_{side}", "sphere", (0.60 * sign, 0.0, 1.19), (0.135, 0.09, 0.09), mats["protagonist_coat_dark"], f"lowerarm.{side}")
        add_part(f"GEO_Protagonist_Hand_{side}", "sphere", (0.81 * sign, 0.0, 1.19), (0.075, 0.068, 0.065), mats["protagonist_skin"], f"wrist.{side}")
        add_part(f"GEO_Protagonist_Thigh_{side}", "sphere", (0.105 * sign, 0.0, 0.58), (0.10, 0.105, 0.20), mats["protagonist_trousers"], f"upperleg.{side}")
        add_part(f"GEO_Protagonist_Shin_{side}", "sphere", (0.105 * sign, 0.0, 0.27), (0.075, 0.08, 0.18), mats["protagonist_trousers"], f"lowerleg.{side}")
        add_part(f"GEO_Protagonist_Shoe_{side}", "sphere", (0.105 * sign, -0.06, 0.055), (0.072, 0.14, 0.055), mats["protagonist_shoe"], f"foot.{side}")
    add_part("GEO_Protagonist_Head", "sphere", (0.0, -0.015, 1.48), (0.20, 0.195, 0.205), mats["protagonist_skin"], "head", segments=20, rings=12)
    add_part("GEO_Protagonist_HairBack", "sphere", (0.0, 0.05, 1.53), (0.205, 0.185, 0.18), mats["protagonist_hair"], "head", segments=18, rings=10)
    add_part("GEO_Protagonist_HairTop", "sphere", (0.0, -0.02, 1.61), (0.195, 0.18, 0.11), mats["protagonist_hair"], "head")
    add_part("GEO_Protagonist_HairFringe", "sphere", (0.04, -0.165, 1.59), (0.145, 0.075, 0.055), mats["protagonist_hair"], "head", (math.radians(-16.0), 0.0, 0.12))
    for side, sign in (("l", 1.0), ("r", -1.0)):
        add_part(f"GEO_Protagonist_HairSide_{side}", "sphere", (0.16 * sign, -0.05, 1.52), (0.06, 0.09, 0.09), mats["protagonist_hair"], "head")
        add_part(f"GEO_Protagonist_Ear_{side}", "sphere", (0.20 * sign, -0.005, 1.46), (0.048, 0.04, 0.068), mats["protagonist_skin"], "head")
        add_part(f"GEO_Protagonist_EyeWhite_{side}", "sphere", (0.08 * sign, -0.195, 1.50), (0.052, 0.04, 0.06), mats["protagonist_eye_white"], "head")
        add_part(f"GEO_Protagonist_Iris_{side}", "sphere", (0.08 * sign, -0.23, 1.50), (0.027, 0.018, 0.033), mats["protagonist_iris"], "head")
        add_part(f"GEO_Protagonist_Pupil_{side}", "sphere", (0.08 * sign, -0.242, 1.50), (0.014, 0.01, 0.02), mats["protagonist_pupil"], "head")
        add_part(f"GEO_Protagonist_Glint_{side}", "sphere", (0.072 * sign, -0.25, 1.515), (0.007, 0.005, 0.008), mats["protagonist_eye_white"], "head")
        add_part(f"GEO_Protagonist_Brow_{side}", "sphere", (0.08 * sign, -0.21, 1.575), (0.058, 0.02, 0.018), mats["protagonist_brow"], "head", (0.0, 0.16 * sign, 0.0))
        add_part(f"GEO_Protagonist_GlassRim_{side}", "sphere", (0.08 * sign, -0.232, 1.50), (0.062, 0.018, 0.062), mats["protagonist_glass"], "head")
        add_part(f"GEO_Protagonist_GlassLens_{side}", "sphere", (0.08 * sign, -0.242, 1.50), (0.052, 0.012, 0.052), mats["protagonist_lens"], "head")
    add_part("GEO_Protagonist_GlassBridge", "cube", (0.0, -0.245, 1.505), (0.03, 0.012, 0.01), mats["protagonist_glass"], "head")
    add_part("GEO_Protagonist_Nose", "sphere", (0.0, -0.222, 1.445), (0.048, 0.058, 0.05), mats["protagonist_skin_dark"], "head")
    add_part("GEO_Protagonist_Mouth", "sphere", (0.0, -0.205, 1.36), (0.06, 0.018, 0.018), mats["protagonist_lips"], "head")
    add_part("GEO_Protagonist_SatchelStrap", "cube", (0.0, -0.195, 1.10), (0.035, 0.025, 0.34), mats["protagonist_bag_dark"], "chest", (0.0, 0.0, math.radians(42.0)))
    add_part("GEO_Protagonist_Satchel", "sphere", (0.28, -0.03, 0.82), (0.09, 0.16, 0.13), mats["protagonist_bag"], "hips")
    add_part("GEO_Protagonist_SatchelFlap", "sphere", (0.30, -0.03, 0.89), (0.08, 0.15, 0.075), mats["protagonist_bag_dark"], "hips")

    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = "GEO_Protagonist_Body"
    body.data.name = "GEO_Protagonist_Body"
    body.parent = rig
    for modifier in list(body.modifiers):
        if modifier.type != "ARMATURE":
            body.modifiers.remove(modifier)
    if not any(modifier.type == "ARMATURE" for modifier in body.modifiers):
        modifier = body.modifiers.new("Armature", "ARMATURE")
        modifier.object = rig
    return root, [rig, body]


def build_protagonist(output_dir: Path, manifest_path: Path, preview_path: Path, skip_preview: bool) -> dict:
    base.reset_scene()
    collection = base.new_collection("COL_Modeling_Protagonist")
    mats = build_materials()
    mats["protagonist_skin"] = material("MAT_Protagonist_Skin", (0.86, 0.62, 0.47, 1.0), 0.62)
    mats["protagonist_skin_dark"] = material("MAT_Protagonist_Skin_Dark", (0.78, 0.50, 0.38, 1.0), 0.64)
    mats["protagonist_hair"] = material("MAT_Protagonist_Hair", (0.055, 0.035, 0.025, 1.0), 0.58)
    mats["protagonist_coat"] = material("MAT_Protagonist_Coat", (0.56, 0.45, 0.29, 1.0), 0.76)
    mats["protagonist_coat_dark"] = material("MAT_Protagonist_Coat_Dark", (0.37, 0.28, 0.17, 1.0), 0.78)
    mats["protagonist_shirt"] = material("MAT_Protagonist_Shirt", (0.18, 0.31, 0.48, 1.0), 0.62)
    mats["protagonist_trousers"] = material("MAT_Protagonist_Trousers", (0.055, 0.06, 0.075, 1.0), 0.68)
    mats["protagonist_shoe"] = material("MAT_Protagonist_Shoe", (0.16, 0.075, 0.035, 1.0), 0.44)
    mats["protagonist_bag"] = material("MAT_Protagonist_Satchel", (0.28, 0.13, 0.045, 1.0), 0.56)
    mats["protagonist_bag_dark"] = material("MAT_Protagonist_Satchel_Dark", (0.12, 0.055, 0.025, 1.0), 0.60)
    mats["protagonist_metal"] = material("MAT_Protagonist_Metal", (0.62, 0.48, 0.18, 1.0), 0.32, 0.7)
    mats["protagonist_glass"] = material("MAT_Protagonist_GlassFrame", (0.09, 0.07, 0.045, 1.0), 0.36, 0.5)
    mats["protagonist_lens"] = material("MAT_Protagonist_GlassLens", (0.72, 0.80, 0.82, 1.0), 0.18)
    mats["protagonist_eye_white"] = material("MAT_Protagonist_Eye_White", (0.96, 0.95, 0.91, 1.0), 0.35)
    mats["protagonist_iris"] = material("MAT_Protagonist_Iris", (0.13, 0.18, 0.11, 1.0), 0.32)
    mats["protagonist_pupil"] = material("MAT_Protagonist_Pupil", (0.012, 0.012, 0.015, 1.0), 0.30)
    mats["protagonist_brow"] = material("MAT_Protagonist_Brow", (0.045, 0.03, 0.02, 1.0), 0.75)
    mats["protagonist_lips"] = material("MAT_Protagonist_Lips", (0.48, 0.20, 0.16, 1.0), 0.55)
    root, char_objects = build_character_protagonist(mats, collection)
    rig, body = char_objects[0], char_objects[1]
    root.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()
    low, high = mesh_bounds([body])
    triangles = triangle_count([body])
    mats_used = sorted({mat.name for mat in body.data.materials if mat is not None})
    bones = ["root", "hips", "spine", "chest", "head"]
    for side in ("l", "r"):
        bones.extend([
            f"upperarm.{side}", f"lowerarm.{side}", f"wrist.{side}",
            f"upperleg.{side}", f"lowerleg.{side}", f"foot.{side}", f"toes.{side}",
        ])
    filename = "msh_char_protagonist_lod00.glb"
    output = output_dir / filename
    base.export_selected([root, rig, body], output, animations=False, apply=False)
    if not output.is_file() or output.stat().st_size == 0:
        raise RuntimeError(f"No se generó {output}")
    entry = {
        "name": "GEO_Char_Protagonist",
        "file": filename,
        "phase": PROTAGONIST_STAGE,
        "output": str(output.relative_to(ROOT)).replace("\\", "/"),
        "sha256": sha256_file(output),
        "bytes": output.stat().st_size,
        "triangles": triangles,
        "mesh_parts": 1,
        "source_parts": [body.name],
        "materials": mats_used,
        "bounds_min": low,
        "bounds_max": high,
        "pivot": "root empty at (0,0,0); pies en z=0; huesos KayKit",
        "root": "GEO_Char_Protagonist",
        "armature": "Rig",
        "body_mesh": "GEO_Protagonist_Body",
        "bones": bones,
        "animations_in_blender": False,
        "retarget_bone_map": "res://assets/rigs/res_rig_kaykit_humanoid.tres",
        "shared_animation_library": "res://assets/animations/res_anim_humanoid_core.tres",
        "parts": [rig.name, body.name],
        "reference": f"games/retro_rpg/assets_src/storyboards/{PROTAGONIST_STORYBOARD_FILE}",
        "license": "Procedural asset generated by this repository; no third-party model",
        "generator": "scripts/tools/blender_modeling_system.py",
    }
    entries = [entry]
    preview_ok = False
    if not skip_preview:
        preview_ok = render_single_preview(collection, preview_path, Vector((0.0, 0.0, 0.95)), 2.5)
    manifest = {
        "tool": "blender_modeling_system",
        "phase": PROTAGONIST_STAGE,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "blender_version": bpy.app.version_string,
        "storyboards": [f"games/retro_rpg/assets_src/storyboards/{PROTAGONIST_STORYBOARD_FILE}"],
        "style": "mid-poly caricaturizado; rig humanoid KayKit (19 huesos), pivote en pies, SIN keyframes en Blender; animación compartida por librería",
        "preview": str(preview_path.relative_to(ROOT)).replace("\\", "/") if preview_ok else None,
        "props": entries,
    }
    write_phase_manifest(manifest_path, PROTAGONIST_STAGE, manifest)
    return {"manifest": manifest, "entries": entries, "preview_ok": preview_ok}


def build_street_lamp(atlas: bpy.types.Material, collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_StreetLamp", collection)
    parts: list[bpy.types.Object] = []
    stone, stone_dark, iron, glow = (0, 3), (1, 3), (0, 2), (0, 1)

    def box(name: str, size: tuple[float, float, float], center: tuple[float, float, float], cell: tuple[int, int], bevel: float = 0.008) -> bpy.types.Object:
        part = atlas_box(name, size, center, cell, atlas, collection, root, bevel=bevel)
        parts.append(part)
        return part

    parts.append(atlas_prism("GEO_Lamp_Base", 8, 0.34, 0.27, 0.32, (0.0, 0.0, 0.0), stone_dark, stone, atlas, collection, root))
    box("GEO_Lamp_Plinth", (0.56, 0.56, 0.12), (0.0, 0.0, 0.08), stone, 0.015)
    parts.append(atlas_prism("GEO_Lamp_Pedestal", 8, 0.19, 0.13, 0.44, (0.0, 0.0, 0.32), iron, iron, atlas, collection, root))
    parts.append(atlas_prism("GEO_Lamp_Pole", 8, 0.065, 0.048, 2.25, (0.0, 0.0, 0.76), iron, iron, atlas, collection, root))
    parts.append(atlas_prism("GEO_Lamp_Collar", 8, 0.13, 0.10, 0.12, (0.0, 0.0, 3.01), iron, iron, atlas, collection, root))
    box("GEO_Lamp_Glass", (0.26, 0.26, 0.42), (0.0, 0.0, 3.31), glow, 0.01)
    for ix, x in enumerate((-0.14, 0.14)):
        for iy, y in enumerate((-0.14, 0.14)):
            box(f"GEO_Lamp_Corner_{ix + 1}{iy + 1}", (0.032, 0.032, 0.46), (x, y, 3.31), iron, 0.004)
    box("GEO_Lamp_FrameTop", (0.34, 0.34, 0.045), (0.0, 0.0, 3.54), iron, 0.006)
    parts.append(atlas_prism("GEO_Lamp_Roof", 4, 0.36, 0.05, 0.31, (0.0, 0.0, 3.56), iron, iron, atlas, collection, root, rotation_z=math.pi / 4.0))
    box("GEO_Lamp_Finial", (0.06, 0.06, 0.14), (0.0, 0.0, 3.93), iron, 0.008)
    return root, parts


def build_street_bench(atlas: bpy.types.Material, collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_StreetBench", collection)
    parts: list[bpy.types.Object] = []
    wood, wood_dark, iron = (2, 3), (3, 3), (0, 2)

    def box(name: str, size: tuple[float, float, float], center: tuple[float, float, float], cell: tuple[int, int], bevel: float = 0.008) -> bpy.types.Object:
        part = atlas_box(name, size, center, cell, atlas, collection, root, bevel=bevel)
        parts.append(part)
        return part

    for index, y in enumerate((-0.24, -0.08, 0.08, 0.24)):
        box(f"GEO_Bench_SeatSlat_{index + 1}", (1.8, 0.13, 0.055), (0.0, y, 0.47), wood if index % 2 == 0 else wood_dark, 0.014)
    for index, z in enumerate((0.66, 0.82, 0.98)):
        box(f"GEO_Bench_BackSlat_{index + 1}", (1.8, 0.055, 0.13), (0.0, 0.33, z), wood if index % 2 == 0 else wood_dark, 0.012)
    for index, x in enumerate((-0.76, 0.76)):
        box(f"GEO_Bench_FrontLeg_{index + 1}", (0.075, 0.075, 0.46), (x, -0.23, 0.23), iron, 0.01)
        box(f"GEO_Bench_BackLeg_{index + 1}", (0.075, 0.075, 1.0), (x, 0.31, 0.50), iron, 0.01)
        box(f"GEO_Bench_SeatRail_{index + 1}", (0.065, 0.62, 0.065), (x, 0.02, 0.42), iron, 0.008)
        box(f"GEO_Bench_ArmRest_{index + 1}", (0.08, 0.56, 0.065), (x, 0.02, 0.68), iron, 0.01)
    box("GEO_Bench_Stretcher", (1.52, 0.06, 0.06), (0.0, 0.05, 0.17), iron, 0.008)
    return root, parts


def build_street_planter_tree(atlas: bpy.types.Material, collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_PlanterTree", collection)
    parts: list[bpy.types.Object] = []
    stone, stone_dark, wood_dark, leaf, leaf_dark, leaf_light, soil = (0, 3), (1, 3), (3, 3), (1, 2), (2, 2), (3, 1), (2, 1)
    parts.append(atlas_prism("GEO_Planter_Body", 8, 0.84, 0.72, 0.46, (0.0, 0.0, 0.0), stone, stone_dark, atlas, collection, root))
    parts.append(atlas_prism("GEO_Planter_Rim", 8, 0.88, 0.86, 0.12, (0.0, 0.0, 0.46), stone_dark, stone, atlas, collection, root))
    parts.append(atlas_prism("GEO_Planter_Soil", 8, 0.67, 0.67, 0.05, (0.0, 0.0, 0.56), soil, soil, atlas, collection, root))
    parts.append(atlas_prism("GEO_Planter_Trunk", 8, 0.13, 0.09, 1.12, (0.0, 0.0, 0.58), wood_dark, wood_dark, atlas, collection, root))
    parts.append(atlas_prism("GEO_Planter_LeavesLower", 8, 0.94, 0.68, 0.86, (0.0, 0.0, 1.42), leaf_dark, leaf_dark, atlas, collection, root, rotation_z=0.22))
    parts.append(atlas_prism("GEO_Planter_LeavesMid", 8, 0.72, 0.46, 0.78, (0.0, 0.0, 2.02), leaf, leaf, atlas, collection, root, rotation_z=0.42))
    parts.append(atlas_prism("GEO_Planter_LeavesTop", 8, 0.46, 0.16, 0.58, (0.0, 0.0, 2.55), leaf_light, leaf_light, atlas, collection, root, rotation_z=0.12))
    return root, parts


def build_street_fountain(atlas: bpy.types.Material, collection: bpy.types.Collection) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    root = new_prop_root("GEO_Prop_StreetFountain", collection)
    parts: list[bpy.types.Object] = []
    stone, stone_dark, water = (0, 3), (1, 3), (3, 2)
    parts.append(atlas_prism("GEO_Fountain_Basin", 8, 1.56, 1.44, 0.38, (0.0, 0.0, 0.0), stone_dark, stone, atlas, collection, root, rotation_z=math.pi / 8.0))
    parts.append(atlas_prism("GEO_Fountain_WaterSurface", 8, 1.22, 1.22, 0.05, (0.0, 0.0, 0.36), water, water, atlas, collection, root, rotation_z=math.pi / 8.0))
    parts.append(atlas_prism("GEO_Fountain_Pedestal", 8, 0.38, 0.29, 0.88, (0.0, 0.0, 0.38), stone, stone_dark, atlas, collection, root))
    parts.append(atlas_prism("GEO_Fountain_UpperBowl", 8, 0.88, 0.66, 0.22, (0.0, 0.0, 1.24), stone_dark, stone, atlas, collection, root))
    parts.append(atlas_prism("GEO_Fountain_UpperWater", 8, 0.62, 0.62, 0.04, (0.0, 0.0, 1.45), water, water, atlas, collection, root))
    parts.append(atlas_prism("GEO_Fountain_Column", 8, 0.14, 0.11, 0.62, (0.0, 0.0, 1.47), stone, stone, atlas, collection, root))
    parts.append(atlas_prism("GEO_Fountain_Finial", 4, 0.26, 0.04, 0.28, (0.0, 0.0, 2.09), stone_dark, stone, atlas, collection, root, rotation_z=math.pi / 4.0))
    return root, parts


def build_street(output_dir: Path, manifest_path: Path, preview_path: Path, skip_preview: bool) -> dict:
    base.reset_scene()
    collection = base.new_collection("COL_Modeling_Street")
    image = build_street_atlas(STREET_ATLAS_PATH)
    atlas = base.make_atlas_material("MAT_Props_Street_Atlas", image)
    street_assets = (
        ("msh_prop_street_lamp_lod00.glb", "GEO_Prop_StreetLamp", build_street_lamp, (-3.7, 0.0, 0.0)),
        ("msh_prop_street_bench_lod00.glb", "GEO_Prop_StreetBench", build_street_bench, (-1.8, 0.0, 0.0)),
        ("msh_prop_street_planter_lod00.glb", "GEO_Prop_PlanterTree", build_street_planter_tree, (0.5, 0.0, 0.0)),
        ("msh_prop_street_fountain_lod00.glb", "GEO_Prop_StreetFountain", build_street_fountain, (3.6, 0.0, 0.0)),
    )
    entries: list[dict] = []
    for filename, root_name, builder, preview_position in street_assets:
        root, source_parts = builder(atlas, collection)
        root.location = (0.0, 0.0, 0.0)
        bpy.context.view_layer.update()
        low, high = mesh_bounds(source_parts)
        triangles = triangle_count(source_parts)
        source_names = [obj.name for obj in source_parts]
        materials = sorted({mat.name for obj in source_parts for mat in obj.data.materials if mat is not None})
        merged = merge_static_parts(f"{root_name}_Mesh", source_parts)
        output = output_dir / filename
        base.export_selected([root, merged], output)
        if not output.is_file() or output.stat().st_size == 0:
            raise RuntimeError(f"No se generó {output}")
        entries.append({
            "name": root_name,
            "file": filename,
            "phase": STREET_STAGE,
            "output": str(output.relative_to(ROOT)).replace("\\", "/"),
            "sha256": sha256_file(output),
            "bytes": output.stat().st_size,
            "triangles": triangles,
            "mesh_parts": 1,
            "source_parts": source_names,
            "materials": materials,
            "atlas": str(STREET_ATLAS_PATH.relative_to(ROOT)).replace("\\", "/"),
            "bounds_min": low,
            "bounds_max": high,
            "pivot": "root empty at (0,0,0); base z=0",
            "root": root_name,
            "parts": [merged.name],
            "reference": f"games/retro_rpg/assets_src/storyboards/{STREET_STORYBOARD_FILE}",
            "license": "Procedural asset generated by this repository; no third-party model",
            "generator": "scripts/tools/blender_modeling_system.py",
        })
        root.location = preview_position
        bpy.context.view_layer.update()

    preview_ok = False
    if not skip_preview and entries:
        preview_ok = render_single_preview(collection, preview_path, Vector((0.0, 0.0, 1.35)), 10.5, "TEXTURE")

    manifest = {
        "tool": "blender_modeling_system",
        "phase": STREET_STAGE,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "blender_version": bpy.app.version_string,
        "storyboards": [f"games/retro_rpg/assets_src/storyboards/{STREET_STORYBOARD_FILE}"],
        "atlas": str(STREET_ATLAS_PATH.relative_to(ROOT)).replace("\\", "/"),
        "atlas_size": 512,
        "material": "MAT_Props_Street_Atlas",
        "style": "mid-poly caricaturizado; kit de mobiliario urbano con atlas 512 compartido y UV por celda; pivote base z=0; 1 m = 1 unidad",
        "preview": str(preview_path.relative_to(ROOT)).replace("\\", "/") if preview_ok else None,
        "props": entries,
    }
    write_phase_manifest(manifest_path, STREET_STAGE, manifest)
    return {"manifest": manifest, "entries": entries, "preview_ok": preview_ok}


def build_characters(output_dir: Path, manifest_path: Path, preview_path: Path, skip_preview: bool) -> dict:
    base.reset_scene()
    collection = base.new_collection("COL_Modeling_Characters")
    mats = build_materials()
    mats["nieves_skin"] = material("MAT_Nieves_Skin", (0.93, 0.69, 0.54, 1.0), 0.62)
    mats["nieves_skin_dark"] = material("MAT_Nieves_Skin_Dark", (0.86, 0.56, 0.44, 1.0), 0.64)
    mats["nieves_blush"] = material("MAT_Nieves_Blush", (0.90, 0.43, 0.38, 1.0), 0.70)
    mats["nieves_hair"] = material("MAT_Nieves_Hair", (0.09, 0.045, 0.025, 1.0), 0.55)
    mats["nieves_cardigan"] = material("MAT_Nieves_Cardigan", (0.03, 0.22, 0.20, 1.0), 0.66)
    mats["nieves_blouse"] = material("MAT_Nieves_Blouse", (0.90, 0.86, 0.72, 1.0), 0.58)
    mats["nieves_skirt"] = material("MAT_Nieves_Skirt", (0.025, 0.035, 0.09, 1.0), 0.64)
    mats["nieves_shoe"] = material("MAT_Nieves_Shoe", (0.16, 0.075, 0.035, 1.0), 0.42)
    mats["nieves_button"] = material("MAT_Nieves_Button", (0.50, 0.34, 0.09, 1.0), 0.32, 0.65)
    mats["nieves_gold"] = material("MAT_Nieves_Gold", (0.75, 0.52, 0.12, 1.0), 0.30, 0.70)
    mats["nieves_eye_white"] = material("MAT_Nieves_Eye_White", (0.97, 0.97, 0.94, 1.0), 0.35)
    mats["nieves_iris"] = material("MAT_Nieves_Iris", (0.16, 0.25, 0.12, 1.0), 0.32)
    mats["nieves_pupil"] = material("MAT_Nieves_Pupil", (0.012, 0.012, 0.015, 1.0), 0.30)
    mats["nieves_brow"] = material("MAT_Nieves_Brow", (0.07, 0.035, 0.02, 1.0), 0.75)
    mats["nieves_lips"] = material("MAT_Nieves_Lips", (0.55, 0.18, 0.16, 1.0), 0.55)

    root, char_objects = build_character_nieves(mats, collection)
    rig, body = char_objects[0], char_objects[1]
    root.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()
    low, high = mesh_bounds([body])
    triangles = triangle_count([body])
    mats_used = sorted({mat.name for mat in body.data.materials if mat is not None})
    bones = ["root", "hips", "spine", "chest", "head"]
    for side in ("l", "r"):
        bones.extend([
            f"upperarm.{side}", f"lowerarm.{side}", f"wrist.{side}",
            f"upperleg.{side}", f"lowerleg.{side}", f"foot.{side}", f"toes.{side}",
        ])
    filename = "msh_char_nieves_lod00.glb"
    output = output_dir / filename
    base.export_selected([root, rig, body], output, animations=False, apply=False)
    if not output.is_file() or output.stat().st_size == 0:
        raise RuntimeError(f"No se generó {output}")
    entry = {
        "name": "GEO_Char_Nieves",
        "file": filename,
        "phase": CHARACTER_STAGE,
        "output": str(output.relative_to(ROOT)).replace("\\", "/"),
        "sha256": sha256_file(output),
        "bytes": output.stat().st_size,
        "triangles": triangles,
        "mesh_parts": 1,
        "source_parts": [body.name],
        "materials": mats_used,
        "bounds_min": low,
        "bounds_max": high,
        "pivot": "root empty at (0,0,0); pies en z=0; huesos KayKit",
        "root": "GEO_Char_Nieves",
        "armature": "Rig",
        "body_mesh": "GEO_Nieves_Body",
        "bones": bones,
        "animations_in_blender": False,
        "retarget_bone_map": "res://assets/rigs/res_rig_kaykit_humanoid.tres",
        "shared_animation_library": "res://assets/animations/res_anim_humanoid_core.tres",
        "parts": [rig.name, body.name],
        "reference": f"games/retro_rpg/assets_src/storyboards/{CHARACTER_STORYBOARD_FILE}",
        "license": "Procedural asset generated by this repository; no third-party model",
        "generator": "scripts/tools/blender_modeling_system.py",
    }
    entries = [entry]
    preview_ok = False
    if not skip_preview:
        preview_ok = render_single_preview(collection, preview_path, Vector((0.0, 0.0, 0.95)), 2.35)

    manifest = {
        "tool": "blender_modeling_system",
        "phase": CHARACTER_STAGE,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "blender_version": bpy.app.version_string,
        "storyboards": [f"games/retro_rpg/assets_src/storyboards/{CHARACTER_STORYBOARD_FILE}"],
        "style": "mid-poly caricaturizado; rig humanoid KayKit (19 huesos), pivote en pies, SIN keyframes en Blender; animación compartida por librería",
        "preview": str(preview_path.relative_to(ROOT)).replace("\\", "/") if preview_ok else None,
        "props": entries,
    }
    write_phase_manifest(manifest_path, CHARACTER_STAGE, manifest)
    return {"manifest": manifest, "entries": entries, "preview_ok": preview_ok}


def main() -> int:
    args = parse_args()
    for attribute in ("output_dir", "manifest", "preview"):
        value = getattr(args, attribute)
        if not value.is_absolute():
            setattr(args, attribute, ROOT / value)
    if args.phase == "complex":
        result = build_complex(args.output_dir, args.manifest, args.preview, args.skip_preview)
        phase = COMPLEX_STAGE
    elif args.phase == "buildings":
        result = build_buildings(args.output_dir, args.manifest, args.preview, args.skip_preview)
        phase = BUILDING_STAGE
    elif args.phase == "sculptures":
        result = build_sculptures(args.output_dir, args.manifest, args.preview, args.skip_preview)
        phase = SCULPTURE_STAGE
    elif args.phase == "machines":
        result = build_machines(args.output_dir, args.manifest, args.preview, args.skip_preview)
        phase = MACHINE_STAGE
    elif args.phase == "characters":
        result = build_characters(args.output_dir, args.manifest, args.preview, args.skip_preview)
        phase = CHARACTER_STAGE
    elif args.phase == "street":
        result = build_street(args.output_dir, args.manifest, args.preview, args.skip_preview)
        phase = STREET_STAGE
    elif args.phase == "character_roque":
        result = build_roque(args.output_dir, args.manifest, args.preview, args.skip_preview)
        phase = ROQUE_STAGE
    elif args.phase == "character_protagonist":
        result = build_protagonist(args.output_dir, args.manifest, args.preview, args.skip_preview)
        phase = PROTAGONIST_STAGE
    else:
        result = build_simple(args.output_dir, args.manifest, args.preview, args.skip_preview)
        phase = STAGE
    print("MODELING_SYSTEM_OK " + json.dumps({
        "phase": phase,
        "props": len(result["entries"]),
        "files": [entry["file"] for entry in result["entries"]],
        "preview_ok": result["preview_ok"],
        "manifest": str(args.manifest),
        "preview": str(args.preview),
    }, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
