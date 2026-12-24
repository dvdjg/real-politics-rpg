# retro-rpg — Arquitectura Narrativa y Ecosistema de Lore

Base de datos viva, lorebook y motor de diseño de un CRPG en perspectiva isométrica/cenital con pseudo-3D que combina narrativa densa, simulación de gestión/city-builder y crítica política al estatismo, corporativismo y clientelismo.

El objetivo actual es un RPG para PC low-spec, consolas portátiles chinas de 8 GB de RAM o más con Snapdragon 8 Gen 2 o superior, Steam Deck, móvil Android y navegador, con simulación fuerte de dinámicas humanas mediante IA (conversaciones, relaciones, emociones y comportamientos sociales). El foco actual de desarrollo es la **versión PC** (Windows/Linux low-spec y Steam Deck), manteniendo todo preparado y compatible con Android; la opción navegador se replantea más adelante.

## Motor y simulación con IA

- Godot 4.8 stable en `E:\Programa\bin\Godot`; proyecto en `games/retro_rpg/godot-projects/real-politics/`.
- Renderer Mobile para PC, Steam Deck y Android; override `gl_compatibility` para web.
- Dirección visual confirmada: isométrico moderno/pseudo-3D con ligera perspectiva, geometría libre, rotación y zoom; edificios, exteriores e interiores con cutaway de muros/tejados y habitación activa; personajes/props 3D low-poly con animaciones graciosas; iluminación tradicional realista sin cel-shading; protagonista elegible; MVP de pueblo miniatura; control táctil Android y más opciones en PC. Decisiones abiertas en `games/retro_rpg/docs/decisions/direccion_visual_perspectiva.md`.
- Voz y futuro online: STT `whisper.cpp`, TTS Piper/Kokoro, minijuegos comunitarios, editor PC y servidor autoritativo futuro; ver `games/retro_rpg/docs/decisions/voz_dialogos_online_editor.md` y `roadmaps/roadmap_online_minijuegos_editor.md`.
- Tiempo real y presupuesto: objetivo Ayn Thor 8 GB (~7 GB útiles, pico ≤6 GB); plan de 7 spikes en `roadmaps/roadmap_spikes_validacion.md`; Fase 0 técnica (logger JSONL C++20, tests y CI) y Cloudflare en `dev/cloudflare.md`.
- Arquitectura híbrida estructurado + LLM + Amo del Calabozo: ver `games/retro_rpg/docs/decisions/arquitectura_ia_simulacion.md`.
- MVP y fases: ver `games/retro_rpg/docs/roadmaps/roadmap_mvp_simulacion_ia.md`.
- Entorno, comandos y pruebas de exportación: ver `dev/godot.md`.
- Entorno Android (Android Studio, NDK, ADB y dispositivos reales): ver `dev/android.md`.
- Núcleo C++20 y GDExtension (PC actual + compilación Android preparada): ver `dev/cpp.md`; el proyecto nativo vive en `games/retro_rpg/godot-projects/real-politics/gdextension/` y el wrapper de `llama.cpp` ya está enlazado en Windows.
- MCP de Godot MCP, Godot AI y Blender MCP: ver `dev/mcp.md` y `opencode.json`.
- Skills locales del repo: `.opencode/skills/npc-memory-contract` y `.opencode/skills/blender-to-godot-glb`.
- Estado actual, entorno, comandos y traspaso para otro hilo: ver `dev/HANDOFF.md`.
- Guía de estilo y contratos: `docs/style/CODE_STYLE.md`, `docs/style/ASSET_NAMING.md`, `docs/style/DOC_CONTRACTS.md`; validación `python scripts/validate_style.py` y hook `.githooks/pre-commit`.
- Biblioteca de tools reutilizables: `docs/tools/README.md` (`scripts/tools/`); referencias locales de APIs: `docs/references/README.md`; QA visual local con VLM, storyboards y simulación del jugador: `games/retro_rpg/docs/decisions/feedback_visual_expresividad_y_simulacion_jugador.md`; coordinación entre agentes/instancias: `dev/coordination.md`; pipeline 3D por capas (ComfyUI/storyboard → Blender → Godot, retargeting y smoke): `games/retro_rpg/docs/decisions/pipeline_3d_comfyui_blender_godot.md` (`python scripts/tools/pipeline3d_regenerate.py`); Fase 3 Web/WASM + Cloudflare: `docs/references/web_wasm_cloudflare.md` (`python scripts/tools/phase3_web_regenerate.py`, `/play/`).
- Motor de IA local para PC/Steam Deck con compatibilidad Android: ver `roadmaps/roadmap_motor_ia_local_android_steamdeck.md`.
- Utility LAN de generación de imágenes/vídeo 2D para pruebas (`\\LEGION\Legion-IA`, ComfyUI/Ollama): ver `dev/legion_ia.md`.

## Estructura multi-juego

Los RPGs se gestionan bajo `games/<slug>/`. Cada juego es autocontenido (lore, mecánicas, personajes,
misiones, plantillas). Los archivos de desarrollo, scripts y tooling viven en `dev/`.

```
.
├── games/
│   └── retro_rpg/          # juego actual
│       ├── .obsidian/
│       ├── docs/
│       ├── mechanics/
│       ├── world/
│       ├── characters/
│       ├── quests/
│       ├── templates/
│       └── godot-projects/
│           └── real-politics/   # proyecto Godot 4.8 (renderer Mobile)
├── .opencode/
│   └── skills/
│       ├── npc-memory-contract/
│       └── blender-to-godot-glb/
├── roadmaps/
│   ├── INDEX.md
│   ├── roadmap_general.md
│   └── roadmap_ia_generativa_web_android.md
└── dev/
    ├── HANDOFF.md
    └── scripts/
```

## Entorno recomendado

### Obsidian (edición visual del lore local)

Instala **Obsidian** (https://obsidian.md) y abre la carpeta del juego (p. ej. `games/retro_rpg`)
como vault.

Plugins recomendados:

- `Obsidian Git` — auto-sync con este repositorio.
- `Dataview` — consultas dinámicas de NPCs, misiones y dependencias.
- `Excalidraw` o `Canvas` — diagramas de flujo de misiones y redes clientelares.
- `Text Generator` / `Smart Connections` — conectar la IA con las notas locales.

### Control de versiones

Este repositorio usa Git. Cada nota es Markdown con YAML frontmatter para que Dataview/IA puedan
consultar metadatos (facción, ideología, memoria subjetiva, impacto city-builder).

## Convenciones

- Memoria subjetiva: la versión del NPC no tiene por qué coincidir con la realidad ni con la de
  otros personajes. Usa `subjective_memory` en las plantillas.
- Las misiones distinguen "Relato Político" vs "Realidad de la Misión".
- Las facciones declaran cuota de poder, presupuesto absorbido y capacidad de disturbios/paros.

## Índice de documentación

Ver `games/retro_rpg/INDEX.md` para el índice completo del juego, `dev/INDEX.md` para desarrollo, `dev/HANDOFF.md` para el traspaso de hilo/entorno y `roadmaps/INDEX.md` para los roadmaps generales y transversales del repositorio (incluido el de IA generativa en aplicaciones web y Android).
