#!/usr/bin/env python3
"""Regenera y verifica los assets de la Fase 1 con un solo comando.

Pasos: Blender (assets 3D) -> ComfyUI Legion-IA (texturas 2D) -> import y smoke de Godot.
Por defecto Blender se abre con ventana visible; usa --background-blender para CI/headless.
Los pasos ya generados pueden reutilizarse con --skip-blender / --skip-comfy.
"""
from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

import ui_sessions

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics"
TOOLS = ROOT / "scripts" / "tools"
BLEND_PATH = ROOT / "games" / "retro_rpg" / "assets_src" / "blender" / "blend_phase1_assets.blend"

DEFAULT_BLENDER = r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"
DEFAULT_GODOT = r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe"
EXPECTED_FILES = [
    PROJECT / "assets" / "models" / "msh_bldg_placeholder_lod00.glb",
    PROJECT / "assets" / "models" / "msh_prop_tree_lod00.glb",
    PROJECT / "assets" / "models" / "msh_char_pawn_lod00.glb",
    PROJECT / "assets" / "textures" / "tex_ui_icon_town_256.png",
    PROJECT / "assets" / "textures" / "tex_ui_portrait_npc_256.png",
    PROJECT / "assets" / "textures" / "tex_town_ground_tile_256.png",
]


def run(command: list[str], cwd: Path = ROOT) -> subprocess.CompletedProcess[str]:
    print("$ " + " ".join(f'"{part}"' if " " in part else part for part in command))
    return subprocess.run(command, cwd=str(cwd), text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)


def ensure_ok(result: subprocess.CompletedProcess[str], label: str) -> None:
    if result.stdout:
        print(result.stdout.rstrip())
    if result.returncode != 0:
        raise RuntimeError(f"{label} terminó con código {result.returncode}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--blender-bin", default=os.environ.get("BLENDER_BIN", DEFAULT_BLENDER))
    parser.add_argument("--godot-bin", default=os.environ.get("GODOT_BIN", DEFAULT_GODOT))
    parser.add_argument("--background-blender", action="store_true", help="Ejecutar Blender sin UI (CI)")
    parser.add_argument("--skip-blender", action="store_true")
    parser.add_argument("--skip-comfy", action="store_true")
    parser.add_argument("--skip-godot", action="store_true")
    parser.add_argument("--size", type=int, default=256)
    parser.add_argument("--steps", type=int, default=20)
    parser.add_argument("--seed", type=int, default=12345)
    args = parser.parse_args()

    if not args.skip_blender:
        script = TOOLS / "blender_phase1_assets.py"
        script_args = [
            "--output-dir",
            str(PROJECT / "assets" / "models"),
            "--blend-path",
            str(BLEND_PATH),
        ]
        if args.background_blender:
            command = [
                args.blender_bin,
                "--background",
                "--factory-startup",
                "--python",
                str(script),
                "--python-exit-code",
                "1",
                "--",
                *script_args,
            ]
            result = run(command)
            ensure_ok(result, "Blender")
            if "BLENDER_PHASE1_OK" not in result.stdout:
                raise RuntimeError("Blender no confirmó BLENDER_PHASE1_OK")
        else:
            existing = ui_sessions.find_blender()
            if existing is None:
                ui_sessions.ensure("blender", args.blender_bin, ui_sessions.DEFAULT_GODOT_GUI, str(BLEND_PATH), "", 30.0)
            try:
                response = ui_sessions.run_blender_script(script, script_args, timeout=600.0)
                if response.get("status") != "success":
                    raise RuntimeError(f"Blender MCP devolvió error: {response}")
                result_text = str(response.get("result", {}).get("result", ""))
                if "BLENDER_PHASE1_OK" not in result_text:
                    raise RuntimeError("Blender no confirmó BLENDER_PHASE1_OK")
                print(result_text.rstrip())
            except OSError as exc:
                print(f"Aviso: no se pudo usar el servidor MCP de Blender ({exc}); se regenera en segundo plano sin abrir otra ventana.")
                command = [
                    args.blender_bin,
                    "--background",
                    "--factory-startup",
                    "--python",
                    str(script),
                    "--python-exit-code",
                    "1",
                    "--",
                    *script_args,
                ]
                result = run(command)
                ensure_ok(result, "Blender")
                if "BLENDER_PHASE1_OK" not in result.stdout:
                    raise RuntimeError("Blender no confirmó BLENDER_PHASE1_OK")

    if not args.skip_comfy:
        result = run([
            sys.executable,
            str(TOOLS / "comfyui_phase1_assets.py"),
            "--output-dir",
            str(PROJECT / "assets" / "textures"),
            "--manifest",
            str(ROOT / "games" / "retro_rpg" / "assets_src" / "comfyui" / "phase1_manifest.json"),
            "--size",
            str(args.size),
            "--steps",
            str(args.steps),
            "--seed",
            str(args.seed),
        ])
        ensure_ok(result, "ComfyUI")
        if "COMFYUI_PHASE1_OK" not in result.stdout:
            raise RuntimeError("ComfyUI no confirmó COMFYUI_PHASE1_OK")

    missing = [str(path.relative_to(ROOT)) for path in EXPECTED_FILES if not path.is_file()]
    if missing:
        raise RuntimeError("Faltan assets esperados: " + ", ".join(missing))

    if not args.skip_godot:
        result = run([args.godot_bin, "--headless", "--path", str(PROJECT), "--import"])
        ensure_ok(result, "Godot import")
        result = run([
            args.godot_bin,
            "--headless",
            "--path",
            str(PROJECT),
            "--scene",
            "res://scenes/scn_town_phase1_smoke.tscn",
            "--",
            "--autotest",
        ])
        ensure_ok(result, "Godot Phase 1 smoke")
        if "PHASE1_SMOKE_OK" not in result.stdout:
            raise RuntimeError("Godot no confirmó PHASE1_SMOKE_OK")

    print("PHASE1_OK")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"PHASE1_FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
