#!/usr/bin/env python3
"""Normaliza los `.glb.import` de Godot para evitar PNG extraídos fuera de convención.

Godot, al importar un GLB con texturas embebidas, por defecto extrae PNG sidecar
(`..._Image_0.png`, `..._tex_...png`) cuyo nombre no cumple la convención de assets. Este script:
- fuerza `gltf/embedded_image_handling=2` en cada `.glb.import`,
- elimina los sidecars `<glb_stem>_*.png` y sus `.import`,
- informa de cuántos archivos ha corregido.

Uso: python scripts/tools/normalize_godot_glb_imports.py [--models-dir ...] [--dry-run]
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_MODELS = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics" / "assets" / "models"
PATTERN = re.compile(r"gltf/embedded_image_handling=\d+")


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models-dir", type=Path, default=DEFAULT_MODELS)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    models_dir = args.models_dir if args.models_dir.is_absolute() else ROOT / args.models_dir
    if not models_dir.is_dir():
        print(f"GLB_IMPORTS_FAIL: no existe {models_dir}", file=sys.stderr)
        return 1
    checked = 0
    fixed = 0
    sidecars = 0
    for glb in sorted(models_dir.glob("*.glb")):
        import_path = glb.with_name(glb.name + ".import")
        if not import_path.is_file():
            continue
        checked += 1
        text = import_path.read_text(encoding="utf-8")
        changed = False
        replaced = PATTERN.sub("gltf/embedded_image_handling=2", text)
        if replaced != text:
            text = replaced
            changed = True
        if changed:
            fixed += 1
            if not args.dry_run:
                import_path.write_text(text, encoding="utf-8", newline="\n")
        sidecar_paths = sorted(models_dir.glob(glb.stem + "_*.png")) + sorted(models_dir.glob(glb.stem + "_*.png.import"))
        for sidecar in sidecar_paths:
            sidecars += 1
            if not args.dry_run:
                sidecar.unlink()
    print(f"GLB_IMPORTS_OK checked={checked} fixed={fixed} sidecars_removed={sidecars} dry_run={args.dry_run}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
