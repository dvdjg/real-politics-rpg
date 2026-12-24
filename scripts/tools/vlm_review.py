#!/usr/bin/env python3
"""Revisión visual local con VLM (Ollama Legion-IA) para QA de escenas, personajes y animaciones.

Uso típico:
  python scripts/tools/vlm_review.py builds/reviews/phase2.png \
      --context "Escena fase 2: jugador, NPC, puerta y menú" \
      --focus "¿Se solapan etiquetas o elementos? ¿La puerta parece abierta?"

Por defecto usa qwen3-vl:8b-instruct-q8_0 en http://legion:11434 con fallback
http://192.168.1.136:11434. No usa servicios en la nube. Guarda informe Markdown y
metadatos JSON en builds/reviews/ (ignorado por Git). Acepta imágenes sueltas,
GIF animados y vídeos (extrae una hoja de contactos con frames numerados).
"""
from __future__ import annotations

import argparse
import base64
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

try:
    from PIL import Image, ImageDraw
except ImportError as exc:  # pragma: no cover
    raise SystemExit("Falta Pillow: instala con `python -m pip install pillow`") from exc

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_MODEL = "qwen3-vl:8b-instruct-q8_0"
DEFAULT_ENDPOINTS = ["http://legion:11434", "http://192.168.1.136:11434"]
DEFAULT_REVIEW_DIR = ROOT / "builds" / "reviews"

PRESETS = {
    "detailed": (
        "Eres director de arte y QA visual de un CRPG isométrico con simulación política. "
        "Analiza TODAS las imágenes adjuntas con máximo detalle y sentido crítico. "
        "No inventes nada que no se vea; si algo no se distingue, dilo. "
        "Responde en español y estructura la respuesta con estos apartados:\n"
        "1. Inventario exacto de lo visible (objetos, personajes, UI, texto, posiciones y capas).\n"
        "2. Cámara, encuadre, iluminación, paleta y calidad de materiales/texturas.\n"
        "3. Defectos visuales concretos: solapamientos, recortes, etiquetas ilegibles, proporciones raras, sombras o texturas incorrectas.\n"
        "4. Legibilidad de la interfaz y jerarquía visual.\n"
        "5. Personajes: expresividad facial y corporal, pose, silueta, empatía o antipatía que transmiten.\n"
        "6. Affordances e interacción: ¿se entiende qué se puede hacer y con quién?\n"
        "7. Continuidad/animación si hay varios fotogramas o imágenes comparadas.\n"
        "8. Cinco mejoras priorizadas (impacto alto primero) y qué defecto concreto corrigen."
    ),
    "scene": (
        "Actúa como director de arte de un CRPG isométrico. Evalúa la escena adjunta como si fueras a publicarla. "
        "Describe con precisión qué se ve, dónde está cada elemento, qué tapa a qué, y si la composición guía bien la mirada. "
        "Señala sin rodeos defectos de encuadre, solapamientos, etiquetas, proporciones, iluminación, repetición de texturas, "
        "elementos flotantes o enterrados y problemas de legibilidad de la UI. "
        "Explica también si se entiende la interacción disponible (NPC, puerta, dato, menú) y propón cinco mejoras concretas."
    ),
    "character": (
        "Actúa como director de animación y character designer. Analiza la expresividad del personaje en la imagen: "
        "mirada, cejas, boca, postura, manos, silueta, ropa y qué emoción o actitud transmite (alegría, decepción, melancolía, "
        "altivez, humillación, indiferencia, mala leche, simpatía...). No asumas que debe ser simpático: describe lo que realmente "
        "proyecta. Señala si parece un maniquí o una figura rígida, qué rasgos lo hacen expresivo o inexpresivo y cómo modular "
        "rostro/cuerpo para distintas emociones sin cambiar el diseño base. Termina con cinco mejoras concretas."
    ),
    "animation": (
        "Actúa como supervisor de animación. Se adjunta una hoja de contactos con fotogramas numerados en orden (o varias imágenes "
        "en secuencia). Describe qué cambia entre fotogramas, si el movimiento es fluido y legible, si hay popping, saltos, "
        "partes que se deforman, cambios de identidad o ritmo irregular. Indica qué emoción/acción se lee en cada tramo y "
        "cómo mejorarla. No inventes movimientos que no se vean en los fotogramas."
    ),
    "storyboard_compare": (
        "Compara la primera imagen (storyboard/referencia) con la segunda (render/modelo). "
        "Enumera coincidencias y diferencias concretas de composición, proporciones, ropa, rostro, emoción, colores, "
        "iluminación y lenguaje visual. Prioriza qué aleja al render de la referencia y da cinco cambios concretos."
    ),
    "ui": (
        "Actúa como diseñador de UI/UX para juego táctil. Revisa la interfaz de la captura: jerarquía, contraste, legibilidad "
        "de textos, tamaños táctiles, solapamientos, alineación, estados habilitado/deshabilitado y claridad de la acción principal. "
        "Describe cada problema con su ubicación aproximada y propón cinco correcciones priorizadas."
    ),
}

DEFAULT_FOCUS = (
    "¿Hay algún elemento visualmente roto, tapado, flotando o fuera de lugar? "
    "¿Las etiquetas de personajes se solapan o se leen mal? "
    "¿Se distinguen claramente el jugador, el NPC, la puerta y el objeto/dato? "
    "¿La interfaz parece usable en pantalla táctil? "
    "¿Qué cambiarías primero para que la escena se vea más clara y profesional?"
)


def resolve_endpoints(explicit: str | None) -> list[str]:
    if explicit:
        return [explicit.rstrip("/")]
    env = os.environ.get("OLLAMA_URL", "").strip()
    candidates = [env] if env else []
    candidates.extend(DEFAULT_ENDPOINTS)
    unique: list[str] = []
    for candidate in candidates:
        normalized = candidate.rstrip("/")
        if normalized and normalized not in unique:
            unique.append(normalized)
    return unique


def png_bytes(image: Image.Image) -> bytes:
    buffer = io.BytesIO()
    image.convert("RGBA").save(buffer, format="PNG")
    return buffer.getvalue()


def static_image_png(path: Path) -> bytes:
    with Image.open(path) as image:
        return png_bytes(image)


def sample_indices(total: int, wanted: int) -> list[int]:
    if total <= 0:
        return []
    if total <= wanted:
        return list(range(total))
    return sorted({round(index * (total - 1) / (wanted - 1)) for index in range(wanted)})


def make_contact_sheet(frames: list[Image.Image], labels: list[str], destination: Path, columns: int = 3) -> None:
    if not frames:
        raise RuntimeError("no hay fotogramas para la hoja de contactos")
    cell_width = 480
    cell_height = 300
    header = 28
    rows = (len(frames) + columns - 1) // columns
    sheet = Image.new("RGB", (columns * cell_width, rows * (cell_height + header)), (28, 32, 38))
    draw = ImageDraw.Draw(sheet)
    for index, (frame, label) in enumerate(zip(frames, labels)):
        frame_copy = frame.convert("RGBA")
        frame_copy.thumbnail((cell_width, cell_height), Image.Resampling.LANCZOS)
        x = (index % columns) * cell_width
        y = (index // columns) * (cell_height + header)
        draw.rectangle([x, y, x + cell_width, y + header], fill=(12, 16, 22))
        draw.text((x + 8, y + 7), f"{index + 1}. {label}", fill=(245, 245, 245))
        sheet.paste(frame_copy, (x + (cell_width - frame_copy.width) // 2, y + header + (cell_height - frame_copy.height) // 2), frame_copy)
    destination.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(destination, format="PNG")


def prepare_gif(path: Path, frame_count: int, work_dir: Path) -> tuple[Path, int, dict]:
    with Image.open(path) as image:
        total = int(getattr(image, "n_frames", 1))
        duration_ms = image.info.get("duration")
        indices = sample_indices(total, frame_count)
        frames: list[Image.Image] = []
        labels: list[str] = []
        for index in indices:
            image.seek(index)
            frames.append(image.convert("RGBA").copy())
            labels.append(f"fotograma {index + 1}/{total}")
    sheet_path = work_dir / f"{path.stem}_contact_sheet.png"
    make_contact_sheet(frames, labels, sheet_path)
    return sheet_path, len(frames), {"kind": "gif", "source_frames": total, "duration_ms": duration_ms, "sampled": len(frames)}


def prepare_video(path: Path, frame_count: int, work_dir: Path) -> tuple[Path, int, dict]:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise RuntimeError("ffmpeg no está en PATH; no se puede extraer fotogramas del vídeo")
    frame_dir = work_dir / f"{path.stem}_frames"
    frame_dir.mkdir(parents=True, exist_ok=True)
    command = [
        ffmpeg, "-y", "-hide_banner", "-loglevel", "error", "-i", str(path),
        "-vf", "fps=2,scale=480:-1", "-frames:v", str(frame_count), str(frame_dir / "frame_%03d.png"),
    ]
    result = subprocess.run(command, capture_output=True, text=True, check=False)
    if result.returncode != 0:
        raise RuntimeError("ffmpeg falló: " + result.stderr.strip()[:500])
    frame_paths = sorted(frame_dir.glob("frame_*.png"))[:frame_count]
    frames: list[Image.Image] = []
    labels: list[str] = []
    for index, frame_path in enumerate(frame_paths):
        with Image.open(frame_path) as frame:
            frames.append(frame.convert("RGBA").copy())
        labels.append(f"fotograma {index + 1} (~{index * 0.5:.1f}s)")
    sheet_path = work_dir / f"{path.stem}_contact_sheet.png"
    make_contact_sheet(frames, labels, sheet_path)
    return sheet_path, len(frames), {"kind": "video", "sampled": len(frames)}


def prepare_inputs(paths: list[Path], frame_count: int, work_dir: Path) -> tuple[list[bytes], list[Path], list[dict]]:
    encoded: list[bytes] = []
    display_paths: list[Path] = []
    metadata: list[dict] = []
    for path in paths:
        if not path.is_file():
            raise RuntimeError(f"no existe la imagen: {path}")
        suffix = path.suffix.lower()
        if suffix == ".gif":
            sheet_path, sampled, info = prepare_gif(path, frame_count, work_dir)
            encoded.append(static_image_png(sheet_path))
            display_paths.append(sheet_path)
            metadata.append({"input": str(path), "prepared": str(sheet_path), **info})
        elif suffix in {".mp4", ".webm", ".mov", ".mkv", ".avi"}:
            sheet_path, sampled, info = prepare_video(path, frame_count, work_dir)
            encoded.append(static_image_png(sheet_path))
            display_paths.append(sheet_path)
            metadata.append({"input": str(path), "prepared": str(sheet_path), **info})
        else:
            encoded.append(static_image_png(path))
            display_paths.append(path)
            metadata.append({"input": str(path), "kind": "image"})
    return encoded, display_paths, metadata


def build_prompt(preset: str, context: str, focus: str, image_labels: list[str], metadata: list[dict], extra_prompt: str) -> str:
    base = PRESETS.get(preset, PRESETS["detailed"])
    lines = [base, "", "Imágenes adjuntas en orden:"]
    for index, label in enumerate(image_labels):
        info = metadata[index] if index < len(metadata) else {}
        prefix = f"{index + 1}. {label}"
        if info.get("kind") == "gif":
            prefix += f" (hoja de contactos de GIF: {info.get('sampled')} fotogramas de {info.get('source_frames')}; leer en orden izquierda-derecha y arriba-abajo)"
        elif info.get("kind") == "video":
            prefix += f" (hoja de contactos de vídeo: {info.get('sampled')} fotogramas; leer en orden)"
        lines.append(prefix)
    if context.strip():
        lines.extend(["", "Contexto de la escena:", context.strip()])
    if focus.strip():
        lines.extend(["", "Preguntas concretas que debes responder explícitamente:", focus.strip()])
    if extra_prompt.strip():
        lines.extend(["", "Instrucciones adicionales:", extra_prompt.strip()])
    lines.extend([
        "",
        "Insiste en detalles concretos y verificables: colores, posiciones, proporciones, textos y defectos. "
        "Distingue entre lo que observas y lo que supones. Si un fotograma o zona no se ve, dilo.",
    ])
    return "\n".join(lines)


def call_vlm(endpoints: list[str], model: str, prompt: str, images: list[bytes], timeout: float) -> tuple[str, str]:
    payload = {
        "model": model,
        "messages": [{"role": "user", "content": prompt, "images": [base64.b64encode(image).decode("ascii") for image in images]}],
        "stream": False,
        "options": {"temperature": 0.15},
    }
    body = json.dumps(payload).encode("utf-8")
    last_error: Exception | None = None
    for endpoint in endpoints:
        request = urllib.request.Request(
            endpoint + "/api/chat",
            data=body,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(request, timeout=timeout) as response:
                data = json.loads(response.read().decode("utf-8"))
            content = str(data.get("message", {}).get("content", "")).strip()
            if not content:
                raise RuntimeError("respuesta vacía del VLM")
            return content, endpoint
        except (urllib.error.URLError, TimeoutError, RuntimeError, KeyError, json.JSONDecodeError) as exc:
            last_error = exc
            continue
    raise RuntimeError(f"no se pudo consultar el VLM en {endpoints}: {last_error}")


def main() -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("images", nargs="+", type=Path, help="Imágenes, GIF animados o vídeos en orden")
    parser.add_argument("--preset", choices=sorted(PRESETS), default="detailed")
    parser.add_argument("--context", default="")
    parser.add_argument("--focus", default=DEFAULT_FOCUS)
    parser.add_argument("--extra-prompt", default="")
    parser.add_argument("--model", default=os.environ.get("VLM_MODEL", DEFAULT_MODEL))
    parser.add_argument("--endpoint", default=None, help="URL Ollama; si se omite prueba legion y la IP LAN")
    parser.add_argument("--timeout", type=float, default=300.0)
    parser.add_argument("--frame-count", type=int, default=6)
    parser.add_argument("--out", type=Path, default=None)
    parser.add_argument("--quiet", action="store_true")
    args = parser.parse_args()

    timestamp = time.strftime("%Y%m%d_%H%M%S")
    review_dir = DEFAULT_REVIEW_DIR
    out_path = args.out if args.out is not None else review_dir / f"vlm_{timestamp}.md"
    out_path = out_path if out_path.is_absolute() else ROOT / out_path
    out_path.parent.mkdir(parents=True, exist_ok=True)
    work_dir = out_path.parent / f"{out_path.stem}_assets"
    work_dir.mkdir(parents=True, exist_ok=True)

    encoded, display_paths, metadata = prepare_inputs(args.images, max(2, args.frame_count), work_dir)
    labels = [str(path.relative_to(ROOT)) if path.is_relative_to(ROOT) else str(path) for path in display_paths]
    prompt = build_prompt(args.preset, args.context, args.focus, labels, metadata, args.extra_prompt)
    endpoints = resolve_endpoints(args.endpoint)
    started = time.time()
    response, endpoint = call_vlm(endpoints, args.model, prompt, encoded, args.timeout)
    elapsed = time.time() - started

    report = [
        "# Revisión visual VLM",
        "",
        f"- Fecha: {time.strftime('%Y-%m-%d %H:%M:%S')}",
        f"- Modelo: `{args.model}`",
        f"- Endpoint: `{endpoint}`",
        f"- Preset: `{args.preset}`",
        f"- Duración: {elapsed:.1f} s",
        f"- Entradas: {', '.join(str(path) for path in args.images)}",
        "",
        "## Respuesta del VLM",
        "",
        response,
        "",
        "## Prompt enviado",
        "",
        "```text",
        prompt,
        "```",
        "",
    ]
    out_path.write_text("\n".join(report), encoding="utf-8")
    meta_path = out_path.with_suffix(".json")
    meta_path.write_text(
        json.dumps(
            {
                "timestamp": time.strftime("%Y-%m-%dT%H:%M:%S"),
                "model": args.model,
                "endpoint": endpoint,
                "preset": args.preset,
                "elapsed_seconds": round(elapsed, 2),
                "inputs": metadata,
                "prepared_images": [str(path) for path in display_paths],
                "report": str(out_path),
                "response": response,
            },
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )
    if not args.quiet:
        print(response)
    print(f"VLM_REVIEW_OK report={out_path} meta={meta_path} model={args.model} endpoint={endpoint} elapsed={elapsed:.1f}s")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"VLM_REVIEW_FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
