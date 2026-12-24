---
id: "dev_legion_ia"
title: "Legion-IA — utilidad LAN de imágenes/vídeo (ComfyUI + Ollama)"
status: "reference"
---

# Legion-IA — utilidad LAN de imágenes/vídeo (ComfyUI + Ollama)

## Qué es y acceso

`\\LEGION\Legion-IA` es el recurso compartido de solo lectura del host **LEGION** con documentación, scripts y plantillas API de la utilidad de generación de imágenes/vídeo de la LAN. La documentación completa de operación está en `\\LEGION\Legion-IA\24-acceso-ia-lan.md` y `LEEME.txt` (no copiar credenciales ni volcar el documento entero aquí).

- Host LAN: `LEGION` (`192.168.1.136`); alias `legion` resuelve en Windows por NetBIOS/LLMNR. En Linux/macOS/WSL usar la IP o añadir `192.168.1.136 legion` a hosts.
- ComfyUI API/UI: `http://legion:8000` (alternativa `http://192.168.1.136:8000`); escucha en `0.0.0.0:8000`.
- Ollama (visión/QA): `http://legion:11434` (modelos disponibles: `qwen3-vl:8b-instruct-q8_0`, `qwen3:8b`, `qwen2.5-coder:7b`, `gemma3:12b`).
- SMB: `\\LEGION\Legion-IA` y `\\LEGION\Public` solo lectura; `\\LEGION\programa` lectura/escritura (usar solo si se necesita). Cuenta SMB y contraseña las gestiona el administrador; no están en este repo.
- GPU: NVIDIA GeForce RTX 5080 Laptop GPU, 16 GB VRAM (aprox. 15,9 GB visibles); RAM ~64 GB.
- Arranque: accesos directos en Legion **Arrancar ComfyUI** / **Parar ComfyUI** (servidor no es servicio de Windows; tras reiniciar Legion hay que arrancarlo). No usar Comfy Desktop antiguo a la vez.

## Contenido del recurso compartido

- `24-acceso-ia-lan.md`: guía operativa completa (servicio, preflight, endpoints, modelos, plantillas, prompts, vídeo, restauración, administración, problemas, checklist).
- `LEEME.txt`: resumen de acceso.
- `lan_access_check.py`: comprobación de acceso/modelos/nodos usando solo Python stdlib (`python \\LEGION\Legion-IA\lan_access_check.py --url http://legion:8000`).
- `workflows/api/`: 14 plantillas JSON listas para `POST /prompt` + `index.json` con campos editables.
- `workflows.py`, `export_workflows.py`, `loras.py`: constructores/exportadores de workflows y utilidades de LoRA; el repo original vive en Legion (`C:\Users\dvdjg\Documents\programa\AI\Amiga\Asset-Generator`), no en este repo.

### Plantillas disponibles (`workflows/api/`)

`sdxl_txt2img.json`, `illustrious_txt2img.json`, `flux1_txt2img.json`, `flux2_klein_txt2img.json`, `img2img_restore_sdxl.json`, `img2img_restore_sdxl_nocontrol.json`, `flux2_klein_edit.json`, `upscale_sdxl.json`, `inpaint_sdxl.json`, `wan22_i2v.json`, `ltx23_t2v.json`, `ltx23_i2v.json`, `rmbg_cutout.json`, `pixel_art_doctor.json`.

Modelos/familias útiles para pruebas 2D: SDXL, Illustrious-XL (anime/ilustración), FLUX.1 Dev, FLUX.2 Klein/Dev, Qwen-Image-Edit, LoRA de pixel art, ControlNet SDXL, IPAdapter, UltimateSDUpscale, BiRefNet (fondo transparente) y LTX/WAN para vídeo. Los nombres exactos se consultan en vivo con `GET /models/<carpeta>`.

## Verificación realizada (2026-12-24)

- `curl http://legion:8000/system_stats` y `http://192.168.1.136:8000/system_stats`: **HTTP 200**.
- ComfyUI `0.42.0`, frontend `1.57.1`, PyTorch `2.10.0+cu130`, Python `3.12.11`; GPU `NVIDIA GeForce RTX 5080 Laptop GPU` con `vram_total` ~16 GB y ~15,6 GB libres en la comprobación; RAM ~63,3 GB.
- `GET /queue`: vacía (`queue_running=[]`, `queue_pending=[]`).
- Acceso SMB leído correctamente: documentación, scripts y las 14 plantillas presentes.

## Flujo de uso resumido

1. Comprobar servicio: `curl -s http://legion:8000/system_stats` (o IP) y `python \\LEGION\Legion-IA\lan_access_check.py --url http://legion:8000`; debe devolver `OK`.
2. Mirar `/queue` y VRAM libre; un trabajo pesado a la vez.
3. Elegir plantilla de `workflows/api/` y editar solo sus campos clave según `index.json` (para SDXL/Flux/Flux2 no mezclar familias de modelo/LoRA).
4. Si hay imagen de entrada: `POST /upload/image` y poner el nombre devuelto en `LoadImage`.
5. Enviar `{ "prompt": <workflow API>, "client_id": "..." }` a `POST /prompt`; sondear `GET /history/{prompt_id}`; descargar salidas por `GET /view?filename=...&subfolder=...&type=output`.
6. Revisar la salida (idealmente con visión Ollama) y registrar modelo, plantilla, prompt, seed y parámetros usados en el expediente/nota de pruebas.
7. Para imágenes 2D de pruebas de este juego, tener en cuenta la dirección visual confirmada: **isométrico/pseudo-3D, iluminación tradicional (no cel-shading), figuras graciosas ligeramente infantilizadas con personalidad**, y evitar introducir assets definitivos sin revisión.

## Seguridad y límites

- **La API de ComfyUI no tiene autenticación**; usar solo en la red local de confianza y no exponer el puerto en el router.
- La administración de ComfyUI-Manager/nodos está restringida a Legion; no intentar instalar nodos/modelos por LAN.
- No hay autenticación en Ollama; mismo criterio de red privada.
- Respetar licencias de checkpoints/LoRAs/modelos y la normativa aplicable; el contenido generado es responsabilidad de quien lo solicita.
- No guardar contraseñas ni tokens en documentación, prompts ni repositorio.
- Los archivos se leyeron desde `\\LEGION\Legion-IA` el 2026-12-24; si Legion no responde, revisar que ComfyUI esté arrancado y la IP/firewall antes de asumir un fallo del recurso.

## Uso previsto en este repositorio

- Generación de imágenes 2D de prueba (conceptos de personajes/edificios, sprites provisionales, retratos, escenarios, UI) para iterar arte y comunicación antes de producir assets finales en Blender/Godot.
- 2026-12-24: primer storyboard/referencia de personaje generado con FLUX.2 Klein vía `scripts/tools/comfyui_storyboard.py`: `games/retro_rpg/assets_src/storyboards/sb_town_marcelino_estados_v01.png` + `storyboard_manifest.json`; primera revisión VLM de escena Fase 2 en `builds/reviews/phase2_scene_initial.md` y `phase2_scene_after_fixes.md`, y revisión final `scn_town_phase2_smoke.md`.
- VLM local para QA visual: `qwen3-vl:8b-instruct-q8_0` en `http://legion:11434` (fallback `http://192.168.1.136:11434`), usado por `scripts/tools/vlm_review.py` y `visual_feedback.py` (imágenes, GIF y vídeo). Acceso resumido en `docs/references/game_programming_vlm.md`; sin nube para QA.
