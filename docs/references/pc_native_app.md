# Aplicación nativa PC — Fase 6 (2026-12-24)

Referencia de la exportación Windows x86_64 del mini-juego, su HUD de simulación y la integración del LLM local en el ejecutable nativo. El foco es la app PC/Steam Deck; Android y Web se mantienen aparte.

## Preset y herramienta

- `games/retro_rpg/godot-projects/real-politics/export_presets.cfg` añade `Windows Desktop` (x86_64, release, `custom_features="pc_app"`, `binary_format/embed_pck=true`, salida `builds/windows/real-politics.exe`), excluyendo `addons/*,scripts/dev/*`.
- `scripts/tools/phase6_pc_export.py` compila la GDExtension Windows release (llama.cpp estático + `NativeDecisionContract`), retira temporalmente los autoloads de desarrollo `MCPRuntime`, `_mcp_game_helper` y `SessionControl` de `project.godot` durante `--import`/`--export-release` y restaura el archivo en `finally`. Verifica el `.exe` exportado con `-- --pc-autotest` y `-- --autotest`.
- El `.exe` y el PCK incrustado no se versionan (`builds/` ignorado). La extensión nativa release se enlaza desde `gdextension/bin/windows/`. El preset incluye `data/lore_npcs/*.md` en el PCK (`include_filter`).

## App nativa PC dentro de `phase2_scene.gd`

- Se activa con la feature `pc_app` (preset Windows), `RP_PC_MODE=1` en desarrollo o `--pc-autotest`; no cambia el flujo de los smokes/player-sim existentes.
- HUD lateral: reloj de simulación (`Día · HH:MM · velocidad/pausa`), estado del LLM local (`activo`/fallback por reglas), necesidades de Marcelino (hambre, descanso, social, logro), botón `Turno de Marcelino` (pasa a `Cancelar pensamiento` mientras el worker está activo), pausa/velocidad `x1/x4/x12` y botones `Guardar`/`Cargar`.
- Tick real: `_process` avanza minutos de simulación, decae las necesidades con `CharacterNeeds.advance()` y actualiza el HUD. El botón de turno con LLM lanza `AgentDecisionCycle.run()` en un `Thread` de Godot y el hilo principal sigue pintando y puede cancelar; `NativeLlamaBackend.request_cancel()` usa un flag atómico que el bucle de tokens de llama.cpp consulta en cada paso (la cancelación provoca fallback determinista si no hay JSON válido). Sin modelo, el turno es síncrono por reglas. El perfil de Marcelino incluye personalidad, necesidades, emociones, dos recuerdos y relación con `player`.
- LLM local: `NativeLLMBackend` construye un prompt ChatML de Qwen2.5 con el contexto compacto y una gramática GBNF dinámica para las acciones disponibles; `NativeDecisionContract` (C++20) valida la salida. Si no hay modelo, la configuración falla, la gramática no está disponible o el contrato rechaza la respuesta, el ciclo devuelve `rule_based_fallback` y el juego sigue.
- Resolución del modelo: `RP_LLM_MODEL`/`PHASE5_MODEL`, `user://models/qwen2.5-0.5b-instruct-q4_k_m.gguf`, `builds/models/` del repo en desarrollo y `../../../../../builds/models/` relativo al `.exe` exportado. El GGUF no se empaqueta en el PCK.
- Lore Markdown: `scripts/tools/export_lore_npcs.py` selecciona 12 NPCs de `games/retro_rpg/characters/citizens/`, valida su frontmatter con PyYAML, copia el Markdown intacto a `data/lore_npcs/` y genera `manifest.json` (origen, id, SHA-256) y `profiles.json` (frontmatter normalizado para el PCK, porque el parser GDScript de Markdown falló al ejecutarse desde el `.exe` exportado). `NpcLoreLoader.load_directory("res://data/lore_npcs")` carga `profiles.json` y construye `CharacterProfile` con identidad, facción, rol, agenda oculta, trauma/autoengaño, actividades, ideas, memoria subjetiva y relaciones; si no existe el bundle, cae al parser de frontmatter Markdown en runtime (usado en desarrollo). El HUD muestra `Lore: 12 NPCs · 12 recuerdos`; el perfil de Marcelino sigue siendo el activo del turno. El botón `Pulso del Amo del Calabozo` ejecuta `DirectorAgent.run_tick` con un hilo estancado y muestra `Amo: N acción(es) [tipo] · backend=...`; en la app PC usa el mismo `NativeLLMBackend` con ChatML compacto (resumen de personajes, hilos estancados, eventos y motivo) y gramática GBNF para `{"actions":[...]}` (`nudge_goal`/`no_op` con ids conocidos, o `inject_event` si no hay personajes). `DirectorAgent.validate_actions` valida tipos, ids y máximo 2 acciones/tick; si el modelo no da una acción válida y hay estancamiento, cae a `rule_based_fallback` (`nudge_goal`/`inject_event`). Falta usar los 12 perfiles en el turno/selector y pasar el contrato del Amo a C++20.
- Los `llama.cpp` logs van a stdout/stderr; `run_tests.ps1` tolera stderr nativo durante el smoke PC para no confundirlo con un fallo.
- Guardado (`save_game`/`load_game`): conserva favor/interacciones/dato/puerta/posición y añade `sim` (día y minuto flotante) y `marcelino` (necesidades, emociones, actividad, ubicación, recuerdos y relación con el jugador). Los guardados v1 antiguos sin esas claves siguen cargando.

## Evidencia

- `python scripts/tools/phase6_pc_export.py --skip-ext --visible-screenshot` → `PHASE6_PC_EXPORT_OK exe=games/.../builds/windows/real-politics.exe bytes=105769672` (luego `real-politics-v2.exe` 105.772.424 con ajustes de voz); (`--voice-spike` añade la escena de voz documentada en `voice_spike_pc.md`); `PC_APP_SMOKE_OK sim_minute=600 backend=llm action=wait llm_loaded=true async_tested=true lore_npcs=12 director_actions=1 director_backend=llm`; `PC_APP_ASYNC_OK backend=rule_based_fallback action=talk`; `PHASE2_SMOKE_OK` en el `.exe` exportado; captura visible `builds/reviews/pc_native_exported.png`.
- Desarrollo visible (`RP_PC_MODE=1 RP_PC_SCREENSHOT=...`) → `PC_APP_SCREENSHOT_OK`; captura `builds/reviews/pc_native_app_v2.png` con el diálogo `Marcelino [llm/wait]: «El ciudadano espera junto a la puerta del ayuntamiento.»`.
- `scripts/run_tests.ps1` → `NPC_LORE_LOADER_OK count=12 memories=12 relations=11`, `DIRECTOR_AGENT_SMOKE_OK actions=1 max=2 backend=rule_based_fallback type=nudge_goal`, `PC_APP_SMOKE_OK ... director_actions=1 director_backend=llm` y `TESTS_OK`; CI añade los pasos de lore, Director y native PC app smoke (sin modelo, backend por reglas).
- El `--autotest` de Fase 2 sigue pasando en editor y en el ejecutable exportado; el player-sim conserva sus marcas.

## Steam Deck / Proton (decisión 2026-12-24)

- Objetivo para Steam Deck: ejecutar la **versión Windows x86_64** de `builds/windows/real-politics.exe` mediante **Proton** (Steam Deck es Linux x86_64 con Proton; el renderer Mobile usa Vulkan y la GDExtension release incluye llama.cpp estático CPU/AVX2). No se exige un build Linux nativo como requisito; el preset Linux nativo queda opcional y no iniciado.
- Empaquetado previsto: copiar el `.exe` (PCK incrustado) y la DLL de GDExtension release a la biblioteca de Steam y añadirlo como juego no-Steam; el GGUF se descarga aparte o se copia a `builds/models/`/`user://models/` (no va en el PCK). Aún no se ha probado en Steam Deck físico ni en un entorno Proton de este equipo: es una validación pendiente, no un resultado.
- La ruta `OS.get_executable_path().get_base_dir().path_join("../../../../../builds/models/")` está pensada para el layout repo; en Steam Deck habrá que definir `RP_LLM_MODEL` o colocar el GGUF en `user://models/qwen2.5-0.5b-instruct-q4_k_m.gguf`.

## Comandos

```powershell
python scripts/tools/phase6_pc_export.py
python scripts/tools/phase6_pc_export.py --skip-ext --visible-screenshot
$env:RP_PC_MODE="1"; & "E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe" --path games\retro_rpg\godot-projects\real-politics --scene res://scenes/scn_town_phase2_smoke.tscn
```

```bash
RP_PC_MODE=1 "E:/Programa/bin/Godot/Godot_v4.8-stable_win64_console.exe" --path games/retro_rpg/godot-projects/real-politics --scene res://scenes/scn_town_phase2_smoke.tscn
```

## Límites y siguientes pasos

- El turno LLM ya usa worker/cancelación cooperativa; la cancelación no interrumpe el prompt decode (solo el bucle de generación) y el modelo sigue siendo el 0.5B; falta medir latencia percibida y añadir timeout duro.
- Solo existe preset Windows x86_64; Linux/Steam Deck y el empaquetado de modelos/descarga bajo demanda quedan pendientes.
- El guardado PC persiste reloj, necesidades, emociones, recuerdos y relación de Marcelino; falta persistir también el estado de la escena/otros NPCs y usar los 12 perfiles del lore en la simulación/Director (por ahora se cargan y validan, pero el turno activo sigue siendo Marcelino).
- Hay 12 NPCs del lore cargados como `CharacterProfile`; solo Marcelino está activo en el turno/escena (falta selector/más personajes en escena y persistir el estado de los 12). El Amo del Calabozo ya usa el LLM local con GBNF y fallback; falta el contrato C++20 y la ejecución asíncrona del pulso.
- Calidad del modelo 0.5B: respuestas JSON válidas por gramática, pero elección de acción y diálogo pobres; el fallback por reglas sigue siendo la red de seguridad.
