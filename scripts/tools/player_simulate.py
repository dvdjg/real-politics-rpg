#!/usr/bin/env python3
"""Simula a un jugador (toque, ratón, arrastre y clics de UI) con eventos sintéticos en Godot.

Modo local visible (por defecto): reutiliza la ventana de juego abierta por `ui_sessions.py`
mediante SessionControl (puerto 8766), sin abrir ni cerrar otra instancia. Si no hay ventana,
la abre una vez y la deja abierta. `--headless` ejecuta un driver corto en segundo plano
(CI/automatización) y lo registra en la coordinación mientras dura.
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
DEFAULT_GODOT = r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe"
DEFAULT_DRIVER = "res://tests/phase2_player_sim.gd"


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-bin", default=os.environ.get("GODOT_BIN", DEFAULT_GODOT))
    parser.add_argument("--driver", default=DEFAULT_DRIVER)
    parser.add_argument("--headless", action="store_true", help="Usar worker headless nuevo (CI); no reutiliza ventana")
    parser.add_argument("--no-reuse", action="store_true", help="Forzar worker nuevo aunque haya ventana (no recomendado)")
    parser.add_argument("--timeout", type=float, default=120.0)
    parser.add_argument("--log", default=str(PROJECT / "builds" / "logs" / "player_sim.log"))
    args = parser.parse_args()
    log_path = Path(args.log)
    log_path.parent.mkdir(parents=True, exist_ok=True)

    if not args.headless and not args.no_reuse:
        import ui_sessions

        ensured = ui_sessions.ensure("godot-game", ui_sessions.DEFAULT_BLENDER, args.godot_bin, str(ui_sessions.DEFAULT_BLEND), ui_sessions.DEFAULT_GAME_SCENE, 30.0)
        if ensured != 0:
            print("PLAYER_SIMULATE_FAIL no hay instancia visible con SessionControl; relanza con ui_sessions.py ensure godot-game o usa --headless", file=sys.stderr)
            return 1
        try:
            response = ui_sessions.control_command("run_player_sim", timeout=args.timeout)
        except (OSError, RuntimeError, json.JSONDecodeError) as exc:
            print(f"PLAYER_SIMULATE_FAIL control de instancia: {exc}", file=sys.stderr)
            return 1
        log_path.write_text(json.dumps(response, ensure_ascii=False, indent=2), encoding="utf-8")
        result = response.get("result", {}) if isinstance(response, dict) else {}
        marker = str(result.get("marker", ""))
        pid = result.get("pid", "")
        if bool(response.get("ok", False)) and bool(result.get("ok", False)) and "PLAYER_SIM_OK" in marker:
            print(marker)
            print(f"PLAYER_SIMULATE_OK driver=instance-reuse pid={pid} reused=true log={log_path}")
            return 0
        print(marker or json.dumps(response, ensure_ascii=False), file=sys.stderr)
        print(f"PLAYER_SIMULATE_FAIL instancia reutilizada pid={pid} log={log_path}", file=sys.stderr)
        return 1

    import agent_coord

    command = [args.godot_bin]
    if args.headless:
        command.append("--headless")
    command.extend(["--path", str(PROJECT), "--script", args.driver])
    process = subprocess.Popen(
        command,
        cwd=str(ROOT),
        text=True,
        encoding="utf-8",
        errors="replace",
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    instance_id = agent_coord.register_instance(
        program="godot-headless-worker",
        pid=process.pid,
        owner=os.environ.get("RP_AGENT_ID", "").strip() or "unassigned",
        purpose="simulación de jugador headless (driver %s)" % args.driver,
        command=" ".join(command),
        log=str(log_path),
        reuse_key="",
    )
    try:
        output, _ = process.communicate(timeout=args.timeout)
    except subprocess.TimeoutExpired:
        process.kill()
        output, _ = process.communicate()
        agent_coord.unregister_instance(instance_id)
        print(f"PLAYER_SIMULATE_FAIL timeout log={log_path}", file=sys.stderr)
        return 1
    agent_coord.unregister_instance(instance_id)
    output = output or ""
    log_path.write_text(output, encoding="utf-8")
    print(output.rstrip())
    if process.returncode != 0 or "PLAYER_SIM_OK" not in output:
        print(f"PLAYER_SIMULATE_FAIL rc={process.returncode} log={log_path}", file=sys.stderr)
        return 1
    print(f"PLAYER_SIMULATE_OK driver={args.driver} headless={args.headless} reused=false log={log_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
