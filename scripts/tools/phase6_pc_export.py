#!/usr/bin/env python3
"""Exporta y verifica la aplicación nativa PC (preset Windows Desktop, x86_64).

Uso:
  python scripts/tools/phase6_pc_export.py [--skip-ext] [--skip-verify]

El preset usa la feature `pc_app`; la tool retira temporalmente los autoloads de desarrollo
(MCPRuntime, _mcp_game_helper, SessionControl) para que el ejecutable exportado no dependa
de addons/scripts excluidos y restaura project.godot en `finally`.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT_DIR = ROOT / "games/retro_rpg/godot-projects/real-politics"
MANIFEST = PROJECT_DIR / "export_presets.cfg"
BUILD_DIR = PROJECT_DIR / "builds/windows"
EXE_PATH = BUILD_DIR / "real-politics.exe"
DEFAULT_GODOT = Path(r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe")
DEFAULT_MODEL = ROOT / "builds/models/qwen2.5-0.5b-instruct-q4_k_m.gguf"
REPORT = ROOT / "builds/reviews/pc_native_export.json"
LOG = ROOT / "builds/phase6_pc_export.log"
PRESET_NAME = "Windows Desktop"
DEV_AUTOLOADS = ("MCPRuntime", "_mcp_game_helper", "SessionControl")


def strip_dev_autoloads(project_text: str) -> str:
    pattern = re.compile(r"^\s*(?:" + "|".join(re.escape(name) for name in DEV_AUTOLOADS) + r")(?:\.\w+)?\s*=")
    lines = [line for line in project_text.splitlines(keepends=True) if not pattern.match(line)]
    text = "".join(lines)
    start = text.find("[editor_plugins]")
    if start >= 0:
        next_section = text.find("\n[", start + 1)
        replacement = "[editor_plugins]\n\nenabled=PackedStringArray()\n"
        if next_section >= 0:
            text = text[:start] + replacement + text[next_section + 1:]
        else:
            text = text[:start] + replacement
    return text


def run(command: list[str], cwd: Path, timeout: float = 900.0, env: dict[str, str] | None = None) -> subprocess.CompletedProcess[str]:
    print("$ " + " ".join(str(part) for part in command))
    return subprocess.run(command, cwd=str(cwd), env=env, text=True, encoding="utf-8", errors="replace", capture_output=True, timeout=timeout)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, default=DEFAULT_GODOT)
    parser.add_argument("--skip-ext", action="store_true")
    parser.add_argument("--skip-verify", action="store_true")
    parser.add_argument("--visible-screenshot", action="store_true")
    parser.add_argument("--jobs", type=int, default=8)
    args = parser.parse_args()

    if not MANIFEST.is_file():
        print(f"PHASE6_PC_FAIL missing={MANIFEST}")
        return 1
    if PRESET_NAME not in MANIFEST.read_text(encoding="utf-8"):
        print(f"PHASE6_PC_FAIL preset_ausente={PRESET_NAME}")
        return 1
    expected_main_scene = "res://scenes/scn_town_phase2_smoke.tscn"
    project_text_before = (PROJECT_DIR / "project.godot").read_text(encoding="utf-8")
    main_scene_match = re.search(r'run/main_scene="([^"]+)"', project_text_before)
    if main_scene_match is None or main_scene_match.group(1) != expected_main_scene:
        print(f"PHASE6_PC_FAIL main_scene_inesperado={main_scene_match.group(1) if main_scene_match else 'ausente'}; se esperaba {expected_main_scene}")
        return 1
    gdext = PROJECT_DIR / "gdextension"
    if not args.skip_ext:
        scons = run([sys.executable, "-m", "SCons", "platform=windows", "target=template_release", "arch=x86_64", f"-j{args.jobs}"], gdext, 900.0)
        if scons.returncode != 0:
            print((scons.stdout + scons.stderr)[-2000:])
            print("PHASE6_PC_FAIL scons_release")
            return 1
        print("PHASE6_PC_EXT_OK")
    project_file = PROJECT_DIR / "project.godot"
    original_project = project_file.read_text(encoding="utf-8")
    patched_project = strip_dev_autoloads(original_project)
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    try:
        project_file.write_text(patched_project, encoding="utf-8")
        imported = run([str(args.godot), "--headless", "--path", str(PROJECT_DIR), "--import"], ROOT, 300.0)
        if imported.returncode != 0:
            print((imported.stdout + imported.stderr)[-2000:])
            print("PHASE6_PC_FAIL import")
            return 1
        exported = run([str(args.godot), "--headless", "--path", str(PROJECT_DIR), "--export-release", PRESET_NAME, str(EXE_PATH)], ROOT, 600.0)
        LOG.write_text((exported.stdout or "") + (exported.stderr or ""), encoding="utf-8")
    finally:
        project_file.write_text(original_project, encoding="utf-8")
    if exported.returncode != 0 or not EXE_PATH.is_file():
        print((LOG.read_text(encoding="utf-8", errors="replace"))[-2000:])
        print("PHASE6_PC_FAIL export")
        return 1
    size_bytes = EXE_PATH.stat().st_size
    print(f"PHASE6_PC_EXPORT_OK exe={EXE_PATH.relative_to(ROOT)} bytes={size_bytes}")
    if args.skip_verify:
        return 0

    report = {
        "preset": PRESET_NAME,
        "exe": str(EXE_PATH.relative_to(ROOT)),
        "exe_bytes": size_bytes,
        "release_extension": (gdext / "bin/windows/real_politics_native.windows.template_release.x86_64.dll").is_file(),
        "checks": {},
    }
    environment = os.environ.copy()
    if DEFAULT_MODEL.is_file():
        environment["RP_LLM_MODEL"] = str(DEFAULT_MODEL)
    headless = run([str(EXE_PATH), "--headless", "--", "--pc-autotest"], BUILD_DIR, 180.0, environment)
    pc_output = (headless.stdout or "") + (headless.stderr or "")
    (ROOT / "builds/pc_native_export_pc.log").write_text(pc_output, encoding="utf-8", errors="replace")
    pc_ok = headless.returncode == 0 and "PC_APP_SMOKE_OK" in pc_output
    print(f"PHASE6_PC_VERIFY pc_smoke={pc_ok}")
    for line in pc_output.splitlines():
        if line.startswith("PC_APP_"):
            print(line)
    phase2 = run([str(EXE_PATH), "--headless", "--", "--autotest"], BUILD_DIR, 120.0, environment)
    phase2_output = (phase2.stdout or "") + (phase2.stderr or "")
    phase2_ok = phase2.returncode == 0 and "PHASE2_SMOKE_OK" in phase2_output
    print(f"PHASE6_PC_VERIFY phase2_smoke={phase2_ok}")
    report["checks"] = {
        "pc_autotest_ok": pc_ok,
        "phase2_autotest_ok": phase2_ok,
        "llm_model_present": DEFAULT_MODEL.is_file(),
    }
    if args.visible_screenshot:
        screenshot = ROOT / "builds/reviews/pc_native_exported.png"
        visible_env = environment.copy()
        visible_env["RP_PC_SCREENSHOT"] = str(screenshot)
        visible = run([str(EXE_PATH)], BUILD_DIR, 60.0, visible_env)
        visible_output = (visible.stdout or "") + (visible.stderr or "")
        shot_ok = visible.returncode == 0 and screenshot.is_file()
        report["checks"]["visible_screenshot_ok"] = shot_ok
        report["screenshot"] = str(screenshot.relative_to(ROOT))
        print(f"PHASE6_PC_VERIFY visible_screenshot={shot_ok}")
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if not (pc_ok and phase2_ok):
        print("PHASE6_PC_FAIL verify")
        return 1
    summary = re.search(r"PC_APP_SMOKE_OK[^\r\n]*", pc_output)
    print("PHASE6_PC_OK " + (summary.group(0) if summary else "pc_smoke=true"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
