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
- Pendiente: aprender/ampliar modelado de casas, vehículos, máquinas, alimentos, personajes y criaturas con piezas y LODs; ruta Image-to-3D local (Hunyuan3D/TripoSR/InstantMesh) aún sin instalar; grabar refs/storyboards, licencias y revisiones VLM.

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
| **B. Blender/3D** | Aprender y producir casas, vehículos, máquinas, alimentos, personajes y criaturas con pipeline y QA | `assets_src/storyboards/**`, `assets_src/pipeline3d/**`, `assets/models/**`, `assets/textures/**`, `assets/rigs/**`, `scripts/tools/blender_pipeline3d_assets.py`, `pipeline3d_regenerate.py`, `comfyui_storyboard.py` | No editar scripts de gameplay/UI sin claim; reutilizar Blender visible y VLM; no meter binarios grandes ni mixes con licencia dudosa |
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

1. Revisar `pipeline_3d_comfyui_blender_godot.md`, `dev/HANDOFF.md` (sección Blender), `assets_src/pipeline3d/blender_manifest.json` y `ui_sessions.py status`.
2. Elegir un lote pequeño y verificable: una casa modular nueva, un vehículo/máquina, un alimento/prop y una criatura/personaje; generar storyboard/ref 2D en ComfyUI, modelar por piezas en Blender (pivotes/base/nombres `GEO_*`, `MAT_*`), exportar GLB, añadir manifiesto y licencia.
3. Validar con captura visible + VLM local y un smoke/inspección estructural; actualizar manifiestos y referencia si procede. Reutilizar la ventana Blender existente; no cerrar la de otro hilo.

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
