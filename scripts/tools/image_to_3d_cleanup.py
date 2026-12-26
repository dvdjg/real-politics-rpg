#!/usr/bin/env python3
"""Normaliza una malla image-to-3D (TRELLIS.2 u otra) para Real Politics.

Importa un GLB crudo en Blender, une mallas si hay varias, aplica escala real,
centra la base en el origen (z=0), renombra objeto/material, exporta GLB y
opcionalmente renderiza una captura de revisión. La optimización de texturas y
geometría se hace antes con `gltf-transform` (ver docs/references/blender_modeling_system.md).

Uso dentro de Blender:
  blender --background --factory-startup --python-exit-code 1 \
    --python scripts/tools/image_to_3d_cleanup.py -- \
    --input builds/downloads/image_to_3d/crate_pruned.glb \
    --output games/retro_rpg/godot-projects/real-politics/assets/models/msh_prop_crate_trellis2_lod00.glb \
    --target-width 0.62 --root-name GEO_Prop_CrateTrellis2 \
    --material-name MAT_Prop_Crate_Trellis2 --preview builds/reviews/crate_trellis2_optimized.png
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
TOOLS = Path(__file__).resolve().parent
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import blender_modeling_system as ms  # noqa: E402
import blender_pipeline3d_assets as base  # noqa: E402


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--target-width", type=float, default=0.62)
    parser.add_argument("--root-name", required=True)
    parser.add_argument("--material-name", default="")
    parser.add_argument("--preview", type=Path)
    parser.add_argument("--smooth", action="store_true", default=True)
    return parser.parse_args(argv)


def resolve(path: Path) -> Path:
    return path if path.is_absolute() else ROOT / path


def bounds_of(obj: bpy.types.Object) -> tuple[Vector, Vector]:
    points = [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]
    lo = Vector((min(p.x for p in points), min(p.y for p in points), min(p.z for p in points)))
    hi = Vector((max(p.x for p in points), max(p.y for p in points), max(p.z for p in points)))
    return lo, hi


def main() -> int:
    args = parse_args()
    source = resolve(args.input)
    output = resolve(args.output)
    preview = resolve(args.preview) if args.preview else None
    if not source.is_file():
        raise FileNotFoundError(source)

    base.reset_scene()
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not meshes:
        raise RuntimeError("El GLB no contiene mallas")
    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.active_object
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    low, high = bounds_of(obj)
    width = high.x - low.x
    if width <= 0.0:
        raise RuntimeError("Ancho de malla inválido")
    factor = args.target_width / width
    obj.data.transform(Matrix.Scale(factor, 4))
    low, high = bounds_of(obj)
    offset = Vector((-(low.x + high.x) * 0.5, -(low.y + high.y) * 0.5, -low.z))
    obj.data.transform(Matrix.Translation(offset))
    obj.data.update()
    obj.name = args.root_name
    obj.data.name = args.root_name
    if args.material_name:
        for mat in obj.data.materials:
            if mat is not None:
                mat.name = args.material_name
    if args.smooth:
        for polygon in obj.data.polygons:
            polygon.use_smooth = True

    low, high = bounds_of(obj)
    triangles = ms.triangle_count([obj])
    output.parent.mkdir(parents=True, exist_ok=True)
    base.export_selected([obj], output)
    summary = {
        "source": str(source),
        "output": str(output),
        "triangles": triangles,
        "bounds_min": [round(low.x, 4), round(low.y, 4), round(low.z, 4)],
        "bounds_max": [round(high.x, 4), round(high.y, 4), round(high.z, 4)],
        "scale_factor": round(factor, 6),
        "root": args.root_name,
        "material": args.material_name,
    }
    if preview is not None:
        collection = obj.users_collection[0] if obj.users_collection else bpy.context.scene.collection
        ms.setup_preview(collection)
        scene = bpy.context.scene
        scene.render.resolution_x = 1200
        scene.render.resolution_y = 800
        scene.display.shading.color_type = "TEXTURE"
        cam = bpy.data.objects.get("PREVIEW_Camera")
        size = max(high.x - low.x, high.y - low.y, (high.z - low.z) * 1.6, 0.2)
        target = Vector((0.0, 0.0, (low.z + high.z) * 0.5))
        if cam is not None:
            cam.location = target + Vector((0.9, -2.0, 1.15))
            cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
            cam.data.ortho_scale = size * 1.55
        summary["preview"] = str(preview)
        summary["preview_ok"] = ms.render_preview(preview)
    print("IMAGE_TO_3D_CLEANUP_OK " + json.dumps(summary, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
