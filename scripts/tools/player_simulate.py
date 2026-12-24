#!/usr/bin/env python3
"""Simula a un jugador (toque, ratón, arrastre y clics de UI) con eventos sintéticos en Godot.

Por defecto lanza la ventana visible para que se pueda observar la interacción; usa
`--headless` para CI. El driver por defecto es `res://tests/phase2_player_sim.gd` y
puede sustituirse con `--driver` para otros escenarios que usen PlayerInputSimulator.
"""
from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics"
DEFAULT_GODOT = r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe"
DEFAULT_DRIVER = "res://tests/phase2_player_sim.gd"


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-bin", default=os.environ.get("GODOT_BIN", DEFAULT_GODOT))
    parser.add_argument("--driver", default=DEFAULT_DRIVER)
    parser.add_argument("--headless", action="store_true", help="Ejecutar sin ventana (tests/CI)")
    parser.add_argument("--timeout", type=float, default=120.0)
    parser.add_argument("--log", default=str(PROJECT / "builds" / "logs" / "player_sim.log"))
    args = parser.parse_args()

    command = [args.godot_bin]
    if args.headless:
        command.append("--headless")
    command.extend(["--path", str(PROJECT), "--script", args.driver])
    result = subprocess.run(
        command,
        cwd=str(ROOT),
        text=True,
        encoding="utf-8",
        errors="replace",
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        timeout=args.timeout,
        check=False,
    )
    output = result.stdout or ""
    log_path = Path(args.log)
    log_path.parent.mkdir(parents=True, exist_ok=True)
    log_path.write_text(output, encoding="utf-8")
    print(output.rstrip())
    if result.returncode != 0 or "PLAYER_SIM_OK" not in output:
        print(f"PLAYER_SIMULATE_FAIL rc={result.returncode} log={log_path}", file=sys.stderr)
        return 1
    print(f"PLAYER_SIMULATE_OK driver={args.driver} headless={args.headless} log={log_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
