#!/usr/bin/env python3
"""Genera los tres assets low-poly de la Fase 1 (edificio, árbol/farola y peón) en Blender.

Uso (visible, por defecto deja Blender abierto para inspección):
  blender.exe --python scripts/tools/blender_phase1_assets.py -- \
      --output-dir <assets/models> --blend-path <assets_src/blender/blend_phase1_assets.blend>

Uso automatizado (cierra Blender al terminar):
  blender.exe --python scripts/tools/blender_phase1_assets.py -- ... --quit

El script es paramétrico y extensible: añade nuevas entradas a ASSET_SPECS o llama a los
helpers make_* desde otros scripts de Blender.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import bpy


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    argv = argv[argv.index("--") + 1 :] if "--" in argv else []
    parser = argparse.ArgumentParser(description="Genera assets low-poly de Fase 1.")
    parser.add_argument("--output-dir", required=True, help="Carpeta de salida de los .glb")
    parser.add_argument("--blend-path", required=True, help="Ruta del .blend con las fuentes")
    parser.add_argument("--quit", action="store_true", help="Cerrar Blender al terminar")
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
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"


def make_material(name: str, rgba: tuple[float, float, float, float], roughness: float = 0.65, metallic: float = 0.0) -> bpy.types.Material:
    material = bpy.data.materials.get(name) or bpy.data.materials.new(name=name)
    material.use_nodes = True
    material.diffuse_color = rgba
    node = material.node_tree.nodes.get("Principled BSDF")
    if node is not None:
        node.inputs["Base Color"].default_value = rgba
        node.inputs["Roughness"].default_value = roughness
        node.inputs["Metallic"].default_value = metallic
    return material


def move_to_collection(obj: bpy.types.Object, collection: bpy.types.Collection) -> None:
    for current in list(obj.users_collection):
        current.objects.unlink(obj)
    collection.objects.link(obj)


def apply_transforms(obj: bpy.types.Object) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def finish_object(obj: bpy.types.Object, name: str, collection: bpy.types.Collection, material: bpy.types.Material) -> bpy.types.Object:
    obj.name = name
    obj.data.name = name
    obj.data.materials.clear()
    obj.data.materials.append(material)
    apply_transforms(obj)
    move_to_collection(obj, collection)
    return obj


def make_collection(name: str) -> bpy.types.Collection:
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    return collection


def build_building(collection: bpy.types.Collection) -> list[bpy.types.Object]:
    body_material = make_material("MAT_Building_Base", (0.72, 0.48, 0.32, 1.0), 0.8)
    roof_material = make_material("MAT_Building_Roof", (0.42, 0.16, 0.12, 1.0), 0.75)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 2.0))
    body = bpy.context.view_layer.objects.active
    body.scale = (4.0, 4.0, 4.0)
    finish_object(body, "GEO_Building_Body", collection, body_material)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 4.35))
    roof = bpy.context.view_layer.objects.active
    roof.scale = (4.5, 4.5, 0.7)
    finish_object(roof, "GEO_Building_Roof", collection, roof_material)
    return [body, roof]


def build_tree(collection: bpy.types.Collection) -> list[bpy.types.Object]:
    trunk_material = make_material("MAT_Tree_Trunk", (0.34, 0.20, 0.10, 1.0), 0.85)
    foliage_material = make_material("MAT_Tree_Foliage", (0.22, 0.52, 0.22, 1.0), 0.7)

    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.20, depth=1.8, location=(0.0, 0.0, 0.9))
    trunk = bpy.context.view_layer.objects.active
    finish_object(trunk, "GEO_Tree_Trunk", collection, trunk_material)

    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1.0, location=(0.0, 0.0, 2.35))
    foliage = bpy.context.view_layer.objects.active
    foliage.scale = (1.15, 1.15, 1.0)
    finish_object(foliage, "GEO_Tree_Foliage", collection, foliage_material)
    return [trunk, foliage]


def build_pawn(collection: bpy.types.Collection) -> list[bpy.types.Object]:
    clothes_material = make_material("MAT_Pawn_Clothes", (0.18, 0.36, 0.68, 1.0), 0.7)
    skin_material = make_material("MAT_Pawn_Skin", (0.90, 0.67, 0.50, 1.0), 0.6)

    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=0.48, radius2=0.32, depth=1.0, location=(0.0, 0.0, 0.5))
    body = bpy.context.view_layer.objects.active
    finish_object(body, "GEO_Pawn_Body", collection, clothes_material)

    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.62, location=(0.0, 0.0, 1.42))
    head = bpy.context.view_layer.objects.active
    head.scale = (1.0, 0.95, 1.0)
    finish_object(head, "GEO_Pawn_Head", collection, skin_material)
    return [body, head]


def export_collection(collection: bpy.types.Collection, filepath: Path) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    objects = list(collection.objects)
    if not objects:
        raise RuntimeError(f"La colección {collection.name} está vacía")
    for obj in objects:
        obj.hide_set(False)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]

    available = set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())
    kwargs = {
        "filepath": str(filepath),
        "export_format": "GLB",
        "use_selection": True,
        "export_apply": True,
        "export_materials": "EXPORT",
    }
    optional = {
        "export_yup": True,
        "export_cameras": False,
        "export_lights": False,
        "export_extras": False,
    }
    for key, value in optional.items():
        if key in available:
            kwargs[key] = value
    bpy.ops.export_scene.gltf(**kwargs)


def main() -> int:
    args = parse_args()
    output_dir = Path(args.output_dir).resolve()
    blend_path = Path(args.blend_path).resolve()
    output_dir.mkdir(parents=True, exist_ok=True)
    blend_path.parent.mkdir(parents=True, exist_ok=True)

    reset_scene()
    building_collection = make_collection("COL_Phase1_Building")
    tree_collection = make_collection("COL_Phase1_Tree")
    pawn_collection = make_collection("COL_Phase1_Pawn")

    build_building(building_collection)
    build_tree(tree_collection)
    build_pawn(pawn_collection)

    exports = {
        "building": output_dir / "msh_bldg_placeholder_lod00.glb",
        "tree": output_dir / "msh_prop_tree_lod00.glb",
        "pawn": output_dir / "msh_char_pawn_lod00.glb",
    }
    export_collection(building_collection, exports["building"])
    export_collection(tree_collection, exports["tree"])
    export_collection(pawn_collection, exports["pawn"])

    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    manifest = {
        "tool": "blender_phase1_assets",
        "blender": bpy.app.version_string,
        "blend": str(blend_path),
        "exports": {key: str(path) for key, path in exports.items()},
    }
    print("BLENDER_PHASE1_OK " + json.dumps(manifest, ensure_ascii=False))
    return 0


def _run_gui() -> None:
    try:
        args = parse_args()
        main()
        if args.quit:
            bpy.ops.wm.quit_blender()
    except Exception as exc:  # noqa: BLE001
        print(f"BLENDER_PHASE1_FAIL: {exc}", file=sys.stderr)
        try:
            bpy.ops.wm.quit_blender()
        except Exception:  # noqa: BLE001
            pass
    return None


if __name__ == "__main__":
    if bpy.app.background:
        try:
            raise SystemExit(main())
        except Exception as exc:  # noqa: BLE001
            print(f"BLENDER_PHASE1_FAIL: {exc}", file=sys.stderr)
            raise SystemExit(1)
    else:
        bpy.app.timers.register(_run_gui, first_interval=0.5)
