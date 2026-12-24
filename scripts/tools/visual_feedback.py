#!/usr/bin/env python3
"""Ejecuta una escena Godot, captura una captura visible y la revisa con VLM local (Legion-IA).

Uso:
  python scripts/tools/visual_feedback.py \
      --scene res://scenes/scn_town_phase2_smoke.tscn \
      --context "Escena Fase 2 tras ajustar UI" \
      --focus "¿Hay solapamientos o elementos flotantes?"

Por defecto ejecuta la escena visible con `--autotest`, guarda la captura en
`builds/reviews/<escena>.png`, el log de Godot en `builds/logs/visual_feedback.log`
y el informe VLM en `builds/reviews/<escena>.md`. No usa servicios en la nube.
"""
from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics"
TOOLS = ROOT / "scripts" / "tools"
REVIEW_DIR = ROOT / "builds" / "reviews"
LOG_PATH = PROJECT / "builds" / "logs" / "visual_feedback.log"
DEFAULT_GODOT = r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe"


def scene_slug(scene: str) -> str:
    name = scene.rsplit("/", 1)[-1]
    if "." in name:
        name = name.rsplit(".", 1)[0]
    return name or "scene"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--scene", default="res://scenes/scn_town_phase2_smoke.tscn")
    parser.add_argument("--godot-bin", default=os.environ.get("GODOT_BIN", DEFAULT_GODOT))
    parser.add_argument("--screenshot", type=Path, default=None)
    parser.add_argument("--report", type=Path, default=None)
    parser.add_argument("--no-capture", action="store_true", help="Revisar una captura existente sin relanzar Godot")
    parser.add_argument("--expect", default=None, help="Marcador de éxito en stdout de Godot (por defecto se infiere)")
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
    LOG_PATH.parent.mkdir(parents=True, exist_ok=True)

    if not args.no_capture:
        expected = args.expect
        if expected is None:
            expected = "PHASE2_SMOKE_OK" if "phase2" in slug else "PHASE1_SMOKE_OK"
        environment = os.environ.copy()
        environment["PHASE1_SCREENSHOT"] = str(screenshot)
        environment["PHASE2_SCREENSHOT"] = str(screenshot)
        command = [
            args.godot_bin,
            "--path",
            str(PROJECT),
            "--scene",
            args.scene,
            "--",
            "--autotest",
        ]
        result = subprocess.run(
            command,
            cwd=str(ROOT),
            env=environment,
            text=True,
            encoding="utf-8",
            errors="replace",
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            timeout=args.timeout,
        )
        LOG_PATH.write_text(result.stdout or "", encoding="utf-8")
        if result.returncode != 0 or expected not in (result.stdout or ""):
            print(result.stdout or "")
            print(f"VISUAL_FEEDBACK_FAIL: Godot no confirmó {expected} (rc={result.returncode}) log={LOG_PATH}", file=sys.stderr)
            return 1
        if not screenshot.is_file():
            print(f"VISUAL_FEEDBACK_FAIL: no se creó la captura {screenshot}", file=sys.stderr)
            return 1
        print(f"VISUAL_CAPTURE_OK scene={args.scene} screenshot={screenshot} log={LOG_PATH}")

    if not screenshot.is_file():
        print(f"VISUAL_FEEDBACK_FAIL: no existe la captura {screenshot}", file=sys.stderr)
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
        print(f"VISUAL_FEEDBACK_FAIL: falló la revisión VLM report={report}", file=sys.stderr)
        return 1
    print(f"VISUAL_FEEDBACK_OK screenshot={screenshot} report={report} meta={report.with_suffix('.json')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
