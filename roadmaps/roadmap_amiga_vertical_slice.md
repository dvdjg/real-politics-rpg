---
id: "roadmap_amiga_vertical_slice"
title: "Roadmap — integración Amiga-Cpp y vertical slice jugable"
status: "active"
---

# Roadmap — integración Amiga-Cpp y vertical slice jugable

## Estado de partida (2026-12-27)

- **Real Politics:** núcleo y GDExtension en **C++23** (`SConstruct` usa `/std:c++23` con MSVC 14.52+ y `/std:c++latest` como fallback con 14.51; `-std=c++23` en Clang/GCC/NDK). Windows debug/release, tests C++, Android debug y Web/WASM local verificados con C++23 (Emscripten 6.0.12; Worker pendiente de regenerar/desplegar).
- **Amiga-Cpp (repo externo):** referencia actual `C:\Users\David\Documents\Programa\Amiga\Amiga-Cpp`, `master` remoto en `4da8be5a28f4e6a3eccab813ad1dc09a92d28524` («feat(api): SaveStore, resolución de colisión y teclado mantenido/KeyRepeat»), descendiente de `0b7c69e3` y de `5531cdbc`/`19cc6220`. Incluye `header_only.json`, `CMakeLists.txt` con target `INTERFACE AmigaCpp::headers`, CI `.github/workflows/header-only.yml` y sweep estricto C++23; según el reporte de mantenimiento, 163/163 tests host en GCC/Clang estricto y MSVC 14.52 `/std:c++23`, además de 620 cabeceras públicas compiladas por separado. Submódulo `gdextension/deps/Amiga-Cpp` añadido en Real Politics y fijado a `4da8be5a`; `AMIGA_CPP_ROOT` sigue disponible como override local.
- **Probe header-only ampliado:** `gdextension/tests/test_amiga_cpp.cpp` cubre `eng/core` (`ByteWriter/ByteReader`, `astar`), `eng/rpg` (`FactStore`, `save_fact_store/load_fact_store`, quests declarativas), `eng/ai/planning` (GOAP) y `eng/sim` (`SimWorld`/reloj de frame). Se compila automáticamente desde el submódulo `4da8be5a` (o `AMIGA_CPP_ROOT`); ejecutado en Windows MSVC C++23 (fallback `/std:c++latest`): **13 tests / 123 asserts OK** (incluye los 6/65 previos). Las cabeceras se consumen vía submódulo, sin copiarlas al repo.
- **Protagonista, suelo, diálogo y lore (2026-12-27):** generado `msh_char_protagonist_lod00.glb` (9.080 tris, rig KayKit, idle/walk compartidos) y sustituido el peón; `tex_town_ground_tile_512.png` generado sin costuras con `generate_ground_texture.py`; `DialoguePanel` integrado en la escena principal con `DialogueSpikeEngine` y guardado/carga JSON; selector `LorePanel` con los 12 NPCs del lore. Medición visible PC: `draw_calls=56`, `render_objects=268`, FPS≈35,5–38,9, RAM≈397–408 MB, carga≈0,7 s. Capturas + VLM: `builds/reviews/phase2_protagonist_ground.png`, `phase2_dialogue_panel.png`, `phase2_lore_selector.png`.
- **Entorno navegable y colisiones (2026-12-27):** generados con Blender el kit urbano `street` (farola, banco, jardinera-árbol y fuente con atlas compartido `tex_props_street_atlas_512.png`) y Roque (`msh_char_roque_lod00.glb`, rig KayKit compartido). La escena principal integra colisiones convexas por malla (`ConvexPolygonShape3D` con transformación exacta del objeto; cápsulas para NPCs), jugador `CharacterBody3D` con `move_and_collide`, y rejilla `AStarGrid2D` de 40×40 celdas (0,5 m; 520 bloqueadas) con huellas poligonales convexas proyectadas; overlay de depuración con `F3`/`--nav-debug`. `PHASE2_SMOKE_OK` y `PLAYER_SIM_OK` incluyen prueba física contra el edificio, clic contra obstáculo y alternancia de overlay; captura visible + VLM en `builds/reviews/phase2_nav_collisions.png`.

## Prioridades

### 1. Integración de Amiga-Cpp como librería nativa (en curso)

- [x] Probe mínimo header-only (`eng/core`: `ByteWriter/ByteReader`, `pathfinding`; `eng/rpg`: `FactStore`) compilando con Real Politics y tests doctest.
- [x] Empaquetado header-only y CI en Amiga-Cpp (`header_only.json`, `AmigaCpp::headers`, matriz GCC/Clang/MSVC y tests 544/163 según reporte de mantenimiento).
- [x] Dependencia reproducible: submódulo `gdextension/deps/Amiga-Cpp` fijado a `4da8be5a`; `AMIGA_CPP_ROOT` queda como override local. `python -m SCons tests` lo detecta automáticamente.
- [x] Probe ampliado a `eng/rpg` (`FactStore`, `save_fact_store/load_fact_store`, quests), `eng/ai/planning` (GOAP) y `eng/sim` (`SimWorld`); **13 tests / 123 asserts OK** en MSVC C++23 (fallback `/std:c++latest`). Queda comprobar MSVC 14.52+ `/std:c++23`, GCC/Clang estricto, Android NDK y CI con este probe ampliado.
- [ ] Definir frontera C++↔GDScript: un único dueño del estado de personajes (`CharacterProfile`/`CharacterNeeds`/`CharacterRelation` de GDScript) y adaptador explícito para `eng/sim`; no duplicar estado.
- [ ] Medir coste de compilación y tamaño de la GDExtension antes de adoptar más módulos.

### 2. Vertical slice jugable

- [ ] Integrar grafo de diálogo clásico, flags, staging y guardado en la app PC real (no solo `scn_dialogue_spike`), con Marcelino, Nieves y Roque en una escena de pueblo usando los assets ya generados.
  - Avance (2026-12-27): la escena principal `scn_town_phase2_smoke` usa protagonista, casas `eurotown` LOD0/1/2, Nieves, Roque, 19 props/esculturas/máquinas y suelo empedrado 512; integra `DialoguePanel` con el grafo clásico (Marcelino/Nieves/Roque, viaje, flags, guardado/carga) y el selector de los 12 NPCs del lore. Colisiones: trimesh para edificios, convex hull por malla para props, cápsulas para NPCs/jugador, rejilla A* con huellas poligonales y overlay F3. Verificado con `PHASE2_SMOKE_OK`, `PLAYER_SIM_OK ... dialogue_ui` y capturas visibles + VLM (`phase2_protagonist_ground.png`, `phase2_dialogue_panel.png`, `phase2_lore_selector.png`).
- [ ] Cargar los 12 NPCs del lore en mundo/selector (hoy solo Marcelino está activo) y cerrar el bucle: hablar → descubrir → cambiar estado → guardar/cargar → final.
- [ ] Añadir un smoke E2E y pruebas de persistencia; sin esto los avances de assets y ADC no son juego.

### 3. C++23 en todos los targets y CI

- [x] Verificar la build **Web/WASM** local con `-std=c++23` (Emscripten 6.0.12): `WEB_EXPORT_OK` en 516,7 s, extensión 208.397 B; Chrome visible con `serve_web.py`, 0 errores de consola, peticiones `index.wasm`, `index.side.wasm`, `index.pck` y `real_politics_native.web.template_release.wasm32.nothreads.wasm`, escena Fase 2 renderizada. Corregido el arranque de `emcc` en Windows (`emcc.exe`); queda regenerar/desplegar el Worker si se publica en `/play/`.
- [ ] Verificar el job Linux de CI con C++23 y actualizar el workflow si algún compilador necesita fallback.
- [ ] Al actualizar a MSVC 14.52+, confirmar que `SConstruct` usa `/std:c++23` sin fallback y que todos los jobs pasan.

### 4. Simulación de mundo y agentes

- [ ] Tick de mundo determinista, planes diarios/objetivos, relaciones y facciones; usar Amiga-Cpp (`eng/core`, `eng/rpg`, `eng/ai`) para lo estructurado y dejar LLM/ADC como capa de excepciones.
- [ ] Medir en PC low-spec, Steam Deck y Ayn Thor 8 GB: tiempo de tick, memoria, latencia del ADC y tamaño de guardado.

### 5. Rendimiento y contenido de assets

- [ ] Medir draw calls/memoria en una escena de pueblo con varios edificios y NPCs; aplicar compresión de texturas Android/Steam Deck y `visibility_range` para LODs.
- [ ] Ampliar variedad (Roque, más tipologías con el atlas `eurotown`, interiores) solo cuando la escena real lo pida; no seguir iterando props simples.

## Próximos pasos inmediatos

1. Probe de Amiga-Cpp ampliado (Save/Quest/GOAP/sim) y Web/WASM local C++23 verificado; comprobar CI/GCC/Clang/NDK y preparar la vertical slice con los tres NPCs y el guardado persistente.
2. Preparar la vertical slice con los tres NPCs y el guardado persistente.
3. Regenerar/desplegar el Worker si se publica en `/play/`; después medir tick/ADC en hardware real.
