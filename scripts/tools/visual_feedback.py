#!/usr/bin/env python3
"""Captura una escena Godot y la revisa con VLM local, reutilizando la instancia visible abierta.

No abre una ventana nueva por captura: usa SessionControl (puerto 8766) de la ventana
gestionada por `ui_sessions.py`, ejecuta el autotest dentro de esa misma instancia, guarda
la captura y restaura la escena original. Después lanza la revisión VLM local de Legion-IA.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics"
TOOLS = ROOT / "scripts" / "tools"
REVIEW_DIR = ROOT / "builds" / "reviews"
LOG_DIR = PROJECT / "builds" / "logs"
LOG_PATH = LOG_DIR / "visual_feedback.log"
DEFAULT_GODOT = r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe"


def scene_slug(scene: str) -> str:
    name = scene.rsplit("/", 1)[-1]
    if "." in name:
        name = name.rsplit(".", 1)[0]
    return name or "scene"


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--scene", default="res://scenes/scn_town_phase2_smoke.tscn")
    parser.add_argument("--godot-bin", default=os.environ.get("GODOT_BIN", DEFAULT_GODOT))
    parser.add_argument("--screenshot", type=Path, default=None)
    parser.add_argument("--report", type=Path, default=None)
    parser.add_argument("--no-capture", action="store_true", help="Revisar una captura existente sin ejecutar la escena")
    parser.add_argument("--expect", default=None, help="Marcador de éxito (por defecto se infiere)")
    parser.add_argument("--preset", default="scene")
    parser.add_argument("--context", default="")
    parser.add_argument("--focus", default="")
    parser.add_argument("--extra-prompt", default="")
    parser.add_argument("--model", default=os.environ.get("VLM_MODEL", "qwen3-vl:8b-instruct-q8_0"))
    parser.add_argument("--endpoint", default=None)
    parser.add_argument("--timeout", type=float, default=600.0)
    args = parser.parse_args()

    slug = scene_slug(args.scene)
    screenshot = args.screenshot or (REVIEW_DIR / f"{slug}.png")
    report = args.report or (REVIEW_DIR / f"{slug}.md")
    screenshot = screenshot if screenshot.is_absolute() else ROOT / screenshot
    report = report if report.is_absolute() else ROOT / report
    screenshot.parent.mkdir(parents=True, exist_ok=True)
    report.parent.mkdir(parents=True, exist_ok=True)
    LOG_DIR.mkdir(parents=True, exist_ok=True)

    if not args.no_capture:
        import ui_sessions

        ensured = ui_sessions.ensure("godot-game", ui_sessions.DEFAULT_BLENDER, args.godot_bin, str(ui_sessions.DEFAULT_BLEND), ui_sessions.DEFAULT_GAME_SCENE, 30.0)
        if ensured != 0:
            print("VISUAL_FEEDBACK_FAIL no hay instancia visible con SessionControl; ejecuta ui_sessions.py ensure godot-game", file=sys.stderr)
            return 1
        try:
            response = ui_sessions.control_command(
                "run_autotest",
                {"scene": args.scene, "screenshot": str(screenshot)},
                timeout=args.timeout,
            )
        except (OSError, RuntimeError, json.JSONDecodeError) as exc:
            print(f"VISUAL_FEEDBACK_FAIL control de instancia: {exc}", file=sys.stderr)
            return 1
        LOG_PATH.write_text(json.dumps(response, ensure_ascii=False, indent=2), encoding="utf-8")
        result = response.get("result", {}) if isinstance(response, dict) else {}
        marker = str(result.get("marker", ""))
        if not bool(response.get("ok", False)) or int(result.get("exit_code", 1)) != 0:
            print(marker or json.dumps(response, ensure_ascii=False), file=sys.stderr)
            print(f"VISUAL_FEEDBACK_FAIL autotest en instancia reutilizada log={LOG_PATH}", file=sys.stderr)
            return 1
        expected = args.expect
        if expected is None:
            if "pipeline3d" in slug:
                expected = "PIPELINE3D_SMOKE_OK"
            elif "phase2" in slug:
                expected = "PHASE2_SMOKE_OK"
            else:
                expected = "PHASE1_SMOKE_OK"
        if expected not in marker:
            print(f"VISUAL_FEEDBACK_FAIL marcador esperado {expected} no encontrado: {marker}", file=sys.stderr)
            return 1
        if not screenshot.is_file():
            print(f"VISUAL_FEEDBACK_FAIL no se creó la captura {screenshot}", file=sys.stderr)
            return 1
        print(f"VISUAL_CAPTURE_OK scene={args.scene} screenshot={screenshot} reused=true pid={result.get('pid', '')} log={LOG_PATH}")

    if not screenshot.is_file():
        print(f"VISUAL_FEEDBACK_FAIL no existe la captura {screenshot}", file=sys.stderr)
        return 1

    command = [
        sys.executable,
        str(TOOLS / "vlm_review.py"),
        str(screenshot),
        "--preset",
        args.preset,
        "--context",
        args.context,
        "--model",
        args.model,
        "--out",
        str(report),
        "--quiet",
    ]
    if args.focus:
        command.extend(["--focus", args.focus])
    if args.extra_prompt:
        command.extend(["--extra-prompt", args.extra_prompt])
    if args.endpoint:
        command.extend(["--endpoint", args.endpoint])
    review = subprocess.run(
        command,
        cwd=str(ROOT),
        text=True,
        encoding="utf-8",
        errors="replace",
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        timeout=args.timeout,
    )
    print(review.stdout or "")
    if review.returncode != 0:
        print(f"VISUAL_FEEDBACK_FAIL falló la revisión VLM report={report}", file=sys.stderr)
        return 1
    print(f"VISUAL_FEEDBACK_OK screenshot={screenshot} report={report} meta={report.with_suffix('.json')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
