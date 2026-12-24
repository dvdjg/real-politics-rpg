#!/usr/bin/env python3
"""Valida contratos de clase y nombres de assets del repositorio.

Sin dependencias externas. Devuelve 0 si todo es válido y 1 si hay incidencias.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics"
CONTRACT_TAGS = ("Para qué sirve:", "Quién la usa:", "Necesita:", "Límites:")
CPP_CONTRACT_TAGS = ("Para qué sirve:", "Quién la usa:", "Necesita:", "No hace:")

ASSET_DIRS = [
    ROOT / "games" / "retro_rpg" / "assets_src",
    PROJECT / "assets",
    PROJECT / "scenes",
    PROJECT / "shaders",
    PROJECT / "audio",
]
LEGACY_ASSET_NAMES = {"main.tscn", "icon.svg"}
SKIP_PARTS = {".git", ".godot", "addons", "builds", "_build", "bin", "node_modules", "deps", "public", "android", "__pycache__"}
FORBIDDEN_EXTENSIONS = {".gguf", ".apk", ".aab", ".dll", ".so", ".dylib", ".exe", ".pck", ".wasm"}

ASSET_PATTERNS = {
    ".tscn": re.compile(r"^scn_[a-z0-9]+(?:_[a-z0-9]+)+\.tscn$"),
    ".blend": re.compile(r"^blend_[a-z0-9]+(?:_[a-z0-9]+)+\.blend$"),
    ".glb": re.compile(r"^msh_[a-z0-9]+(?:_[a-z0-9]+)+_lod\d{2}\.glb$"),
    ".gltf": re.compile(r"^msh_[a-z0-9]+(?:_[a-z0-9]+)+_lod\d{2}\.gltf$"),
    ".png": re.compile(r"^(?:tex_[a-z0-9]+(?:_[a-z0-9]+)+_\d+|sb_[a-z0-9]+(?:_[a-z0-9]+)+_v\d{2})\.png$"),
    ".webp": re.compile(r"^tex_[a-z0-9]+(?:_[a-z0-9]+)+_\d+\.webp$"),
    ".jpg": re.compile(r"^tex_[a-z0-9]+(?:_[a-z0-9]+)+_\d+\.jpg$"),
    ".jpeg": re.compile(r"^tex_[a-z0-9]+(?:_[a-z0-9]+)+_\d+\.jpeg$"),
    ".gdshader": re.compile(r"^shd_[a-z0-9]+(?:_[a-z0-9]+)+\.gdshader$"),
    ".ogg": re.compile(r"^aud_[a-z0-9]+(?:_[a-z0-9]+)+_(?:[a-z]{2}(?:_[a-z]{2})?)\.ogg$"),
    ".wav": re.compile(r"^aud_[a-z0-9]+(?:_[a-z0-9]+)+_(?:[a-z]{2}(?:_[a-z]{2})?)\.wav$"),
    ".mp3": re.compile(r"^aud_[a-z0-9]+(?:_[a-z0-9]+)+_(?:[a-z]{2}(?:_[a-z]{2})?)\.mp3$"),
    ".tres": re.compile(r"^mat_[a-z0-9]+(?:_[a-z0-9]+)+\.tres$|^res_[a-z0-9]+(?:_[a-z0-9]+)+\.tres$"),
}


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8-sig", errors="replace")


def check_gdscript_contracts(errors: list[str]) -> None:
    scripts_dir = PROJECT / "scripts"
    for path in sorted(scripts_dir.rglob("*.gd")):
        text = read_text(path)
        if not re.search(r"^class_name\s+\w+", text, re.MULTILINE):
            continue
        header = "\n".join(text.splitlines()[:40])
        missing = [tag for tag in CONTRACT_TAGS if tag not in header]
        if missing:
            rel = path.relative_to(ROOT)
            errors.append(f"{rel}: falta contrato de clase ({', '.join(missing)})")


def check_cpp_contracts(errors: list[str]) -> None:
    src_dir = PROJECT / "gdextension" / "src"
    for path in sorted(src_dir.glob("*.h")):
        text = read_text(path)
        class_match = re.search(r"^class\s+\w+\s*(?:final\s*)?(?::|\{)", text, re.MULTILINE)
        if not class_match:
            continue
        before = text[: class_match.start()]
        blocks = re.findall(r"/\*\*.*?\*/", before, re.DOTALL)
        contract = blocks[-1] if blocks else ""
        missing = [tag for tag in CPP_CONTRACT_TAGS if tag not in contract]
        if missing:
            rel = path.relative_to(ROOT)
            errors.append(f"{rel}: falta contrato de clase ({', '.join(missing)})")


def check_assets(errors: list[str]) -> None:
    for directory in ASSET_DIRS:
        if not directory.exists():
            continue
        for path in sorted(directory.rglob("*")):
            if not path.is_file():
                continue
            if any(part in SKIP_PARTS for part in path.relative_to(ROOT).parts):
                continue
            if path.name in LEGACY_ASSET_NAMES or path.name.endswith(".import") or path.name.endswith(".uid"):
                continue
            suffix = path.suffix.lower()
            pattern = ASSET_PATTERNS.get(suffix)
            if pattern is None:
                continue
            if not pattern.match(path.name):
                rel = path.relative_to(ROOT)
                errors.append(f"{rel}: nombre de asset no cumple la convención ({suffix})")


def check_forbidden_files(errors: list[str]) -> None:
    for path in sorted(ROOT.rglob("*")):
        if not path.is_file():
            continue
        parts = path.relative_to(ROOT).parts
        if any(part in SKIP_PARTS for part in parts):
            continue
        if path.suffix.lower() in FORBIDDEN_EXTENSIONS:
            rel = path.relative_to(ROOT)
            errors.append(f"{rel}: artefacto binario/modelo prohibido en el repo")


def main() -> int:
    errors: list[str] = []
    check_gdscript_contracts(errors)
    check_cpp_contracts(errors)
    check_assets(errors)
    check_forbidden_files(errors)
    if errors:
        print("STYLE CHECK FAILED:")
        for error in errors:
            print(f" - {error}")
        return 1
    print("STYLE_OK: contratos de clase, nombres de assets y artefactos verificados.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
