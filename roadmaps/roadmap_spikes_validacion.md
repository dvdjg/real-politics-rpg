---
id: "roadmap_spikes_validacion"
title: "Roadmap — spikes de validación técnica antes del MVP (PC + Ayn Thor 8 GB)"
status: "draft"
fecha_referencia: "2026-12"
---

# Roadmap — spikes de validación técnica antes del MVP

## Objetivo y reglas

Antes de construir el pueblo MVP de 8 lugares se validan por separado las piezas críticas con **7 spikes desechables**, cada uno con un criterio de éxito binario y reproducible con un script. No se pasa al siguiente hasta que el anterior sea reproducible.

- **Tiempo real** confirmado (con pausa/velocidad ajustable si se decide), preparado para futura expansión online autoritativa.
- **Dispositivo objetivo principal**: Ayn Thor con **8 GB de RAM** (Android, arm64); se reserva ~1 GB para el sistema → **7 GB para todo el juego**. Steam Deck se valida con la **versión Windows x86_64 vía Proton** (Vulkan + CPU/AVX2); el build Linux nativo es opcional y no bloqueante (decisión 2026-12-24).
- **Presupuesto de trabajo propuesto**: pico de proceso del juego ≤ **6 GB**, con margen de seguridad ≥1 GB; avisos/eviction al acercarse a 6,5 GB. Se medirá en los spikes 4–6 con el logger JSONL y se ajustará con datos reales.
- PC low-spec/Steam Deck siguen siendo el foco de desarrollo diario; Android/Ayn Thor se mantiene compilando y se valida en dispositivo real.
- Web/WASM queda pospuesto como producto, pero el spike de Fase 3 se conserva para no arrastrar deuda técnica.

### Reparto orientativo de los 7 GB (a validar con medidas)

| Componente | Presupuesto orientativo | Notas |
|---|---|---|
| Motor Godot + escena + UI + audio + assets activos | 1,5–2,0 GB | Renderer Mobile; assets bajo demanda; medir pico real |
| LLM local (GGUF Q4/Q5, 0.5B–1.5B) | 1,5–2,5 GB | Cargar solo durante decisiones/diálogos; modelo y contextos acotados |
| STT `whisper.cpp` (base/small q5_1) | 0,3–0,6 GB | Push-to-talk; cargar bajo demanda y liberar tras transcribir |
| TTS Piper / Kokoro opcional | 0,2–0,5 GB | Voces por demanda; Kokoro solo en gama alta/PC si cabe |
| Margen de seguridad / picos temporales | ≥1,0 GB | Evitar OOM kill de Android; medir RSS real, no estimaciones |

## Fases

### Fase 0 — Repo, C++20, trazas y tests (en curso; base local completada)

- Estructura adaptada al repo existente: GDExtension en `games/retro_rpg/godot-projects/real-politics/gdextension/`, proyecto Godot en el mismo árbol, scripts raíz en `scripts/`, tests Godot en `tests/`, tests C++ en `gdextension/tests/` (doctest 2.4.11), CI en `.github/workflows/phase0.yml`.
- Logger C++20 `JsonlLogger` + wrapper `NativeLogger`: salida JSONL con `timestamp`, `level`, `subsystem`, `event_id`, `frame_ms`, `ram_mb`, `message`; escribe en `user://logs/...` o ruta absoluta; usable sin Godot en tests.
- Script único de tests: `scripts/run_tests.ps1` y `scripts/run_tests.sh` (tests C++ + smoke Godot que llama a C++20 y verifica la traza).
- Workflow GitHub Actions `phase0.yml`: tests C++ en Ubuntu, build de GDExtension Linux y smoke Godot/C++ (descarga Godot 4.8 Linux); verificado en remoto (run `51545837807`, ambos jobs en success).
- Cloudflare: Worker `real-politics-online` desplegado con `/api/health`, `/api/server-info`, `/api/ws` (Durable Object mínimo) y `/downloads/*` redirigido a GitHub Releases; assets grandes en GitHub Releases/Pages. Ver `dev/cloudflare.md`.
- **Criterio de éxito**: push ejecuta tests en verde y Godot headless llama a C++20 y escribe una traza JSONL. Local: `TESTS_OK` y `PHASE0_SMOKE_OK`; CI remoto verde (run `51545837807`).

### Fase 1 — Pipeline Blender → Godot + ComfyUI (2D) — completada

- Blender 5.3.1 (`scripts/tools/blender_phase1_assets.py`): 3 primitivas estilizadas (edificio, árbol, peón) con pivote en la base, escala 1 m = 1 unidad, materiales PBR simples, export `.glb` + `.blend` (`assets_src/blender/blend_phase1_assets.blend`).
- ComfyUI Legion-IA (`scripts/tools/comfyui_phase1_assets.py`, plantilla local FLUX.2 Klein): icono, retrato de NPC y textura tileable redimensionados a 256×256 en `assets/textures/`, con manifiesto de trazabilidad.
- Escena isométrica mínima (`scenes/scn_town_phase1_smoke.tscn`): carga los 3 `.glb`, aplica icono/retrato en UI y mueve el peón con click/tap-to-move; cámara perspectiva FOV 32° con ligera perspectiva.
- **Criterio de éxito**: `python scripts/tools/phase1_regenerate.py` regenera desde Blender/ComfyUI, reimporta Godot sin errores y ejecuta el smoke con bounding boxes/nodos (`PHASE1_SMOKE_OK`); captura visible en `builds/phase1_smoke.png`. Herramientas documentadas en `docs/tools/README.md`.

### Mini-reto pipeline 3D (Fase 1 ampliada) — completado

- Un comando `python scripts/tools/pipeline3d_regenerate.py` (CI con `--background-blender`) descarga/verifica KayKit Adventurers (CC0, commit/SHA256 fijados), ejecuta Blender procedural y Godot.
- Entregables: edificio modular 100 % script (34 piezas, un solo atlas/material, base en y=0), coche oficial con 13 piezas separadas (`wheel_*`, `beacon`, `body`) animado por código sin keyframes de Blender, y Knight/Mage con retargeting `SkeletonProfileHumanoid` + `BoneMap` compartiendo `idle/walk/talk` (`shared` AnimationLibrary).
- Evidencia: `PIPELINE3D_SMOKE_OK building_parts=34 atlas_materials=1 car_parts=13 wheels=4 wheels_spin=true beacon_spin=true humans=2 shared_clips=idle,walk,talk retarget=GeneralSkeleton` y `MARCELINO_SHOWCASE_OK bones=19 clips=idle,walk,talk model=Marcelino`; Marcelino procedural inspirado en el storyboard ComfyUI integrado como NPC de Fase 2; documentado en `games/retro_rpg/docs/decisions/pipeline_3d_comfyui_blender_godot.md` y `docs/references/godot_retargeting_3d_pipeline.md`.

### Fase 2 — Mini-juego de humo («Un NPC, una puerta, un dato») — completada

- Escena `scenes/scn_town_phase2_smoke.tscn` + `scripts/phase2_scene.gd`: mover al jugador, acercarse al NPC Marcelino, abrir menú, pulsar «Pedir un favor» (regla C++20 `NativeSocialRule`/`SocialRule`), desbloquear dato y puerta, guardar/cargar estado JSON (`user://saves/phase2_state.json`) y emitir telemetría JSONL (`scene_loaded`, `interaction`, `save`, `load`, `fps`, `telemetry` con `load_ms`, FPS medio y `ram_mb`).
- Criterio de éxito verificado: `--scene res://scenes/scn_town_phase2_smoke.tscn -- --autotest` headless → `PHASE2_SMOKE_OK favor=1 interactions=1 data=true door=true`; tests C++ 6 casos/65 asserts; `scripts/run_tests.ps1` → `TESTS_OK`.

### Fase 3 — Web/WASM y Cloudflare — completada (2026-12-24)

- Emscripten SDK 6.0.12 en `E:\Programa\tools\emsdk` (coincide con las plantillas oficiales `web_dlink_nothreads_*` de Godot 4.8; no se recompiló Godot). GDExtension web `platform=web target=template_release arch=wasm32 threads=no` → side module de 164 KB enlazado en `.gdextension` como `web.release.wasm32`.
- `scripts/tools/phase3_web_regenerate.py`: compila extensión (o `--skip-ext`), retira temporalmente autoloads de desarrollo y `[editor_plugins]` de `project.godot` (el plugin MCP reinyecta `MCPRuntime`, que falla en Web por `EditorPlugin`), exporta preset Web con `extensions_support=true`, `thread_support=false`, `exclude_filter="addons/*,scripts/dev/*"`, y restaura el proyecto en `finally`.
- Cloudflare Workers Assets limita 25 MiB/archivo: `index.side.wasm` (36 MB) se divide en 3 partes de 12 MiB y el Worker las concatena en streaming en `/play/index.side.wasm`; `/play/` y el wasm llevan COOP/COEP/CORP. `deploy/cloudflare/build.mjs` copia `builds/web` + landing; `npm run deploy` publicado.
- Criterio verificado en remoto `/play/` con `agent-browser` visible (sesión `phase3remote`): 0 errores de consola; `index.side.wasm` 36.021.148 bytes y extensión nativa 167.234 bytes servidos 200; clic en suelo → acercarse a Marcelino → Hablar → Pedir favor (regla C++) → `Favor: 1`, `Dato: revelado`, `Puerta: abierta`. Capturas en `builds/reviews/web_remote_*.png`; detalle en `docs/references/web_wasm_cloudflare.md`.

### Fase 4 — Pipeline Android remoto (Ayn Thor, dispositivo real) — preparada, pendiente dispositivo

- 2026-12-24: `SConstruct`/`.gdextension` corrigen prefijo `lib` obligatorio en `.so` Android; GDExtension debug arm64 recompilada (NDK r29, 182 KB) y APK debug Gradle de 78 MB con `libreal_politics_native...so` + `assets.sparsepck` en `builds/android/` (`ANDROID_BUILD_OK`, `notes en docs/references/android_pipeline.md`).
- `scripts/tools/phase4_android_pipeline.py`: compila extensión, exporta APK, verifica contenido y con ADB instala/lanza/recoge logcat + PSS + JSONL; sin dispositivo imprime `ANDROID_DEVICE_PENDING` (`adb devices -l` vacío).
- **Criterio de éxito completo pendiente**: conectar/emparejar Ayn Thor por ADB, ejecutar `--skip-build --device <serial>` y obtener `ANDROID_PIPELINE_OK` con FPS/RAM/PSS y pico ≤6 GB.

### Fase 5 — Spike aislado de LLM local — PC completado, Android pendiente

- Modelo Qwen2.5-0.5B-Instruct Q4_K_M (Apache-2.0, SHA-256 y commit fijados en `games/retro_rpg/assets_src/models/phase5_llm_manifest.json`; GGUF ignorado en `builds/models/`).
- `scripts/tools/phase5_llm_spike.py` descarga/verifica el GGUF, ejecuta 10 llamadas con `NativeLlamaBackend` y valida la respuesta con `NativeDecisionContract` (C++20, lista blanca/ tipos/ rangos) y gramática GBNF opcional; mide tokens/s, RSS y libera el modelo.
- Evidencia PC (Windows CPU, 4 hilos): `PHASE5_SPIKE_OK ... calls=10 valid=10 fallbacks=0 tokens_per_s=21.13 peak_rss_mb=670.0 unloaded=true`; sin gramática: `valid=3 fallbacks=7 tokens_per_s=69.43` (fallback determinista); `PHASE5_CONTRACT_SMOKE_OK` en `run_tests`/CI. Detalle en `docs/references/local_llm_phase5.md`.
- **Criterio de éxito Android pendiente**: compilar/enlazar llama.cpp arm64 y repetir las 10 llamadas en Ayn Thor sin OOM, con pico PSS ≤6 GB y fallback determinista si el contrato falla.

### Fase 6 — Spike aislado de voz (`whisper.cpp` + Piper) — spike PC inicial completado (2026-12-24)

- STT push-to-talk 3–5 s en español con `whisper.cpp` (`base-q5_1`/`small-q5_1`); TTS Piper con frase corta.
- Medir pico de RAM del ciclo STT → liberar/pausar → LLM → TTS en el mismo Android; decidir qué se carga/descarga bajo demanda.
- **Avance PC (2026-12-24)**: escena de banco de pruebas `scn_voice_spike.tscn` con la trama no canónica «El expediente de la fuente vacía», Whisper.cpp v1.9.6 + Piper 1.9.2 + voz CC0, guardrails/LLM/inspector y lanzador Windows (`scripts/tools/voice_spike_pc.py`); `VOICE_SPIKE_RULES_OK checks=4102`, `VOICE_SPIKE_LLM_OK llm_used=3/3`, bucle TTS→STT y `VOICE_SPIKE_UI_OK` con `tts=Piper` y LLM real; `VOICE_SELFTEST_OK` sobre el `.exe` exportado. Falta probar el micrófono físico, medir pico de RAM del ciclo completo y validar en Steam Deck vía Proton/Android. Ampliado el 2026-12-25 con el laboratorio de voces (`docs/references/voice_lab.md`): fichas completas, contextos de quest, Amo, modelo directo y turnos autónomos; `VOICE_LAB_AUTOTEST_OK` y autoplay de la build exportada `real-politics-v17.exe`; Qwen3-1.7B con ChatML multiturno e historial estructurado, TTS Piper directo y STT `small-q5_1` + `-sns` verificados, con pipeline de selftest de caché limpia y salida silenciada.
- **Cierre (2026-12-25)**: el spike de voz se da por concluido sin llevar STT/TTS al juego. Las pruebas mostraron latencias altas, baja precisión de STT, prosodia pobre en Piper/Kokoro y respuestas frágiles con LLM de 1–2B; el juego usará **diálogos clásicos preconstruidos** y el LLM local se reserva para el **ADC como director/guía offline** con propuestas validadas. Ver `games/retro_rpg/docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc.md`; las herramientas de voz quedan archivadas como experimentación.
- **Criterio de éxito (histórico, ya no aplica al MVP)**: pregunta por voz en español en el mini-juego y respuesta hablada del LLM sin colgar la app y dentro del presupuesto de 7 GB.

### Fase 7 — MVP del pueblo de 8 lugares

- Sustituir las 3 primitivas por los 8 lugares: ayuntamiento, juzgado, comisaría, banco/empresa, mercado, barrio residencial, sede de partido/sindicato/ONG y bar/plaza de rumores.
- Conectar memoria subjetiva/tablas en C++20 al contrato JSON validado en Fase 5; reutilizar pipeline de trazas/tests/Android/Cloudflare.
- **Criterio de éxito**: partida real-time en el pueblo MVP sin errores, con presupuesto de rendimiento medido y tests verdes.

## Estado actual (2026-12-24)

- Fase 0: logger JSONL, wrapper Godot, tests C++ (3 tests/30 asserts), smoke Godot/C++ y scripts `run_tests` funcionando en local y en GitHub Actions (run `51545837807`, ambos jobs verdes); Cloudflare Worker desplegado y verificado (`/api/health` 200, redirección de descargas 302). Pendiente: probar WebSocket en producción si se amplía el hub.
- Fase 1: completada; tools en `scripts/tools/`, assets GLB/PNG en `assets/`, escena de humo `scn_town_phase1_smoke.tscn` validada en local (`PHASE1_OK`); referencias locales en `docs/references/legion_ia/`.
- Fase 2: completada; regla C++20 `SocialRule`/`NativeSocialRule`, escena `scn_town_phase2_smoke.tscn`, guardado JSON y trazas JSONL con FPS/RAM (`PHASE2_SMOKE_OK`, 6 tests C++/65 asserts); sesiones UI persistentes y trazas activas con `scripts/tools/ui_sessions.py` (`TRACE_OK`).
- Pipeline de feedback añadido (2026-12-24): `vlm_review.py`/`visual_feedback.py` (VLM local Legion-IA), `player_simulate.py` + `PlayerInputSimulator` (eventos sintéticos; bug real de clics bloqueados por UI corregido), `comfyui_storyboard.py` (storyboard `sb_town_marcelino_estados_v01.png`), poda de logs >24 h y documentación en `feedback_visual_expresividad_y_simulacion_jugador.md`.
- Mini-reto 3D completado: `pipeline3d_regenerate.py` (Blender procedural + retargeting Godot 4.8 + smoke `PIPELINE3D_SMOKE_OK`); decisión en `games/retro_rpg/docs/decisions/pipeline_3d_comfyui_blender_godot.md`; ruta Image-to-3D local pendiente de instalar/validar.
- Fase 3: completada (Web/WASM + Cloudflare `/play/`); Fase 4: APK Gradle+GDExtension reconstruido con Marcelino y script listo, pendiente de dispositivo ADB (Ayn Thor); Fase 5: spike PC completado (Qwen2.5-0.5B Q4, 10/10 JSON válido con gramática, 0,67 GB RSS, 21 t/s), Android pendiente de llama.cpp arm64/dispositivo; Fases 6–7 no iniciadas.
- App nativa PC inicial separada de los spikes (2026-12-24): preset Windows Desktop + `phase6_pc_export.py`, `.exe` release verificado (`PC_APP_SMOKE_OK ... backend=llm action=wait llm_loaded=true async_tested=true lore_npcs=12 director_actions=1` y `PHASE2_SMOKE_OK`), HUD con tick/pausa/velocidad, turno de Marcelino con LLM local asíncrono/cancelable, guardado de simulación, 12 NPCs del lore Markdown y Amo del Calabozo con fallback determinista; ver `docs/references/pc_native_app.md`. Steam Deck: objetivo de ejecución es el `.exe` Windows vía Proton (no Linux nativo obligatorio). Pendiente: Amo con LLM/contrato propio, NPCs del lore en el turno/selector, prueba en Steam Deck real y benchmark de latencia.
