---
id: "dev_parallel_briefing"
title: "Briefing para hilos/agentes paralelos — estado, fronteras y siguientes frentes"
status: "reference"
---

# Briefing para hilos/agentes paralelos

Estado de referencia: **2026-12-25**, rama `main`, último commit `8242e7a` (`feat(dialogue): add three-NPC conversational quest and ADC staging`). Antes de editar, ejecutar `python scripts/tools/agent_coord.py status` y leer `AGENTS.md`, `README.md`, `dev/HANDOFF.md` y `dev/coordination.md`.

## 1. Norte del proyecto

- CRPG político con simulación de dinámicas humanas, perspectiva isométrica/pseudo-3D, narrativa densa, gestión/city-builder y crítica al estatismo, corporativismo y clientelismo.
- Plataformas objetivo: PC low-spec, Steam Deck (**build Windows x86_64 vía Proton**), Android (Ayn Thor 8 GB / Snapdragon 8 Gen 2 objetivo de pruebas), móvil y web más adelante.
- Motor: **Godot 4.8 stable** + núcleo/GDExtension **C++20**; GDScript para escenas/UI/pegamento; LLM local con `llama.cpp`/GGUF detrás de `NativeLLMBackend` (`LLMBackend`).
- Presupuesto de trabajo: pico ≤6 GB en 8 GB; el modelo local de voz/chat de 1–2B consume ~2 GB; `Qwen2.5-3B Q4` se descartó para tiempo real (3,28 GB, ~3 t/s, 58–83 s de carga). `Qwen3-1.7B Q4_K_M` es el modelo por defecto del laboratorio; `Qwen2.5-1.5B` alternativa rápida; `Qwen2.5-0.5B` fallback.
- Reglas de producto: offline-first, fallback determinista por reglas, el LLM nunca muta el estado directamente, todo pasa por validación del host; conservar lore/canon y documentación existente; no usar APIs de nube para QA visual (VLM local Legion-IA).

## 2. Decisión vigente: sin voz, diálogo clásico + ADC offline

- **El juego no usará STT ni TTS.** El spike de voz se cerró el 2026-12-25 por latencias altas, baja precisión de comprensión/síntesis, prosodia pobre (Piper davefx-medium y Kokoro-82M no entonan preguntas de forma fiable) y fragilidad de modelos 1–2B. Las herramientas `voice_lab`/`voice_spike` quedan **solo como evidencia/experimentación**, fuera del camino del juego. No reactivar voz sin decisión explícita del usuario.
- Los NPC hablan mediante **diálogos clásicos preconstruidos** en texto (nodos/opciones/condiciones/efectos, ES/EN, memoria y estado explícitos).
- El **Amo del Calabozo (ADC)** es director/guía offline: recibe un **ledger estructurado** de lo que hace el protagonista (acciones, interacciones, descubrimientos, flags, objetos, NPCs) y propone eventos, quests, ramas/opciones de diálogo y staging (mover objetos/NPCs). El host valida canon, IDs, conocimiento del NPC, efectos, presupuestos, duplicados y seguridad antes de aplicar.
- Documentos clave:
  - `games/retro_rpg/docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc.md` — decisión y motivaciones.
  - `games/retro_rpg/docs/decisions/propuesta_spike_dialogo_clasico_adc.md` — propuesta, quest «El acta fuera de sitio», contrato ADC y prueba de staging (con revisión 2).
  - `games/retro_rpg/docs/decisions/arquitectura_ia_simulacion.md`, `guardrails_conversacion_libre.md`, `estrategia_modelos_locales_voz.md`, `voz_dialogos_online_editor.md` — contexto histórico y arquitectura.
  - `games/retro_rpg/docs/ideas_to_evaluate/amo_del_calabozo_quests_generativas.md` — línea futura de quests generativas.

## 3. Qué existe ya y qué es solo spike

### App nativa PC

- Proyecto: `games/retro_rpg/godot-projects/real-politics/`.
- Exportador: `scripts/tools/phase6_pc_export.py` (preset `Windows Desktop`, feature `pc_app`, retira autoloads de desarrollo y restaura `project.godot`). Salida ignorada en `builds/windows/`; las builds versionadas se copian/manejan como `real-politics-vNN.exe`. Última build del spike de diálogo: `real-politics-v19.exe` (`105.923.432` bytes, 22:47).
- App PC: HUD de simulación, reloj/pausa/velocidad, necesidades, 12 NPCs del lore cargados (`export_lore_npcs.py` + `NpcLoreLoader`), turno de Marcelino con LLM local/reglas, DirectorAgent en HUD, guardado/carga.
- Evidencia histórica y límites: `docs/references/pc_native_app.md`, `docs/references/local_llm_phase5.md`, `dev/HANDOFF.md`.
- Pendiente crítico: probar en **Steam Deck real vía Proton** y **Ayn Thor/Android real** (no hay dispositivo ADB conectado; Android sigue en `ANDROID_DEVICE_PENDING`). La extensión Android actual no enlaza llama.cpp (solo `NativeCore`); el salto a LLM Android está pendiente.

### Spike de diálogo clásico + ADC (último trabajo, `8242e7a`)

- Archivos: `scripts/ai/dialogue_spike_engine.gd` (`DialogueSpikeEngine`), `scripts/dialogue_spike.gd`, `scenes/scn_dialogue_spike.tscn`, `tests/dialogue_spike_autotest.gd`, `scripts/tools/dialogue_spike_pc.py`.
- Abrir: `python scripts/tools/dialogue_spike_pc.py --play` (usa el `.exe` más reciente, o Godot con `--source`); autoplay QA: `python scripts/tools/dialogue_spike_pc.py --autoplay`.
- Quest demo no canónica **«El acta fuera de sitio»**: Marcelino (puerta), Nieves (Contratación), Roque (tasca); tres localizaciones navegables, flags, opciones claras, finales denunciar/negociar/publicar.
- UI: opciones numeradas con destino, ratón, teclas `1–9`, `↑↓`/`Enter`, `R`; panel de escena con lugar/NPCs/objetos; panel ADC (estado, observación, turnos, repeticiones, variantes, staging). Sin audio.
- ADC: `Thread.PRIORITY_LOW`; recibe ledger multi-NPC sin textos completos; reescribe etiquetas y respuestas de varios NPCs conservando intención e información (validación de similitud, contenido, longitudes, fórmulas de asistente); timeout/cancelación con fallback determinista; observación derivada del ledger.
- Staging probado: tras 5 intentos sin avance, el ADC mueve `factura_grava` al mostrador de Marcelino y traslada a Nieves a la puerta; aparece `careo_factura`; elegirlo activa `careo_abierto`, desbloquea `n_entregar_acta`, se obtiene `acta_recuperada` y se desbloquean finales.
- Evidencia: `DIALOGUE_SPIKE_AUTOTEST_OK npcs=3 quest=ok repeat=ok rewrites=ok staging=ok invalid=ok restart=ok` (sin LLM, en `run_tests`/CI); autoplay exportado `DIALOGUE_SPIKE_UI_OK options=8 turns=9 staging=true careo=true acta_recuperada=true final_unlocked=true adc_llm=true adc_observations=1 adc_variants=1 used_adc=false model=Qwen3-1.7B-Q4_K_M.gguf`; captura `builds/reviews/dialogue_spike_selftest.png`.
- Límites: sigue siendo un **spike aislado**; falta convertir su grafo/ledger/staging en sistema de datos reutilizable, integrarlo en la app PC y en el mundo real, persistir staging/opciones, y medir en hardware objetivo. El ADC LLM tarda ~10–20 s por análisis; el staged determinista garantiza que el test no dependa de él. El humor/tono debe seguir siendo claro y funcional, no ingenio críptico.

### 3D/Blender

- Pipeline oficial: `games/retro_rpg/docs/decisions/pipeline_3d_comfyui_blender_godot.md`. Regla: **ComfyUI/storyboard 2D antes de modelar; Blender procedural por piezas, pivotes correctos, 1 m = 1 unidad, base en el suelo; no esculpir anatomía/máquinas con LLM a ciegas.**
- Personajes: base riggeada KayKit (CC0), retargeting Godot con `SkeletonProfileHumanoid` + `BoneMap` (`assets/rigs/res_rig_kaykit_humanoid.tres`) y librería compartida `assets/animations/res_anim_humanoid_core.tres`; Marcelino procedural modelado desde storyboard (`msh_char_marcelino_lod00.glb`). Mixamo descartado por licencia/offline.
- Máquinas/vehículos: piezas separadas con pivotes (`body`, `wheel_*`, `beacon`), animación por código en Godot, sin keyframes en Blender.
- Assets existentes: `assets/models/msh_bldg_modular_townhall_lod00.glb`, `msh_prop_official_car_lod00.glb`, `msh_char_knight/mage/marcelino_lod00.glb`; manifiestos en `assets_src/pipeline3d/`.
- Herramientas: `scripts/tools/pipeline3d_regenerate.py` (`--background-blender`, `--verify-only`), `blender_pipeline3d_assets.py`, `comfyui_storyboard.py`, `vlm_review.py`/`visual_feedback.py`. Blender visible abierto (instancia `blender` pid 31428; comprobar `ui_sessions.py status`; no cerrar ventanas ajenas). VLM local Legion-IA para QA visual.
- **Image-to-3D local (línea abierta, pistas del usuario):** evaluar generar mallas desde una o varias imágenes 2D en la GPU de Legion y pasarlas a Blender MCP para importar, escalar, limpiar, componer y renderizar; el agente especializado debe investigar alternativas locales (Hunyuan3D, TRELLIS/TRELLIS 2, SF3D, Modly), requisitos de VRAM/licencia, texturizado PBR, remesh/auto-rigging y seguridad de MCP de terceros. No sustituye las reglas de piezas/pivotes ni el rig KayKit; las fuentes aportadas están en `docs/references/image_to_3d_local_legion.md`.
- **Pipeline game-ready (recomendaciones de Gemini aportadas por el usuario, para más adelante):** encadenar image-to-3D/PBR → retopología/UV/bake high→low/LODs/colisión → rigging → mecanismos; separar piezas antes de generar objetos con partes móviles; usar Blender MCP para reglas de motor, bake y QA (wireframe/UV/normales/poses extremas); en Godot la animación rígida sigue por código. Detalle y adaptación (sin Mixamo, sin `UCX_`, GLB) en `docs/references/image_to_3d_local_legion.md`; no está implementado.
- **Optimización Godot 4 y mecanismos (respuesta de Gemini, 2026-12-26):** objetivo declarado para el pipeline: Godot 4, **mid-poly caricaturizado**, escenarios europeos contemporáneos, Android + Steam Deck. Dos capas: (1) optimización de malla/texturas fuera del motor o en lote (`glTF-Transform` para dedup/prune/weld/Draco/Meshopt, InstaLOD comercial a evaluar, Blender `bpy`/MCP para retopología/UV packing/bake; extraer texturas en importación GLB, ETC2/ASTC en Android y S3TC/BPTC en escritorio/Steam Deck, mipmaps; probar KTX2/Basis real); (2) restricciones físicas y mecanismos en escenas/recursos canónicos de Godot (`.tscn` con `RigidBody3D`/`AnimatableBody3D`, `CollisionShape3D`, `Joint3D`; parámetros en `.tres`), no en el GLB; `-col`/`-convcol`/`-convcolonly` u OMI Physics para colisiones, joints calibrados en Godot y revisar Jolt. Kits modulares por tipología con atlases compartidos por distrito; decorado fusionado + LODs/occlusion, máquinas interactivas por piezas + joints; personajes con esqueleto limpio/BoneMap y LOD sin tocar rig. Detalle en `docs/references/image_to_3d_local_legion.md`; pendiente de validar y no cambia el canon visual low-poly sin decisión expresa.
- Pendiente: aprender/ampliar modelado de casas, vehículos, máquinas, alimentos, personajes y criaturas con piezas y LODs; ruta Image-to-3D local aún sin instalar/validar: evaluar en la **GPU de Legion** (RTX 5080 Laptop, 16 GB VRAM) Hunyuan3D/TRELLIS/TRELLIS 2/SF3D/Modly y el patrón imagen 2D → malla local → Blender MCP (importar/limpiar/retención) → GLB Godot; pistas y fuentes en `docs/references/image_to_3d_local_legion.md`; grabar refs/storyboards, licencias, pesos (no versionar) y revisiones VLM.

### Tests, estilo y coordinación

- `scripts/run_tests.ps1` / `.sh` y `.github/workflows/phase0.yml` (incluye `dialogue_spike_autotest.gd`); `python scripts/validate_style.py`; `powershell -File dev/scripts/verify_structure.ps1`.
- Regla del usuario: ejecutar solo las pruebas relacionadas con el cambio; no lanzar la suite completa salvo cambio transversal, publicación o petición expresa. Evitar análisis de calidad proactivo (Code Analyzer/PMD/ESLint) sin petición.
- Documentación: conservar bloques existentes; no borrar capturas/textos aportados por el usuario; actualizar docs con evidencia verificable; referencias nuevas en `docs/references/` + índice.
- Git: `git status/diff/log` permitido siempre; los cambios se publican con commit/push automático al cerrar el turno salvo indicación contraria. En paralelo, commits pequeños y rebase antes de push; no force-push.

## 4. Frentes paralelos recomendados (reclamar rutas antes de editar)

Usar `python scripts/tools/agent_coord.py status`, luego `start-agent --agent <id> --role "..."` y `claim --agent <id> --task <id> --title "..." --paths "..." --ttl 7200`. Si hay `CLAIM_CONFLICT`, no tocar esas rutas. Renovar con `progress`/`heartbeat`; cerrar con `release` + `stop-agent`.

| Hilo | Objetivo | Rutas principales | Evitar / coordinar |
|---|---|---|---|
| **A. Narrativa y quests** | Argumento principal, guiones, quests, relaciones, giros coherentes con canon; aplicar tono claro y funcional del spike | `games/retro_rpg/docs/plots_unconsolidated/**`, `docs/plots_consolidated/**`, `quests/**`, `characters/**`, `docs/decisions/convencion_npcs.md` | `world/history_timeline/**`, `world/characters/relaciones_dinamicas.md` y `templates/**` son compartidos: un solo dueño o propuesta en nota |
| **B. Blender/3D** | Investigar e implementar modelado procedural en Blender + ruta Image-to-3D local en GPU de Legion; producir casas, vehículos, máquinas, alimentos, esculturas, personajes y criaturas con QA | `assets_src/storyboards/**`, `assets_src/pipeline3d/**`, `assets/models/**`, `assets/textures/**`, `assets/rigs/**`, `scripts/tools/blender_pipeline3d_assets.py`, `blender_modeling_system.py`, `pipeline3d_regenerate.py`, `comfyui_storyboard.py`, `docs/references/blender_modeling_system.md`, `docs/references/image_to_3d_local_legion.md` | No editar scripts de gameplay/UI sin claim; reutilizar Blender visible y VLM; no meter binarios/pesos grandes ni mixes con licencia dudosa; no ocupar la GPU de Legion sin coordinar |
| **C. Engine/diálogo/ADC** | Convertir el spike en grafo de diálogo de datos + ledger/validador/staging persistentes e integrarlo en la app PC; contratos C++20 si aplica | `scripts/ai/dialogue_spike_engine.gd`, `scripts/dialogue_spike.gd`, `scenes/scn_dialogue_spike.tscn`, `tests/dialogue_spike_autotest.gd`, `scripts/phase2_scene.gd`, `scripts/ai/director_agent.gd`, `scripts/core/**`, `gdextension/**` | `project.godot`, `AGENTS.md`, `run_tests.*`, CI y `HANDOFF` son compartidos: reclamar explícitamente; no tocar el archivo de otro hilo |
| **D. QA/CI/tooling** | Convertir evidencia en regresiones: tests de diálogo/quest, validador de contenido, smoke de staging, estabilidad de tools y reporte | `tests/**` (coordinar con C), `scripts/tools/*`, `.github/workflows/**`, `scripts/run_tests.*`, `dev/scripts/**`, `dev/HANDOFF.md` | No editar tests de un hilo activo sin acuerdo; cambios de CI/runner requieren claim de rutas compartidas |

**Regla de oro para el paralelismo:** un archivo compartido tiene un solo dueño a la vez; las ideas de otro hilo se dejan como nota/propuesta en `agent_coord progress` o en un archivo propio, no se pisan. Para el mapa de relaciones, mejor un integrador que aplique cambios de varios hilos en commits separados.

## 5. Plan de arranque sugerido (primer turno de cada hilo)

### Hilo A — Narrativa

1. Leer `docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc.md`, `arquitectura_ia_simulacion.md`, `convencion_npcs.md`, `templates/template_quest.md`/`template_npc.md`, `docs/decisions/direccion_visual_perspectiva.md` y el estado actual de `plots_*`/`quests/`.
2. Producir una **biblia breve de arco**: premisa política, 3 actos, 5–8 personajes con deseo/miedo/autoengaño, 3 giros coherentes (sin trampas), y una quest conversacional por acto.
3. Para cada quest: objetivo, conflicto, pistas, opciones, flags, finales, relación con el canon, qué sabe cada NPC (conocimiento limitado), y variantes de tono claras (sin chistes que oculten información).
4. Entregar en archivos propios de `plots_unconsolidated/`/`quests/` con enlaces Obsidian; no tocar código ni `relaciones_dinamicas` sin coordinar al integrador.

### Hilo B — Blender/3D

1. Revisar `pipeline_3d_comfyui_blender_godot.md`, `dev/HANDOFF.md` (sección Blender), `assets_src/pipeline3d/blender_manifest.json`, `docs/references/image_to_3d_local_legion.md` y `ui_sessions.py status`.
2. Investigar en la web el sistema de modelado (procedural Blender + image-to-3D local con inferencia en la GPU de Legion): requisitos, licencias, VRAM y fuentes; documentar en `docs/references/blender_modeling_system.md` e índice.
3. Elegir un lote pequeño y verificable por fases: primero props sencillos, luego complejos, edificios modulares, esculturas, máquinas/vehículos y por último personajes. Generar storyboard/ref 2D en ComfyUI, modelar/generar la malla, limpiar por piezas en Blender (pivotes/base/nombres `GEO_*`, `MAT_*`), exportar GLB, añadir manifiesto y licencia.
4. Validar con captura visible + VLM local y un smoke/inspección estructural; actualizar manifiestos y referencia si procede. Reutilizar la ventana Blender existente; no cerrar la de otro hilo. La inferencia image-to-3D, si se prueba, corre en Legion; no dejar procesos GPU colgados ni bloquear ComfyUI/Ollama.

### Hilo C — Engine

1. Leer el spike `dialogue_spike_engine.gd` y `propuesta_spike_dialogo_clasico_adc.md`; diseñar el esquema de datos reutilizable (nodos/opciones/intents/requisitos/efectos, NPCs, localizaciones, objetos) y el contrato ADC (`rewrites`, `staging`, `dialogue_patch`).
2. Integrar el grafo/validación en la app PC y sustituir la quest demo por contenido real cuando A lo entregue; persistir flags/opciones/staging en guardado; mantener ADC en hilo de baja prioridad y fallback determinista.
3. Tests: mantener `dialogue_spike_autotest` verde y añadir pruebas de integración/guardado; no romper `run_tests`.

### Hilo D — QA/ideas

1. Revisar el estado de tests/CI y proponer una matriz mínima de regresiones del nuevo diálogo/ADC (sin tocar tests de C sin acuerdo).
2. Investigar ideas de otros proyectos en `docs/references/` y documentar solo lo adoptable: UX de aventuras clásicas/CRPG, estructura de quests, agentes directores, pipeline Blender/glTF, alternativas de MCP; sin añadir dependencias ni servicios sin autorización.

## 6. Deudas y bloqueos conocidos

- **Voz:** cerrada; no reintroducir STT/TTS ni “arreglar” el laboratorio de voz sin petición explícita. `voice_lab`, `voice_spike` y `voice_spike_pc.py` son archivo/experimentación.
- **Steam Deck / Ayn Thor:** sin medición real de rendimiento, memoria, guardado y flujo completo; `ANDROID_DEVICE_PENDING`; el APK actual no incluye llama.cpp. No dar por validado nada de eso.
- **ADC:** el spike demo todavía no genera quests nuevas ni nodos complejos; el staging es lógico de escena y limitado a entidades registradas. Hay que convertir el contrato en API de juego, validar conocimiento por NPC y presupuesto/cooldown y decidir cuándo se ejecuta (entre escenas, no durante la conversación).
- **Contenido:** la quest demo es no canónica; el lore oficial está en `games/retro_rpg/world/history_timeline/timeline_eventos.md` y los archivos de personajes. Cualquier trama nueva debe respetar el canon o documentar el cambio en `docs/decisions/`.
- **3D:** los assets son low-poly de prueba; falta pipeline de LODs/decimación, animaciones de gestos, criaturas y personajes originales; la ruta Image-to-3D no está instalada.
- **Infraestructura:** no hay un banco de evaluación narrativa ni editor de diálogos todavía; el siguiente salto de calidad es convertir el spike en datos + validador + UI de juego.

## 7. Comandos útiles

```text
python scripts/tools/agent_coord.py status
python scripts/tools/agent_coord.py start-agent --agent <id> --role "<rol>"
python scripts/tools/agent_coord.py claim --agent <id> --task <tarea> --title "<objetivo>" --paths "ruta1,carpeta/**" --ttl 7200
python scripts/tools/agent_coord.py progress --agent <id> --task <tarea> --note "..."
python scripts/tools/agent_coord.py release --agent <id> --task <tarea> --note "resultado/commit"
python scripts/tools/agent_coord.py stop-agent --agent <id>
python scripts/tools/ui_sessions.py status
python scripts/tools/dialogue_spike_pc.py --play
python scripts/tools/dialogue_spike_pc.py --autoplay
powershell -File scripts/run_tests.ps1
python scripts/validate_style.py
powershell -File dev/scripts/verify_structure.ps1
```

Lectura mínima obligatoria al abrir cada hilo: `AGENTS.md`, `README.md`, `dev/HANDOFF.md`, `dev/coordination.md`, este briefing y la decisión/documento del dominio que vaya a tocar.

## 8. Prompts listos para abrir hilos paralelos

Estado de partida al copiarlos: `main` limpio, último commit documental `b80aeab`, último código relevante `8242e7a`.

### 8.1 Coordinador

```text
Eres el coordinador de varios agentes que trabajan en paralelo en el repo `E:\Programa\AI\real-politics-rpg`.

Lee primero: `AGENTS.md`, `README.md`, `dev/HANDOFF.md`, `dev/coordination.md`, `dev/parallel_briefing.md`, `games/retro_rpg/docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc.md` y `games/retro_rpg/docs/decisions/propuesta_spike_dialogo_clasico_adc.md`.

Objetivo de tu hilo: mantener el reparto de trabajo entre agentes sin que se pisen, revisar integraciones y cerrar el estado al final.
- Ejecuta `python scripts/tools/agent_coord.py status` y `python scripts/tools/ui_sessions.py status`.
- Registra tu agente con `agent_coord.py start-agent --agent coordinator --role "Coordinador de frentes paralelos"`.
- Mantén una tabla de tareas activas: agente, tarea, rutas reclamadas, estado y commit.
- Reparte los frentes: (A) narrativa/quests/relaciones, (B) modelado procedural Blender, (C) engine/diálogo/ADC, (D) QA/investigación de referencias. No dupliques tareas.
- Si dos agentes reclaman rutas solapadas, no edites tú esas rutas: deja la resolución en `agent_coord.py progress` y pide al agente correspondiente que libere o se coordine.
- Revisa los commits que lleguen; integra solo cambios con evidencia (tests, manifiestos, capturas/VLM local cuando aplique) y actualiza `dev/HANDOFF.md`/`dev/parallel_briefing.md` solo con hechos verificados.
- No toques código de dominio salvo una integración pequeña y reclamada explícitamente. No cierres ni relances ventanas de otros hilos. No uses APIs de nube.
- Al terminar, libera tus tareas y deja un resumen con: estado por frente, commits, conflictos pendientes y próximos pasos.
```

### 8.2 Modelado Blender (frente principal)

```text
Eres el agente de modelado 3D/Blender de Real Politics. Trabaja de forma autónoma, investiga en la web y entrega un sistema real, no solo una propuesta.

CONTEXTO Y LECTURA OBLIGATORIA
- Repo: `E:\Programa\AI\real-politics-rpg`; Godot 4.8, Blender 5.3; briefing común en `dev/parallel_briefing.md`.
- Lee `AGENTS.md`, `dev/HANDOFF.md`, `dev/coordination.md`, `dev/parallel_briefing.md`, `games/retro_rpg/docs/decisions/pipeline_3d_comfyui_blender_godot.md`, `docs/references/godot_retargeting_3d_pipeline.md`, `docs/references/image_to_3d_local_legion.md`, `dev/mcp.md` y `.opencode/skills/blender-to-godot-glb/SKILL.md`.
- Ejecuta `python scripts/tools/agent_coord.py status`; regístrate como `blender-modeling` y reclama tus rutas (abajo). Si hay `CLAIM_CONFLICT`, no edites esas rutas.

MISIÓN
Investigar en la web y construir un **sistema de generación automática de assets 3D** para Real Politics que cubra dos rutas complementarias y lleve sus resultados hasta Godot:
A) **Modelado procedural/paramétrico en Blender** (`bpy`/Geometry Nodes/scripts reproducibles) a partir de storyboards/refs 2D de ComfyUI.
B) **Image-to-3D local** (una o varias imágenes 2D → malla texturizada PBR) ejecutado en la **GPU de Legion** (RTX 5080 Laptop, 16 GB VRAM), si la investigación lo hace viable, con importación, limpieza y composición en **Blender MCP**.
Trabaja por fases en este orden, sin saltarte ninguna: 1) objetos sencillos, 2) objetos complejos/ensamblajes, 3) edificios modulares, 4) esculturas/relieves/monumentos low-poly, 5) máquinas y vehículos por piezas, 6) personajes (lo último).

INVESTIGACIÓN PREVIA OBLIGATORIA (web real, sin nube para assets)
- Investiga con `websearch`/`webfetch` ambas rutas: Blender Python (`bpy`), Geometry Nodes, modificadores, asset libraries, add-ons y scripts de generación procedural; y pipelines image-to-3D (preprocesado/segmentación, vistas consistentes o latentes 3D, extracción de malla, texturizado PBR, remesh/watertight/auto-rigging, formatos GLB/OBJ, requisitos GPU/CUDA/VRAM).
- Referencias de partida del usuario en `docs/references/image_to_3d_local_legion.md`: Hunyuan3D, TRELLIS/TRELLIS 2, SF3D (pesos abiertos); Meshy/Tripo/Rodin solo como comparación comercial; Modly (escritorio open source local); docs de `sandraschi/blender-mcp` (`API.md`, `USAGE.md`, `PRD.md`); topic `image-to-3d` de GitHub y comparativas SupaVoxel/Hello 3D/ImageTo3DApp. Verifica cada URL, licencia, versión y requisito; no des por buena una afirmación sin comprobarla.
- Documenta hallazgos y decisiones en `docs/references/blender_modeling_system.md` (o amplía `godot_retargeting_3d_pipeline.md`), actualiza `docs/references/image_to_3d_local_legion.md` con lo verificado e indexa en `docs/references/README.md`.
- Decide y justifica cuándo usar cada ruta: procedural para piezas modulares/rígidas y control de pivotes; image-to-3D para formas complejas/orgánicas con limpieza posterior. Ninguna ruta permite saltarse piezas/pivotes de máquinas ni el rig KayKit de personajes. No “esculpir con un LLM” ni usar APIs de nube para assets del repo.
- Si investigas Image-to-3D local: comprueba que los modelos quepan y funcionen en la GPU de Legion; mide tiempo y pico de VRAM; no dejes procesos GPU colgados ni bloquees ComfyUI/Ollama del usuario. Puedes inspeccionar Legion en lectura y prototipar en entorno aislado; antes de instalar modelos/servicios pesados o cambiar su configuración, coordina y pide confirmación. Los pesos grandes no se versionan.

REGLAS DEL PROYECTO
- Referencia 2D antes de modelar: genera storyboards/orthographic reference sheets con ComfyUI local de Legion-IA (`scripts/tools/comfyui_storyboard.py`; no APIs de nube) y guárdalos en `games/retro_rpg/assets_src/storyboards/sb_<dominio>_<tema>_v<NN>.png` con manifiesto.
- Image-to-3D local: separa **generación de malla** (inferencia en Legion) de **edición/escena** (Blender MCP); exporta a un staging local, revisa malla/UV/PBR, aplica escala/pivote/limpieza/reducción y solo entonces integra en `assets/models/`. Verifica mapas albedo/rugosidad/metalicidad/normales y que el auto-rigging (si se usa) sea compatible con KayKit o se descarte. Audita permisos, sandboxing y límites de cualquier MCP/script de terceros antes de conectarlo; no ejecutes scripts no revisados.
- **Game-ready (recomendaciones Gemini en `image_to_3d_local_legion.md`, a evaluar):** no integrar mallas crudas. Toda malla pasa por presupuesto medido, retopología/Decimate preservando silueta, UVs sin solape, bake Normal/AO high→low cuando aporte, LOD0/LOD1/LOD2 y colisión simple (`-col`/`-colonly` en Godot; no `UCX_`). Para objetos móviles, generar/separar piezas por pieza y poner pivotes en el eje de giro; constraints/drivers de Blender solo para autoría/preview, la animación definitiva va por GDScript. QA con capturas de wireframe, UVs, normales y poses extremas, además del render final. Los límites de triángulos/texturas se fijan tras medir, no a ciegas.
- **Optimización Android + Steam Deck y mecanismos Godot (respuesta Gemini, a evaluar):** el cuello de botella es draw calls + memoria de texturas, no solo triángulos. Optimizar en lote con `glTF-Transform` (dedup/prune/weld/Draco/Meshopt si Godot lo soporta), evaluar InstaLOD (comercial) y usar Blender `bpy`/MCP para mid-poly, quads limpios en zonas de deformación, UV packing/atlas compartido por familia de edificios y bake. En Godot, extraer texturas del GLB (`Extract Textures`), compresión GPU ETC2/ASTC en Android y S3TC/BPTC en escritorio/Steam Deck, mipmaps activos; medir KTX2/Basis en nuestra versión. Los mecanismos físicos no viven en el GLB: colisiones con `-col`/`-convcol`/`-convcolonly` u OMI Physics, y joints/parámetros en escenas `.tscn` (prefab/variant con `RigidBody3D`/`AnimatableBody3D`/`Joint3D`) + `Resource` `.tres` reutilizable; revisar Jolt antes de asumir equivalencias. Decorado/fachadas: malla fusionada + LODs/occlusion; máquinas interactivas: piezas separadas + pivotes + joints. Personajes: esqueleto limpio/BoneMap y LOD sin tocar el rig base. Estilo objetivo indicado por el usuario para el pipeline: mid-poly caricaturizado, escenarios europeos contemporáneos; no cambiar el canon visual sin decisión expresa.
- 1 m = 1 unidad, Z-up en Blender, pivote en la base/suelo, origen correcto, escala aplicada, nombres `GEO_*`/`MAT_*`, low-poly estilizado, sin geometría negativa ni partes sueltas sin nombre.
- Edificios/props: piezas modulares y reutilizables; UVs limpias y materiales simples/PBR o atlas; base en el suelo.
- Máquinas/vehículos: piezas separadas con pivotes correctos (`body`, `wheel_fl/fr/rl/rr`, `beacon`, etc.); SIN armature ni keyframes para máquinas; animación por código GDScript en Godot.
- Personajes: reutiliza el rig humanoid KayKit (`assets/rigs/res_rig_kaykit_humanoid.tres`, `SkeletonProfileHumanoid`/`BoneMap`) y la librería compartida (`assets/animations/res_anim_humanoid_core.tres`) y el retargeting existente; nada de Mixamo ni rigs propietarios. No generes anatomía con LLM a ciegas; usa referencias 2D y modelado procedural/low-poly controlado.
- Reutiliza y amplía `scripts/tools/blender_pipeline3d_assets.py` y `scripts/tools/pipeline3d_regenerate.py`; no dupliques el pipeline con otro nombre. Crea un módulo/CLI reutilizable (`scripts/tools/blender_modeling_system.py` o similar) con fases, semilla determinista, salida GLB y manifiesto SHA-256.
- Usa la ventana visible de Blender existente (`ui_sessions.py status`; MCP `localhost:9876`); no cierres ni relances ventanas ajenas. Genera también un modo headless reutilizable para CI.
- QA visual: renderiza capturas en `builds/reviews/`, revísalas con el VLM local de Legion-IA (`scripts/tools/vlm_review.py`, preset adecuado) y compara contra la referencia del storyboard; no valides solo con una captura estática si hay animación.

RUTAS A RECLAMAR
`scripts/tools/blender_modeling_system.py,scripts/tools/image_to_3d*,scripts/tools/blender_pipeline3d_assets.py,scripts/tools/pipeline3d_regenerate.py,scripts/tools/comfyui_storyboard.py,games/retro_rpg/assets_src/pipeline3d/**,games/retro_rpg/assets_src/storyboards/**,games/retro_rpg/godot-projects/real-politics/assets/models/**,games/retro_rpg/godot-projects/real-politics/assets/textures/**,games/retro_rpg/godot-projects/real-politics/assets/rigs/**,games/retro_rpg/godot-projects/real-politics/assets/animations/**,games/retro_rpg/godot-projects/real-politics/scripts/pipeline3d_smoke.gd,games/retro_rpg/godot-projects/real-politics/scenes/scn_pipeline3d_smoke.tscn,games/retro_rpg/godot-projects/real-politics/tests/pipeline3d_setup.gd,games/retro_rpg/godot-projects/real-politics/tests/marcelino_setup.gd,docs/references/blender_modeling_system.md,docs/references/image_to_3d_local_legion.md,docs/references/godot_retargeting_3d_pipeline.md,docs/references/README.md`
Si necesitas tocar `run_tests.*`, CI, `project.godot` o `AGENTS.md`, reclámalos explícitamente; si están ocupados, deja la propuesta en tu nota de progreso.

ENTREGABLES POR FASE (no pases a la siguiente sin cerrar la anterior)
- **Fase 0 — Investigación y arquitectura:** informe con enfoques evaluados (procedural, image-to-3D y cadena game-ready: retopología, UV/bake, LODs, colisión, optimización de texturas/draw calls para Android+Steam Deck, mecanismos con `.tscn`/`.tres`), fuentes verificadas, licencias, decisión, estructura del generador, comandos, catálogo de referencias y prueba de concepto mínima en Legion si la ruta image-to-3D es viable (o motivo de descarte).
- **Fase 1 — Objetos sencillos:** lote de props pequeños (cajas, botellas, vasos, faroles, carteles, herramientas) desde referencias ComfyUI; GLBs, manifiesto, captura + VLM; incluye al menos una prueba comparativa image-to-3D si la ruta está operativa.
- **Fase 2 — Objetos complejos:** muebles, puestos de mercado, conjuntos de escritorio/tasca; varias piezas/materiales y pivotes.
- **Fase 3 — Edificios:** kit modular (muros, ventanas, puertas, tejados, planta) + edificio de prueba; base al suelo, UV atlas compartido por familia tipológica y draw calls medidos.
- **Fase 4 — Esculturas/relieves/monumentos:** 2–3 piezas low/mid-poly caricaturizadas con referencia 2D y revisión visual.
- **Fase 5 — Máquinas/vehículos:** 2–3 máquinas o vehículos con piezas móviles separadas y pivotes en ejes reales; sin keyframes. Animar por código GDScript o, si se prueba física real, prototipo de escena `.tscn` con `Joint3D` y parámetros en `.tres` (sin meter cinemática en el GLB; coordinar con el hilo de engine).
- **Fase 6 — Personajes:** 2–3 personajes low/mid-poly caricaturizados (incluido uno con rig KayKit/retargeting compartido); validar esqueleto, pivote en pies y clips compartidos; LOD sin tocar el rig base.
Cada fase: actualizar manifiestos, documentación, smoke/validación, captura/VLM local, `agent_coord.py progress --note`, commit y push. Si un bloqueo impide una fase, documenta el bloqueo y continúa con lo que sí puedas cerrar, sin fingir resultados.

CRITERIO DE CIERRE
- Existe un comando reproducible que regenera o verifica los assets por fase y produce `PIPELINE3D_SMOKE_OK` (o el smoke equivalente) sin red.
- Evidencia de GLB válidos, manifiestos con hashes/licencias, capturas revisadas y commits claros.
- Informe final: sistema construido, fases completadas, assets y comandos, enlaces a docs, límites reales y siguientes pasos.
```

### 8.3 Narrativa, quests y relaciones

```text
Eres el agente de diseño narrativo de Real Politics. Trabaja en paralelo con el resto de hilos sin tocar código.

Lee `AGENTS.md`, `dev/HANDOFF.md`, `dev/coordination.md`, `dev/parallel_briefing.md`, `games/retro_rpg/docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc.md`, `games/retro_rpg/docs/decisions/arquitectura_ia_simulacion.md`, `convencion_npcs.md`, `docs/decisions/guardrails_conversacion_libre.md`, las plantillas de `templates/` y el canon de `world/history_timeline/timeline_eventos.md`. Ejecuta `agent_coord.py status`, regístrate como `narrative-design` y reclama tus rutas.

Objetivo: diseñar un argumento principal coherente y entretenido, guiones conversacionales clásicos, quests encadenadas y relaciones entre personajes, con giros de guion justificados por lo que cada NPC sabe y desea. El tono debe ser claro y funcional, no críptico: el jugador entiende qué ha descubierto y qué opción nueva se abre; el humor, si aparece, es seco y situacional.

Entrega:
1. Biblia breve del arco: premisa política, 3 actos, conflicto, 3 giros, 5–8 personajes con deseo/miedo/autoengaño/anhelo y qué ocultan.
2. Tres quests conversacionales por capítulos, cada una con objetivo, conflicto, pistas, condiciones, flags, efectos, opciones del jugador, respuestas de NPC, conocimiento limitado por personaje, finales alternativos y consecuencias en relaciones.
3. Mapa de relaciones y cómo evoluciona; vínculo especial/evento clave y secretos con consecuencias mecánicas.
4. Todo en archivos propios dentro de `plots_unconsolidated/`, `plots_consolidated/` o `quests/` siguiendo plantillas; enlaces Obsidian. No editar `world/history_timeline/**`, `world/characters/relaciones_dinamicas.md` ni templates sin reclamarlos explícitamente; si necesitas un cambio de canon, propónlo y documéntalo.
5. Valida coherencia contra lore y canon; no uses nombres/datos inventados fuera del repositorio; no toques código ni assets. Usa commits pequeños y deja `progress` con archivos tocados y pendientes.
```

### 8.4 Engine, diálogo y ADC

```text
Eres el agente de engine/diálogo/ADC de Real Politics.

Lee `AGENTS.md`, `dev/HANDOFF.md`, `dev/coordination.md`, `dev/parallel_briefing.md`, `games/retro_rpg/docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc.md`, `propuesta_spike_dialogo_clasico_adc.md`, `arquitectura_ia_simulacion.md`, `dev/cpp.md` y el código del spike (`scripts/ai/dialogue_spike_engine.gd`, `scripts/dialogue_spike.gd`, `scripts/ai/director_agent.gd`, `scripts/ai/native_llm_backend.gd`, `scripts/phase2_scene.gd`, `tests/dialogue_spike_autotest.gd`). Ejecuta `agent_coord.py status`, regístrate como `engine-dialogue` y reclama rutas.

Objetivo: convertir el spike de diálogo clásico + ADC en un sistema reutilizable integrado en la app PC y en el núcleo del juego, sin volver a voz. Sin STT/TTS. Offline-first, LLM local opcional, determinismo y validación del host.

Tareas:
1. Diseñar el esquema de datos del grafo de diálogo (nodos/opciones/intents/condiciones/efectos/knowledge_scope) y el esquema del ledger multi-NPC; implementarlo en GDScript/C++20 reutilizable.
2. Integrar el motor de diálogo clásico y el ADC asíncrono (`Thread.PRIORITY_LOW`): rewrites de ambos lados, validación de intención/contenido/similitud, staging de objetos/NPCs, cooldown/presupuesto, cancelación y fallback determinista. Persistir flags/opciones/staging en guardado; nunca mutar estado directamente desde el LLM.
3. Sustituir la quest demo por contenido real cuando el hilo de narrativa lo entregue, manteniendo `dialogue_spike_autotest` verde y añadiendo tests de integración/guardado.
4. No tocar Blender/assets ni narrativa sin coordinar; rutas compartidas (`project.godot`, `run_tests.*`, CI, `AGENTS.md`, `HANDOFF.md`) requieren claim explícito. Pruebas solo relacionadas con el cambio; no suite completa salvo transversal/publicación.
5. Evidencia: tests, smoke PC, autoplay visible si cambia UI, commits y resumen con límites.
```

### 8.5 QA, investigación e ideas

```text
Eres el agente de QA/investigación de Real Politics. Trabaja sin pisar código de otros hilos.

Lee `dev/parallel_briefing.md`, `dev/HANDOFF.md`, `AGENTS.md`, `docs/references/README.md`, `docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc.md` y `propuesta_spike_dialogo_clasico_adc.md`. Ejecuta `agent_coord.py status`, regístrate como `qa-research` y reclama tus rutas.

Objetivo: investigar ideas de otros proyectos que mejoren el juego y convertir la evidencia en regresiones útiles, sin añadir dependencias ni servicios sin autorización.
- Investiga en la web (documentando fuentes y licencias en `docs/references/**` + índice) sobre: UX de aventuras clásicas y CRPG, sistemas de diálogo/quests, agentes directores, modelado procedural/Asset Libraries, pipelines Blender/glTF, alternativas de MCP y herramientas de validación.
- Propón y, si reclamas las rutas, implementa checks de bajo riesgo: validador de grafo de diálogo/quests, comprobación de enlaces/documentación, matriz de regresiones, smoke de staging/ADC sin LLM, verificación de manifiestos/licencias.
- No edites `tests/dialogue_spike_autotest.gd`, `scripts/run_tests.*`, `.github/workflows/**` ni tests de engine sin coordinar con su dueño; si están ocupados, deja la propuesta en `agent_coord.py progress` o en un archivo propio.
- No uses APIs de nube para QA: VLM/ComfyUI locales de Legion-IA. No cierres ventanas ajenas ni lances instancias duplicadas.
- Entrega informe con hallazgos aplicables, descartes justificados, checks añadidos, resultados y próximos pasos; commits pequeños y `progress`.
```
