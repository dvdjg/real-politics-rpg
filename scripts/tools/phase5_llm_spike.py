#!/usr/bin/env python3
"""Spike aislado de Fase 5: descarga/verifica GGUF local, ejecuta 10 llamadas con contrato JSON en C++20 y mide RAM.

Uso:
  python scripts/tools/phase5_llm_spike.py --download-only
  python scripts/tools/phase5_llm_spike.py [--no-grammar] [--json-out RUTA]

Requiere Godot 4.8 con la extensión Windows enlazada a llama.cpp y psutil para medir el pico RSS.
El GGUF y el informe quedan en rutas ignoradas por Git; el manifiesto y la licencia están versionados.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MANIFEST_PATH = ROOT / "games/retro_rpg/assets_src/models/phase5_llm_manifest.json"
DEFAULT_MODEL = ROOT / "builds/models/qwen2.5-0.5b-instruct-q4_k_m.gguf"
DEFAULT_GODOT = Path(r"E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe")
PROJECT_DIR = ROOT / "games/retro_rpg/godot-projects/real-politics"
GRAMMAR_PATH = ROOT / "builds/phase5_decision.gbnf"
LOG_PATH = ROOT / "builds/phase5_llm_spike.log"
REPORT_PATH = ROOT / "builds/reviews/phase5_llm_spike.json"
DECISION_GRAMMAR = '''root ::= "{" "\\"action\\":" action ",\\"dialogue\\":" string ",\\"emotion_delta\\":{" "\\"trust\\":" num "}}"
action ::= "\\"talk\\"" | "\\"wait\\"" | "\\"observe\\""
string ::= "\\"" [^"]* "\\""
num ::= "0" | "1" | "-1"
'''


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def ensure_model(model_path: Path, download_only: bool) -> dict:
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    license_path = ROOT / manifest["license_file"]
    if not license_path.is_file():
        raise RuntimeError(f"falta la licencia del modelo: {license_path}")
    if model_path.is_file():
        actual = sha256_file(model_path)
        if actual != manifest["sha256"]:
            raise RuntimeError(f"SHA-256 del GGUF no coincide: {actual} != {manifest['sha256']}")
        print(f"PHASE5_MODEL_OK path={model_path} bytes={model_path.stat().st_size} sha256={actual}")
        return manifest
    if not download_only and "--allow-download" not in sys.argv:
        raise RuntimeError(f"falta el GGUF {model_path}; ejecuta antes --download-only o pasa --allow-download")
    model_path.parent.mkdir(parents=True, exist_ok=True)
    partial = model_path.with_suffix(model_path.suffix + ".part")
    print(f"PHASE5_MODEL_DOWNLOAD url={manifest['download_url']} destino={model_path}")
    request = urllib.request.Request(manifest["download_url"], headers={"User-Agent": "real-politics-phase5/1.0"})
    with urllib.request.urlopen(request, timeout=120) as response, partial.open("wb") as out:
        while True:
            chunk = response.read(1024 * 1024)
            if not chunk:
                break
            out.write(chunk)
    actual = sha256_file(partial)
    if actual != manifest["sha256"]:
        partial.unlink(missing_ok=True)
        raise RuntimeError(f"SHA-256 descargado no coincide: {actual} != {manifest['sha256']}")
    partial.replace(model_path)
    print(f"PHASE5_MODEL_OK path={model_path} bytes={model_path.stat().st_size} sha256={actual}")
    return manifest


def process_tree_rss(monitored: object) -> int:
    import psutil

    total = 0
    try:
        processes = [monitored, *monitored.children(recursive=True)]
    except psutil.Error:
        processes = [monitored]
    for process in processes:
        try:
            total += process.memory_info().rss
        except psutil.Error:
            pass
    return total


def run_spike(args: argparse.Namespace, model_path: Path) -> tuple:
    grammar = "" if args.no_grammar else DECISION_GRAMMAR
    GRAMMAR_PATH.write_text(grammar, encoding="utf-8")
    environment = os.environ.copy()
    environment["PHASE5_MODEL"] = str(model_path)
    environment["PHASE5_GRAMMAR"] = str(GRAMMAR_PATH) if grammar else ""
    command = [
        str(args.godot),
        "--headless",
        "--path",
        str(PROJECT_DIR),
        "--script",
        "res://tests/phase5_llm_spike.gd",
    ]
    import psutil

    LOG_PATH.parent.mkdir(parents=True, exist_ok=True)
    with LOG_PATH.open("wb") as log_file:
        process = subprocess.Popen(command, cwd=str(ROOT), env=environment, stdout=log_file, stderr=subprocess.STDOUT)
        peak_rss = 0
        monitored = psutil.Process(process.pid)
        start = time.monotonic()
        while process.poll() is None:
            peak_rss = max(peak_rss, process_tree_rss(monitored))
            if time.monotonic() - start > args.timeout:
                process.kill()
                print("PHASE5_LLM_FAIL timeout")
                return 124, "", peak_rss
            time.sleep(0.05)
        elapsed = time.monotonic() - start
    raw_log = LOG_PATH.read_bytes()
    try:
        output = raw_log.decode("utf-8")
    except UnicodeDecodeError:
        output = raw_log.decode("cp1252", errors="replace")
    return process.returncode, output, peak_rss, elapsed


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", type=Path, default=DEFAULT_MODEL)
    parser.add_argument("--godot", type=Path, default=DEFAULT_GODOT)
    parser.add_argument("--download-only", action="store_true")
    parser.add_argument("--allow-download", action="store_true")
    parser.add_argument("--no-grammar", action="store_true", help="Prueba sin gramática GBNF para ejercitar el fallback determinista")
    parser.add_argument("--timeout", type=float, default=180.0)
    parser.add_argument("--json-out", type=Path, default=REPORT_PATH)
    args = parser.parse_args()

    try:
        manifest = ensure_model(args.model, args.download_only)
    except Exception as error:  # noqa: BLE001
        print(f"PHASE5_MODEL_FAIL {error}")
        return 1
    if args.download_only:
        return 0
    if not args.godot.is_file():
        print(f"PHASE5_LLM_FAIL godot_no_encontrado={args.godot}")
        return 1
    result = run_spike(args, args.model)
    if len(result) == 3:
        return result[0]
    returncode, output, peak_rss_bytes, elapsed = result
    for line in output.splitlines():
        if line.startswith("PHASE5_"):
            print(line)
    ok_match = re.search(
        r"PHASE5_LLM_OK calls=(\d+) valid=(\d+) fallbacks=(\d+) prompt_tokens=(\d+) generated_tokens=(\d+) decode_ms=([0-9.]+) tokens_per_s=([0-9.]+) load_ms=(\d+)",
        output,
    )
    unload_ok = "PHASE5_UNLOAD_OK unloaded=true" in output
    if returncode != 0 or ok_match is None or not unload_ok:
        print(f"PHASE5_LLM_FAIL rc={returncode} unload_ok={unload_ok} log={LOG_PATH}")
        return 1
    calls, valid, fallbacks = int(ok_match.group(1)), int(ok_match.group(2)), int(ok_match.group(3))
    if calls != 10 or valid + fallbacks != 10:
        print(f"PHASE5_LLM_FAIL calls={calls} valid={valid} fallbacks={fallbacks}")
        return 1
    report = {
        "model": manifest["id"],
        "model_sha256": manifest["sha256"],
        "grammar": not args.no_grammar,
        "calls": calls,
        "valid_json": valid,
        "fallbacks": fallbacks,
        "prompt_tokens": int(ok_match.group(4)),
        "generated_tokens": int(ok_match.group(5)),
        "decode_ms": float(ok_match.group(6)),
        "tokens_per_s": float(ok_match.group(7)),
        "load_ms": int(ok_match.group(8)),
        "elapsed_s": round(elapsed, 2),
        "peak_rss_mb": round(peak_rss_bytes / (1024 * 1024), 1),
        "unloaded": True,
        "pc_spike_ok": True,
        "android_validation": "pending_device (Ayn Thor)",
        "log": str(LOG_PATH.relative_to(ROOT)),
    }
    args.json_out.parent.mkdir(parents=True, exist_ok=True)
    args.json_out.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(
        f"PHASE5_SPIKE_OK model={manifest['id']} calls={calls} valid={valid} fallbacks={fallbacks} "
        f"tokens_per_s={report['tokens_per_s']:.2f} peak_rss_mb={report['peak_rss_mb']} unloaded=true report={args.json_out}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
