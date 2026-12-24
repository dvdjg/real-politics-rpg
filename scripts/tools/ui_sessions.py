#!/usr/bin/env python3
"""Gestiona sesiones UI persistentes de Blender y Godot en Windows con trazas activas.

Reutiliza una ventana ya abierta antes de lanzar otra instancia. Si el usuario
cerró la sesión, `ensure` la vuelve a abrir en modo visible. Cada sesión lanzada
guarda stdout/stderr en `builds/logs/` y se verifica que sus servidores MCP
respondan y que el log no contenga errores conocidos.
"""
from __future__ import annotations

import argparse
import json
import os
import socket
import subprocess
import sys
import time
from pathlib import Path

import agent_coord

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics"
LOG_DIR = PROJECT / "builds" / "logs"
BLENDER_LOG = LOG_DIR / "blender_ui.log"
GODOT_EDITOR_LOG = LOG_DIR / "godot_editor.log"
GODOT_GAME_LOG = LOG_DIR / "godot_game.log"
DEFAULT_BLENDER = r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"
DEFAULT_GODOT_GUI = r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64.exe"
DEFAULT_BLEND = ROOT / "games" / "retro_rpg" / "assets_src" / "blender" / "blend_phase1_assets.blend"
DEFAULT_GAME_SCENE = "res://scenes/scn_town_phase2_smoke.tscn"
LOG_MAX_AGE_HOURS = 24
WINGET_LINKS = r"C:\Users\David\AppData\Local\Microsoft\WinGet\Links"
GODOT_AI_HTTP_PORT = 8642
GODOT_AI_WS_PORT = 9500
BLENDER_MCP_PORT = 9876
GAME_CONTROL_PORT = 8766
TRACE_ERROR_MARKERS = {
    "blender": ["Traceback (most recent call last)"],
    "godot-editor": [
        "Usage: uvx",
        "No such option",
        "The launched server process exited",
        "Launched server reported",
    ],
    "godot-game": ["SCRIPT ERROR", "Parse Error", "Invalid call"],
}

PS_UI_PROCESSES = r"""
$commands = @{}
Get-CimInstance Win32_Process | Where-Object { $_.Name -match 'blender|godot' } | ForEach-Object {
    $commands[[int]$_.ProcessId] = $_.CommandLine
}
Get-Process | Where-Object { $_.ProcessName -match 'blender|godot' } | ForEach-Object {
    $cmd = $commands[$_.Id]
    [pscustomobject]@{
        id = $_.Id
        name = $_.ProcessName
        window = $_.MainWindowTitle
        handle = [int64]$_.MainWindowHandle
        command_line = $cmd
    } | ConvertTo-Json -Compress
}
"""


def list_ui_processes() -> list[dict[str, object]]:
    if os.name != "nt":
        return []
    result = subprocess.run(
        ["powershell", "-NoProfile", "-Command", PS_UI_PROCESSES],
        cwd=str(ROOT),
        capture_output=True,
        text=True,
        check=False,
    )
    processes: list[dict[str, object]] = []
    for line in result.stdout.splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            item = json.loads(line)
        except json.JSONDecodeError:
            continue
        if isinstance(item, dict):
            processes.append(item)
    return processes


def is_godot(proc: dict[str, object]) -> bool:
    return "godot" in str(proc.get("name", "")).lower()


def is_blender(proc: dict[str, object]) -> bool:
    return "blender" in str(proc.get("name", "")).lower()


def is_visible(proc: dict[str, object]) -> bool:
    return int(proc.get("handle", 0) or 0) != 0 and bool(str(proc.get("window", "")).strip())


def command_of(proc: dict[str, object]) -> str:
    return str(proc.get("command_line") or "").lower()


def find_blender() -> dict[str, object] | None:
    for proc in list_ui_processes():
        if is_blender(proc) and is_visible(proc):
            return proc
    return None


def find_godot_editor() -> dict[str, object] | None:
    for proc in list_ui_processes():
        if not is_godot(proc) or not is_visible(proc):
            continue
        cmd = command_of(proc)
        if "--headless" in cmd or "--scene" in cmd:
            continue
        if "--editor" in cmd and ("real-politics" in cmd or str(PROJECT).lower() in cmd):
            return proc
    return None


def find_godot_game(scene: str = "") -> dict[str, object] | None:
    scene_lower = scene.lower()
    for proc in list_ui_processes():
        if not is_godot(proc) or not is_visible(proc):
            continue
        cmd = command_of(proc)
        if "--headless" in cmd or "--scene" not in cmd:
            continue
        if scene_lower == "" or scene_lower in cmd:
            return proc
    return None


def find_existing(target: str, scene: str = DEFAULT_GAME_SCENE) -> dict[str, object] | None:
    if target == "blender":
        return find_blender()
    if target == "godot-editor":
        return find_godot_editor()
    if target == "godot-game":
        return find_godot_game("")
    return None


def log_path_for(target: str) -> Path:
    if target == "blender":
        return BLENDER_LOG
    if target == "godot-editor":
        return GODOT_EDITOR_LOG
    return GODOT_GAME_LOG


def build_child_environment(extra: dict[str, str] | None = None) -> dict[str, str]:
    environment = os.environ.copy()
    if os.name == "nt":
        parts = [part for part in environment.get("PATH", "").split(";") if part]
        filtered = [part for part in parts if part.lower() != WINGET_LINKS.lower()]
        environment["PATH"] = ";".join([WINGET_LINKS, *filtered])
    if extra:
        environment.update(extra)
    return environment


def launch_detached(command: list[str], log_path: Path, extra_env: dict[str, str] | None = None) -> int:
    LOG_DIR.mkdir(parents=True, exist_ok=True)
    flags = 0
    if os.name == "nt":
        flags = subprocess.DETACHED_PROCESS | subprocess.CREATE_NEW_PROCESS_GROUP
    with open(log_path, "wb") as log_file:
        header = f"=== {time.strftime('%Y-%m-%d %H:%M:%S')} | {command} ===\n"
        log_file.write(header.encode("utf-8"))
        log_file.flush()
        process = subprocess.Popen(
            command,
            cwd=str(ROOT),
            env=build_child_environment(extra_env),
            stdin=subprocess.DEVNULL,
            stdout=log_file,
            stderr=subprocess.STDOUT,
            creationflags=flags,
            close_fds=True,
        )
    return int(process.pid)


def register_session_instance(target: str, proc: dict[str, object], purpose: str = "") -> str:
    purposes = {
        "blender": "Blender visible de trabajo/qa",
        "godot-editor": "Editor Godot visible del proyecto",
        "godot-game": "Ventana visible del juego para QA/simulación",
    }
    return agent_coord.register_instance(
        program=target,
        pid=int(proc.get("id", 0) or 0),
        owner=os.environ.get("RP_AGENT_ID", "").strip() or "unassigned",
        purpose=purpose or purposes.get(target, target),
        command=str(proc.get("command_line") or ""),
        log=str(log_path_for(target).relative_to(ROOT)),
        reuse_key=target,
        control_port=GAME_CONTROL_PORT if target == "godot-game" else None,
        instance_id=target,
    )


def control_command(command: str, params: dict[str, object] | None = None, timeout: float = 120.0) -> dict[str, object]:
    request_id = f"rp-{time.time_ns()}"
    payload = {"id": request_id, "command": command, "params": params or {}}
    with socket.create_connection(("127.0.0.1", GAME_CONTROL_PORT), timeout=3.0) as connection:
        connection.settimeout(timeout)
        connection.sendall((json.dumps(payload) + "\n").encode("utf-8"))
        buffer = b""
        while b"\n" not in buffer:
            chunk = connection.recv(65536)
            if not chunk:
                break
            buffer += chunk
        if not buffer:
            raise RuntimeError("la instancia de juego cerró la conexión de control")
        line = buffer.split(b"\n", 1)[0].decode("utf-8", errors="replace")
    response = json.loads(line)
    if not isinstance(response, dict):
        raise RuntimeError("respuesta de control inválida")
    return response


def control_available() -> bool:
    try:
        response = control_command("ping", timeout=3.0)
        return bool(response.get("ok", False))
    except (OSError, RuntimeError, json.JSONDecodeError):
        return False


def port_open(port: int, host: str = "127.0.0.1", timeout: float = 0.5) -> bool:
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return True
    except OSError:
        return False


def wait_for_port(port: int, timeout: float) -> bool:
    deadline = time.time() + timeout
    while time.time() < deadline:
        if port_open(port):
            return True
        time.sleep(0.5)
    return port_open(port)


def wait_for_window(target: str, scene: str, timeout: float) -> dict[str, object] | None:
    deadline = time.time() + timeout
    while time.time() < deadline:
        existing = find_existing(target, scene)
        if existing is not None:
            return existing
        time.sleep(0.5)
    return find_existing(target, scene)


def read_log_tail(path: Path, max_lines: int = 300) -> str:
    if not path.is_file():
        return ""
    text = path.read_text(encoding="utf-8", errors="replace")
    return "\n".join(text.splitlines()[-max_lines:])


def verify_target(target: str, timeout: float = 30.0) -> tuple[bool, str]:
    if target == "godot-game":
        proc = find_godot_game()
        if proc is None:
            return False, "ventana de juego ausente"
        if not wait_for_port(GAME_CONTROL_PORT, min(timeout, 8.0)):
            return False, f"control de instancia no escucha en {GAME_CONTROL_PORT} (relanzar con ui_sessions para habilitar reuso)"
        log_text = read_log_tail(GODOT_GAME_LOG)
        for marker in TRACE_ERROR_MARKERS["godot-game"]:
            if marker in log_text:
                return False, f"log contiene {marker!r}"
        return True, f"pid={proc.get('id')} control={GAME_CONTROL_PORT} log={GODOT_GAME_LOG.relative_to(ROOT)}"
    if target == "blender":
        if not wait_for_port(BLENDER_MCP_PORT, timeout):
            return False, f"MCP Blender no escucha en {BLENDER_MCP_PORT}"
        log_text = read_log_tail(BLENDER_LOG)
        for marker in TRACE_ERROR_MARKERS["blender"]:
            if marker in log_text:
                return False, f"log contiene {marker!r}"
        return True, f"MCP={BLENDER_MCP_PORT} log={BLENDER_LOG.relative_to(ROOT)}"
    if target == "godot-editor":
        if find_godot_editor() is None:
            return False, "editor Godot ausente"
        if not wait_for_port(GODOT_AI_HTTP_PORT, timeout):
            return False, f"Godot AI HTTP no escucha en {GODOT_AI_HTTP_PORT}"
        if not wait_for_port(GODOT_AI_WS_PORT, 5.0):
            return False, f"Godot AI WS no escucha en {GODOT_AI_WS_PORT}"
        log_text = read_log_tail(GODOT_EDITOR_LOG)
        for marker in TRACE_ERROR_MARKERS["godot-editor"]:
            if marker in log_text:
                return False, f"log contiene {marker!r}"
        return True, (
            f"GodotAI={GODOT_AI_HTTP_PORT}/{GODOT_AI_WS_PORT} "
            f"log={GODOT_EDITOR_LOG.relative_to(ROOT)}"
        )
    return False, f"target desconocido: {target}"


def ensure(target: str, blender_bin: str, godot_bin: str, blend_path: str, scene: str, wait: float) -> int:
    existing = find_existing(target, scene)
    if existing is not None:
        register_session_instance(target, existing)
        print(f"UI_REUSE {target} pid={existing.get('id')} window={existing.get('window')!r}")
    else:
        extra_env: dict[str, str] = {}
        if target == "blender":
            command = [blender_bin, blend_path]
        elif target == "godot-editor":
            command = [godot_bin, "--path", str(PROJECT), "--editor"]
        elif target == "godot-game":
            command = [godot_bin, "--path", str(PROJECT), "--scene", scene]
            extra_env = {"RP_SESSION_CONTROL": "1", "RP_SESSION_CONTROL_PORT": str(GAME_CONTROL_PORT)}
        else:
            raise ValueError(f"target UI desconocido: {target}")
        launched_pid = launch_detached(command, log_path_for(target), extra_env)
        opened = wait_for_window(target, scene, wait)
        if opened is None:
            opened = {"id": launched_pid, "window": "", "command_line": " ".join(command)}
        register_session_instance(target, opened)
        print(f"UI_OPENED {target} pid={opened.get('id')} window={opened.get('window')!r} log={log_path_for(target)}")
    verified, detail = verify_target(target, timeout=max(wait, 5.0))
    if not verified:
        print(f"UI_TRACE_FAIL {target}: {detail}", file=sys.stderr)
        return 1
    print(f"UI_TRACE_OK {target}: {detail}")
    return 0


def send_blender_command(command: dict[str, object], host: str = "localhost", port: int = BLENDER_MCP_PORT, timeout: float = 600.0) -> dict[str, object]:
    with socket.create_connection((host, port), timeout=10.0) as connection:
        connection.settimeout(timeout)
        connection.sendall(json.dumps(command).encode("utf-8"))
        buffer = b""
        while True:
            chunk = connection.recv(65536)
            if not chunk:
                break
            buffer += chunk
            try:
                return json.loads(buffer.decode("utf-8"))
            except (json.JSONDecodeError, UnicodeDecodeError):
                continue
    raise RuntimeError("Blender MCP cerró la conexión sin respuesta JSON")


def run_blender_script(script_path: Path, script_args: list[str], timeout: float = 600.0) -> dict[str, object]:
    script_path = script_path.resolve()
    code = (
        "import json, sys\n"
        f"sys.argv = ['blender', '--'] + {json.dumps(script_args)}\n"
        f"source_path = {json.dumps(str(script_path))}\n"
        "with open(source_path, 'r', encoding='utf-8-sig') as source_file:\n"
        "    source_text = source_file.read()\n"
        "namespace = {'__name__': 'ui_session_script', '__file__': source_path}\n"
        "exec(compile(source_text, source_path, 'exec'), namespace)\n"
        "namespace['main']()\n"
    )
    return send_blender_command({"type": "execute_code", "params": {"code": code}}, timeout=timeout)


def prune_old_logs(max_age_hours: float = LOG_MAX_AGE_HOURS) -> list[str]:
    removed: list[str] = []
    if not LOG_DIR.is_dir():
        return removed
    active_names: set[str] = set()
    if find_blender() is not None:
        active_names.add(BLENDER_LOG.name)
    if find_godot_editor() is not None:
        active_names.add(GODOT_EDITOR_LOG.name)
    if find_godot_game() is not None:
        active_names.add(GODOT_GAME_LOG.name)
    cutoff = time.time() - max_age_hours * 3600.0
    for path in sorted(LOG_DIR.iterdir()):
        if not path.is_file() or path.suffix.lower() not in {".log", ".jsonl", ".txt"}:
            continue
        if path.name in active_names:
            continue
        try:
            if path.stat().st_mtime >= cutoff:
                continue
            path.unlink()
            removed.append(str(path.relative_to(ROOT)))
        except OSError:
            continue
    return removed


def print_status() -> int:
    processes = list_ui_processes()
    if not processes:
        print("UI_STATUS none")
    else:
        for proc in processes:
            print(
                "UI_PROCESS name=%s pid=%s visible=%s window=%r command=%s"
                % (proc.get("name"), proc.get("id"), is_visible(proc), proc.get("window"), proc.get("command_line"))
            )
        for target in ("blender", "godot-editor", "godot-game"):
            existing = find_existing(target)
            if existing is not None:
                register_session_instance(target, existing)
    print(agent_coord.status_text())
    return 0


def run_trace_check() -> int:
    failures = 0
    print("TRACE_STATUS ports: blender=%s godot_ai_http=%s godot_ai_ws=%s game_control=%s" % (
        port_open(BLENDER_MCP_PORT),
        port_open(GODOT_AI_HTTP_PORT),
        port_open(GODOT_AI_WS_PORT),
        port_open(GAME_CONTROL_PORT),
    ))
    for target in ("blender", "godot-editor", "godot-game"):
        if find_existing(target) is None:
            print(f"TRACE_SKIP {target}: sin sesión abierta")
            continue
        verified, detail = verify_target(target, timeout=2.0)
        if verified:
            print(f"TRACE_OK {target}: {detail}")
        else:
            print(f"TRACE_FAIL {target}: {detail}", file=sys.stderr)
            failures += 1
    for path in (BLENDER_LOG, GODOT_EDITOR_LOG, GODOT_GAME_LOG):
        if path.is_file():
            print(f"TRACE_LOG {path.relative_to(ROOT)} bytes={path.stat().st_size}")
    if failures > 0:
        return 1
    print("TRACE_OK")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="command", required=True)
    subparsers.add_parser("status")
    subparsers.add_parser("trace")
    ensure_parser = subparsers.add_parser("ensure")
    ensure_parser.add_argument("target", choices=["blender", "godot-editor", "godot-game", "all"])
    ensure_parser.add_argument("--blender-bin", default=os.environ.get("BLENDER_BIN", DEFAULT_BLENDER))
    ensure_parser.add_argument("--godot-bin", default=os.environ.get("GODOT_GUI_BIN", DEFAULT_GODOT_GUI))
    ensure_parser.add_argument("--blend-path", default=str(DEFAULT_BLEND))
    ensure_parser.add_argument("--scene", default=DEFAULT_GAME_SCENE)
    ensure_parser.add_argument("--wait", type=float, default=30.0)
    exec_parser = subparsers.add_parser("exec-blender")
    exec_group = exec_parser.add_mutually_exclusive_group(required=True)
    exec_group.add_argument("--file", type=Path)
    exec_group.add_argument("--code")
    exec_parser.add_argument("--args", nargs=argparse.REMAINDER, default=[])
    exec_parser.add_argument("--timeout", type=float, default=600.0)
    args = parser.parse_args()

    removed_logs = prune_old_logs()
    if removed_logs:
        print("TRACE_PRUNE removed=%d files=%s" % (len(removed_logs), ",".join(removed_logs)))
    if args.command == "status":
        return print_status()
    if args.command == "trace":
        return run_trace_check()
    if args.command == "ensure":
        targets = ["blender", "godot-editor", "godot-game"] if args.target == "all" else [args.target]
        status = 0
        for target in targets:
            status = max(status, ensure(target, args.blender_bin, args.godot_bin, args.blend_path, args.scene, args.wait))
        return status
    if args.command == "exec-blender":
        if args.file is not None:
            response = run_blender_script(args.file, args.args, args.timeout)
        else:
            response = send_blender_command({"type": "execute_code", "params": {"code": args.code}}, timeout=args.timeout)
        print(json.dumps(response, ensure_ascii=False))
        return 0 if response.get("status") == "success" else 1
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
