#!/usr/bin/env python3
"""Construye GDExtension web (Emscripten 6.0.12) y exporta el mini-juego Web de Godot.

Un comando:
  python scripts/tools/phase3_web_regenerate.py
  python scripts/tools/phase3_web_regenerate.py --skip-ext --verify-only

Durante la exportación Web se retiran temporalmente los autoloads de desarrollo
(MCPRuntime, _mcp_game_helper, SessionControl) y se excluyen addons/dev scripts del PCK;
project.godot se restaura siempre en finally. El resultado queda en
games/retro_rpg/godot-projects/real-politics/builds/web (ignorado por Git).
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics"
GDEXT = PROJECT / "gdextension"
WEB_DIR = PROJECT / "builds" / "web"
PROJECT_FILE = PROJECT / "project.godot"
DEFAULT_EMSDK = Path(os.environ.get("EMSDK", r"E:\Programa\tools\emsdk"))
DEFAULT_GODOT = r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe"
EXPECTED_OUTPUTS = [
    "index.html",
    "index.js",
    "index.wasm",
    "index.side.wasm",
    "index.pck",
    "real_politics_native.web.template_release.wasm32.nothreads.wasm",
]
DEV_AUTOLOADS = ("MCPRuntime", "_mcp_game_helper", "SessionControl")
LOG_DIR = ROOT / "builds"


def emsdk_environment(emsdk: Path) -> dict[str, str]:
    environment = os.environ.copy()
    upstream = emsdk / "upstream" / "emscripten"
    node_dir = emsdk / "node" / "24.19.0_64bit"
    python_dir = emsdk / "python" / "3.13.3_64bit"
    parts = [str(emsdk), str(upstream)]
    if node_dir.is_dir():
        parts.append(str(node_dir))
    environment["EMSDK"] = str(emsdk)
    if (node_dir / "node.exe").is_file():
        environment["EMSDK_NODE"] = str(node_dir / "node.exe")
    if (python_dir / "python.exe").is_file():
        environment["EMSDK_PYTHON"] = str(python_dir / "python.exe")
    environment["PATH"] = os.pathsep.join(parts + [environment.get("PATH", "")])
    return environment


def run_logged(command: list[str], cwd: Path, env: dict[str, str] | None, log_path: Path, timeout: float) -> subprocess.CompletedProcess[str]:
    print("$ " + " ".join(command))
    result = subprocess.run(
        command,
        cwd=str(cwd),
        env=env,
        text=True,
        encoding="utf-8",
        errors="replace",
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        timeout=timeout,
        check=False,
    )
    output = result.stdout or ""
    LOG_DIR.mkdir(parents=True, exist_ok=True)
    log_path.write_text(output, encoding="utf-8")
    return result


def build_extension(emsdk: Path, jobs: int, skip_ext: bool) -> Path:
    web_lib = GDEXT / "bin" / "web" / "real_politics_native.web.template_release.wasm32.nothreads.wasm"
    if skip_ext:
        if not web_lib.is_file():
            raise RuntimeError(f"Falta {web_lib}; ejecuta sin --skip-ext")
        print(f"WEB_EXT_REUSE {web_lib.relative_to(ROOT)}")
        return web_lib
    environment = emsdk_environment(emsdk)
    emcc_name = "emcc.exe" if os.name == "nt" else "emcc"
    emcc_path = emsdk / "upstream" / "emscripten" / emcc_name
    emcc_command = str(emcc_path) if emcc_path.is_file() else "emcc"
    emcc = subprocess.run([emcc_command, "--version"], env=environment, text=True, capture_output=True, check=False)
    if emcc.returncode != 0:
        raise RuntimeError(f"Emscripten no está disponible en {emsdk}: {emcc.stdout[:200]}")
    version_line = (emcc.stdout or "").splitlines()[0]
    print("EMSCRIPTEN " + version_line)
    if "6.0.12" not in version_line:
        print("Aviso: se esperaba Emscripten 6.0.12 (versión de las plantillas Godot 4.8); continuando.")
    log_path = LOG_DIR / "phase3_web_ext_build.log"
    result = run_logged(
        [sys.executable, "-m", "SCons", "platform=web", "target=template_release", "arch=wasm32", "threads=no", f"-j{jobs}"],
        GDEXT,
        environment,
        log_path,
        timeout=1200.0,
    )
    if result.returncode != 0 or not web_lib.is_file():
        print((result.stdout or "")[-3000:])
        raise RuntimeError(f"falló la compilación GDExtension web; ver {log_path}")
    print(f"WEB_EXT_OK {web_lib.relative_to(ROOT)} bytes={web_lib.stat().st_size}")
    return web_lib


def strip_dev_autoloads(project_text: str) -> str:
    lines = project_text.splitlines(keepends=True)
    pattern = re.compile(r"^\s*(?:" + "|".join(re.escape(name) for name in DEV_AUTOLOADS) + r")(?:\.\w+)?\s*=")
    filtered = [line for line in lines if not pattern.match(line)]
    if len(filtered) == len(lines):
        raise RuntimeError("no se encontraron autoloads de desarrollo que retirar para Web")
    text = "".join(filtered)
    # Los addons de editor inyectan MCPRuntime al cargar el proyecto; para Web se desactivan.
    text = re.sub(
        r"(\[editor_plugins\]\s*\n\s*enabled=)PackedStringArray\([^\n]*\)",
        r"\1PackedStringArray()",
        text,
        count=1,
    )
    return text


def export_web(godot_bin: str, verify_only: bool) -> subprocess.CompletedProcess[str]:
    original_bytes = PROJECT_FILE.read_bytes()
    patched = strip_dev_autoloads(original_bytes.decode("utf-8"))
    export_log = LOG_DIR / "phase3_web_export.log"
    if not verify_only:
        WEB_DIR.mkdir(parents=True, exist_ok=True)
        for old in WEB_DIR.glob("*"):
            if old.is_file():
                old.unlink()
    try:
        PROJECT_FILE.write_text(patched, encoding="utf-8")
        import_result = run_logged(
            [godot_bin, "--headless", "--path", str(PROJECT), "--import"],
            ROOT,
            None,
            LOG_DIR / "phase3_web_import.log",
            timeout=180.0,
        )
        if import_result.returncode != 0 or "SCRIPT ERROR" in (import_result.stdout or ""):
            print((import_result.stdout or "")[-2000:])
            raise RuntimeError("falló godot --import para Web")
        if verify_only:
            return import_result
        result = run_logged(
            [godot_bin, "--headless", "--path", str(PROJECT), "--export-release", "Web", "builds/web/index.html"],
            ROOT,
            None,
            export_log,
            timeout=240.0,
        )
        if result.returncode != 0 or "SCRIPT ERROR" in (result.stdout or "") or "ERROR:" in (result.stdout or ""):
            print((result.stdout or "")[-3000:])
            raise RuntimeError(f"falló la exportación Web; ver {export_log}")
        missing = [name for name in EXPECTED_OUTPUTS if not (WEB_DIR / name).is_file()]
        if missing:
            raise RuntimeError("faltan salidas Web: " + ", ".join(missing))
        return result
    finally:
        PROJECT_FILE.write_bytes(original_bytes)


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot-bin", default=os.environ.get("GODOT_BIN", DEFAULT_GODOT))
    parser.add_argument("--emsdk", type=Path, default=DEFAULT_EMSDK)
    parser.add_argument("--skip-ext", action="store_true")
    parser.add_argument("--verify-only", action="store_true")
    parser.add_argument("--jobs", type=int, default=8)
    args = parser.parse_args()

    started = time.time()
    if not args.verify_only:
        build_extension(args.emsdk, args.jobs, args.skip_ext)
    export_web(args.godot_bin, args.verify_only)
    if not args.verify_only:
        print(f"WEB_EXPORT_OK dir={WEB_DIR} elapsed={time.time() - started:.1f}s")
    else:
        print("WEB_VERIFY_OK")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"PHASE3_WEB_FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
