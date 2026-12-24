#!/usr/bin/env python3
"""Copia una selección de NPCs del lore Markdown al proyecto Godot para cargarlos en runtime.

Uso:
  python scripts/tools/export_lore_npcs.py [--check]

Lee `games/retro_rpg/characters/citizens/<slug>.md`, valida el frontmatter YAML con PyYAML
(campos obligatorios de la convención de NPCs), copia el Markdown intacto a
`games/retro_rpg/godot-projects/real-politics/data/lore_npcs/` y escribe `manifest.json` con
origen, id y SHA-256. No incluye credenciales ni datos personales.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

try:
    import yaml
except ImportError as error:  # pragma: no cover
    raise SystemExit(f"Falta PyYAML: {error}")

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIR = ROOT / "games/retro_rpg/characters/citizens"
DEST_DIR = ROOT / "games/retro_rpg/godot-projects/real-politics/data/lore_npcs"
MANIFEST_PATH = DEST_DIR / "manifest.json"
SELECTED_SLUGS = [
    "bonifacio",
    "burocrata_hastido",
    "agustin_gonzalez",
    "dona_carmen_pensionista_cautiva",
    "empresario_desocupacion",
    "actuario_silenciado",
    "funcionario_agencia_tributaria",
    "banquero_central",
    "autonomo_independiente",
    "cientifico_independiente",
    "ciudadano_vigilado",
    "farandula_cultural",
]
REQUIRED_KEYS = ["id", "name", "faction", "social_class", "ideology", "public_role", "hidden_agenda"]


def split_frontmatter(text: str) -> tuple[dict, str]:
    if not text.startswith("---"):
        raise ValueError("sin frontmatter YAML")
    parts = text.split("---", 2)
    if len(parts) < 3:
        raise ValueError("frontmatter incompleto")
    data = yaml.safe_load(parts[1]) or {}
    if not isinstance(data, dict):
        raise ValueError("frontmatter no es un mapa")
    return data, text


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Solo validar que los archivos copiados coinciden con el lore")
    args = parser.parse_args()
    entries = []
    profiles = []
    missing = []
    for slug in SELECTED_SLUGS:
        source = SOURCE_DIR / f"{slug}.md"
        if not source.is_file():
            missing.append(slug)
            continue
        raw = source.read_bytes()
        text = raw.decode("utf-8-sig")
        try:
            data, _ = split_frontmatter(text)
        except Exception as error:  # noqa: BLE001
            print(f"LORE_NPCS_FAIL slug={slug} error={error}")
            return 1
        missing_keys = [key for key in REQUIRED_KEYS if not str(data.get(key, "")).strip()]
        if missing_keys:
            print(f"LORE_NPCS_FAIL slug={slug} missing={','.join(missing_keys)}")
            return 1
        destination = DEST_DIR / f"{slug}.md"
        digest = hashlib.sha256(raw).hexdigest()
        if args.check:
            if not destination.is_file() or destination.read_bytes() != raw:
                print(f"LORE_NPCS_FAIL desactualizado={slug}")
                return 1
        else:
            DEST_DIR.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(raw)
        entries.append({
            "id": str(data["id"]),
            "slug": slug,
            "name": str(data["name"]),
            "faction": str(data.get("faction", "")),
            "public_role": str(data.get("public_role", "")),
            "source": str(source.relative_to(ROOT)).replace("\\", "/"),
            "file": f"data/lore_npcs/{slug}.md",
            "sha256": digest,
            "has_subjective_memory": isinstance(data.get("subjective_memory"), dict),
            "has_relationships": isinstance(data.get("relationships"), list) and bool(data.get("relationships")),
        })
        normalized = {str(key): value for key, value in data.items()}
        profiles.append({"file": f"data/lore_npcs/{slug}.md", "frontmatter": normalized})
    if missing:
        print(f"LORE_NPCS_FAIL missing={','.join(missing)}")
        return 1
    manifest = {
        "schema_version": 1,
        "source_dir": "games/retro_rpg/characters/citizens",
        "count": len(entries),
        "npcs": entries,
    }
    bundle_path = DEST_DIR / "profiles.json"
    bundle = {"schema_version": 1, "npcs": profiles}
    if not args.check:
        MANIFEST_PATH.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        bundle_path.write_text(json.dumps(bundle, ensure_ascii=False, indent=2, default=str) + "\n", encoding="utf-8")
    else:
        existing = json.loads(MANIFEST_PATH.read_text(encoding="utf-8")) if MANIFEST_PATH.is_file() else {}
        if existing.get("npcs") != entries or not bundle_path.is_file():
            print("LORE_NPCS_FAIL manifest_desactualizado")
            return 1
    print(f"LORE_NPCS_EXPORT_OK count={len(entries)} dest={DEST_DIR.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
