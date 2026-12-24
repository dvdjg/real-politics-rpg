#!/usr/bin/env python3
"""Pipeline 3D reproducible: descarga KayKit -> Blender -> Godot (retarget + smoke).

Un solo comando:
  python scripts/tools/pipeline3d_regenerate.py

Por defecto reutiliza/abre Blender visible (MCP) y ejecuta el smoke Godot headless.
CI/headless: añade `--background-blender`.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics"
MODELS = PROJECT / "assets" / "models"
TEXTURES = PROJECT / "assets" / "textures"
ASSETS_SRC = ROOT / "games" / "retro_rpg" / "assets_src"
PIPELINE_ASSETS = ASSETS_SRC / "pipeline3d"
RAW_DIR = ROOT / "builds" / "downloads" / "kaykit-adventurers-1.0"
LOG_DIR = PROJECT / "builds" / "logs"
GODOT_LOG = LOG_DIR / "pipeline3d_godot.log"
BLENDER_LOG = ROOT / "builds" / "pipeline3d_blender.log"
TOOLS = ROOT / "scripts" / "tools"
DEFAULT_GODOT = r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe"
DEFAULT_BLENDER = r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"
KAYKIT_COMMIT = "672074b73ba276876a19e8816ecdc5241817ab47"
RAW_BASE = f"https://raw.githubusercontent.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/{KAYKIT_COMMIT}/addons/kaykit_character_pack_adventures"
SOURCES = [
    {"name": "Knight.glb", "url": f"{RAW_BASE}/Characters/gltf/Knight.glb", "sha256": "60428e3abc09ba83e595d256e3af8c5c976b46cdae599f0802fc82b4a3445168"},
    {"name": "Mage.glb", "url": f"{RAW_BASE}/Characters/gltf/Mage.glb", "sha256": "cf898585da33fab50c724d31605fb931eb2912e6d2280092141e98ca81ad507d"},
    {"name": "LICENSE.txt", "url": f"{RAW_BASE}/LICENSE.txt", "sha256": "ae322141814056dda0deea7540d74c41d87aee1da319977cd1bd84ee5a923629"},
]
LICENSE_DEST = PIPELINE_ASSETS / "KAYKIT_ADVENTURERS_LICENSE.txt"
BLENDER_SCRIPT = TOOLS / "blender_pipeline3d_assets.py"
GENERATED_GLBS = [
    "msh_bldg_modular_townhall_lod00.glb",
    "msh_prop_official_car_lod00.glb",
    "msh_char_knight_lod00.glb",
    "msh_char_mage_lod00.glb",
    "msh_char_marcelino_lod00.glb",
]
CHARACTER_SUBRESOURCE = {
    "msh_char_knight_lod00.glb": "PATH:GEO_Char_Knight/Rig/Skeleton3D",
    "msh_char_mage_lod00.glb": "PATH:GEO_Char_Mage/Rig/Skeleton3D",
    "msh_char_marcelino_lod00.glb": "PATH:GEO_Char_Marcelino/Rig/Skeleton3D",
}
BONE_MAP_RES = "res://assets/rigs/res_rig_kaykit_humanoid.tres"


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def ensure_sources(force: bool = False) -> None:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    for source in SOURCES:
        path = RAW_DIR / source["name"]
        valid = path.is_file() and sha256_file(path) == source["sha256"]
        if force or not valid:
            print(f"Descargando {source['url']}")
            request = urllib.request.Request(source["url"], headers={"User-Agent": "real-politics-pipeline3d"})
            with urllib.request.urlopen(request, timeout=120) as response:
                path.write_bytes(response.read())
            actual = sha256_file(path)
            if actual != source["sha256"]:
                raise RuntimeError(f"SHA256 inesperado para {path}: {actual}")
        print(f"SOURCE_OK {source['name']} sha256={source['sha256']}")
    LICENSE_DEST.parent.mkdir(parents=True, exist_ok=True)
    LICENSE_DEST.write_bytes((RAW_DIR / "LICENSE.txt").read_bytes())


def run_godot(godot_bin: str, arguments: list[str], label: str, timeout: float = 180.0) -> subprocess.CompletedProcess[str]:
    LOG_DIR.mkdir(parents=True, exist_ok=True)
    command = [godot_bin, "--headless", "--path", str(PROJECT), *arguments]
    print("$ " + " ".join(command))
    result = subprocess.run(
        command,
        cwd=str(ROOT),
        text=True,
        encoding="utf-8",
        errors="replace",
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        timeout=timeout,
        check=False,
    )
    output = result.stdout or ""
    with GODOT_LOG.open("a", encoding="utf-8") as log_file:
        log_file.write(f"\n=== {time.strftime('%Y-%m-%d %H:%M:%S')} {label} rc={result.returncode} ===\n{output}\n")
    if result.returncode != 0 or "SCRIPT ERROR" in output:
        print(output[-4000:])
        raise RuntimeError(f"{label} falló (rc={result.returncode}); ver {GODOT_LOG}")
    return result


def blender_arguments() -> list[str]:
    return [
        "--building-output", str(MODELS / GENERATED_GLBS[0]),
        "--building-atlas", str(TEXTURES / "tex_bldg_townhall_atlas_256.png"),
        "--machine-output", str(MODELS / GENERATED_GLBS[1]),
        "--knight-source", str(RAW_DIR / "Knight.glb"),
        "--mage-source", str(RAW_DIR / "Mage.glb"),
        "--knight-output", str(MODELS / GENERATED_GLBS[2]),
        "--mage-output", str(MODELS / GENERATED_GLBS[3]),
        "--marcelino-output", str(MODELS / GENERATED_GLBS[4]),
        "--manifest", str(PIPELINE_ASSETS / "blender_manifest.json"),
    ]


def run_blender(blender_bin: str, background: bool, timeout: float = 600.0) -> str:
    script_args = blender_arguments()
    if background:
        command = [blender_bin, "--background", "--factory-startup", "--python-exit-code", "1", "--python", str(BLENDER_SCRIPT), "--", *script_args]
        print("$ " + " ".join(command))
        result = subprocess.run(command, cwd=str(ROOT), text=True, encoding="utf-8", errors="replace", stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout, check=False)
        BLENDER_LOG.write_text(result.stdout or "", encoding="utf-8")
        if result.returncode != 0 or "BLENDER_PIPELINE3D_OK" not in (result.stdout or ""):
            print((result.stdout or "")[-4000:])
            raise RuntimeError(f"Blender falló (rc={result.returncode}); ver {BLENDER_LOG}")
        marker_line = next(line for line in (result.stdout or "").splitlines() if "BLENDER_PIPELINE3D_OK" in line)
        print("BLENDER_PIPELINE3D_OK")
        return marker_line
    import ui_sessions

    existing = ui_sessions.find_blender()
    if existing is None:
        ui_sessions.ensure("blender", blender_bin, ui_sessions.DEFAULT_GODOT_GUI, str(ui_sessions.DEFAULT_BLEND), "", 30.0)
    try:
        response = ui_sessions.run_blender_script(BLENDER_SCRIPT, script_args, timeout=timeout)
        if response.get("status") != "success":
            raise RuntimeError(f"Blender MCP devolvió error: {response}")
        output = str(response.get("result", {}).get("result", ""))
        if "BLENDER_PIPELINE3D_OK" not in output:
            raise RuntimeError("Blender no confirmó BLENDER_PIPELINE3D_OK")
        lines = [line for line in output.splitlines() if "BLENDER_PIPELINE3D_OK" in line]
        BLENDER_LOG.write_text(output, encoding="utf-8")
        print("BLENDER_PIPELINE3D_OK (instancia visible reutilizada)")
        return lines[-1] if lines else output
    except OSError as exc:
        print(f"Aviso: no se pudo usar Blender MCP ({exc}); se ejecuta en segundo plano.")
        return run_blender(blender_bin, True, timeout)


def configure_godot_imports() -> None:
    for glb_name in GENERATED_GLBS:
        import_path = MODELS / f"{glb_name}.import"
        if not import_path.is_file():
            continue
        text = import_path.read_text(encoding="utf-8")
        text = re.sub(r"gltf/embedded_image_handling=\d+", "gltf/embedded_image_handling=2", text)
        node_path = CHARACTER_SUBRESOURCE.get(glb_name)
        if node_path is not None:
            block = (
                "_subresources={\n\"nodes\": {\n\"%s\": {\n\"retarget/bone_map\": Resource(\"%s\")\n}\n}\n}"
                % (node_path, BONE_MAP_RES)
            )
            if "_subresources={}" in text:
                text = text.replace("_subresources={}", block)
            elif "_subresources={" in text and "retarget/bone_map" not in text:
                text = re.sub(r"_subresources=\{[^}]*\}", block, text, count=1)
            elif "retarget/bone_map" not in text:
                text += "\n" + block + "\n"
        import_path.write_text(text, encoding="utf-8")
    for pattern in [
        "msh_bldg_modular_townhall_lod00_tex_*.png*",
        "msh_char_knight_lod00_*texture*.png*",
        "msh_char_mage_lod00_*texture*.png*",
    ]:
        for path in MODELS.glob(pattern):
            path.unlink()
            print(f"Sidecar extraído eliminado: {path.name}")


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-bin", default=os.environ.get("GODOT_BIN", DEFAULT_GODOT))
    parser.add_argument("--blender-bin", default=os.environ.get("BLENDER_BIN", DEFAULT_BLENDER))
    parser.add_argument("--background-blender", action="store_true", help="Ejecutar Blender sin UI (CI/headless)")
    parser.add_argument("--skip-download", action="store_true")
    parser.add_argument("--skip-blender", action="store_true")
    parser.add_argument("--skip-godot", action="store_true")
    parser.add_argument("--verify-only", action="store_true", help="No regenera; solo valida el smoke Godot")
    args = parser.parse_args()

    started = time.time()
    if not args.verify_only and not args.skip_download:
        ensure_sources()
    elif LICENSE_DEST.is_file():
        pass

    blender_marker = ""
    if not args.skip_blender and not args.verify_only:
        blender_marker = run_blender(args.blender_bin, args.background_blender)

    smoke_line = ""
    godot_result = None
    if not args.skip_godot:
        run_godot(args.godot_bin, ["--import"], "import-1", timeout=180.0)
        setup = run_godot(args.godot_bin, ["--script", "res://tests/pipeline3d_setup.gd"], "pipeline3d-setup", timeout=120.0)
        if "PIPELINE3D_SETUP_OK" not in (setup.stdout or ""):
            raise RuntimeError("Godot no confirmó PIPELINE3D_SETUP_OK")
        configure_godot_imports()
        run_godot(args.godot_bin, ["--import"], "import-2", timeout=180.0)
        marcelino_setup = run_godot(args.godot_bin, ["--script", "res://tests/marcelino_setup.gd"], "marcelino-setup", timeout=120.0)
        if "MARCELINO_SETUP_OK" not in (marcelino_setup.stdout or ""):
            raise RuntimeError("Godot no confirmó MARCELINO_SETUP_OK")
        godot_result = run_godot(args.godot_bin, ["--scene", "res://scenes/scn_pipeline3d_smoke.tscn", "--", "--autotest"], "pipeline3d-smoke", timeout=120.0)
        output = godot_result.stdout or ""
        lines = [line for line in output.splitlines() if "PIPELINE3D_SMOKE_OK" in line]
        if not lines:
            raise RuntimeError("Godot no confirmó PIPELINE3D_SMOKE_OK")
        smoke_line = lines[-1].strip()
        print(smoke_line)

    blender_manifest_path = PIPELINE_ASSETS / "blender_manifest.json"
    blender_manifest = json.loads(blender_manifest_path.read_text(encoding="utf-8")) if blender_manifest_path.is_file() else {}
    manifest = {
        "tool": "pipeline3d_regenerate",
        "created_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "elapsed_seconds": round(time.time() - started, 2),
        "third_party": {
            "pack": "KayKit Character Pack: Adventurers 1.0",
            "author": "Kay Lousberg (kaylousberg.com)",
            "license": "CC0 1.0",
            "source_repository": "https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0",
            "source_commit": KAYKIT_COMMIT,
            "license_file": str(LICENSE_DEST.relative_to(ROOT)),
            "raw_sources": [{"name": s["name"], "url": s["url"], "sha256": s["sha256"]} for s in SOURCES],
        },
        "outputs": {
            "building": str((MODELS / GENERATED_GLBS[0]).relative_to(ROOT)),
            "building_atlas": "games/retro_rpg/godot-projects/real-politics/assets/textures/tex_bldg_townhall_atlas_256.png",
            "machine": str((MODELS / GENERATED_GLBS[1]).relative_to(ROOT)),
            "knight": str((MODELS / GENERATED_GLBS[2]).relative_to(ROOT)),
            "mage": str((MODELS / GENERATED_GLBS[3]).relative_to(ROOT)),
            "marcelino": str((MODELS / GENERATED_GLBS[4]).relative_to(ROOT)),
            "bone_map": "games/retro_rpg/godot-projects/real-politics/assets/rigs/res_rig_kaykit_humanoid.tres",
        },
        "blender": blender_manifest,
        "godot": {
            "bone_map": BONE_MAP_RES,
            "smoke": smoke_line,
            "log": str(GODOT_LOG.relative_to(ROOT)),
            "retarget_node": "GeneralSkeleton",
            "shared_clips": ["idle", "walk", "talk"],
            "marcelino_animation": "res://assets/animations/res_anim_humanoid_core.tres",
            "marcelino_setup": "tests/marcelino_setup.gd",
        },
    }
    manifest_path = PIPELINE_ASSETS / "pipeline_manifest.json"
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Manifiesto: {manifest_path}")
    print(f"PIPELINE3D_OK elapsed={manifest['elapsed_seconds']}s")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"PIPELINE3D_FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
