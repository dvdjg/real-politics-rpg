#!/usr/bin/env python3
"""Lanza o automatiza el spike de diálogo clásico con ADC asíncrono.

Uso:
  python scripts/tools/dialogue_spike_pc.py --play
  python scripts/tools/dialogue_spike_pc.py --autoplay
  python scripts/tools/dialogue_spike_pc.py --autoplay --source
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "games/retro_rpg/godot-projects/real-politics"
DEFAULT_GODOT = Path(r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe")
SCREENSHOT = ROOT / "builds/reviews/dialogue_spike_selftest.png"
REPORT = ROOT / "builds/reviews/dialogue_spike_selftest.json"

sys.path.insert(0, str(Path(__file__).resolve().parent))
from voice_spike_pc import active_exe, bring_window_to_front  # noqa: E402


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--play", action="store_true", help="Abre la escena en la app exportada más reciente (o Godot si no hay .exe)")
    parser.add_argument("--autoplay", action="store_true", help="Ejecuta el autoplay visible, valida el marcador y guarda captura")
    parser.add_argument("--source", action="store_true", help="Fuerza ejecutar desde el proyecto Godot en vez del .exe")
    parser.add_argument("--godot", type=Path, default=DEFAULT_GODOT)
    parser.add_argument("--timeout", type=float, default=120.0)
    args = parser.parse_args()
    if not args.play and not args.autoplay:
        parser.print_help()
        return 2
    selected_exe = active_exe()
    use_exe = selected_exe.is_file() and not args.source
    if args.play:
        env = os.environ.copy()
        startupinfo = None
        if os.name == "nt":
            startupinfo = subprocess.STARTUPINFO()
            startupinfo.dwFlags |= subprocess.STARTF_USESHOWWINDOW
            startupinfo.wShowWindow = 1
        if use_exe:
            command = [str(selected_exe), "--", "--dialogue-spike"]
            cwd = str(selected_exe.parent)
            label = f"exe={selected_exe}"
        else:
            command = [str(args.godot), "--path", str(PROJECT), "--", "--dialogue-spike"]
            cwd = str(ROOT)
            label = "godot_proyecto"
        process = subprocess.Popen(command, env=env, cwd=cwd, startupinfo=startupinfo)
        focus = bring_window_to_front(process)
        print(f"DIALOGUE_SPIKE_PLAY {label} pid={process.pid} focus={focus.get('focused')}")
        return 0
    env = os.environ.copy()
    env["RP_DIALOGUE_AUTOPLAY"] = "1"
    env["RP_DIALOGUE_SCREENSHOT"] = str(SCREENSHOT)
    for key in ("RP_VOICE_MODEL", "RP_LLM_MODEL", "PHASE5_MODEL", "RP_DIALOGUE_MODEL"):
        env.pop(key, None)
    if use_exe:
        command = [str(selected_exe), "--", "--dialogue-spike"]
        runner = selected_exe.name
        cwd = str(selected_exe.parent)
    else:
        command = [str(args.godot), "--path", str(PROJECT), "--", "--dialogue-spike"]
        runner = "godot"
        cwd = str(ROOT)
    started = time.monotonic()
    try:
        result = subprocess.run(command, env=env, cwd=cwd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=args.timeout)
    except subprocess.TimeoutExpired:
        print(f"DIALOGUE_SPIKE_AUTOPLAY_FAIL timeout={args.timeout}")
        return 1
    elapsed_ms = round((time.monotonic() - started) * 1000)
    output = (result.stdout or "") + (result.stderr or "")
    markers = [line for line in output.splitlines() if line.startswith("DIALOGUE_SPIKE_")]
    ok = result.returncode == 0 and any("DIALOGUE_SPIKE_UI_OK" in line for line in markers) and SCREENSHOT.is_file()
    report = {
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "runner": runner,
        "returncode": result.returncode,
        "elapsed_ms": elapsed_ms,
        "ok": ok,
        "markers": markers[-8:],
        "screenshot": str(SCREENSHOT.relative_to(ROOT)) if SCREENSHOT.is_file() else "",
    }
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("\n".join(markers[-6:]))
    print(("DIALOGUE_SPIKE_AUTOPLAY_OK" if ok else "DIALOGUE_SPIKE_AUTOPLAY_FAIL") + f" runner={runner} elapsed_ms={elapsed_ms} screenshot={SCREENSHOT}")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
