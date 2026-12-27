# Biblioteca de tools reutilizables

Tools paramétricas y reutilizables del repositorio. Antes de escribir un script nuevo para una tarea repetitiva, buscar aquí y ampliar una existente si es posible. Cuando una tool tenga UI gráfica (Blender, Godot, navegador), lanzarla visible para que el usuario pueda verla; las opciones headless quedan reservadas para CI/automatización. Las sesiones UI se reutilizan si ya están abiertas y dejan trazas activas en `games/retro_rpg/godot-projects/real-politics/builds/logs/` (ignorado por Git).

## Índice

| Tool | Ruta | Uso | Parámetros clave |
|---|---|---|---|
| Runner de tests | `scripts/run_tests.ps1`, `scripts/run_tests.sh` | Ejecuta tests C++ (doctest), import de Godot y smokes de Fase 0 y Fase 1. | `GODOT_BIN`, `PYTHON` (opcional) |
| Validador de estilo | `scripts/validate_style.py` | Valida contratos de clase, nombres de assets y artefactos prohibidos. | Sin parámetros; devuelve 0/1 |
| Generador Blender Fase 1 | `scripts/tools/blender_phase1_assets.py` | Crea edificio, árbol y peón low-poly con pivote en la base y exporta `.glb` + `.blend`. | `--output-dir`, `--blend-path`, `--quit` |
| Generador ComfyUI Fase 1 | `scripts/tools/comfyui_phase1_assets.py` | Genera icono, retrato y textura tileable vía API Legion-IA y los redimensiona a PNG. | `--base-url`, `--output-dir`, `--template`, `--manifest`, `--size`, `--steps`, `--seed`, `--only` |
| Regenerador Fase 1 | `scripts/tools/phase1_regenerate.py` | Orquesta Blender → ComfyUI → import/smoke Godot con un solo comando; reutiliza la sesión Blender abierta vía MCP. | `--blender-bin`, `--godot-bin`, `--background-blender`, `--skip-blender`, `--skip-comfy`, `--skip-godot`, `--size`, `--steps`, `--seed` |
| Sesiones UI y trazas | `scripts/tools/ui_sessions.py` | Comprueba/reutiliza/abre Blender, editor Godot y ventana de juego; captura logs en `builds/logs/`, poda logs >24 h y verifica puertos MCP/errores. | `status`, `ensure blender\|godot-editor\|godot-game\|all`, `trace`, `exec-blender --code\|--file`; `--scene`, `--wait`, `--godot-bin`, `--blender-bin` |
| Revisión visual VLM local | `scripts/tools/vlm_review.py` | Analiza imágenes sueltas, GIF o vídeo (hoja de contactos) con `qwen3-vl` en Legion-IA; guarda informe y metadatos en `builds/reviews/`. | `images...`, `--preset detailed\|scene\|character\|animation\|storyboard_compare\|ui`, `--context`, `--focus`, `--extra-prompt`, `--out`, `--frame-count`, `--endpoint`, `--model`, `--quiet` |
| Feedback visual de escena | `scripts/tools/visual_feedback.py` | Ejecuta el autotest y captura **dentro de la ventana de juego abierta** (`SessionControl`), restaura la escena y lanza la revisión VLM; sin ventana nueva por prueba. | `--scene`, `--context`, `--focus`, `--preset`, `--screenshot`, `--report`, `--expect`, `--no-capture` |
| Simulación de jugador | `scripts/tools/player_simulate.py` + `scripts/sim/player_input_simulator.gd` | Reutiliza la ventana de juego abierta vía `SessionControl` (sin abrir otra instancia); `--headless` usa worker efímero registrado. Driver `tests/phase2_player_sim.gd`. | `--headless`, `--no-reuse`, `--driver`, `--godot-bin`, `--log`, `--timeout` |
| Coordinación agentes/instancias | `scripts/tools/agent_coord.py` | Estado local de agentes, tareas/rutas reclamadas e instancias abiertas; evita colisiones entre hilos. | `status`, `start-agent`, `heartbeat`, `claim`, `progress`, `release`, `stop-agent`, `instances`, `register-instance`, `prune` |
| Storyboards ComfyUI | `scripts/tools/comfyui_storyboard.py` | Genera reference/storyboard con FLUX.2 Klein y versiona `sb_<nombre>_vNN.png` + manifiesto. | `--name`, `--prompt`, `--size`, `--steps`, `--seed`, `--base-url`, `--output-dir`, `--template` |
| Export Web/WASM Fase 3 | `scripts/tools/phase3_web_regenerate.py` | Compila GDExtension web (Emscripten 6.0.12), parchea temporalmente autoloads/plugins de desarrollo, exporta el preset Web y restaura `project.godot`. | `--skip-ext`, `--verify-only`, `--emsdk`, `--godot-bin`, `--jobs` |
| Pipeline Android Fase 4 | `scripts/tools/phase4_android_pipeline.py` | Compila GDExtension Android, exporta APK Gradle, instala/ejecuta en ADB si hay dispositivo y recoge logcat/RAM/FPS. | `--build-only`, `--skip-build`, `--skip-ext`, `--device`, `--duration`, `--android-sdk`, `--android-ndk`, `--java-home` |
| Spike LLM local Fase 5 | `scripts/tools/phase5_llm_spike.py` | Descarga/verifica el GGUF Qwen2.5-0.5B, ejecuta 10 llamadas con gramática/contrato C++23 en Godot headless y mide RSS, tokens/s y liberación. | `--download-only`, `--allow-download`, `--model`, `--godot`, `--no-grammar`, `--json-out`, `--timeout` |
| Export app nativa PC | `scripts/tools/phase6_pc_export.py` | Compila la GDExtension Windows release, exporta el preset Windows Desktop con feature `pc_app`, verifica el `.exe` con `--pc-autotest`/`--autotest` y opcionalmente captura la app visible. | `--skip-ext`, `--skip-verify`, `--visible-screenshot`, `--godot`, `--jobs` |
| Voz PC Fase 6 (laboratorio y banco antiguo) | `scripts/tools/voice_spike_pc.py` | Instala/verifica Whisper.cpp+Piper+voz, ejecuta la matriz de reglas/LLM y autoplay del banco antiguo, prueba TTS→WAV→STT y lanza el laboratorio de voces o el banco antiguo desde Windows. | `--install-voice`, `--selftest`, `--play`, `--skip-llm`, `--skip-ui`, `--skip-hardware`, `--use-exe`, `--ui-timeout`, `--godot` |
| Spike de diálogo clásico + ADC | `scripts/tools/dialogue_spike_pc.py` | Lanza el spike de conversación clásica (`--dialogue-spike`) en la app exportada más reciente, activa la ventana o ejecuta el autoplay visible con captura y validación del marcador. | `--play`, `--autoplay`, `--source`, `--godot`, `--timeout` |
| Exportar NPCs del lore | `scripts/tools/export_lore_npcs.py` | Selecciona y valida 12 NPCs de `characters/citizens/`, copia su Markdown a `data/lore_npcs/` y escribe `manifest.json` con SHA-256. | `--check` |
| Servidor Web local | `scripts/tools/serve_web.py` | Sirve `builds/web` en local con cabeceras COOP/COEP/CORP y MIME wasm. | `--directory`, `--port`, `--bind` |
| Pipeline 3D completo | `scripts/tools/pipeline3d_regenerate.py` | Descarga/verifica KayKit, genera edificio/coche/personajes + Marcelino en Blender, importa con retargeting Godot, crea la librería filtrada de Marcelino y ejecuta smokes. | `--background-blender`, `--skip-download`, `--skip-blender`, `--skip-godot`, `--verify-only`, `--godot-bin`, `--blender-bin` |
| Assets 3D procedurales | `scripts/tools/blender_pipeline3d_assets.py` | Script Blender: edificio modular con atlas único, coche oficial por piezas, limpieza/export de Knight/Mage KayKit y Marcelino procedural inspirado en el storyboard. | `--building-output`, `--building-atlas`, `--machine-output`, `--knight-source`, `--mage-source`, `--knight-output`, `--mage-output`, `--manifest` |
| Sistema de modelado procedural | `scripts/tools/blender_modeling_system.py` | Genera assets por fases en Blender 5.3: `simple` (5 props), `complex` (puesto/mesa/estantería), `buildings` (`eurotown` + LODs), `sculptures` (busto/obelisco), `machines` (furgoneta y bomba con piezas/pivotes), `characters` (Nieves), `character_roque` (Roque), `character_protagonist` (protagonista), todos con rig KayKit compartido, y `street` (farola, banco, jardinera-árbol y fuente con atlas 512). | `--phase simple\|complex\|buildings\|sculptures\|machines\|characters\|character_roque\|character_protagonist\|street`, `--output-dir`, `--manifest`, `--preview`, `--skip-preview` |
| Tile de suelo empedrado | `scripts/tools/generate_ground_texture.py` | Genera `assets/textures/tex_town_ground_tile_512.png` (512², sin costuras, adoquines irregulares y musgo) con semilla fija. | sin parámetros; salida fija en el proyecto |
| Verificación rig personaje | `games/retro_rpg/godot-projects/real-politics/scripts/dev/character_rig_check.gd` | Script SceneTree headless que carga `msh_char_nieves_lod00.glb` retargetado, comprueba 19 huesos humanoid, clips `idle/talk/walk` de la librería compartida y pies en y=0. | Ejecutar con `Godot --headless --path <proyecto> --script res://scripts/dev/character_rig_check.gd`; marcador `CHARACTER_RIG_CHECK_OK` |
| Normalizar imports GLB de Godot | `scripts/tools/normalize_godot_glb_imports.py` | Fuerza `gltf/embedded_image_handling=2` en los `.glb.import` y elimina sidecars PNG extraídos (`<glb_stem>_*.png`/`.import`) para que Godot no deje nombres fuera de convención. Ejecutar tras `Godot --headless --import`. | `--models-dir`, `--dry-run` |
| Limpieza image-to-3D | `scripts/tools/image_to_3d_cleanup.py` | Normaliza una malla image-to-3D en Blender: une mallas, escala a ancho real, base/pivote en `(0,0,0)`, renombra y exporta GLB + preview opcional. Antes se optimiza con `gltf-transform`. | `--input`, `--output`, `--target-width`, `--root-name`, `--material-name`, `--preview`, `--smooth` |
| Image-to-3D TRELLIS.2 (Legion) | `scripts/tools/legion_image_to_3d.py` | Sube una imagen a ComfyUI de Legion, aplica el perfil `full` o `fast` al workflow nativo TRELLIS.2 versionado, espera el trabajo, descarga el GLB crudo y guarda workflow/metadatos con SHA-256. No usa nube. | `--image`, `--name`, `--profile full\|fast`, `--output-dir`, `--workflow`, `--base-url`, `--timeout`, `--seed-offset`, `--upsample`, `--remesh-resolution`, `--smooth-iters`, `--face-target`, `--texture-size`, `--normal-resolution`, `--ao-resolution`, `--pad-factor`, `--dry-run` |
| Comparativa de assets 3D (Godot) | `games/retro_rpg/godot-projects/real-politics/scripts/dev/asset_compare.gd` + `scenes/scn_asset_compare.tscn` | Carga 6 props (3 cajas, taza, farol, taburete), mide triángulos/vértices/materiales/superficies y draw calls incrementales por prop, y guarda captura + JSON. Ejecutar con ventana visible; `--scene res://scenes/scn_asset_compare.tscn`. | Variables de entorno `ASSET_COMPARE_SCREENSHOT` y `ASSET_COMPARE_REPORT`; por defecto `res://builds/reviews/asset_compare.{png,json}` |
| Revisión PBR individual | `games/retro_rpg/godot-projects/real-politics/scripts/dev/asset_review.gd` + `scenes/scn_asset_review.tscn` | Renderiza cada GLB solo (16 assets: 4 TRELLIS, 4 simples/complejos, 3 LODs de edificio, 2 esculturas, furgoneta, bomba y Nieves) con PBR real y encuadre 3/4 automático en 1024×1024; guarda PNG por asset, `asset_review_report.json` y `draw_calls_incremental`. | Variable `ASSET_REVIEW_DIR` (por defecto `res://builds/reviews/pbr_individual`); ejecutar con `--scene res://scenes/scn_asset_review.tscn` en ventana visible |

## Ejemplos

```powershell
# Capturar una escena y revisarla con VLM local
python scripts/tools/visual_feedback.py --scene res://scenes/scn_town_phase2_smoke.tscn `
  --context "Escena Fase 2" --focus "¿Hay solapamientos, recortes o objetos flotantes?"

# Revisar una imagen o animación concreta
python scripts/tools/vlm_review.py builds/reviews/scn_town_phase2_smoke.png --preset character
python scripts/tools/vlm_review.py animacion.gif --preset animation --frame-count 6

# Simular al jugador reutilizando la ventana de juego abierta (o abrirla una vez si no existe)
python scripts/tools/player_simulate.py
# CI/automatización: worker headless efímero, registrado en la coordinación
python scripts/tools/player_simulate.py --headless

# Ver/reclamar trabajo entre agentes e instancias
python scripts/tools/agent_coord.py status
python scripts/tools/agent_coord.py claim --agent mi-hilo --task tarea --title "..." --paths "ruta/**"

# Generar storyboard de referencia antes de modelar
python scripts/tools/comfyui_storyboard.py --name town_marcelino_estados --prompt "..."

# Fase 3 Web/WASM (Emscripten 6.0.12) + servidor local con COOP/COEP
python scripts/tools/phase3_web_regenerate.py
python scripts/tools/serve_web.py --port 8060

# Fase 4 Android (Gradle + GDExtension); sin dispositivo solo construye y avisa
python scripts/tools/phase4_android_pipeline.py
python scripts/tools/phase4_android_pipeline.py --build-only
python scripts/tools/phase5_llm_spike.py --download-only
python scripts/tools/phase5_llm_spike.py
python scripts/tools/phase5_llm_spike.py --no-grammar
python scripts/tools/phase6_pc_export.py
python scripts/tools/phase6_pc_export.py --skip-ext --visible-screenshot
python scripts/tools/export_lore_npcs.py
python scripts/tools/export_lore_npcs.py --check
python scripts/tools/voice_spike_pc.py --install-voice
python scripts/tools/voice_spike_pc.py --selftest
python scripts/tools/voice_spike_pc.py --play

# Pipeline 3D completo (un comando; Blender visible reutilizado por defecto; CI: --background-blender)
python scripts/tools/pipeline3d_regenerate.py
python scripts/tools/pipeline3d_regenerate.py --background-blender
python scripts/tools/pipeline3d_regenerate.py --verify-only

# Sesiones UI persistentes (reutiliza ventanas abiertas; solo relanza si se cerraron)
python scripts/tools/ui_sessions.py ensure all
python scripts/tools/ui_sessions.py trace

# Regenerar todo (reutiliza Blender visible abierto vía MCP, ComfyUI LAN, Godot headless)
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
- `phase1_regenerate.py`: Python 3 stdlib; usa `BLENDER_BIN` y `GODOT_BIN` si están definidos. Por defecto reutiliza la sesión Blender visible abierta (MCP `localhost:9876`) o la abre si no existe; `--background-blender` solo para CI/headless.
- `ui_sessions.py`: Python 3 stdlib en Windows; `ensure` antepone WinGet Links al `PATH` del hijo para que Godot AI use `uvx 0.14.0` y no el `uvx` antiguo de `C:\Python313\Scripts`. Verifica MCP Blender `9876` y Godot AI `8642/9500`; logs activos en `builds/logs/{blender_ui,godot_editor,godot_game}.log`. `trace` falla si una sesión abierta no responde o el log contiene errores conocidos (`Usage: uvx`, `No such option`, `SCRIPT ERROR`, etc.). Al ejecutarse poda logs con más de 24 h (nunca los de sesiones abiertas) y avisa con `TRACE_PRUNE`.
- `vlm_review.py` / `visual_feedback.py`: Python 3 + Pillow; `ffmpeg` opcional para vídeo. Por defecto consulta Ollama local `qwen3-vl:8b-instruct-q8_0` (Legion `:11434`/IP) y guarda informes en `builds/reviews/`; no usa nube. `visual_feedback.py` escribe el log de Godot en `builds/logs/visual_feedback.log`.
- `player_simulate.py` + `PlayerInputSimulator` + `Phase2PlayerSimulation`: usan `Input.parse_input_event` con coordenadas de viewport (el driver fija `root.size` en headless) y eventos `ScreenTouch`/`MouseButton`/`ScreenDrag`/`Key`; no mueven el cursor real del SO. En local reutilizan la instancia `godot-game` por `SessionControl` (`8766`); esta recarga la escena y su script raíz desde disco (los scripts internos del control/simulador requieren relanzar la ventana si se editan). `--headless` registra/desregistra un worker efímero.
- `agent_coord.py`: estado local en `builds/coordination/state.json` con lock; `ui_sessions.py` registra/actualiza instancias (`blender`, `godot-editor`, `godot-game`), `player_simulate.py` registra workers headless y `visual_feedback.py` no crea instancias. Ver reglas de convivencia en `dev/coordination.md`.
- `comfyui_storyboard.py`: requiere Pillow y ComfyUI Legion-IA; salida `games/retro_rpg/assets_src/storyboards/sb_<nombre>_vNN.png` + `storyboard_manifest.json`; primera referencia `sb_town_marcelino_estados_v01.png`.
- `phase4_android_pipeline.py`: Gradle Android + GDExtension arm64 (NDK 29.0.14206865, JDK 21); APK `builds/android/real-politics-debug.apk` (~78 MB) con `libreal_politics_native...so`; sin dispositivo imprime `ANDROID_DEVICE_PENDING`; con ADB instala, lanza, mide PSS/FPS y lee `user://logs/phase2_smoke.jsonl`. Detalle en `docs/references/android_pipeline.md`.
- `phase5_llm_spike.py`: GGUF en `builds/models/` (ignorado), manifiesto y licencia en `games/retro_rpg/assets_src/models/`; ejecuta `tests/phase5_llm_spike.gd` con `NativeLlamaBackend` + `NativeDecisionContract` y guarda `builds/reviews/phase5_llm_spike.json`. Detalle en `docs/references/local_llm_phase5.md`.
- `phase6_pc_export.py`: preset `Windows Desktop` (`custom_features="pc_app"`), salida `builds/windows/real-politics.exe`; retira temporalmente autoloads de desarrollo y los restaura; verifica el ejecutable nativo con LLM local si existe `builds/models/`. Detalle en `docs/references/pc_native_app.md`.
- `export_lore_npcs.py`: manifiesto y copias Markdown en `games/retro_rpg/godot-projects/real-politics/data/lore_npcs/`; el runtime los carga con `NpcLoreLoader` (`scripts/core/npc_lore_loader.gd`) y se valida con `tests/npc_lore_loader_smoke.gd`.
- `dialogue_spike_pc.py`: `--play` abre `scn_dialogue_spike.tscn` con `--dialogue-spike` en el `.exe` más reciente (o Godot con `--source`) y enfoca la ventana; `--autoplay` ejecuta la escena visible con `RP_DIALOGUE_AUTOPLAY=1`, guarda `builds/reviews/dialogue_spike_selftest.png` y exige `DIALOGUE_SPIKE_UI_OK`. Detalle en `games/retro_rpg/docs/decisions/propuesta_spike_dialogo_clasico_adc.md`.
- `voice_spike_pc.py`: dependencias en `builds/voice/` (ignorado); `--play` abre el laboratorio con Whisper `small-q5_1`, deja que use su modelo LLM por defecto (`--voice-spike`) y activa la ventana en primer plano (`SW_SHOWNORMAL` + `AppActivate` por PID en Windows), y `--selftest --use-exe` prueba banco antiguo (`--voice-spike-legacy`) y laboratorio (`--voice-spike`) con caché TTS temporal limpia, salida silenciada y comprobación de WAV no vacíos (`lab_ui=True`, `tts_verified=3`, modelo Qwen3-1.7B por defecto con ChatML multiturno). El banco antiguo y su autotest `tests/voice_spike_autotest.gd` siguen en `run_tests`/CI; el laboratorio tiene `tests/voice_lab_autotest.gd`. Detalle en `docs/references/voice_lab.md` y `docs/references/voice_spike_pc.md`.
- `phase3_web_regenerate.py` + `serve_web.py`: Emscripten 6.0.12 en `E:\Programa\tools\emsdk` (fuera del repo); exporta `builds/web` con GDExtension `web_dlink_nothreads`; el Worker divide `index.side.wasm` en partes <25 MiB. Detalle en `docs/references/web_wasm_cloudflare.md`.
- `pipeline3d_regenerate.py` + `blender_pipeline3d_assets.py`: Blender 5.3 (background o MCP visible) y Godot 4.8; descarga KayKit Adventurers (CC0, commit fijado, SHA256 en `docs/references/godot_retargeting_3d_pipeline.md`) a `builds/downloads/` si falta; salidas versionadas en `assets/models`, `assets/textures`, `assets/rigs` y manifiestos en `assets_src/pipeline3d/`. El comando completo tarda ~35 s; `--verify-only` valida Godot sin regenerar.
- `blender_modeling_system.py`: Blender 5.3; reutiliza helpers de `blender_pipeline3d_assets.py`; fases `simple`, `complex`, `buildings`, `sculptures`, `machines`, `characters` (Nieves), `character_roque` (Roque), `character_protagonist` (protagonista; los tres con 19 huesos KayKit, `_subresources` con BoneMap en el `.glb.import`, sin keyframes) y `street` (kit urbano con atlas 512) escriben manifiesto `assets_src/pipeline3d/modeling_manifest.json` y previews en `builds/reviews/modeling_{simple,complex,buildings,sculptures,machines,characters,roque,protagonist,street}_preview.png`; estado y próximos pasos en `docs/references/blender_modeling_system.md`.
- `normalize_godot_glb_imports.py`: Python 3 stdlib; corrige `gltf/embedded_image_handling=2` en `.glb.import` existentes y elimina sidecars PNG extraídos (`<glb_stem>_*.png` y `.png.import`); se ejecuta tras el `--import` de Godot. Corrige el fallo detectado al importar texturas PBR embebidas (PNG `_Image_*` y `_tex_*` con nombres no válidos para `validate_style.py`).
- `image_to_3d_cleanup.py`: Blender 5.3; pensado para GLB ya optimizados con `gltf-transform` (`@gltf-transform/cli` 4.5.1 instalado globalmente con npm). No descarga ni genera modelos; normaliza escala/pivote/nombres y exporta. El resultado TRELLIS.2 de referencia está en `assets/models/msh_prop_crate_trellis2_lod00.glb` y su trazabilidad en `assets_src/pipeline3d/image_to_3d_manifest.json`; detalle en `docs/references/image_to_3d_local_legion.md`.
- `legion_image_to_3d.py`: Python 3 stdlib; requiere ComfyUI 0.42.0 en Legion con los pesos TRELLIS.2 ya instalados y el workflow `docs/references/legion_ia/trellis2_image_to_3d_workflow.json` (copia del ejecutado en el smoke; sin datos personales). Perfiles: `full` (1536/768/700k/4096/2048/1024/1.1) y `fast` (1024/512/smooth 10/200k/2048/1024/512/1.0). Salida cruda y metadatos en `builds/downloads/image_to_3d/` (ignorado); no copia nada a `assets/models/` ni ejecuta la optimización. En el smoke: perfil `full` 952,2 s / 48,87 MiB / 699.414 tris; perfil `fast` 302,8 s / 14,33 MiB / 199.978 tris. Durante la espera muestrea `/system_stats` cada 15 s y guarda `peak_vram_used_mib_sampled`/`vram_sampling` en `_run.json` (código añadido; pendiente de validar en una corrida nueva).
- `asset_compare.gd` + `scn_asset_compare.tscn`: escena de QA en `scripts/dev/` y `scenes/`; se lanza con Godot visible (`--path games/retro_rpg/godot-projects/real-politics --scene res://scenes/scn_asset_compare.tscn`). En la prueba local (D3D12 12_0, Forward Mobile, AMD Radeon) los 6 props cargaron y renderizaron con PBR; cada uno sumó 1 draw call incremental y el total fue 6 (+1 base). La captura/informe quedan en `builds/reviews/` (ignorados).
- `asset_review.gd` + `scn_asset_review.tscn`: render PBR individual 1024×1024 de cada GLB (`pbr_<id>.png`) con encuadre automático y medición de `draw_calls_incremental`; 16 assets en la última pasada (4 TRELLIS, 4 simples/complejos, 3 LODs de edificio, 2 esculturas, furgoneta, bomba y Nieves). En la pasada de props el VLM pareado dio falsos positivos (p. ej. luz interior en el farol que la captura no muestra): contrastar siempre con la imagen renderizada y el modelo. Draw calls incrementales medidos: LODs de edificio 2, esculturas 1, furgoneta 6, bomba 2 y Nieves 1. Salida en `builds/reviews/pbr_individual/` (ignorada).
- `character_rig_check.gd`: SceneTree headless para `msh_char_nieves_lod00.glb`; comprueba `GeneralSkeleton` con 19 huesos humanoid retargetados, clips idle/talk/walk de `res_anim_humanoid_core.tres` y pies en y=0. En la última pasada: `CHARACTER_RIG_CHECK_OK ... skeleton=GeneralSkeleton bones=19 clips=["idle", "talk", "walk"] min_y=0.0000 height=1.7750`.
- Referencias de API locales: `docs/references/README.md` (incluye API de Legion-IA/ComfyUI).
- Los assets generados (`assets/models/msh_*_lod00.glb`, `assets/textures/tex_*_256.png`) se versionan (son pequeños y reproducibles); los binarios de compilación/modelos GGUF no.

## Ampliar una tool

- Mantener los scripts con `argparse` y valores por defecto relativos a la raíz del repo.
- Añadir la nueva tool a esta tabla y a `README.md`/`AGENTS.md` si es relevante para otros hilos.
- Reutilizar helpers y assets existentes antes de duplicar lógica.
