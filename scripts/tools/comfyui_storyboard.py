#!/usr/bin/env python3
"""Genera un storyboard/reference sheet con ComfyUI Legion-IA antes de modelar.

Ejemplo:
  python scripts/tools/comfyui_storyboard.py --name town_marcelino_estados \
      --prompt "Character reference storyboard sheet of Marcelino, ..."

Guarda `sb_<nombre>_vNN.png` en games/retro_rpg/assets_src/storyboards/,
actualiza `storyboard_manifest.json` y reutiliza la plantilla FLUX.2 Klein local.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
import time
import uuid
from pathlib import Path

from comfyui_phase1_assets import first_output, prepare_workflow, request_json, save_resized_png, wait_for_job

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUTPUT = ROOT / "games" / "retro_rpg" / "assets_src" / "storyboards"
DEFAULT_TEMPLATE = ROOT / "docs" / "references" / "legion_ia" / "flux2_klein_txt2img.json"
NAME_PATTERN = re.compile(r"^[a-z0-9]+(?:_[a-z0-9]+)+$")
FILE_PATTERN = re.compile(r"^sb_%s_v(\d{2})\.png$")


def next_version(output_dir: Path, name: str) -> int:
    pattern = re.compile(FILE_PATTERN.pattern % re.escape(name))
    current = 0
    if output_dir.is_dir():
        for path in output_dir.glob(f"sb_{name}_v*.png"):
            match = pattern.match(path.name)
            if match:
                current = max(current, int(match.group(1)))
    return current + 1


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--name", required=True, help="Slug del storyboard, p. ej. town_marcelino_estados")
    parser.add_argument("--prompt", required=True, help="Prompt del storyboard/reference sheet")
    parser.add_argument("--base-url", default="http://legion:8000")
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--template", type=Path, default=DEFAULT_TEMPLATE)
    parser.add_argument("--size", type=int, default=1024)
    parser.add_argument("--steps", type=int, default=20)
    parser.add_argument("--seed", type=int, default=12345)
    parser.add_argument("--timeout", type=float, default=900.0)
    args = parser.parse_args()

    if not NAME_PATTERN.match(args.name):
        raise SystemExit("--name debe ser snake_case en minúsculas ASCII con al menos dos segmentos")
    if args.size % 16 != 0 or args.size < 256:
        raise SystemExit("--size debe ser múltiplo de 16 y >= 256")

    output_dir = args.output_dir if args.output_dir.is_absolute() else ROOT / args.output_dir
    output_dir.mkdir(parents=True, exist_ok=True)
    version = next_version(output_dir, args.name)
    destination = output_dir / f"sb_{args.name}_v{version:02d}.png"
    template = json.loads(args.template.read_text(encoding="utf-8"))
    stats = request_json(args.base_url, "/system_stats", timeout=15.0)
    system = stats.get("system", {})
    devices = stats.get("devices") or [{}]
    print(f"ComfyUI {system.get('comfyui_version')} | {devices[0].get('name')} | destino {destination}")

    workflow = prepare_workflow(template, args.prompt, args.size, args.steps, args.seed, f"lan/rp_storyboard_{args.name}_v{version:02d}")
    payload = {"prompt": workflow, "client_id": f"real-politics-storyboard-{uuid.uuid4()}"}
    submitted = request_json(args.base_url, "/prompt", payload, timeout=30.0)
    prompt_id = submitted["prompt_id"]
    print(f"Encolado storyboard {args.name} v{version:02d} -> {prompt_id}")
    entry = wait_for_job(args.base_url, prompt_id, args.timeout)
    filename, subfolder, kind = first_output(entry)
    from comfyui_phase1_assets import download_bytes

    raw = download_bytes(args.base_url, filename, subfolder, kind)
    save_resized_png(raw, destination, args.size)

    manifest_path = output_dir / "storyboard_manifest.json"
    manifest: dict = {"tool": "comfyui_storyboard", "updated_at": time.strftime("%Y-%m-%dT%H:%M:%S"), "base_url": args.base_url, "template": str(args.template), "storyboards": []}
    if manifest_path.is_file():
        try:
            existing = json.loads(manifest_path.read_text(encoding="utf-8"))
            if isinstance(existing, dict) and isinstance(existing.get("storyboards"), list):
                manifest["storyboards"] = existing["storyboards"]
        except json.JSONDecodeError:
            pass
    manifest["storyboards"].append({
        "file": destination.name,
        "name": args.name,
        "version": version,
        "prompt": args.prompt,
        "size": args.size,
        "steps": args.steps,
        "seed": args.seed,
        "prompt_id": prompt_id,
        "comfyui_version": system.get("comfyui_version"),
        "device": devices[0].get("name"),
        "created_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
    })
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Storyboard guardado: {destination}")
    print(f"Manifiesto: {manifest_path}")
    print(f"COMFYUI_STORYBOARD_OK path={destination} manifest={manifest_path}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"COMFYUI_STORYBOARD_FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
