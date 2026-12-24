#!/usr/bin/env python3
"""Genera icono, retrato NPC y textura tileable de la Fase 1 usando la API de ComfyUI (Legion-IA).

Uso:
  python scripts/tools/comfyui_phase1_assets.py --output-dir \
      games/retro_rpg/godot-projects/real-politics/assets/textures

Requiere Pillow y acceso a http://legion:8000 (o --base-url). Reutiliza la plantilla local
docs/references/legion_ia/flux2_klein_txt2img.json y guarda un manifiesto de trazabilidad.
"""
from __future__ import annotations

import argparse
import copy
import io
import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

try:
    from PIL import Image
except ImportError as exc:  # pragma: no cover
    raise SystemExit("Falta Pillow: instala con `python -m pip install pillow`") from exc

ROOT = Path(__file__).resolve().parents[2]

JOBS = [
    {
        "id": "icon",
        "filename": "tex_ui_icon_town_256.png",
        "prompt": "Minimalist game UI icon for a political satire RPG: a tiny isometric town hall building on a small cobblestone plaza, stylized 3D render, playful slightly childlike shapes, realistic soft lighting, warm cream and terracotta colors, clean silhouette, plain dark neutral background, centered, no text, no letters, no watermark",
    },
    {
        "id": "portrait",
        "filename": "tex_ui_portrait_npc_256.png",
        "prompt": "Expressive bust portrait of a funny slightly childlike low-poly mayor character for a political satire RPG, oversized head, big expressive eyes, warm realistic studio lighting, stylized 3D animation look, neutral soft background, centered, no text, no letters, no watermark",
    },
    {
        "id": "tile",
        "filename": "tex_town_ground_tile_256.png",
        "prompt": "Seamless tileable top-down isometric village plaza ground texture, stylized 3D animation look, cobblestone with small patches of grass, realistic soft daylight, repeating pattern without visible seams, no text, no letters, no watermark",
    },
]


def request_json(base_url: str, path: str, payload: dict | None = None, timeout: float = 30.0):
    data = None
    headers = {}
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"
    request = urllib.request.Request(base_url.rstrip("/") + path, data=data, headers=headers)
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return json.loads(response.read().decode("utf-8"))


def download_bytes(base_url: str, filename: str, subfolder: str, kind: str, timeout: float = 120.0) -> bytes:
    query = urllib.parse.urlencode({"filename": filename, "subfolder": subfolder, "type": kind})
    request = urllib.request.Request(base_url.rstrip("/") + "/view?" + query)
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return response.read()


def prepare_workflow(template: dict, prompt: str, size: int, steps: int, seed: int, prefix: str) -> dict:
    workflow = copy.deepcopy(template)
    fields = {
        "6": {"text": prompt},
        "7": {"text": ""},
        "12": {"width": size, "height": size},
        "16": {"width": size, "height": size, "steps": steps},
        "13": {"noise_seed": seed},
        "14": {"cfg": 1.25},
        "19": {"filename_prefix": prefix},
    }
    for node_id, values in fields.items():
        node = workflow.get(node_id)
        if not isinstance(node, dict) or "inputs" not in node:
            raise RuntimeError(f"La plantilla no contiene el nodo {node_id}")
        node["inputs"].update(values)
    return workflow


def wait_for_job(base_url: str, prompt_id: str, timeout: float) -> dict:
    deadline = time.time() + timeout
    while time.time() < deadline:
        history = request_json(base_url, f"/history/{prompt_id}", timeout=30.0)
        entry = history.get(prompt_id)
        if entry:
            status = entry.get("status", {})
            if status.get("status_str") == "error":
                raise RuntimeError("ComfyUI devolvió error: " + json.dumps(status)[:1000])
            if status.get("completed") or entry.get("outputs"):
                return entry
        time.sleep(2.0)
    raise TimeoutError(f"Tiempo agotado esperando el trabajo {prompt_id}")


def first_output(entry: dict) -> tuple[str, str, str]:
    for node in entry.get("outputs", {}).values():
        for key in ("images", "gifs", "videos"):
            for item in node.get(key, []) or []:
                return item["filename"], item.get("subfolder", ""), item.get("type", "output")
    raise RuntimeError("El trabajo no produjo archivos de salida")


def save_resized_png(raw: bytes, destination: Path, size: int) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(io.BytesIO(raw)) as image:
        image = image.convert("RGBA")
        resized = image.resize((size, size), Image.Resampling.LANCZOS)
        resized.save(destination, format="PNG", optimize=True)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base-url", default="http://legion:8000")
    parser.add_argument("--output-dir", default=str(ROOT / "games/retro_rpg/godot-projects/real-politics/assets/textures"))
    parser.add_argument("--template", default=str(ROOT / "docs/references/legion_ia/flux2_klein_txt2img.json"))
    parser.add_argument("--manifest", default=str(ROOT / "games/retro_rpg/assets_src/comfyui/phase1_manifest.json"))
    parser.add_argument("--size", type=int, default=256)
    parser.add_argument("--steps", type=int, default=20)
    parser.add_argument("--seed", type=int, default=12345)
    parser.add_argument("--timeout", type=float, default=600.0)
    parser.add_argument("--only", action="append", choices=[job["id"] for job in JOBS], help="Generar solo estos ids")
    parser.add_argument("--no-manifest", action="store_true")
    args = parser.parse_args()

    if args.size % 16 != 0 or args.size < 64:
        raise SystemExit("--size debe ser múltiplo de 16 y >= 64")

    output_dir = Path(args.output_dir)
    template = json.loads(Path(args.template).read_text(encoding="utf-8"))
    stats = request_json(args.base_url, "/system_stats", timeout=15.0)
    system = stats.get("system", {})
    devices = stats.get("devices") or [{}]
    queue = request_json(args.base_url, "/queue", timeout=15.0)
    print(f"ComfyUI {system.get('comfyui_version')} | {devices[0].get('name')} | cola {len(queue.get('queue_running', []))}/{len(queue.get('queue_pending', []))}")

    selected = [job for job in JOBS if not args.only or job["id"] in args.only]
    manifest = {
        "tool": "comfyui_phase1_assets",
        "base_url": args.base_url,
        "template": str(Path(args.template)),
        "size": args.size,
        "steps": args.steps,
        "seed": args.seed,
        "comfyui_version": system.get("comfyui_version"),
        "device": devices[0].get("name"),
        "jobs": [],
    }

    for index, job in enumerate(selected):
        destination = output_dir / job["filename"]
        workflow = prepare_workflow(
            template,
            job["prompt"],
            args.size,
            args.steps,
            args.seed + index,
            f"lan/rp_phase1_{job['id']}",
        )
        payload = {"prompt": workflow, "client_id": f"real-politics-tool-{uuid.uuid4()}"}
        submitted = request_json(args.base_url, "/prompt", payload, timeout=30.0)
        prompt_id = submitted["prompt_id"]
        print(f"Encolado {job['id']} -> {prompt_id}")
        entry = wait_for_job(args.base_url, prompt_id, args.timeout)
        filename, subfolder, kind = first_output(entry)
        raw = download_bytes(args.base_url, filename, subfolder, kind)
        save_resized_png(raw, destination, args.size)
        record = {
            "id": job["id"],
            "prompt": job["prompt"],
            "prompt_id": prompt_id,
            "output": str(destination),
            "source_filename": filename,
            "size": args.size,
            "seed": args.seed + index,
        }
        manifest["jobs"].append(record)
        print(f"Guardado {destination}")

    if not args.no_manifest:
        manifest_path = Path(args.manifest)
        manifest_path.parent.mkdir(parents=True, exist_ok=True)
        manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
        print(f"Manifiesto: {manifest_path}")

    print("COMFYUI_PHASE1_OK")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (urllib.error.URLError, urllib.error.HTTPError, TimeoutError, RuntimeError) as exc:
        print(f"COMFYUI_PHASE1_FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
