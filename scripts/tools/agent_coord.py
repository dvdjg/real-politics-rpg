#!/usr/bin/env python3
"""Coordinación local entre agentes/IA y registro de instancias de programas.

Estado compartido (ignorado por Git): builds/coordination/state.json
- Agentes con heartbeat y TTL.
- Tareas/reclamaciones con rutas (globs) para evitar colisiones entre hilos.
- Instancias de programas (Blender, Godot editor/juego, workers) con PID, dueño,
  propósito, log, reuse_key y puerto de control.

Comandos principales:
  python scripts/tools/agent_coord.py status
  python scripts/tools/agent_coord.py start-agent --agent main --role "..." 
  python scripts/tools/agent_coord.py claim --agent main --task phase3-web \
      --title "Fase 3 web/WASM" --paths "scripts/tools/web*,deploy/cloudflare/**"
  python scripts/tools/agent_coord.py progress --agent main --task phase3-web --note "..."
  python scripts/tools/agent_coord.py heartbeat --agent main
  python scripts/tools/agent_coord.py release --agent main --task phase3-web
  python scripts/tools/agent_coord.py instances
"""
from __future__ import annotations

import argparse
import contextlib
import ctypes
import json
import os
import fnmatch
import shutil
import socket
import sys
import time
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STATE_DIR = ROOT / "builds" / "coordination"
STATE_PATH = STATE_DIR / "state.json"
LOCK_PATH = STATE_DIR / ".lock"
DEFAULT_AGENT_LEASE = 14400.0
DEFAULT_TASK_TTL = 7200.0
MAX_HISTORY = 100


def _now() -> float:
    return time.time()


def _iso(epoch: float | None) -> str:
    if epoch is None:
        return ""
    return time.strftime("%Y-%m-%dT%H:%M:%S", time.localtime(epoch))


def _default_state() -> dict:
    return {
        "version": 1,
        "updated_at": _now(),
        "agents": {},
        "tasks": {},
        "instances": {},
        "history": {"agents": [], "tasks": [], "instances": []},
    }


def _load_raw() -> dict:
    if not STATE_PATH.is_file():
        return _default_state()
    try:
        data = json.loads(STATE_PATH.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return _default_state()
    if not isinstance(data, dict):
        return _default_state()
    for key in ("agents", "tasks", "instances"):
        if not isinstance(data.get(key), dict):
            data[key] = {}
    if not isinstance(data.get("history"), dict):
        data["history"] = {"agents": [], "tasks": [], "instances": []}
    return data


def _save_raw(data: dict) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    data["updated_at"] = _now()
    temporary = STATE_PATH.with_suffix(".json.tmp")
    temporary.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    os.replace(temporary, STATE_PATH)


@contextlib.contextmanager
def locked_state():
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    acquired = False
    for _attempt in range(120):
        try:
            os.mkdir(LOCK_PATH)
            acquired = True
            break
        except FileExistsError:
            try:
                if _now() - LOCK_PATH.stat().st_mtime > 30.0:
                    shutil.rmtree(LOCK_PATH, ignore_errors=True)
                    continue
            except OSError:
                pass
            time.sleep(0.1)
    if not acquired:
        raise RuntimeError("no se pudo adquirir el lock de coordinación")
    try:
        data = _load_raw()
        yield data
        _save_raw(data)
    finally:
        shutil.rmtree(LOCK_PATH, ignore_errors=True)


def pid_alive(pid: int) -> bool:
    if pid <= 0:
        return False
    if os.name == "nt":
        try:
            process_query_limited_information = 0x1000
            still_active = 259
            kernel32 = ctypes.windll.kernel32
            handle = kernel32.OpenProcess(process_query_limited_information, False, int(pid))
            if not handle:
                return False
            exit_code = ctypes.c_ulong(0)
            ok = kernel32.GetExitCodeProcess(handle, ctypes.byref(exit_code))
            kernel32.CloseHandle(handle)
            return bool(ok) and exit_code.value == still_active
        except Exception:
            return False
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


def default_agent() -> str:
    return os.environ.get("RP_AGENT_ID", "").strip() or "unassigned"


def normalize_path(path: str) -> str:
    value = path.strip().replace("\\", "/")
    while value.startswith("./"):
        value = value[2:]
    while "//" in value:
        value = value.replace("//", "/")
    value = value.rstrip("/")
    for suffix in ("/**", "/*"):
        if value.endswith(suffix):
            value = value[: -len(suffix)]
    return value


def normalize_paths(paths: list[str] | str) -> list[str]:
    if isinstance(paths, str):
        raw = paths.replace(",", "\n").splitlines()
    else:
        raw = []
        for item in paths:
            raw.extend(str(item).replace(",", "\n").splitlines())
    return [normalized for normalized in (normalize_path(item) for item in raw) if normalized]


def _fixed_prefix(pattern: str) -> str:
    wildcard_positions = [pattern.find(mark) for mark in ("*", "?", "[") if pattern.find(mark) >= 0]
    if not wildcard_positions:
        return pattern
    return pattern[: min(wildcard_positions)].rstrip("/")


def paths_overlap(first: str, second: str) -> bool:
    a = normalize_path(first).lower()
    b = normalize_path(second).lower()
    if not a or not b:
        return False
    if a == b or a.startswith(b + "/") or b.startswith(a + "/"):
        return True
    if fnmatch.fnmatch(a, b) or fnmatch.fnmatch(b, a):
        return True
    prefix_a = _fixed_prefix(a)
    prefix_b = _fixed_prefix(b)
    if prefix_a and prefix_b and (prefix_a == prefix_b or prefix_a.startswith(prefix_b + "/") or prefix_b.startswith(prefix_a + "/")):
        return True
    return False


def _cleanup_state(data: dict) -> None:
    now = _now()
    history = data.setdefault("history", {"agents": [], "tasks": [], "instances": []})
    for key in ("agents", "tasks", "instances"):
        if not isinstance(history.get(key), list):
            history[key] = []
    for agent_id, agent in list(data["agents"].items()):
        ttl = float(agent.get("lease_seconds", DEFAULT_AGENT_LEASE))
        if now - float(agent.get("heartbeat", 0.0)) > ttl:
            agent["status"] = "expired"
            history["agents"].append({"id": agent_id, "ended_at": _iso(now), "reason": "heartbeat_expired"})
            data["agents"].pop(agent_id, None)
    for task_id, task in list(data["tasks"].items()):
        if float(task.get("lease_until", 0.0)) < now:
            history["tasks"].append({"id": task_id, "agent": task.get("agent", ""), "ended_at": _iso(now), "reason": "lease_expired", "title": task.get("title", "")})
            data["tasks"].pop(task_id, None)
    for instance_id, instance in list(data["instances"].items()):
        pid = int(instance.get("pid", 0) or 0)
        if pid <= 0 or not pid_alive(pid):
            history["instances"].append({"id": instance_id, "ended_at": _iso(now), "reason": "process_gone", "pid": pid, "program": instance.get("program", ""), "purpose": instance.get("purpose", "")})
            data["instances"].pop(instance_id, None)
    for key in ("agents", "tasks", "instances"):
        if len(history[key]) > MAX_HISTORY:
            history[key] = history[key][-MAX_HISTORY:]


def _ensure_agent(data: dict, agent_id: str, role: str = "") -> dict:
    agents = data["agents"]
    agent = agents.get(agent_id)
    if agent is None:
        agent = {
            "id": agent_id,
            "role": role or "ai-agent",
            "pid": os.getpid(),
            "started_at": _now(),
            "heartbeat": _now(),
            "lease_seconds": DEFAULT_AGENT_LEASE,
            "status": "active",
        }
        agents[agent_id] = agent
    agent["heartbeat"] = _now()
    agent["status"] = "active"
    if role:
        agent["role"] = role
    return agent


def _format_agents(data: dict) -> list[str]:
    lines = []
    for agent_id, agent in sorted(data["agents"].items()):
        lines.append(f"AGENT {agent_id} role={agent.get('role')} pid={agent.get('pid')} last_seen={_iso(float(agent.get('heartbeat', 0.0)))}")
    return lines


def _format_tasks(data: dict) -> list[str]:
    lines = []
    for task_id, task in sorted(data["tasks"].items()):
        paths = ",".join(task.get("paths", []))
        lines.append(
            f"TASK {task_id} agent={task.get('agent')} status={task.get('status', 'claimed')} "
            f"lease_until={_iso(float(task.get('lease_until', 0.0)))} paths=[{paths}] title={task.get('title', '')!r} note={task.get('note', '')!r}"
        )
    return lines


def _format_instances(data: dict) -> list[str]:
    lines = []
    for instance_id, instance in sorted(data["instances"].items()):
        lines.append(
            f"INSTANCE {instance_id} program={instance.get('program')} pid={instance.get('pid')} "
            f"owner={instance.get('owner')} reuse={instance.get('reuse_key', '')} "
            f"control_port={instance.get('control_port', '')} log={instance.get('log', '')} purpose={instance.get('purpose', '')!r}"
        )
    return lines


def register_instance(program: str, pid: int, owner: str | None = None, purpose: str = "", command: str = "", log: str = "", reuse_key: str = "", control_port: int | None = None, instance_id: str | None = None, preserve_owner: bool = True) -> str:
    owner_id = owner or default_agent()
    instance_id = instance_id or (reuse_key or program)
    with locked_state() as data:
        _cleanup_state(data)
        existing = data["instances"].get(instance_id)
        existing_owner = existing.get("owner") if existing else None
        final_owner = existing_owner if preserve_owner and existing_owner and existing_owner not in ("unassigned", "unregistered") else owner_id
        data["instances"][instance_id] = {
            "id": instance_id,
            "program": program,
            "pid": int(pid),
            "owner": final_owner,
            "purpose": purpose or (existing.get("purpose", "") if existing else ""),
            "command": command or (existing.get("command", "") if existing else ""),
            "log": log or (existing.get("log", "") if existing else ""),
            "reuse_key": reuse_key or (existing.get("reuse_key", "") if existing else ""),
            "control_port": control_port if control_port is not None else (existing.get("control_port") if existing else None),
            "started_at": existing.get("started_at", _now()) if existing else _now(),
            "last_seen": _now(),
        }
        return instance_id


def unregister_instance(instance_id: str) -> None:
    with locked_state() as data:
        instance = data["instances"].pop(instance_id, None)
        if instance:
            data["history"]["instances"].append({"id": instance_id, "ended_at": _iso(_now()), "reason": "unregistered", "pid": instance.get("pid", 0), "program": instance.get("program", "")})


def get_instance(instance_id: str) -> dict | None:
    with locked_state() as data:
        _cleanup_state(data)
        instance = data["instances"].get(instance_id)
        return dict(instance) if instance else None


def find_instances(program: str | None = None, reuse_key: str | None = None) -> list[dict]:
    with locked_state() as data:
        _cleanup_state(data)
        result = []
        for instance in data["instances"].values():
            if program and instance.get("program") != program:
                continue
            if reuse_key and instance.get("reuse_key") != reuse_key:
                continue
            result.append(dict(instance))
        return result


def register_agent(agent_id: str, role: str = "", pid: int | None = None) -> dict:
    with locked_state() as data:
        _cleanup_state(data)
        agent = _ensure_agent(data, agent_id, role)
        if pid is not None:
            agent["pid"] = int(pid)
        return dict(agent)


def heartbeat(agent_id: str) -> None:
    with locked_state() as data:
        _cleanup_state(data)
        agent = _ensure_agent(data, agent_id)
        for task in data["tasks"].values():
            if task.get("agent") == agent_id:
                task["heartbeat"] = _now()
                task["lease_until"] = _now() + float(task.get("ttl_seconds", DEFAULT_TASK_TTL))


def stop_agent(agent_id: str, release_tasks: bool = True) -> list[str]:
    released = []
    with locked_state() as data:
        _cleanup_state(data)
        agent = data["agents"].pop(agent_id, None)
        if agent:
            data["history"]["agents"].append({"id": agent_id, "ended_at": _iso(_now()), "reason": "stopped"})
        if release_tasks:
            for task_id, task in list(data["tasks"].items()):
                if task.get("agent") == agent_id:
                    data["history"]["tasks"].append({"id": task_id, "agent": agent_id, "ended_at": _iso(_now()), "reason": "agent_stopped", "title": task.get("title", "")})
                    data["tasks"].pop(task_id, None)
                    released.append(task_id)
    return released


def claim_task(agent_id: str, task_id: str, title: str, paths: list[str], ttl: float = DEFAULT_TASK_TTL, note: str = "") -> dict:
    normalized = normalize_paths(paths)
    with locked_state() as data:
        _cleanup_state(data)
        _ensure_agent(data, agent_id)
        for other_id, other in data["tasks"].items():
            if other_id == task_id or other.get("agent") == agent_id:
                continue
            for claimed in other.get("paths", []):
                for requested in normalized:
                    if paths_overlap(claimed, requested):
                        raise RuntimeError(
                            f"CLAIM_CONFLICT task={task_id} paths={requested} choca con task={other_id} "
                            f"agent={other.get('agent')} path={claimed}"
                        )
        task = data["tasks"].get(task_id)
        if task is not None and task.get("agent") != agent_id:
            raise RuntimeError(f"CLAIM_CONFLICT task={task_id} ya pertenece a {task.get('agent')}")
        now = _now()
        data["tasks"][task_id] = {
            "id": task_id,
            "agent": agent_id,
            "title": title,
            "paths": normalized,
            "status": "in_progress",
            "note": note,
            "started_at": task.get("started_at", now) if task else now,
            "heartbeat": now,
            "lease_until": now + ttl,
            "ttl_seconds": ttl,
        }
        return dict(data["tasks"][task_id])


def progress_task(agent_id: str, task_id: str, note: str, status: str = "in_progress") -> dict:
    with locked_state() as data:
        _cleanup_state(data)
        _ensure_agent(data, agent_id)
        task = data["tasks"].get(task_id)
        if task is None or task.get("agent") != agent_id:
            raise RuntimeError(f"task {task_id} no está reclamada por {agent_id}")
        task["note"] = note
        task["status"] = status
        task["heartbeat"] = _now()
        task["lease_until"] = _now() + float(task.get("ttl_seconds", DEFAULT_TASK_TTL))
        return dict(task)


def release_task(agent_id: str, task_id: str, note: str = "") -> None:
    with locked_state() as data:
        _cleanup_state(data)
        task = data["tasks"].get(task_id)
        if task is None:
            raise RuntimeError(f"task {task_id} no existe o ya caducó")
        if task.get("agent") != agent_id:
            raise RuntimeError(f"task {task_id} pertenece a {task.get('agent')}, no a {agent_id}")
        data["tasks"].pop(task_id)
        data["history"]["tasks"].append({"id": task_id, "agent": agent_id, "title": task.get("title", ""), "ended_at": _iso(_now()), "reason": "completed", "note": note or task.get("note", "")})


def task_conflicts(task_id: str, paths: list[str], agent_id: str | None = None) -> list[str]:
    normalized = normalize_paths(paths)
    conflicts = []
    with locked_state() as data:
        _cleanup_state(data)
        for other_id, other in data["tasks"].items():
            if other_id == task_id:
                continue
            if agent_id and other.get("agent") == agent_id:
                continue
            for claimed in other.get("paths", []):
                for requested in normalized:
                    if paths_overlap(claimed, requested):
                        conflicts.append(f"{other_id}({other.get('agent')}):{claimed}")
    return conflicts


def status_data() -> dict:
    with locked_state() as data:
        _cleanup_state(data)
        return data


def status_text() -> str:
    data = status_data()
    lines = [f"COORD_STATE {STATE_PATH.relative_to(ROOT)} updated={_iso(float(data.get('updated_at', 0.0)))}"]
    lines.extend(_format_agents(data) or ["AGENT none"])
    lines.extend(_format_tasks(data) or ["TASK none"])
    lines.extend(_format_instances(data) or ["INSTANCE none"])
    return "\n".join(lines)


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="command", required=True)
    subparsers.add_parser("status")
    subparsers.add_parser("instances")
    subparsers.add_parser("prune")
    start_parser = subparsers.add_parser("start-agent")
    start_parser.add_argument("--agent", required=True)
    start_parser.add_argument("--role", default="ai-agent")
    start_parser.add_argument("--pid", type=int, default=os.getpid())
    hb_parser = subparsers.add_parser("heartbeat")
    hb_parser.add_argument("--agent", required=True)
    stop_parser = subparsers.add_parser("stop-agent")
    stop_parser.add_argument("--agent", required=True)
    stop_parser.add_argument("--keep-tasks", action="store_true")
    claim_parser = subparsers.add_parser("claim")
    claim_parser.add_argument("--agent", required=True)
    claim_parser.add_argument("--task", required=True)
    claim_parser.add_argument("--title", required=True)
    claim_parser.add_argument("--paths", required=True, help="Rutas/globs separadas por comas")
    claim_parser.add_argument("--ttl", type=float, default=DEFAULT_TASK_TTL)
    claim_parser.add_argument("--note", default="")
    progress_parser = subparsers.add_parser("progress")
    progress_parser.add_argument("--agent", required=True)
    progress_parser.add_argument("--task", required=True)
    progress_parser.add_argument("--note", required=True)
    progress_parser.add_argument("--status", default="in_progress")
    release_parser = subparsers.add_parser("release")
    release_parser.add_argument("--agent", required=True)
    release_parser.add_argument("--task", required=True)
    release_parser.add_argument("--note", default="")
    conflicts_parser = subparsers.add_parser("conflicts")
    conflicts_parser.add_argument("--task", required=True)
    conflicts_parser.add_argument("--paths", required=True)
    conflicts_parser.add_argument("--agent", default=None)
    register_parser = subparsers.add_parser("register-instance")
    register_parser.add_argument("--program", required=True)
    register_parser.add_argument("--pid", type=int, required=True)
    register_parser.add_argument("--owner", default=None)
    register_parser.add_argument("--purpose", default="")
    register_parser.add_argument("--command", default="")
    register_parser.add_argument("--log", default="")
    register_parser.add_argument("--reuse-key", default="")
    register_parser.add_argument("--control-port", type=int, default=None)
    unregister_parser = subparsers.add_parser("unregister-instance")
    unregister_parser.add_argument("--id", required=True)
    args = parser.parse_args()

    try:
        if args.command == "status":
            print(status_text())
            return 0
        if args.command == "instances":
            data = status_data()
            print("\n".join(_format_instances(data) or ["INSTANCE none"]))
            return 0
        if args.command == "prune":
            data = status_data()
            print(f"PRUNE_OK live_instances={len(data['instances'])}")
            return 0
        if args.command == "start-agent":
            agent = register_agent(args.agent, args.role, args.pid)
            print(f"AGENT_STARTED {args.agent} role={agent.get('role')} pid={agent.get('pid')}")
            return 0
        if args.command == "heartbeat":
            heartbeat(args.agent)
            print(f"AGENT_HEARTBEAT {args.agent}")
            return 0
        if args.command == "stop-agent":
            released = stop_agent(args.agent, not args.keep_tasks)
            print(f"AGENT_STOPPED {args.agent} released={','.join(released)}")
            return 0
        if args.command == "claim":
            task = claim_task(args.agent, args.task, args.title, args.paths, args.ttl, args.note)
            print(f"CLAIM_OK task={task['id']} agent={task['agent']} paths={','.join(task['paths'])} lease_until={_iso(task['lease_until'])}")
            return 0
        if args.command == "progress":
            task = progress_task(args.agent, args.task, args.note, args.status)
            print(f"PROGRESS_OK task={task['id']} agent={task['agent']} status={task['status']} note={task['note']!r}")
            return 0
        if args.command == "release":
            release_task(args.agent, args.task, args.note)
            print(f"RELEASE_OK task={args.task}")
            return 0
        if args.command == "conflicts":
            conflicts = task_conflicts(args.task, args.paths, args.agent)
            for conflict in conflicts:
                print(f"CONFLICT {conflict}")
            if conflicts:
                return 2
            print("NO_CONFLICTS")
            return 0
        if args.command == "register-instance":
            instance_id = register_instance(args.program, args.pid, args.owner, args.purpose, args.command, args.log, args.reuse_key, args.control_port)
            print(f"INSTANCE_REGISTERED id={instance_id} pid={args.pid} owner={args.owner or default_agent()}")
            return 0
        if args.command == "unregister-instance":
            unregister_instance(args.id)
            print(f"INSTANCE_UNREGISTERED id={args.id}")
            return 0
    except RuntimeError as exc:
        print(f"COORD_ERROR {exc}", file=sys.stderr)
        return 1
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
