# Acceso local al VLM de Legion-IA (E:\Game Programming)

Referencia local para QA visual sin gastar tokens de nube. Fuente: `E:\Game Programming\config\README.md` (sección «Vision model para imágenes») y `docs/references/legion_ia/24-acceso-ia-lan.md`.

## Endpoints y modelos

- Ollama: `http://legion:11434`; si `legion` no resuelve desde Python/otra máquina, usar `http://192.168.1.136:11434`.
- Visión/OCR: `qwen3-vl:8b-instruct-q8_0` (preferido para descripciones detalladas, QA visual y storyboards).
- Texto general: `gemma3:12b`; alternativos disponibles: `qwen3:8b`, `qwen2.5-coder:7b`.
- La configuración de proveedores de Game Programming (`config/ai_providers.json`) declara `vision_model`/`ocr_model` = `qwen3-vl:8b-instruct-q8_0` y `model`/`refine_model` = `gemma3:12b`; no copiar API keys al repo.

## Uso mediante tool del repo

```powershell
# Una imagen con preguntas concretas (revisión de escena)
python scripts/tools/vlm_review.py "ruta/captura.png" --preset scene `
  --context "Escena isométrica Fase 2..." --focus "¿Hay solapamientos o etiquetas cortadas?"

# Capturar una escena y revisarla en un solo paso
python scripts/tools/visual_feedback.py --scene res://scenes/scn_town_phase2_smoke.tscn `
  --context "Escena Fase 2" --focus "Verifica UI, etiquetas y objetos flotantes"

# GIF/vídeo: extrae una hoja de contactos con fotogramas numerados y la analiza
python scripts/tools/vlm_review.py animacion.gif --preset animation --frame-count 6 --out builds/reviews/anim.md
```

- `scripts/tools/vlm_review.py` envía las imágenes por `/api/chat` (Ollama, `stream: false`), con presets `detailed`, `scene`, `character`, `animation`, `storyboard_compare` y `ui`.
- Insistir en observaciones concretas y verificables (colores, posiciones, textos, defectos); pedir que distinga lo observado de lo supuesto. El VLM es una ayuda de QA, no la autoridad final: contrastar con la captura y el código.
- Los informes se guardan en `builds/reviews/` (ignorado por Git); no usar servicios en la nube para estas revisiones. El servidor Ollama es de LAN privada y no tiene autenticación: no exponerlo fuera de la red.
