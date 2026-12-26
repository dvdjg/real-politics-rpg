#!/usr/bin/env python3
"""Ejecuta el workflow nativo TRELLIS.2 de ComfyUI (Legion) sobre una imagen.

Sube la imagen, aplica un perfil (`full` o `fast`) al workflow versionado,
ejecuta la generación por la API local de ComfyUI, descarga el GLB y guarda
metadatos de la ejecución. No usa nodos personalizados ni servicios en nube.

Ejemplo:
  python scripts/tools/legion_image_to_3d.py --image builds/downloads/image_to_3d/input_crate.png \
      --name crate_trellis2_fast --profile fast
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
import re
import sys
import time
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_WORKFLOW = ROOT / "docs" / "references" / "legion_ia" / "trellis2_image_to_3d_workflow.json"
DEFAULT_OUTPUT_DIR = ROOT / "builds" / "downloads" / "image_to_3d"
DEFAULT_BASE_URL = "http://legion:8000"

PROFILES = {
    "full": {
        "upsample": 1536,
        "remesh_resolution": 768,
        "smooth_iters": 20,
        "face_target": 700000,
        "texture_size": 4096,
        "normal_resolution": 2048,
        "ao_resolution": 1024,
        "pad_factor": 1.1,
    },
    "fast": {
        "upsample": 1024,
        "remesh_resolution": 512,
        "smooth_iters": 10,
        "face_target": 200000,
        "texture_size": 2048,
        "normal_resolution": 1024,
        "ao_resolution": 512,
        "pad_factor": 1.0,
    },
}

PROFILE_NODE_KEYS = {
    "upsample": ("94", "target_resolution"),
    "remesh_resolution": ("241", "resolution"),
    "smooth_iters": ("241", "smooth_iters"),
    "face_target": ("186", "target_face_count"),
    "texture_size": ("288", "value"),
    "normal_resolution": ("224", "resolution"),
    "ao_resolution": ("233", "resolution"),
    "pad_factor": ("312", "pad_factor"),
}
SEED_NODES = ("3", "18", "23", "12")
SLUG_RE = re.compile(r"^[a-z0-9]+(?:_[a-z0-9]+)*$")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def request_json(base_url: str, path: str, payload: dict | None = None, timeout: float = 30.0):
    data = None
    headers = {}
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"
    request = urllib.request.Request(base_url.rstrip("/") + path, data=data, headers=headers)
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return json.loads(response.read().decode("utf-8"))


def upload_image(base_url: str, image: Path, upload_name: str, timeout: float = 120.0) -> str:
    boundary = "----rp-image-" + uuid.uuid4().hex
    content = image.read_bytes()
    parts: list[bytes] = []
    fields = {"type": "input", "overwrite": "false", "image": upload_name}
    for key, value in fields.items():
        if key == "image":
            continue
        parts.append(f"--{boundary}\r\nContent-Disposition: form-data; name=\"{key}\"\r\n\r\n{value}\r\n".encode("utf-8"))
    parts.append(
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{upload_name}\"\r\n"
        f"Content-Type: image/png\r\n\r\n".encode("utf-8") + content + b"\r\n"
    )
    parts.append(f"--{boundary}--\r\n".encode("utf-8"))
    body = b"".join(parts)
    request = urllib.request.Request(
        base_url.rstrip("/") + "/upload/image",
        data=body,
        headers={"Content-Type": f"multipart/form-data; boundary={boundary}"},
        method="POST",
    )
    with urllib.request.urlopen(request, timeout=timeout) as response:
        result = json.loads(response.read().decode("utf-8"))
    name = result.get("name") or upload_name
    subfolder = result.get("subfolder") or ""
    return f"{subfolder}/{name}" if subfolder else name


def apply_profile(workflow: dict, profile: str, overrides: dict, seed_offset: int) -> dict:
    values = dict(PROFILES[profile])
    for key, value in overrides.items():
        if value is not None:
            values[key] = value
    result = copy.deepcopy(workflow)
    for key, (node_id, field) in PROFILE_NODE_KEYS.items():
        node = result.get(node_id)
        if not isinstance(node, dict) or "inputs" not in node:
            raise RuntimeError(f"El workflow no contiene el nodo esperado {node_id} ({key})")
        node["inputs"][field] = values[key]
    if seed_offset:
        for node_id in SEED_NODES:
            node = result.get(node_id)
            if isinstance(node, dict) and "seed" in node.get("inputs", {}):
                node["inputs"]["seed"] = int(node["inputs"]["seed"]) + seed_offset
    return result


def find_glb_output(entry: dict, output_node_id: str = "322") -> tuple[str, str, str]:
    outputs = entry.get("outputs") or {}
    node = outputs.get(output_node_id) if isinstance(outputs.get(output_node_id), dict) else None
    if node:
        for item in node.get("3d", []) or []:
            if isinstance(item, dict) and str(item.get("filename", "")).lower().endswith(".glb"):
                return item["filename"], str(item.get("subfolder", "")), str(item.get("type", "output"))
    for node in outputs.values():
        if not isinstance(node, dict):
            continue
        for items in node.values():
            if not isinstance(items, list):
                continue
            for item in items:
                if isinstance(item, dict) and str(item.get("filename", "")).lower().endswith(".glb"):
                    return item["filename"], str(item.get("subfolder", "")), str(item.get("type", "output"))
    raise RuntimeError("El historial de ComfyUI no contiene ningún GLB de salida")


def download_output(base_url: str, filename: str, subfolder: str, kind: str, timeout: float = 300.0) -> bytes:
    query = urllib.parse.urlencode({"filename": filename, "subfolder": subfolder, "type": kind})
    request = urllib.request.Request(base_url.rstrip("/") + "/view?" + query)
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return response.read()


def sample_vram(base_url: str) -> tuple[float | None, float | None]:
    try:
        stats = request_json(base_url, "/system_stats", timeout=15.0)
        devices = stats.get("devices") or [{}]
        total = float(devices[0].get("vram_total", 0))
        free = float(devices[0].get("vram_free", 0))
        if total <= 0:
            return None, None
        return (total - free) / (1024 * 1024), free / (1024 * 1024)
    except Exception:  # noqa: BLE001
        return None, None


def wait_for_job(base_url: str, prompt_id: str, timeout: float, interval: float = 5.0, sample_interval: float = 15.0) -> tuple[dict, dict]:
    deadline = time.time() + timeout
    last_sample = 0.0
    peak_used_mib: float | None = None
    samples = 0
    while time.time() < deadline:
        now = time.time()
        if now - last_sample >= sample_interval:
            used_mib, _ = sample_vram(base_url)
            if used_mib is not None:
                peak_used_mib = used_mib if peak_used_mib is None else max(peak_used_mib, used_mib)
                samples += 1
            last_sample = now
        history = request_json(base_url, f"/history/{prompt_id}", timeout=30.0)
        entry = history.get(prompt_id)
        if entry:
            status = entry.get("status", {})
            if status.get("status_str") == "error":
                raise RuntimeError("ComfyUI devolvió error: " + json.dumps(status, ensure_ascii=False)[:1200])
            if status.get("completed") or entry.get("outputs"):
                sampling = {
                    "peak_vram_used_mib_sampled": round(peak_used_mib, 1) if peak_used_mib is not None else None,
                    "vram_samples": samples,
                    "sampling_interval_seconds": sample_interval,
                }
                return entry, sampling
        time.sleep(interval)
    raise TimeoutError(f"Tiempo agotado esperando el trabajo {prompt_id}")


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--image", type=Path, required=True)
    parser.add_argument("--name", required=True, help="slug para el nombre de salida, p. ej. crate_trellis2_fast")
    parser.add_argument("--profile", choices=sorted(PROFILES), default="fast")
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT_DIR)
    parser.add_argument("--workflow", type=Path, default=DEFAULT_WORKFLOW)
    parser.add_argument("--base-url", default=DEFAULT_BASE_URL)
    parser.add_argument("--timeout", type=float, default=1800.0)
    parser.add_argument("--seed-offset", type=int, default=0)
    parser.add_argument("--upsample", type=int)
    parser.add_argument("--remesh-resolution", type=int)
    parser.add_argument("--smooth-iters", type=int)
    parser.add_argument("--face-target", type=int)
    parser.add_argument("--texture-size", type=int)
    parser.add_argument("--normal-resolution", type=int)
    parser.add_argument("--ao-resolution", type=int)
    parser.add_argument("--pad-factor", type=float)
    parser.add_argument("--dry-run", action="store_true", help="Preparar workflow y salir sin enviar a ComfyUI")
    args = parser.parse_args()

    if not SLUG_RE.match(args.name):
        raise SystemExit("--name debe ser snake_case en minúsculas ASCII")
    image = args.image if args.image.is_absolute() else ROOT / args.image
    output_dir = args.output_dir if args.output_dir.is_absolute() else ROOT / args.output_dir
    workflow_path = args.workflow if args.workflow.is_absolute() else ROOT / args.workflow
    if not image.is_file() or not workflow_path.is_file():
        raise SystemExit(f"No existe imagen ({image}) o workflow ({workflow_path})")
    output_dir.mkdir(parents=True, exist_ok=True)
    output_glb = output_dir / f"{args.name}_raw.glb"
    workflow_out = output_dir / f"{args.name}_workflow_api.json"
    run_meta_path = output_dir / f"{args.name}_run.json"

    overrides = {
        "upsample": args.upsample,
        "remesh_resolution": args.remesh_resolution,
        "smooth_iters": args.smooth_iters,
        "face_target": args.face_target,
        "texture_size": args.texture_size,
        "normal_resolution": args.normal_resolution,
        "ao_resolution": args.ao_resolution,
        "pad_factor": args.pad_factor,
    }
    template = json.loads(workflow_path.read_text(encoding="utf-8"))
    workflow = apply_profile(template, args.profile, overrides, args.seed_offset)

    stats = request_json(args.base_url, "/system_stats", timeout=30.0)
    system = stats.get("system", {})
    devices = stats.get("devices") or [{}]
    queue = request_json(args.base_url, "/queue", timeout=30.0)
    print(f"ComfyUI {system.get('comfyui_version')} | {devices[0].get('name')} | perfil {args.profile} | cola {len(queue.get('queue_running', []))}/{len(queue.get('queue_pending', []))}")

    if args.dry_run:
        workflow_out.write_text(json.dumps(workflow, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"LEGION_IMAGE_TO_3D_DRY_RUN workflow={workflow_out}")
        return 0

    upload_name = f"rp_{args.name}_{uuid.uuid4().hex[:8]}{image.suffix.lower()}"
    uploaded = upload_image(args.base_url, image, upload_name)
    workflow["122"]["inputs"]["image"] = uploaded
    workflow["322"]["inputs"]["filename_prefix"] = f"3d/rp_{args.name}"
    workflow_out.write_text(json.dumps(workflow, ensure_ascii=False, indent=2), encoding="utf-8")

    started = time.time()
    submitted = request_json(args.base_url, "/prompt", {"prompt": workflow, "client_id": f"real-politics-i23d-{uuid.uuid4()}"}, timeout=60.0)
    prompt_id = submitted["prompt_id"]
    print(f"Encolado {args.name} ({args.profile}) -> {prompt_id}")
    entry, vram_sampling = wait_for_job(args.base_url, prompt_id, args.timeout)
    elapsed = time.time() - started
    filename, subfolder, kind = find_glb_output(entry)
    raw = download_output(args.base_url, filename, subfolder, kind)
    output_glb.write_bytes(raw)
    after = request_json(args.base_url, "/system_stats", timeout=30.0)
    after_devices = after.get("devices") or [{}]
    meta = {
        "tool": "legion_image_to_3d",
        "name": args.name,
        "profile": args.profile,
        "effective_settings": {key: workflow[node_id]["inputs"][field] for key, (node_id, field) in PROFILE_NODE_KEYS.items()},
        "base_url": args.base_url,
        "comfyui_version": system.get("comfyui_version"),
        "gpu": devices[0].get("name"),
        "prompt_id": prompt_id,
        "input": str(image.relative_to(ROOT)).replace("\\", "/") if image.is_relative_to(ROOT) else str(image),
        "input_sha256": sha256_file(image),
        "uploaded_image": uploaded,
        "workflow": str(workflow_out.relative_to(ROOT)).replace("\\", "/") if workflow_out.is_relative_to(ROOT) else str(workflow_out),
        "output_file": str(output_glb.relative_to(ROOT)).replace("\\", "/") if output_glb.is_relative_to(ROOT) else str(output_glb),
        "output_sha256": sha256_file(output_glb),
        "output_bytes": len(raw),
        "source_output": {"filename": filename, "subfolder": subfolder, "type": kind},
        "elapsed_seconds": round(elapsed, 1),
        "peak_vram_used_mib_sampled": vram_sampling["peak_vram_used_mib_sampled"],
        "vram_sampling": vram_sampling,
        "vram_free_after_mib": round(after_devices[0].get("vram_free", 0) / (1024 * 1024), 1),
        "started_at": time.strftime("%Y-%m-%dT%H:%M:%S", time.localtime(started)),
    }
    run_meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(meta, ensure_ascii=False))
    print(f"LEGION_IMAGE_TO_3D_OK file={output_glb} elapsed={meta['elapsed_seconds']}s sha256={meta['output_sha256']}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"LEGION_IMAGE_TO_3D_FAIL: {type(exc).__name__}: {exc}", file=sys.stderr)
        raise SystemExit(1)
