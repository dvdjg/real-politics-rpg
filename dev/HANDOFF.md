---
id: "dev_handoff"
title: "Handoff — estado actual y arranque en otro hilo/entorno"
status: "reference"
---

# Handoff — estado actual y arranque en otro hilo/entorno

## Lectura mínima al retomar

Leer en este orden: `AGENTS.md`, `README.md`, este `dev/HANDOFF.md`, `dev/cpp.md`, `dev/mcp.md`, `dev/godot.md`, `dev/android.md`, y los roadmaps `roadmaps/roadmap_general.md` y `roadmaps/roadmap_motor_ia_local_android_steamdeck.md`. Para el diseño de simulación, `games/retro_rpg/docs/decisions/arquitectura_ia_simulacion.md` y `games/retro_rpg/docs/roadmaps/roadmap_mvp_simulacion_ia.md`.

## Estado en una frase (2026-12-24)

Foco actual: **versión PC** (Windows/Linux low-spec y Steam Deck) manteniendo compilación/export Android preparados; núcleo nativo en **C++20** vía GDExtension; `llama.cpp` compilado en Windows y enlazado al wrapper C++/GDExtension detrás de `LLMBackend`; MCP de Godot, Godot AI y Blender configurados y verificados por handshake; dos skills locales creadas. Dirección visual confirmada (2026-12-24): **isométrico/pseudo-3D** con edificios, exteriores e interiores, fácil de manejar en táctil Android, iluminación tradicional **sin cel-shading** y figuras graciosas ligeramente infantilizadas; decisiones abiertas en `games/retro_rpg/docs/decisions/direccion_visual_perspectiva.md`. Utility LAN `\\LEGION\Legion-IA` (ComfyUI/Ollama) documentada y verificada en `dev/legion_ia.md`. Pendiente principal: Fase 5 Android (llama.cpp arm64 + dispositivo Ayn Thor), cerrar el pipeline de simulación/mundo y reiniciar las apps para activar addons/MCP en la interfaz.

## Qué funciona y evidencia

### Godot y exportación

- Proyecto: `games/retro_rpg/godot-projects/real-politics/`; Godot `4.8.stable.official.6b1d9928d` en `E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe`.
- Renderer Mobile; override web `gl_compatibility`; `import_etc2_astc=true`; escena principal `scenes/main.tscn`.
- Smoke test headless (verificado):
  `GODOT_SMOKE_OK action=talk backend=rule_based memories=1 prompt_chars=2037 director_acted=true director_actions=0 native=native-cpp-ok · windows · backends=vulkan, cpu llama=enlazado=true · modelo_cargado=false native_adapter=true`.
- Exports de humo realizados anteriormente: Web release (`builds/web/`) y Android debug (`builds/android/real-politics-debug.apk`, ~78 MB, firmado debug, `com.realpolitics.rpg`); están ignorados por Git. Web verificado en navegador visible y desplegado en el Worker privado; el APK no se ha ejecutado en dispositivo real (sin ADB/Ayn Thor).

### C++20 y GDExtension

- Toolchain: Visual Studio Community 2026 `18.6.11806.211`, MSVC `14.51.36231` (cl `19.51.36243`), CMake `3.31.4`, SCons `4.10.1`, Ninja `1.13.2`, Python `3.13.1`.
- Estándar fijado a **C++20** en `gdextension/SConstruct` (elimina `/std:c++17` de godot-cpp y aplica `/std:c++20` en MSVC, `-std=c++20` en Clang/GCC) y comprobado con `static_assert` en `gdextension/src/native_core.cpp`. MSVC 14.51 no acepta `/std:c++23` (warning D9002); `/std:c++latest` da `_MSVC_LANG=202400`.
- Submódulos: `gdextension/deps/godot-cpp` 10.0.1-stable (`7d69bf2`, API 4.8) y `gdextension/deps/llama.cpp` (`bbc3aab`, 1.2.0-dev/ggml 1.3.0). `git submodule update --init --recursive` tras clonar.
- Clases nativas: `NativeCore` (`ping`, plataforma, backends candidatos), `NativeDecisionContract` (`validate_decision` C++20), `NativeLogger`, `NativeSocialRule` y `NativeLlamaBackend` (`is_compiled`, `is_model_loaded`, `get_backend_info`, `load_model`, `unload_model`, `generate` con gramática GBNF opcional, `get_model_path`, `get_context_size`, `get_last_error`, `get_last_stats`).
- Adaptador GDScript: `scripts/ai/native_llm_backend.gd` (`NativeLLMBackend extends LLMBackend`), instancia `NativeLlamaBackend`, convierte prompt Dictionary a JSON, valida la respuesta con `NativeDecisionContract` (lista blanca de `allowed_actions`) y expone `request_decision`/`request_director_actions`; `configure` acepta hilos y `get_last_stats` devuelve tokens/ms. Sin modelo devuelve `ok=false` y el ciclo cae a reglas.
- llama.cpp Windows compilado en `_build/llama-windows/` como librerías estáticas (`llama.lib`, `ggml.lib`, `ggml-cpu.lib`, `ggml-base.lib`) con **runtime `/MT`** (`CMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded`) para coincidir con godot-cpp (`use_static_cpp`). Script reproducible: `gdextension/scripts/build_llama_windows.ps1`.
- Extensión Windows debug (~5,9 MB) y release (~5,5 MB) enlazadas con llama.cpp; debug carga en Godot (`NativeLlamaBackend` registrado). Android debug `arm64` `.so` (~133 KB) compilada con NDK r29 y C++20; en Android `NativeLlamaBackend` se excluye temporalmente (SConstruct filtra el `.cpp` fuera de Windows), por lo que solo está `NativeCore`.
- **Fase 5 PC (2026-12-24)**: descargado y verificado Qwen2.5-0.5B-Instruct Q4_K_M en `builds/models/` (469 MB, SHA-256 fijado en `games/retro_rpg/assets_src/models/phase5_llm_manifest.json`; licencia Apache-2.0 versionada). `python scripts/tools/phase5_llm_spike.py` → `PHASE5_SPIKE_OK ... calls=10 valid=10 fallbacks=0 tokens_per_s=21.13 peak_rss_mb=670.0 unloaded=true`; con `--no-grammar` → `valid=3 fallbacks=7 tokens_per_s=69.43`. Añadido `tests/phase5_contract_smoke.gd` a `run_tests`/CI. Detalle y límites en `docs/references/local_llm_phase5.md`. Android sigue pendiente (llama.cpp arm64 sin compilar ni enlazar; sin dispositivo ADB).

### MCP

- Configuración del proyecto: `opencode.json` (esquema v2 `mcp.servers`) con:
  - `godot`: `npx -y @keeveeg/godot-mcp@1.1.0-a`, `cwd` al proyecto Godot, timeout 60 s; addon `addons/godot_mcp` v1.1.0; 386 herramientas verificadas.
  - `godot-ai`: `uvx.exe --link-mode copy --from godot-ai==4.6.2 godot-ai attach --port 8642 --ws-port 9500`, `protocol: legacy`; addon `addons/godot_ai` v4.6.2; 47 herramientas verificadas.
  - `blender`: `uvx.exe --from mcp-for-blender==2.7.0 mcp-for-blender`, `BLENDER_HOST=localhost`, `BLENDER_PORT=9876`; 14 herramientas verificadas; addon Blender `blender_mcp.py` instalado y habilitado en preferencias de usuario.
- `opencode mcp list` mostró los tres conectados; handshake MCP directo validó los recuentos de herramientas. Detalle en `dev/mcp.md`.
- **Pendiente al retomar**: reiniciar OpenCode para que esta sesión cargue las herramientas MCP; reiniciar Godot y Blender porque estaban abiertos antes de instalar los addons (el servidor MCP conecta, pero las herramientas de escena necesitan el plugin cargado). No se cerraron ventanas del usuario.

### Skills locales

- `.opencode/skills/npc-memory-contract/SKILL.md`: contrato JSON de agente/director, límites, mutaciones, fallback, fuentes de verdad, flujo de cambio y checklist.
- `.opencode/skills/blender-to-godot-glb/SKILL.md`: convención propuesta (`COL_*`, `MAT_*`, `GEO_*`, 1 m = 1 unidad, Z-up a glTF +Y Up), materiales PBR, export GLB/GLTF, validación en Godot, seguridad de `execute_blender_code`.
- OpenCode carga skills de `.opencode/skills/<name>/SKILL.md` por descripción; si se añaden más, reiniciar o recargar según corresponda.
- Revisión de `arjun988/blender-skills` (94 skills, MIT, 9.2k estrellas): **no instalar el pack completo**. Candidatos seleccionados para revisar/evaluar más adelante: `godot-export`, `export-pipeline`, `materials`, `asset-optimization` (y `lod-pipeline`/`scene-assembly` si el mapa lo necesita). Dependen de ejecutar Python en BlenderMCP y presuponen el addon/servidor activo; copiar solo si se necesita y revisando licencia/telemetría.
- `hybridindie/godot-mcp` (208 herramientas, 3 skills) es una alternativa real a evaluar frente a nuestros dos MCP de Godot; no instalar un tercero sin comparar duplicidades/conflictos. `markshenouda/opencode-blender` es muy inmaduro (2 estrellas, 1 commit) y usa el servidor oficial de Blender Lab en puerto 9191; no mezclar con `mcp-for-blender`.

## Legion-IA: utility LAN de imágenes/vídeo 2D

- Recurso documentado tras leer `\\LEGION\Legion-IA` (2026-12-24): ComfyUI `http://legion:8000` / `http://192.168.1.136:8000` y Ollama `http://legion:11434`; guía completa en `dev/legion_ia.md` y en `\\LEGION\Legion-IA\24-acceso-ia-lan.md`.
- Verificado en vivo: HTTP 200 en `/system_stats` (ComfyUI 0.42.0, RTX 5080 Laptop 16 GB VRAM) y cola vacía. Se puede usar para imágenes 2D de prueba (conceptos, sprites provisionales, retratos, UI) cuando se necesite, sin exponer la API fuera de la LAN ni asumir que hay autenticación.
- No se ha generado ninguna imagen para el juego todavía.

## Guía de estilo y contratos (2026-12-24)

- Documentación: `docs/style/CODE_STYLE.md`, `docs/style/ASSET_NAMING.md`, `docs/style/DOC_CONTRACTS.md`. La estructura real manda: no crear `src_cpp/` ni `godot_project/` en la raíz; usar `gdextension/`, `godot-projects/real-politics/`, `games/retro_rpg/assets_src/` y `scripts/`.
- Validación: `python scripts/validate_style.py` comprueba contratos de clase en `scripts/**/*.gd` y `gdextension/src/*.h`, nombres de assets y artefactos binarios/modelos prohibidos. Hook local `.githooks/pre-commit`; activar con `git config core.hooksPath .githooks` (ya configurado localmente).
- Contratos de clase aplicados a todos los `class_name` actuales y a `NativeCore`, `NativeLogger`, `NativeLlamaBackend` y `JsonlLogger`. Los métodos públicos nuevos de frontera deben llevar el bloque de contrato de `DOC_CONTRACTS.md`; el validador actual comprueba contratos de clase y nombres, no todos los métodos.
- CI: `phase0.yml` ejecutará `validate_style.py` antes de los tests.

## Fase 1 completada — pipeline Blender → Godot + ComfyUI (2026-12-24)

- Assets 3D low-poly generados y versionados: `msh_bldg_placeholder_lod00.glb`, `msh_prop_tree_lod00.glb`, `msh_char_pawn_lod00.glb` en `games/retro_rpg/godot-projects/real-politics/assets/models/`; fuente `games/retro_rpg/assets_src/blender/blend_phase1_assets.blend`.
- Assets 2D generados con ComfyUI (Legion-IA, FLUX.2 Klein 4B, 256×256): `tex_ui_icon_town_256.png`, `tex_ui_portrait_npc_256.png`, `tex_town_ground_tile_256.png` en `assets/textures/`; manifiesto `games/retro_rpg/assets_src/comfyui/phase1_manifest.json`.
- Escena mínima isométrica (`scenes/scn_town_phase1_smoke.tscn` + `scripts/phase1_scene.gd`): cámara perspectiva FOV 32° con ligera perspectiva, 3 modelos GLB, textura de suelo, UI con icono y retrato, tap/click-to-move del peón.
- Tools reutilizables en `scripts/tools/`: `blender_phase1_assets.py`, `comfyui_phase1_assets.py`, orquestador `phase1_regenerate.py`; documentadas en `docs/tools/README.md`. Comando único probado: `python scripts/tools/phase1_regenerate.py` → `PHASE1_OK`.
- Evidencia: `PHASE1_SMOKE_OK models=3 textures=3`; captura visible `builds/phase1_smoke.png`; import Godot sin errores; validación visual con `qwen3-vl` en Legion y revisión de la captura.
- Referencias locales: `docs/references/legion_ia/` (guía API, plantilla FLUX.2 Klein e índice de workflows) indexadas en `docs/references/README.md`.
- Fase 2 completada (regla C++20, escena mini-juego, guardado JSON y telemetría JSONL); ver bloque siguiente. Próximo: Fase 3 (web) o Fase 4 cuando el usuario configure Android; ver `roadmaps/roadmap_spikes_validacion.md`.

## Marcelino modelado desde ComfyUI (2026-12-24)

- `scripts/tools/blender_pipeline3d_assets.py::build_marcelino` modela en procedural un Marcelino low-poly inspirado en `sb_town_marcelino_estados_v01.png` y `tex_ui_portrait_npc_256.png`: gorra azul con placa dorada, ojos grandes, bigote, mejillas, traje/camisa/corbata/botones, 19 huesos KayKit compatibles y skinning rígido. GLB `assets/models/msh_char_marcelino_lod00.glb` (~443 KB, 17 materiales PBR).
- `tests/marcelino_setup.gd` filtra `idle/walk/talk` al rig de Marcelino y genera `assets/animations/res_anim_humanoid_core.tres`; import Godot con `retarget/bone_map` (mismo BoneMap KayKit). Fase 2 usa ya a Marcelino como `NPC_Marcelino` y reproduce `shared/idle`; jugador sigue con peón provisional.
- Showcase: `scenes/scn_marcelino_showcase.tscn` → `MARCELINO_SHOWCASE_OK bones=19 clips=idle,walk,talk model=Marcelino`; captura `builds/reviews/marcelino_model_v1.png` y `marcelino_compare_sheet.png`. Añadido a `run_tests`/CI; pipeline3d completo verificado (`PIPELINE3D_OK`, ~26 s) y Fase 2/player sim siguen verdes. Comparativa VLM con storyboard pendiente por ocupación de Ollama; no usada como evidencia.
- Rebuild posterior (mismo 2026-12-24): Web reexportada y desplegada al Worker privado (`--skip-ext`; PCK remoto con SHA-256 igual al local; recarga visible sin errores, Marcelino visible en `/play/`); APK Android reconstruido con Marcelino (`ANDROID_BUILD_OK bytes=81274858`, corriendo SCons desde `gdextension/`).

## Aplicación nativa PC (2026-12-24)

- Preset `Windows Desktop` en `export_presets.cfg` (`custom_features="pc_app"`, x86_64, release, PCK incrustado) y tool `scripts/tools/phase6_pc_export.py`: retira temporalmente autoloads de desarrollo, compila/enlaza GDExtension release con llama.cpp y verifica el `.exe` exportado. Salida ignorada: `builds/windows/real-politics.exe` (~105,6 MB).
- `phase2_scene.gd` en modo PC (`OS.has_feature("pc_app")`, `RP_PC_MODE=1` o `--pc-autotest`) muestra HUD de simulación: reloj con pausa/velocidad (`x1/x4/x12`), necesidades que decaen, estado del LLM local, botón `Turno de Marcelino` y diálogo. El turno usa `AgentDecisionCycle` + `NativeLLMBackend` (ChatML Qwen2.5 + gramática GBNF dinámica) y `NativeDecisionContract`; sin modelo o con fallo cae a reglas.
- Evidencia: `PHASE6_PC_OK PC_APP_SMOKE_OK sim_minute=600 backend=llm action=wait llm_loaded=true async_tested=true` desde el `.exe` exportado (105.750.216 bytes; también `PHASE2_SMOKE_OK`), `PC_APP_ASYNC_OK` al cancelar un turno, capturas `builds/reviews/pc_native_exported.png` y `pc_native_app_v2.png`; `PC_APP_SMOKE_OK` añadido a `run_tests`/CI (en CI sin modelo → backend de reglas). El turno LLM corre en `Thread` y se cancela con flag atómico en llama.cpp; el Amo del Calabozo está integrado en el HUD con pulso de hilo estancado, LLM local con ChatML+GBNF y fallback determinista (`director_backend=llm`, 1 acción, máximo 2; falta contrato C++20 y async del Amo); `save_game` guarda reloj/necesidades/emociones/recuerdos/relación y el HUD tiene `Guardar`/`Cargar`. `export_lore_npcs.py` + `NpcLoreLoader` cargan 12 NPCs del lore Markdown (`NPC_LORE_LOADER_OK count=12 memories=12 relations=11`; bundle `profiles.json` en el PCK con parser Markdown de fallback) y el HUD muestra `Lore: 12 NPCs · 12 recuerdos`; `PC_APP_SMOKE_OK ... lore_npcs=12 director_actions=1 director_backend=llm`. El exportador PC también vacía `[editor_plugins]` temporalmente (el plugin MCP reinyectaba `MCPRuntime` al exportar). Detalle y límites en `docs/references/pc_native_app.md`.
- Steam Deck (decisión 2026-12-24): se valida ejecutando la **versión Windows x86_64 con Proton**, no hace falta build Linux nativo obligatorio; pendiente probarla en Steam Deck física (Proton/Vulkan, modelo en `user://models` o `RP_LLM_MODEL`) y medir latencia/RAM.
- Pendiente PC: usar los 12 NPCs del lore en la simulación/selector, contrato C++20/async para el Amo, timeouts duros, guardrails de conversación libre y benchmark de latencia percibida.

## Spike de voz PC — «El expediente de la fuente vacía» (2026-12-24)

- `docs/references/voice_spike_pc.md`: trama de prueba no canónica con Marcelino, Nieves y Roque; 3 finales; guardrails deterministas (meta/insulto/injection/seguridad/off-topic), LLM local para color en turnos no-hito y fallback.
- Implementación: `scripts/ai/voice_spike_core.gd`, `scripts/voice_spike.gd`, `scenes/scn_voice_spike.tscn`; `real-politics.exe -- --voice-spike` (también desde fuente) y `scripts/tools/voice_spike_pc.py --install-voice|--selftest|--play`.
- Voz local instalada en `builds/voice/` (ignorado): Whisper.cpp v1.9.6 + `ggml-base-q5_1.bin` (MIT), Piper 1.9.2 en wheel + voz `es_ES-davefx-medium` (CC0); Qwen2.5-0.5B Q4 reutilizado.
- Evidencia: `VOICE_SPIKE_RULES_OK checks=4102` (incluye fuzz determinista), `VOICE_SPIKE_LLM_OK llm_used=3/3`, bucle Piper→WAV→Whisper, `VOICE_SPIKE_UI_OK turns=5 ending=denuncia llm=true llm_called=1 llm_used=1 tts=Piper` (captura `builds/reviews/voice_spike_ui_v2.png`), y `VOICE_SELFTEST_OK` con `runner=exe`. Falta prueba manual con micrófono físico y medir la latencia/RAM en Steam Deck vía Proton.
- Postmortem de voz (2026-12-24): los fallos vinieron de pruebas que no reproducían el uso real (WAV sintético/autoplay con métodos internos), suposiciones de Godot sin documentar (`enable_input`, reconstruir bus/stream al cambiar micrófono), corrutina bloqueante desde señales y `.exe`/`project.godot` viejos; ya están las correcciones, `--selftest` incluye prueba de hardware `switch_capture` y `ptt_flow`, y `voice_spike_pc.md` tiene el postmortem/checklist.
- Modelo de voz grande (2026-12-25): `Qwen3-1.7B-Q4_K_M` (1.107 GB, Apache-2.0) elegido por memoria/calidad; pico sonda 2.058 MB, carga 1,6 s (outlier 46 s bajo carga), /no_think, ctx 1024, 64 tokens, 8 hilos. Qwen2.5-3B Q4 descartado (3.277 MB, ~3 t/s, carga 83 s); 0.5B queda fallback. Manifiesto/licencia en `assets_src/models/voice_llm_manifest.json` y `Qwen3-1.7B-GGUF.LICENSE`. Build `real-politics-v10.exe` (`105.779.800` bytes); selftest LLM 3/3, UI `llm_used=3/5`, KV reuse y `Piper-cache` verificado.
- Optimización CPU/TTS voz (2026-12-25): CPU 7735HS sin AVX512 (build AVX2/REPACK; Vulkan sin SDK, no usado). Implementada caché de prefijo KV en `NativeLlamaBackend` (`reused_prompt_tokens`; poda con `llama_memory_seq_rm` y decodifica sufijo) y pista en mensaje de usuario: 430→reused 355, 3014→2014 ms; 426→reused 398, 1499 ms. Caché WAV TTS Piper por sha256 texto+voz (`user://voice_spike/tts_cache`, `Piper-cache`). Build `real-politics-v9.exe` (`105.777.144` bytes); selftest verde.
- Híbrido de voz (2026-12-25): `VoiceSpikeCore` procesa cada turno normal con LLM (acción de etapa + diálogo final); `preview_response()` genera en copia una respuesta provisional por reglas sin mutar estado, se muestra/habla por SAPI y luego se sustituye por la final del LLM (Piper). La propuesta provisional se pasa como pista al prompt; echo/pregunta casi calcada se rechaza (`echo_rejected`); fallback a reglas solo si el LLM falla. Build `real-politics-v8.exe` (`105.776.680` bytes); autoplay `llm_called=5 llm_used=2`, LLM tests 2/3; limitaciones de calidad/latencia del 0.5B documentadas.
- Latencia/eco de voz (2026-12-25): LLM color desactivado por defecto en la UI de voz (opt-in); peticiones de paso («¿Me deja pasar?», «déjame pasar») son hito determinista de Marcelino; respuestas LLM iguales/contenidas en el texto del jugador se rechazan (`echo_rejected`). Whisper vuelve a `base-q5_1` con `-t 8` y prompt ES (~1,2–1,5 s frente a 4–5 s de small); small queda opcional. Build `real-politics-v7.exe` (`105.775.464` bytes); selftest OK, audio loop «Por favor vengo a auditar…» STT 1239 ms. El TTS Piper sigue tardando 1,5–6 s variables en generarse.
- STT UI vacío corregido (2026-12-25): `OS.execute` en Windows devolvía un único blob con logs+transcripción y el filtro descartaba todo por empezar por `whisper_init...`; ahora se usa `-otxt -of` y se lee el `.txt` (fallback divide la salida). WAV real del usuario `input_4.wav` → `Hola, ¿qué tal?` en `real-politics-v5.exe` (`105.774.632` bytes); modo `RP_VOICE_STT_FILE_TEST`; `VOICE_SELFTEST_OK` (v5, skip-hardware) y flujo saludo determinista.
- WASAPI/auto-fallback (2026-12-25): `sched_reserve` es log normal de llama.cpp; `WASAPI: init_input_device error` es endpoint de entrada no inicializable. Reducido a una activación por cambio; si no hay señal en ~0,9 s se cambia automáticamente a `Predeterminado del sistema` conservando la grabación y se registra como `microphone_fallback`. Prompt inicial ES para Whisper. Build última `real-politics-v4.exe` (`105.773.464` bytes); selftest completo verde (`switch_capture default_before=39 switched_peak=50 default_after=41`).
- Ajustes tras prueba de usuario «hola» (2026-12-25): los WAV mostraban STT correcto (`Hola.`), pero el turno pasaba por LLM (~2,5 s) y respondía seco; los saludos ahora son deterministas e inmediatos (`skip_llm`), `[Música]`/ruido se normaliza a vacío, y cada sesión escribe `user://voice_spike/sessions/session_*.jsonl` con STT crudo, traza LLM y TTS. Nueva build `real-politics-v2.exe` (`105.772.424` bytes); `voice_spike_pc.py` elige el `real-politics*.exe` más reciente; selftest completo con hardware y LLM verde. El usuario tiene abierta una ventana vieja (no se cierra desde aquí): debe cerrarla y ejecutar `voice_spike_pc.py --play`.
- PTT y UI de voz (2026-12-24): corregido el bloqueo de botones (trabajos STT/LLM/TTS en hilo y controles restaurados; `Enter`/`Enviar` mismo camino), añadido `[audio] driver/enable_input=true` en `project.godot` (causa del silencio en `AudioEffectRecord`), medidor de `Nivel` con `AudioEffectCapture` y etiqueta `● REC`; `VOICE_SPIKE_PTT_TEST_OK ... peak=79..190 nonzero=115196..125780` y `VOICE_SPIKE_PTT_FLOW_OK busy=false editable=true`; STT por defecto a `ggml-small-q5_1.bin` (comparativa mejor que base; precisión variable: transcribió «vengo a auditar» en una pasada y «vengo a habitar» en otra). Ambos selectores de audio aplicaron y restauraron Default (`mic_switched=true speakers_switched=true`). El `.exe` normal se reexportó ya (`105.769.672` bytes, 00:42); el usuario tenía abierta una ventana `real-politics-fixed.exe` antigua (pid ajeno, no se cierra): hay que cerrarla y relanzar con `voice_spike_pc.py --play`, que elige el ejecutable más reciente. Cambiar de micrófono ahora desmonta y reconstruye bus/efectos/stream; `VOICE_SPIKE_SWITCH_CAPTURE_OK` 3/3 en dev y en el `.exe` (`default_before=55 switched_peak=57 default_after=48`).
- Selección de dispositivos (2026-12-24): la escena de voz muestra menús de `Micrófono` y `Altavoces` (4/4 dispositivos detectados; salida cambia y se restaura; entrada no reflejó el cambio en `AudioServer.get_input_device()` en esta prueba, pendiente driver/mic real) y guarda preferencias en `user://voice_spike/audio_devices.cfg`; regla permanente para la app definitiva en Ajustes → Audio con predeterminados del sistema.
- Límites: el micrófono físico no se automatiza; la UI y el TTS/STT se probaron con autoplay y WAV sintético; la calidad del 0.5B es limitada y los hitos de trama son deterministas.

## Laboratorio de voces — fichas completas, quests, Amo y autonomía (2026-12-25)

- `docs/references/voice_lab.md`: ampliación del spike con fichas psicológicas ricas y visibles para Marcelino, Nieves y Roque, ficha propia del Amo del Calabozo, chat del modelo directo y contextos/estados independientes. El prompt compacto incluye todas las secciones; el panel derecho muestra la ficha extensa. Todo el contenido es ficción de prueba no canónica.
- Implementación: `scripts/ai/voice_lab_profiles.gd`, `scripts/ai/voice_lab_engine.gd`, `scripts/voice_lab.gd`, `scenes/scn_voice_lab.tscn`, `tests/voice_lab_autotest.gd`; `phase2_scene.gd` abre el laboratorio con `--voice-spike` y conserva el banco antiguo con `--voice-spike-legacy`. `voice_spike_pc.py --play` abre el laboratorio; `--selftest --use-exe` prueba el banco antiguo en el ejecutable más reciente.
- Chat libre con respuesta provisional solo en pantalla (voz SAPI provisional desactivada por defecto) y final del LLM por Piper/caché; turno autónomo del LLM con salida JSON (`move/inspect/talk/wait/think`, o líneas `clave: valor` como fallback) que actualiza estado y memoria de sesión. `NativeLLMBackend.chat_free` limpia bloques de razonamiento, etiquetas y `/no_think` ecoado; `parse_special=true`, parada por EOG/EOT, caché de prefijo KV, sampler top_k 20/top_p 0.80/penalización 1.12 y prompts con instrucciones + ejemplos de voz.
- Modelo por defecto del laboratorio (2026-12-25): Qwen2.5-1.5B-Instruct Q4_K_M (1.117.320.736 bytes, SHA-256 `6a1a2eb6…e434e9407e`, Apache-2.0; manifiesto `voice_lab_manifest.json` y licencia `Qwen2.5-1.5B-Instruct-GGUF.LICENSE`); alternativas Qwen3-1.7B y Qwen2.5-0.5B vía `RP_VOICE_MODEL`. Qwen2.5 da respuestas más naturales y ~4–6 s el primer turno/~1–2 s después (prompt ~825 tokens, KV reutilizada).
- Evidencia: `VOICE_LAB_AUTOTEST_OK profiles=5 contexts=5 dossier_sections=ok prompt=ok autonomous_move=ok` (dev, `run_tests`/CI); autoplay en dev y en `builds/windows/real-politics-v14.exe` (`105.852.096` bytes): `VOICE_LAB_UI_OK contexts=5 turns=4 llm=true autonomous=true location=Puerta del ayuntamiento activity=Vigilar la puerta y ordenar el archivo`; captura `builds/reviews/voice_lab_exported.png`. En sonda, «Buenos días, como te llamas.» → «Buenos días, soy Marcelino. ¿Cómo puedo ayudarte hoy?»; en sesión exportada, «¿Me deja pasar?» → «¡Por supuesto! Pase por favor.» y el Amo/directo responden en español coherente. La build exportada v14 usó Qwen2.5-1.5B sin variables de modelo y generó WAV Piper reales (`tts_verified=3`).
- TTS final y voces superpuestas (corregido 2026-12-25): el usuario oía el provisional SAPI pero no la respuesta del LLM porque `_tts_worker` lanzaba Piper con `cmd.exe` + tubería y creaba WAV de 44 bytes (cabecera sin muestras); el autoplay solo comprobaba `exit_code` y existencia y reutilizaba cachés vacías. Ahora ambos bancos llaman directamente a `piper.exe --model ... --input_file ... --output_file ...`, fijan `PYTHONPATH`, rechazan/regeneran WAV vacíos, detienen cualquier audio antes de PTT/otro turno/cambio de contexto y el autoplay silencia la salida (`RP_VOICE_MUTE=1`). Verificado con WAV reales (`107–496 KB`) y selftest del banco antiguo (`200–510 KB`).
- STT (2026-12-25): el laboratorio usa Whisper `small-q5_1` por defecto con `-t 8 -l es -sns` y prompt ES; `base-q5_1` queda como opción rápida con `RP_WHISPER_MODEL`. En WAV reales small corrigió «acto→acta», «programar en Python» y puntuación (~3 s frente a ~1 s de base). El PTT detiene el TTS y limpia el buffer de captura para no transcribir voces sintetizadas.
- Pipeline anti-regresión (2026-12-25): `voice_spike_pc.py --selftest --use-exe --skip-hardware` crea una caché TTS temporal limpia, silencia la salida, valida WAV >44 bytes y exige `lab_ui=True`, `tts_files=3`, `tts_verified=3` y modelo por defecto Qwen2.5; el bucle de audio usa `small` + `-sns`. Evita repetir el fallo de turnos anteriores: antes solo se miraban códigos de salida y eventos.
- Reflexión de estrategia de modelos (tamaño, from-scratch, fine-tuning QLoRA, niveles y sacrificios): `games/retro_rpg/docs/decisions/estrategia_modelos_locales_voz.md`.
- Límites: Qwen2.5-1.5B aún puede ser demasiado permisivo (Marcelino dejó pasar a la primera), filtrar hechos que su personaje callaría o contradecir su ficha; Qwen3-1.7B alternativo tarda ~8–17 s. El turno autónomo no valida acciones/ubicaciones contra el juego y la memoria solo dura la sesión. Falta medir RSS del lab a contexto 3072 y probar en Ayn Thor/Steam Deck reales.

## Fase 4 preparada — Android Gradle + GDExtension (2026-12-24)

- `SConstruct` y `.gdextension` usan `libreal_politics_native.android.template_debug.arm64.so` (Godot 4.8 rechaza `.so` sin prefijo `lib`); extensión Android debug arm64 recompilada con NDK 29.0.14206865 (182 KB) tras añadir `NativeSocialRule`/`SocialRule`/`NativeLogger`.
- Preset Android con `gradle_build/use_gradle_build=true`; plantilla instalada localmente (`android/build/`, ignorada); APK debug **78 MB** en `builds/android/real-politics-debug.apk` con `lib/arm64-v8a/libreal_politics_native...so` + `assets/assets.sparsepck`. Export Gradle verificado (`ANDROID_BUILD_OK`); el error final de `EditorSettings` en export headless es inocuo.
- `scripts/tools/phase4_android_pipeline.py`: compila extensión → exporta APK → verifica contenido → si hay ADB instala/lanza/recoge logcat + `dumpsys meminfo` + `user://logs/phase2_smoke.jsonl` y valida errores/PSS ≤6 GB; si no hay dispositivo: `ANDROID_DEVICE_PENDING`. Probado `--skip-ext --skip-build` y `--build-only`.
- **Bloqueo actual**: `adb devices -l` vacío; el usuario debe conectar/emparejar el Ayn Thor. Criterio completo pendiente: `ANDROID_PIPELINE_OK` en dispositivo real y medición FPS/RAM/PSS. Detalle en `docs/references/android_pipeline.md` y `dev/android.md`.

## Fase 3 completada — Web/WASM + Cloudflare (2026-12-24)

- Emscripten SDK 6.0.12 instalado en `E:\Programa	ools\emsdk` (fuera del repo); las plantillas oficiales `web_dlink_nothreads_*` de Godot 4.8 ya usan 6.0.12 (no se compiló Godot).
- `scripts/tools/phase3_web_regenerate.py`: compila GDExtension web (`platform=web target=template_release arch=wasm32 threads=no` → `real_politics_native...nothreads.wasm` 164 KB), parchea temporalmente `project.godot` (sin autoloads `MCPRuntime`/`_mcp_game_helper`/`SessionControl` y sin `[editor_plugins]` porque MCPRuntime se reinyecta y falla en Web por `EditorPlugin`), exporta el preset Web (`extensions_support=true`, `thread_support=false`, excluye `addons/*,scripts/dev/*`) y restaura `project.godot` en `finally`. `project.godot` usa ahora `scn_town_phase2_smoke.tscn` como main scene y `rendering_method.web=gl_compatibility`.
- `deploy/cloudflare/build.mjs` copia el export a `public/play/`; `index.side.wasm` (36 MB) supera el límite de 25 MiB de Workers Assets → se parte en 3 ficheros de 12 MiB (`side-wasm-parts.json`) y el Worker (`src/index.js`) los concatena en streaming en `/play/index.side.wasm` con COOP/COEP/CORP. Se descartó Brotli manual (el navegador no descompuso el fetch wasm). Deploy verificado (`DEPLOY_RC=0`), landing `/` enlaza `/play/`.
- Verificación visible con `agent-browser` en la URL privada `/play/` (`phase3remote`): 0 errores de consola; recursos 200 (`index.js` 2,1 MB decoded, `index.side.wasm` 36.021.148 bytes magia wasm, extensión 167.234 bytes); FPS ~74; clic en suelo → acercarse, clic Hablar → menú, clic Pedir favor → `Favor: 1 · Interacciones: 1 · Dato: revelado · Puerta: abierta`; capturas `builds/reviews/web_remote_after_favor.png`, `web_local_after_favor.png`. Sesión de navegador visible `phase3remote` abierta.
- Detalle y límites en `docs/references/web_wasm_cloudflare.md`; actualizar `dev/godot.md`, `dev/cloudflare.md`, `docs/tools/README.md`, `roadmaps/roadmap_spikes_validacion.md`.

## Mini-reto pipeline 3D completado (2026-12-24)

- Decisión y receta por capas (ComfyUI/storyboard → Blender procedural → Godot) en `games/retro_rpg/docs/decisions/pipeline_3d_comfyui_blender_godot.md` y referencia local `docs/references/godot_retargeting_3d_pipeline.md`.
- Un comando: `python scripts/tools/pipeline3d_regenerate.py` (por defecto reutiliza/abre Blender visible por MCP; CI/headless `--background-blender`; `--verify-only` valida Godot). Evidencia: `PIPELINE3D_OK elapsed≈34 s`.
- Assets generados/versionados: `assets/models/msh_bldg_modular_townhall_lod00.glb` (34 piezas, 1 material/atlas `tex_bldg_townhall_atlas_256.png`, pivote base), `msh_prop_official_car_lod00.glb` (13 piezas: body, ventanas, faros, beacon y `wheel_fl/fr/rl/rr`, sin animaciones de Blender), `msh_char_knight_lod00.glb` (8 mallas, 1.75 m, clips `idle`, `walk`, `talk`), `msh_char_mage_lod00.glb` (8 mallas, sin clips).
- Retargeting Godot: `assets/rigs/res_rig_kaykit_humanoid.tres` (`BoneMap` 19 huesos + `SkeletonProfileHumanoid`); `.import` de personajes con `_subresources.nodes["PATH:GEO_Char_.../Rig/Skeleton3D"]["retarget/bone_map"]` y `gltf/embedded_image_handling=2` (sin PNG sidecar); import renombra `GeneralSkeleton` y pistas `%GeneralSkeleton:*`. `pipeline3d_smoke.gd` crea una `AnimationLibrary` compartida (`shared/idle|walk|talk`) para Knight y Mage y compara poses; coche animado solo por código (giro de ruedas/baliza/posición).
- Smoke: `PIPELINE3D_SMOKE_OK building_parts=34 atlas_materials=1 car_parts=13 wheels=4 wheels_spin=true beacon_spin=true humans=2 shared_clips=idle,walk,talk retarget=GeneralSkeleton`; añadido a `run_tests` y CI. Captura + VLM: `builds/reviews/scn_pipeline3d_smoke.png`, `pipeline3d_scene_v1.md` y `pipeline3d_scene_v2.md` (revisión final sin defectos graves tras corregir texto/composición).
- Fuente CC0 elegida tras comparar alternativas (KayKit Adventurers 1.0, commit `672074b…`, SHA256 en manifiesto; descargas en `builds/downloads/`, licencia en `assets_src/pipeline3d/`). `talk` es el clip `Interact` de KayKit renombrado. La ruta Image-to-3D local (Hunyuan3D/TripoSR/InstantMesh) queda pendiente de instalar/validar; no se ha simulado.

## Control de instancias y coordinación entre agentes (2026-12-24)

- `scripts/tools/agent_coord.py`: estado local compartido en `builds/coordination/state.json` (ignorado) con lock: agentes/heartbeat, tareas con rutas/globs reclamadas (evita colisiones con `CLAIM_CONFLICT`), progreso y registro de instancias (PID, dueño, log, `reuse_key`, puerto de control). Documentado en `dev/coordination.md`; regla en `AGENTS.md`.
- `scripts/tools/ui_sessions.py` registra `blender`, `godot-editor` y `godot-game`; `ensure all` reutiliza si están abiertas y solo lanza si faltan; `status` muestra procesos UI + estado de coordinación. `trace` verifica MCP Blender `9876`, Godot AI `8642/9500` y control de juego `8766`.
- La ventana `godot-game` se lanza con `RP_SESSION_CONTROL=1` y autoload `SessionControl` (`scripts/dev/session_control.gd`) escuchando en `127.0.0.1:8766`: ejecuta autotest/captura y simulación de jugador **dentro de la misma instancia**, recarga la escena y su script raíz frescos (`ResourceLoader.CACHE_MODE_IGNORE` al instanciar) y restaura la escena original; no abre ni cierra ventanas por prueba. Los scripts propios del control/simulador se cargan al abrir la ventana (si cambian, relanzarla una vez con aviso); las pruebas headless de CI siguen siendo workers efímeros registrados.
- `player_simulate.py` visible reutiliza la instancia (`PLAYER_SIMULATE_OK driver=instance-reuse pid=... reused=true`, mismo PID) y `visual_feedback.py` captura por `SessionControl` (`reused=true`, `run_autotest` + VLM); `--headless`/CI usan workers efímeros registrados/desregistrados en `agent_coord`. Primera prueba de reutilización: PID `20804` ejecutó autotest/captura y restauró la ventana; el hot reload de `phase2_scene.gd` se comprobó con un marcador temporal y se retiró.

## Feedback visual, storyboards, expresividad y simulación del jugador (2026-12-24)

- Regla permanente: todo cambio visual se captura visible y se revisa con VLM local en Legion-IA (`qwen3-vl:8b-instruct-q8_0`, Ollama `:11434`/IP), contrastando con la captura y el código; sin APIs de nube. Pipeline y límites en `games/retro_rpg/docs/decisions/feedback_visual_expresividad_y_simulacion_jugador.md` y `docs/references/game_programming_vlm.md`.
- Tools nuevas: `scripts/tools/vlm_review.py` (imágenes sueltas, GIF y vídeo mediante hoja de contactos; presets `detailed`, `scene`, `character`, `animation`, `storyboard_compare`, `ui`), `visual_feedback.py` (captura Godot + revisión VLM en un paso), `player_simulate.py` + `scripts/sim/player_input_simulator.gd` (toque/ratón/arrastre/teclado/clic UI) y `comfyui_storyboard.py` (storyboards FLUX.2 Klein).
- Storyboard de referencia creado: `games/retro_rpg/assets_src/storyboards/sb_town_marcelino_estados_v01.png` (6 emociones/poses de Marcelino: amable, altivo, decepcionado, melancólico, humillado, alegre) con `storyboard_manifest.json` y patrón `sb_<dominio>_<tema>_vNN.png` validado por `validate_style.py`.
- QA visual Fase 2: el feedback VLM + captura detectó retrato/icono sobredimensionados, etiquetas casi solapadas, árbol oculto y botones poco contrastados; corregidos en `phase2_scene.gd` (retrato 128×128 real, panel recolocado, tokens al suelo con etiqueta, botones con borde/estilo, árbol a la izquierda). Informes en `builds/reviews/` (ignorados).
- Simulación del jugador: `player_simulate.py --headless` → `PLAYER_SIM_OK ... favor=1 door=open data=revelado`; destapó que el `Control` raíz de la UI consumía clics de suelo (corregido con `MOUSE_FILTER_IGNORE` en fondos/etiquetas/retratos de Fase 1 y Fase 2).
- Logs: `ui_sessions.py` poda automáticamente logs con >24 h en `builds/logs/` (sin tocar logs de sesiones abiertas) y `trace` sigue verificando salud/errores; sesiones Blender, editor Godot y juego Fase 2 permanecen abiertas.

## Fase 2 completada — mini-juego «un NPC, una puerta, un dato» (2026-12-24)

- Regla C++20 pura `SocialRule` (`gdextension/src/social_rule.*`) y wrapper `NativeSocialRule` (`native_social_rule.*`): `pedir_favor` sube el favor hasta 10, cuenta interacciones y desbloquea dato/puerta al llegar a 1; acciones desconocidas se rechazan sin mutar estado; `restore` aplica clamp. Tests doctest en `gdextension/tests/test_social_rule.cpp` (6 casos/65 asserts en total).
- Escena `scenes/scn_town_phase2_smoke.tscn` + `scripts/phase2_scene.gd`: 3 GLB reutilizados, jugador y NPC Marcelino, puerta visual, token de dato, cámara isométrica, movimiento click/tap, botón Hablar/panel con Pedir favor, Guardar/Cargar JSON y telemetría JSONL.
- Persistencia: `user://saves/phase2_state.json` (favor, interacciones, data/door, posición); trazas `user://logs/phase2_smoke.jsonl` (eventos scene_loaded, interaction, save, load, fps, telemetry con `ram_mb` y `load_ms`).
- Evidencia: `--scene res://scenes/scn_town_phase2_smoke.tscn -- --autotest` headless → `PHASE2_SMOKE_OK favor=1 interactions=1 data=true door=true`; captura visible `builds/phase2_smoke.png`; `scripts/run_tests.ps1` → `TESTS_OK`.
- Sesiones UI persistentes: `scripts/tools/ui_sessions.py` (`ensure`/`trace`) reutiliza ventanas abiertas, captura logs en `builds/logs/` y corrige el PATH de Godot AI frente al `uvx` antiguo de Python313; Blender MCP y Godot AI verificados.

## Fase 0 y spikes de validación (2026-12-24)

- Plan de 7 spikes antes del MVP en `roadmaps/roadmap_spikes_validacion.md`; tiempo real confirmado y presupuesto objetivo Ayn Thor 8 GB → 7 GB útiles (pico de trabajo propuesto ≤6 GB con margen ≥1 GB).
- Fase 0: implementado logger C++20 JSONL (`gdextension/src/jsonl_logger.*`), wrapper `NativeLogger`, tests C++ con doctest (`gdextension/tests/test_jsonl_logger.cpp`), smoke Godot (`tests/phase0_smoke.gd`), scripts `scripts/run_tests.ps1` y `.sh`, y workflow `.github/workflows/phase0.yml`.
- Evidencia local: `jsonl_logger_tests` 3 tests/30 asserts OK; `PHASE0_SMOKE_OK` escribiendo `user://logs/phase0_smoke.jsonl`; `scripts/run_tests.ps1` termina con `TESTS_OK`. CI remoto verde en GitHub Actions (run `51545837807`: `C++20 tests` y `Godot + C++20 native JSONL trace` en success).
- Cloudflare: Worker `real-politics-online` desplegado (OAuth Wrangler) con `/api/health`, `/api/server-info`, `/ws` (Durable Object mínimo) y `/downloads/*` redirigido a GitHub Releases; ver `dev/cloudflare.md` y `deploy/cloudflare/`. Assets grandes irán en GitHub Releases/Pages.

## Decisiones de diseño actualizadas (2026-12-24)

- Visual y cámara: isométrico moderno/pseudo-3D con ligera perspectiva (Camera3D perspectiva FOV ~30–35°, pitch ~50–55°, rotación y zoom, geometría libre), selección táctil con objetivos amplios, cutaway de tejados/muros solo de la habitación activa con pista de corte, personajes/props 3D low-poly expresivos, iluminación realista tradicional sin cel-shading, protagonista elegible y pueblo MVP con poderes básicos. Detalle en `games/retro_rpg/docs/decisions/direccion_visual_perspectiva.md`.
- Voz: STT `whisper.cpp` (`ggml-base-q5_1`/`small-q5_1`, ES/EN, push-to-talk+VAD); TTS Piper principal (GPL-3.0 compatible con repo GPL-3.0) y Kokoro-82M (Apache-2.0, opción de calidad); `sherpa-onnx` alternativa unificada. Detalle en `games/retro_rpg/docs/decisions/voz_dialogos_online_editor.md`.
- Online/minijuegos/editor: offline-first, núcleo determinista, contenido comunitario por datos validados, editor PC, servidor autoritativo futuro (ENet nativo/WebSocket web). Roadmap en `roadmaps/roadmap_online_minijuegos_editor.md`. Sin implementar aún.
- Referencias de Gemini evaluadas en `games/retro_rpg/docs/decisions/arquitectura_ia_simulacion.md` (se adoptan ideas de `llm-rpg-world-simulator` como inspector de razones, rumores y snapshots; no se añaden dependencias externas).

## Entorno local y cambios fuera del repo

- SDK Android: `C:\Users\David\AppData\Local\Android\Sdk`; Android Studio `2026.2.3.7`; NDK `29.0.14206865`; platform-tools `37.0.3`; plataforma `android-36`; build-tools `35.0.0`, `36.0.0`, `36.1.0`; Google USB Driver 13; JDK `C:\Program Files\Java\jdk-21`.
- Variables de usuario: `ANDROID_HOME`, `ANDROID_SDK_ROOT`, `ANDROID_NDK_ROOT`; PATH incluye `platform-tools`, Scripts de Python de usuario y prioriza WinGet Links.
- Blender `5.3.1` en `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`; addon MCP en `%APPDATA%\Blender Foundation\Blender\5.3\scripts\addons\blender_mcp.py`; preferencias guardadas.
- uv: usar `C:\Users\David\AppData\Local\Microsoft\WinGet\Links\uvx.exe` (0.14.0) o terminal nueva con PATH actualizado. En `C:\Python313\Scripts` quedan ejecutables antiguos `uv.exe 0.6.17`/`uvx 1.0.3` sin permiso de renombrado para el usuario; no usarlos. `opencode.json` ya usa ruta absoluta de WinGet Links.
- Plantillas Godot: `%APPDATA%\Godot\export_templates\4.8.stable\`. Editor Settings de Godot: SDK Android, JDK, keystore debug; credenciales no documentadas.
- OpenCode: esta sesión se lanzó antes de varios cambios de PATH/uv/MCP; un proceso nuevo debería heredar el PATH actualizado. No hay secretos en `opencode.json`.
- Otros cambios locales: `scons`/`ninja` instalados con pip; `uv 0.14.0` instalado/actualizado vía WinGet; `uvx` antiguo quedó en `C:\Python313\Scripts` (ver nota anterior); addons MCP copiados al proyecto y fijados en Git; Blender addon fuera de Git.

## Cómo reproducir builds C++ en otro entorno

1. Instalar Visual Studio 2026 con C++ (MSVC 14.51+), CMake, Python 3.13, Node/npm, Git; instalar `scons` y `ninja` (`python -m pip install scons ninja`); instalar `uv` oficial y asegurar `uvx` en PATH.
2. Clonar repo con submódulos: `git submodule update --init --recursive` (godot-cpp y llama.cpp).
3. Compilar llama.cpp Windows: `powershell -NoProfile -ExecutionPolicy Bypass -File gdextension/scripts/build_llama_windows.ps1 -Jobs 8` (requiere `vcvars64.bat` de VS y Ninja; deja `_build/llama-windows`).
4. Compilar extensión Windows/Android con los comandos de `dev/cpp.md`; verificar smoke con Godot headless.
5. Usar `dev/android.md` para conectar dispositivo real; `dev/godot.md` para importar/exportar.

## Próximos pasos y orden de spikes

Seguir `roadmaps/roadmap_spikes_validacion.md` sin saltar fases:
1. **Fase 0** (cerrada): mantener CI remoto (`phase0.yml`) y `scripts/run_tests` en verde en cada cambio.
2. **Fase 1** (cerrada): assets 3D/2D generados con tools paramétricas y escena isométrica mínima validada; ver bloque de Fase 1 arriba.
3. **Fase 2** (completada): mini-juego de humo «un NPC, una puerta, un dato» con regla C++20, guardado JSON y telemetría JSONL; ver bloque de Fase 2.
4. **Fase 3** (completada): Web/WASM GDExtension + Cloudflare `/play/`; ver bloque de Fase 3 arriba y `docs/references/web_wasm_cloudflare.md`.
5. **Fase 4** (preparada; pendiente dispositivo): APK Gradle+GDExtension y script `phase4_android_pipeline.py` listos; falta conectar el Ayn Thor por ADB para medir FPS/RAM/PSS y cerrar `ANDROID_PIPELINE_OK`.
6. **Fase 5**: spike aislado LLM local con contrato JSON y 10 llamadas válidas/fallback sin OOM.
7. **Fase 6**: spike aislado de voz `whisper.cpp` + Piper (push-to-talk ES → texto → LLM → voz) midiendo picos de RAM.
8. **Fase 7**: MVP del pueblo de 8 lugares ensamblando lo validado.
- En paralelo: reiniciar OpenCode/Godot/Blender para MCP; mantener Android compilando; usar `npc-memory-contract` y `blender-to-godot-glb`.

## Comparativa con las propuestas de skills de Gemini

- `npc-memory-contract`: la versión de Gemini usa un esquema inventado (`dialogue_line`, `tone`, `stance_shift`, `memory_update`, `rumor_generated`, `confidence`, `distortion_tag`, `SaveState`, `world_truth`, `argumentario_activo`, `district_state`) que no existe en el código del repo. Se han incorporado a nuestra skill solo como **extensiones futuras** con mapeo a los campos reales y sin tocar el contrato vigente; también se añadieron dos reglas útiles: la contradicción entre memorias subjetivas de NPCs es válida y el LLM no modifica leyes/presupuestos/banderas de main_story sin regla de juego. Sus ideas de logs de modelo/cuantización/`prompt_hash`, rechazo estricto de claves desconocidas y rumores por canal quedan anotadas como pendientes.
- `godot-isometric-budget`: no se crea tal cual porque presupone decisiones no tomadas (isométrico, cel-shading/toon, iluminación horneada, HUD táctil+teclado, nombres `Environment/Actors/Interactables/UI/`) y mezcla el foco actual PC con Android. Sí se conservan como ideas futuras: medir VRAM/RAM/frame pacing por plataforma, cargar LLM bajo demanda, fallback sin LLM para pruebas de UI, evitar editar `.tscn` grandes a ciegas y separar macro-simulación de spawn local. Si más adelante se crea, llamarla `godot-low-spec-budget` y partir de los hechos confirmados (PC/Steam Deck primero, Android compatible, renderer Mobile, web pospuesta).

## Limitaciones conocidas

- No hay inferencia real con modelo ni benchmark; `NativeLlamaBackend` no está probado con un GGUF.
- `NativeLlamaBackend` solo se compila/enlaza en Windows actualmente; Android solo compila `NativeCore`.
- El wrapper C++ usa un solo hilo y bloquea durante `generate`; no hay streaming ni cancelación async.
- Godot/Blender abiertos antes de instalar addons requieren reinicio; la sesión OpenCode actual necesita reinicio para ver nuevas herramientas MCP.
- Sin dispositivo Android conectado a `adb`; sin emulador probado; Web pospuesta; QNN/QAIRT no descargado (requiere cuenta Qualcomm); Docker no instalado; release Android no firmada; exportaciones Web/Android no probadas en runtime.
- El build Windows de llama.cpp salió con AVX2 detectado; para CPUs sin AVX2 reconfigurar `ggml-cpu`.
