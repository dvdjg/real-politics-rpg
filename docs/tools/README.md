# Biblioteca de tools reutilizables

Tools paramétricas y reutilizables del repositorio. Antes de escribir un script nuevo para una tarea repetitiva, buscar aquí y ampliar una existente si es posible. Cuando una tool tenga UI gráfica (Blender, Godot, navegador), lanzarla visible para que el usuario pueda verla; las opciones headless quedan reservadas para CI/automatización.

## Índice

| Tool | Ruta | Uso | Parámetros clave |
|---|---|---|---|
| Runner de tests | `scripts/run_tests.ps1`, `scripts/run_tests.sh` | Ejecuta tests C++ (doctest), import de Godot y smokes de Fase 0 y Fase 1. | `GODOT_BIN`, `PYTHON` (opcional) |
| Validador de estilo | `scripts/validate_style.py` | Valida contratos de clase, nombres de assets y artefactos prohibidos. | Sin parámetros; devuelve 0/1 |
| Generador Blender Fase 1 | `scripts/tools/blender_phase1_assets.py` | Crea edificio, árbol y peón low-poly con pivote en la base y exporta `.glb` + `.blend`. | `--output-dir`, `--blend-path`, `--quit` |
| Generador ComfyUI Fase 1 | `scripts/tools/comfyui_phase1_assets.py` | Genera icono, retrato y textura tileable vía API Legion-IA y los redimensiona a PNG. | `--base-url`, `--output-dir`, `--template`, `--manifest`, `--size`, `--steps`, `--seed`, `--only` |
| Regenerador Fase 1 | `scripts/tools/phase1_regenerate.py` | Orquesta Blender → ComfyUI → import/smoke Godot con un solo comando. | `--blender-bin`, `--godot-bin`, `--background-blender`, `--skip-blender`, `--skip-comfy`, `--skip-godot`, `--size`, `--steps`, `--seed` |

## Ejemplos

```powershell
# Regenerar todo (Blender visible, ComfyUI LAN, Godot headless)
python scripts/tools/phase1_regenerate.py

# Reutilizar assets ya generados y validar solo Godot
python scripts/tools/phase1_regenerate.py --skip-blender --skip-comfy

# CI/headless
python scripts/tools/phase1_regenerate.py --background-blender
```

```bash
# Solo Blender visible (deja la ventana abierta si se omite --quit)
"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --factory-startup \
  --python scripts/tools/blender_phase1_assets.py -- \
  --output-dir games/retro_rpg/godot-projects/real-politics/assets/models \
  --blend-path games/retro_rpg/assets_src/blender/blend_phase1_assets.blend --quit

# Solo ComfyUI
python scripts/tools/comfyui_phase1_assets.py --only icon --size 256
```

## Dependencias y notas

- `blender_phase1_assets.py`: se ejecuta dentro de Blender 5.3.1 (sin dependencias Python externas); exporta con `bpy.ops.export_scene.gltf` y guarda fuentes en `games/retro_rpg/assets_src/blender/`.
- `comfyui_phase1_assets.py`: Python 3 + Pillow; requiere ComfyUI en Legion-IA (`http://legion:8000`, alternativa `http://192.168.1.136:8000`) y la plantilla local `docs/references/legion_ia/flux2_klein_txt2img.json`. Deja manifiesto de trazabilidad en `games/retro_rpg/assets_src/comfyui/phase1_manifest.json`.
- `phase1_regenerate.py`: Python 3 stdlib; usa `BLENDER_BIN` y `GODOT_BIN` si están definidos. Por defecto Blender se abre visible; `--background-blender` solo para CI.
- Referencias de API locales: `docs/references/README.md` (incluye API de Legion-IA/ComfyUI).
- Los assets generados (`assets/models/msh_*_lod00.glb`, `assets/textures/tex_*_256.png`) se versionan (son pequeños y reproducibles); los binarios de compilación/modelos GGUF no.

## Ampliar una tool

- Mantener los scripts con `argparse` y valores por defecto relativos a la raíz del repo.
- Añadir la nueva tool a esta tabla y a `README.md`/`AGENTS.md` si es relevante para otros hilos.
- Reutilizar helpers y assets existentes antes de duplicar lógica.
