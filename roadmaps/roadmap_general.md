---
id: "roadmap_general"
title: "Roadmap general — repositorio y aplicaciones"
status: "draft"
---

# Roadmap general — repositorio y aplicaciones

## Visión

Este repositorio agrupa el CRPG `retro_rpg` (con su proyecto Godot en `games/retro_rpg/godot-projects/real-politics/`) y una línea creciente de capacidades de IA aplicables a aplicaciones PC y Android. El foco actual de desarrollo es la **versión PC** (Windows low-spec y Steam Deck ejecutando la versión Windows vía Proton; Linux nativo opcional), manteniendo todo preparado y compatible con **Android** (compilación nativa y export); la opción de navegador queda pospuesta y se replanteará más adelante. La hoja de ruta general coordina ambas líneas y sirve de punto de entrada a los roadmaps específicos, que se guardan en esta misma carpeta `roadmaps/`.

## Estado actual (diciembre de 2026)

- Proyecto Godot 4.8 con renderer Mobile y override web `gl_compatibility`; exports de humo Web y Android debug verificados.
- Esqueleto de simulación social con IA creado: `CharacterProfile` y recursos de dominio, `AgentDecisionCycle`, `DirectorAgent` y backend LLM desacoplado con fallback por reglas.
- Entorno y comandos en `dev/godot.md`.
- Pendiente: integrar modelo real, mundo/tick de simulación, carga de NPCs desde el lore y pruebas en dispositivo Android real.
- Entorno Android (Android Studio 2026.2.3.7, NDK r29, ADB, driver USB) instalado y documentado en `dev/android.md`; sin dispositivo conectado todavía.
- Núcleo C++ vía GDExtension (`NativeCore`, `godot-cpp` 10 API 4.8) en Windows debug/release y compilación Android debug arm64; `llama.cpp` y `godot-cpp` como submódulos. Detalle en `dev/cpp.md`.
- Núcleo C++ actualizado a C++23; `llama.cpp` 1.2.0-dev compilado en Windows (estático `/MT`) y enlazado a `NativeLlamaBackend` + adaptador `NativeLLMBackend`; sin GGUF/modelo probado aún.
- MCP configurados y conectados: Godot MCP (KeeVeeG, 386 herramientas), Godot AI (hi-godot, 47) y Blender MCP `mcp-for-blender` (14); ver `dev/mcp.md`.
- Skills locales creadas en `.opencode/skills/`: `npc-memory-contract` y `blender-to-godot-glb`; selección de skills de terceros revisada en `dev/HANDOFF.md`.
- Dirección visual confirmada: isométrico con pseudo-3D (edificios, exteriores e interiores), táctil Android, iluminación tradicional sin cel-shading y figuras graciosas ligeramente infantilizadas; decisiones abiertas en `games/retro_rpg/docs/decisions/direccion_visual_perspectiva.md`.
- Utility LAN `\\LEGION\Legion-IA` (ComfyUI/Ollama) documentada y verificada para generar imágenes 2D de pruebas cuando se necesite; ver `dev/legion_ia.md`.
- Decisiones de voz y online: STT `whisper.cpp` + TTS Piper/Kokoro; offline-first y servidor autoritativo futuro para minijuegos/editor comunitario; ver `games/retro_rpg/docs/decisions/voz_dialogos_online_editor.md` y `roadmaps/roadmap_online_minijuegos_editor.md`.
- Tiempo real confirmado (con pausa/velocidad si se decide); dispositivo objetivo Ayn Thor 8 GB con presupuesto de 7 GB útiles para el juego. Plan de spikes en `roadmaps/roadmap_spikes_validacion.md`.
- Fase 0 técnica: logger C++23 JSONL (`NativeLogger`), tests C++ doctest + smoke Godot, scripts `scripts/run_tests.ps1/.sh`, workflow `.github/workflows/phase0.yml`; Cloudflare Worker `real-politics-online` desplegado con health/server-info/ws/downloads; ver `dev/cloudflare.md`.
- Fase 1 completada: Blender → GLB (edificio/árbol/peón), ComfyUI Legion-IA (icono/retrato/tile 256) y escena isométrica mínima con tap-to-move; tools en `scripts/tools/` y `docs/tools/README.md`; referencias locales en `docs/references/`.
- Fase 2 completada: mini-juego «un NPC, una puerta, un dato» con regla C++23 `NativeSocialRule`, guardado JSON y telemetría JSONL; sesiones UI persistentes y trazas activas con `scripts/tools/ui_sessions.py`.
- Pipeline QA visual/simulación añadido: VLM local Legion-IA (`vlm_review.py`, `visual_feedback.py`), simulación de jugador con eventos sintéticos (`player_simulate.py`/`PlayerInputSimulator`), storyboards ComfyUI (`comfyui_storyboard.py`, primera referencia Marcelino), logs >24 h podados y regla en `AGENTS.md` + `games/retro_rpg/docs/decisions/feedback_visual_expresividad_y_simulacion_jugador.md`.
- Fase 3 completada: Web/WASM (Emscripten 6.0.12, GDExtension `web_dlink_nothreads`) publicado en Cloudflare `/play/` con COOP/COEP y chunking streaming de `index.side.wasm`; verificado en Chrome visible con 0 errores de consola y flujo Pedir favor funcionando; detalle en `docs/references/web_wasm_cloudflare.md`.
- Fase 4 preparada: GDExtension Android `lib...so` + APK debug Gradle 78 MB y `phase4_android_pipeline.py`; sin ADB conectado queda `ANDROID_DEVICE_PENDING`; detalle en `docs/references/android_pipeline.md`.
- Mini-reto pipeline 3D completado: `pipeline3d_regenerate.py` (KayKit CC0 + Blender procedural + Godot `SkeletonProfileHumanoid`/`BoneMap` + coche por código) → `PIPELINE3D_SMOKE_OK`; ver `games/retro_rpg/docs/decisions/pipeline_3d_comfyui_blender_godot.md`.
- Spike de voz PC (2026-12-24): `docs/references/voice_spike_pc.md`, Whisper.cpp + Piper + Qwen2.5-0.5B con guardrails, UI de depuración y selftest; `VOICE_SPIKE_RULES_OK checks=4102`, `VOICE_SPIKE_UI_OK ... tts=Piper` y `VOICE_SELFTEST_OK` en el `.exe`. Ampliado el 2026-12-25 con el laboratorio de voces (`docs/references/voice_lab.md`: fichas completas, contextos, Amo, chat directo y autonomía; Qwen3-1.7B por defecto con ChatML multiturno e historial real y Qwen2.5-1.5B alternativo; `VOICE_LAB_AUTOTEST_OK` y autoplay de `real-politics-v17.exe`; TTS Piper no vacío y STT small por defecto).
- Conclusión del spike de voz (2026-12-25): sin STT/TTS en el juego; diálogos clásicos preconstruidos y Amo del Calabozo como director/guía offline con propuestas validadas de eventos, quests y opciones de diálogo. Ver `games/retro_rpg/docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc.md`.
- Spike de diálogo clásico + ADC (2026-12-25, revisión 2): quest «El acta fuera de sitio» con Marcelino, Nieves y Roque, opciones numeradas, reescrituras multi-NPC y staging de objeto/NPC para forzar un careo; `real-politics-v19.exe`, `DIALOGUE_SPIKE_AUTOTEST_OK` y autoplay exportado con captura. Ver `games/retro_rpg/docs/decisions/propuesta_spike_dialogo_clasico_adc.md`.
- App nativa PC inicial (2026-12-24): preset `Windows Desktop`, ejecutable `builds/windows/real-politics.exe` (release, PCK incrustado), HUD de simulación con tick/pausa/velocidad y turno de Marcelino con LLM local + gramática/contrato C++23 y fallback por reglas; export/verificación con `scripts/tools/phase6_pc_export.py`; evidencia `PC_APP_SMOKE_OK ... backend=llm action=wait llm_loaded=true` y `PHASE2_SMOKE_OK` en el ejecutable. Detalle en `docs/references/pc_native_app.md`.

## Líneas de trabajo

| Línea | Estado | Roadmap |
|---|---|---|
| Juego `retro_rpg`: MVP de simulación social con IA y multiplataforma low-spec | Base técnica y arquitectura definidas | [[../games/retro_rpg/docs/roadmaps/roadmap_mvp_simulacion_ia\|roadmap_mvp_simulacion_ia]] |
| Integración de Amiga-Cpp, vertical slice jugable y C++23 en todos los targets | Foco actual; probe header-only compilado y tests pasando | [[roadmap_amiga_vertical_slice\|roadmap_amiga_vertical_slice]] |
| IA generativa local compartida para PC/Steam Deck con Android preparada (llama.cpp + GGUF, Vulkan/CPU y Hexagon/OpenCL/CPU) | Foco actual PC; toolchain C++ y entorno Android instalados | [[roadmap_motor_ia_local_android_steamdeck\|roadmap_motor_ia_local_android_steamdeck]] |
| IA generativa en navegador (WebGPU) | Pospuesta; referencia técnica conservada | [[roadmap_ia_generativa_web_android\|roadmap_ia_generativa_web_android]] |
| Voz local, minijuegos comunitarios, editor PC y online | Diseño inicial y roadmap | [[roadmap_online_minijuegos_editor\|roadmap_online_minijuegos_editor]] |
| Spikes de validación técnica (Fase 0–7) antes del MVP | Fases 0–3 verdes; Fase 4 APK Gradle+GDExtension listo, pendiente dispositivo | [[roadmap_spikes_validacion\|roadmap_spikes_validacion]] |
| Base técnica, toolchain Godot y publicación | Operativa para Web y Android debug | `dev/godot.md` |

## Fases generales

### Fase 0 — Base (completada)

- Repositorio de lore y documentación operativo.
- Proyecto Godot 4.8 creado, arquitectura de IA de simulación documentada y esqueleto ejecutable.
- Toolchain de Godot, Android y C++ (MSVC/SCons/godot-cpp) configurados; exports Web y Android debug verificados y GDExtension Windows/Android compilada.
- MCP de Godot, Godot AI y Blender instalados y conectados.

### Fase 1 — MVP de simulación y primera prueba de IA generativa

- Avanzar el MVP del juego: orquestador de mundo, tick, carga de NPCs, UI mínima y primer NPC social.
- Probar un modelo generativo pequeño con llama.cpp/GGUF en PC/Steam Deck, manteniendo compilada la variante Android, y medir en hardware objetivo.
- Mantener el modo estructurado/por reglas como fallback en todo momento.

### Fase 2 — Integración y benchmark en hardware objetivo

- Integrar backend LLM real en el juego con llama.cpp/GGUF (local) y medir en PC low-spec y Steam Deck; validar después en Snapdragon 8 Gen 2 con 8 GB sin romper la compatibilidad Android.
- Definir detección de capacidades y fallback CPU/Vulkan en PC y CPU/OpenCL/Hexagon en Android; la opción web se replantea más adelante.
- Validar la integración mediante GDExtension + Gradle Build Android y, si hace falta, plugin Android v2.

### Fase 3 — Producto multiplataforma

- Versión PC y Steam Deck con criterios de rendimiento cerrados; mantener Android compilando y exportando como plataforma secundaria compatible.
- Firma release Android y empaquetado pendiente cuando se retome Android como foco; la publicación web/PWA queda para cuando se replantee la opción web.
- Extensión de la IA generativa a las tareas y apps concretas que se prioricen.

## Decisiones pendientes

- Qué app de PC/Steam Deck será la primera en recibir IA generativa y con qué caso de uso.
- Modelo y cuantización definitivos por gama (GGUF Q4/Q5) y estrategia de backend en PC/Steam Deck (Vulkan/CPU) y Android (Hexagon/OpenCL/CPU).
- Decidir más adelante si se necesita QNN/QAIRT, LiteRT u otro runtime; la vía principal es llama.cpp.
- Integración de IA generativa en el propio juego frente a apps externas.
- Modelo LLM y vía de inferencia para la simulación del juego.

## Próximos pasos

1. Seguir [[roadmap_amiga_vertical_slice]]: fijar la dependencia de Amiga-Cpp a la revisión actual, integrar el probe en `run_tests`/CI y avanzar la vertical slice jugable.
2. Reiniciar OpenCode/Godot/Blender y validar los MCP en escena real; cerrar el alcance del MVP del juego y empezar el orquestador de mundo en C++/GDExtension.
3. Descargar un GGUF Q4 pequeño y probar `NativeLLMBackend`/`AgentDecisionCycle` en PC/Steam Deck; medir tokens/s, latencia, RAM pico y consumo.
4. Extender llama.cpp a Steam Deck/Linux y Android (CPU/OpenCL y, después, Hexagon), empaquetar el `.so` con Gradle y conectar un dispositivo Android real cuando se retome.
5. Registrar en `roadmaps/` cualquier nuevo roadmap general o transversal que surja.
