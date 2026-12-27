# Referencias locales

Documentación de referencia descargada o copiada al repositorio para consulta offline y para que otros hilos la encuentren desde `AGENTS.md` y `dev/HANDOFF.md`. No guardar secretos, tokens ni credenciales.

## Índice

| Referencia | Origen | Uso |
|---|---|---|
| `legion_ia/24-acceso-ia-lan.md` | `\\LEGION\Legion-IA\24-acceso-ia-lan.md` (copiado 2026-12-24) | Guía operativa completa de ComfyUI/Ollama en LAN: endpoints, modelos, plantillas, prompts, vídeo, seguridad. Resumen en `dev/legion_ia.md`. |
| `legion_ia/flux2_klein_txt2img.json` | `\\LEGION\Legion-IA\workflows\api\flux2_klein_txt2img.json` | Plantilla API de FLUX.2 Klein usada por `scripts/tools/comfyui_phase1_assets.py`. |
| `legion_ia/workflows_index.json` | `\\LEGION\Legion-IA\workflows\api\index.json` | Índice de las 14 plantillas API de ComfyUI y sus campos editables. |
| `legion_ia/trellis2_image_to_3d_workflow.json` | Workflow API ejecutado en el smoke TRELLIS.2 (2026-12-26) | 48 nodos nativos de ComfyUI 0.42.0 (rama TRELLIS.2, sin Pixal3D/MoGe); lo usa `scripts/tools/legion_image_to_3d.py` con perfiles `full`/`fast`; resultados en `image_to_3d_local_legion.md`. |
| `game_programming_vlm.md` | `E:\Game Programming\config\README.md` (2026-12-24) | Acceso al VLM de Legion-IA para QA visual: endpoints, modelos (`qwen3-vl:8b-instruct-q8_0`) y uso con `scripts/tools/vlm_review.py`. |
| `android_pipeline.md` | Pruebas Fase 4 (2026-12-24) | Gradle + GDExtension Android, prefijo lib, APK debug 78 MB, script de dispositivo/telemetría y estado sin ADB. |
| `web_wasm_cloudflare.md` | Pruebas Fase 3 (Godot 4.8 + Emscripten 6.0.12 + Cloudflare Workers, 2026-12-24) | Toolchain, export Web, autoloads/plugins, límite 25 MiB de Workers Assets, chunking streaming y verificación en navegador. |
| `godot_retargeting_3d_pipeline.md` | Docs oficiales Godot 4.8 + código fuente del importador + KayKit Adventurers (2026-12-24) | `SkeletonProfileHumanoid`/`BoneMap`, configuración `.glb.import`, KayKit CC0 y comparativa de fuentes 3D. |
| `image_to_3d_local_legion.md` | Pistas del usuario/Gemini (2026-12-26), pendientes de verificar | Image-to-3D local en GPU de Legion: Hunyuan3D/TRELLIS/SF3D, Modly, Blender MCP, etapas del pipeline, cadena game-ready (retopología/bake/LODs/colisión), mecanismos por piezas, optimización Godot para Android/Steam Deck (glTF-Transform, atlas, compresión, KTX2), prefabs `.tscn`/`.tres` con `Joint3D`, cautelas y fuentes para el agente de modelado 3D. |
| `blender_modeling_system.md` | Implementación local (2026-12-27) | Sistema procedural por fases 0–8: props, TRELLIS.2, objetos complejos, edificios eurotown con atlas/LODs, esculturas, máquinas, personajes Nieves/Roque/Protagonista con rig KayKit, kit urbano con atlas y suelo empedrado 512; integración en la escena principal con colisiones convexas/trimesh, navegación A*, diálogo persistente, selector de 12 NPCs, medición y QA VLM. |
| `local_llm_phase5.md` | Pruebas Fase 5 (llama.cpp + Qwen2.5-0.5B-Instruct Q4_K_M + contrato JSON C++23, 2026-12-24) | Modelo/licencia, gramática GBNF, `NativeDecisionContract`, métricas PC (10/10 JSON, ~21 t/s, ~670 MB RSS) y pendiente Android. |
| `pc_native_app.md` | App nativa PC (preset Windows Desktop, `phase6_pc_export.py`, HUD/ticks y LLM local, 2026-12-24) | Exportación `.exe` verificada, `PC_APP_SMOKE_OK ... backend=llm`, ChatML+GBNF en juego, capturas y límites PC. |
| `voice_spike_pc.md` | Spike de voz PC Fase 6 «El expediente de la fuente vacía» (2026-12-24) | Trama de prueba no canónica, guardrails/caos, inspector LLM, Whisper.cpp+Piper, matriz de 4102 comprobaciones, bucle TTS→STT y lanzador Windows. |
| `voice_lab.md` | Laboratorio de voces: fichas completas, contextos de quest, Amo y autonomía (2026-12-25) | Fichas psicológicas visibles y prompts con ejemplos para Marcelino, Nieves, Roque, Amo y modelo directo; chat libre, turnos autónomos, Qwen3-1.7B por defecto con ChatML multiturno e historial real (Qwen2.5-1.5B alternativo), limpieza de razonamiento y autoplay de la build exportada. |

## APIs y herramientas consultadas localmente

- Blender 5.3.1: firma de `bpy.ops.export_scene.gltf` inspeccionada con `bpy.ops.export_scene.gltf.get_rna_type().properties` (no requiere red).
- Godot 4.8: CLI/proyecto local y documentación del proyecto (`dev/godot.md`).
- ComfyUI Legion-IA: API local documentada en las referencias anteriores; comprobación en vivo con `GET /system_stats` y `/queue`.
