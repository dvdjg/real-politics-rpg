# AGENTS.md — Punto de inicio para la IA

Este repositorio es la base de datos viva, lorebook y motor de diseño de uno o varios CRPGs (perspectiva isométrica/cenital con pseudo-3D) que combinan narrativa densa, simulación de gestión/city-builder, simulación con IA de dinámicas humanas y crítica política al estatismo, corporativismo y clientelismo.

## Estructura multi-juego

- `games/<slug>/` contiene un RPG completo y autocontenido (lore, mecánicas, personajes, misiones,
  plantillas, documentación).
- `dev/` contiene archivos de desarrollo, scripts y tooling compartidos.
- Cada juego tiene su propia carpeta; no mezclar contenido entre juegos.

Juego actual: `games/retro_rpg/`.

Proyecto Godot actual: `games/retro_rpg/godot-projects/real-politics/`.

## Objetivo de plataforma y simulación con IA

- Plataformas objetivo: PC low-spec, consolas portátiles chinas de 8 GB de RAM o más con Snapdragon 8 Gen 2 o superior, Steam Deck, móvil Android y navegador. Foco actual de desarrollo: versión PC (Windows/Linux low-spec y Steam Deck; **Steam Deck ejecuta la versión Windows x86_64 mediante Proton**, el build Linux nativo es opcional y no bloqueante), manteniendo todo preparado y compatible con Android (compilación nativa y export Android); la opción navegador se replantea más adelante.
- Motor: Godot 4.8 stable (`E:\Programa\bin\Godot`), renderer Mobile para PC/Steam Deck/Android y override `gl_compatibility` para web. Las salidas de exportación viven en `builds/`, ignorada por Git y con `.gdignore` para que Godot no la escanee.
- Lenguaje principal: C++23 para el núcleo nativo y la inferencia local mediante GDExtension en `gdextension/` (`godot-cpp` 10 API 4.8, `NativeCore`, `NativeLlamaBackend`); GDScript queda como pegamento de escenas, UI y pruebas (`NativeLLMBackend` adapta el wrapper a `LLMBackend`). Ver `dev/cpp.md`.
- Dirección visual confirmada (2026-12-24): perspectiva isométrica moderna con pseudo-3D y ligera perspectiva, geometría libre con rotación y zoom; escenarios complejos con edificios, exteriores e interiores; cutaway de tejados/muros con pista visual mostrando solo la habitación activa; personajes/objetos 3D low-poly con animaciones graciosas y expresivas; iluminación tradicional realista sin cel-shading; protagonista elegible (5 roles iniciales propuestos); MVP de pueblo miniatura con poderes políticos, económicos, sociales, familiares, judiciales, fuerzas del orden, funcionariado y empresas; control táctil Android prioritario y más opciones en PC. Decisiones abiertas en `docs/decisions/direccion_visual_perspectiva.md`.
- **Selección de dispositivos de audio (regla del usuario, 2026-12-24):** toda versión de la app (Windows y resto de sistemas) debe ofrecer un menú para elegir micrófono y altavoces/salida; por defecto se toman los predeterminados del sistema. Para capturar micrófono, `project.godot` debe tener `[audio] driver/enable_input=true` (si falta, la grabación sale en silencio). En voz, no desactivar el LLM como respuesta buena: usar respuesta provisional rápida por reglas (y/o SAPI) solo como argucia de latencia y dejar que el LLM procese y sustituya con la respuesta final válida; las comparaciones de texto son solo para el provisional, guardrails de seguridad o guía de prompt. En la versión definitiva se configura en Ajustes → Audio con opción de restaurar predeterminados; en el banco antiguo de voz (`voice_spike.gd`, `user://voice_spike/audio_devices.cfg`) y en el laboratorio (`voice_lab.gd`, `user://voice_spike/audio_devices_lab.cfg`) está en la propia pantalla de pruebas. El juego no usará micrófono ni TTS (ver conclusión del spike); la regla de selección de dispositivos sigue aplicando al audio general (música/efectos) y a las herramientas legacy de voz. Detalle en `games/retro_rpg/docs/decisions/voz_dialogos_online_editor.md` y `games/retro_rpg/docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc.md`.
- **Diálogo y voz (decisión 2026-12-25):** el spike concluye que hoy no es práctico usar STT/TTS ni IA conversacional local en el juego (latencias altas, baja precisión de comprensión y síntesis, prosodia pobre e inestabilidad). El juego usa **diálogos clásicos preconstruidos** en texto; el **Amo del Calabozo (ADC)** actúa como director/guía offline con propuestas validadas de eventos, quests y opciones de diálogo. Conclusión y arquitectura en `games/retro_rpg/docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc.md`. El laboratorio/banco de voz quedan como evidencia y herramientas de experimentación (`docs/references/voice_lab.md`, `docs/references/voice_spike_pc.md`), fuera del camino del juego. Futuro online: offline-first, minijuegos/quests comunitarias datos primero, editor PC y servidor autoritativo futuro. Ver `docs/decisions/voz_dialogos_online_editor.md` y `roadmaps/roadmap_online_minijuegos_editor.md`.
- Tiempo real confirmado para preparar la futura expansión online. Dispositivo objetivo: Ayn Thor con 8 GB de RAM (~7 GB útiles para el juego, pico de trabajo propuesto ≤6 GB). Plan de validación por 7 spikes en `roadmaps/roadmap_spikes_validacion.md`; servidor Cloudflare inicial documentado en `dev/cloudflare.md`.
- Utility LAN de generación de imágenes/vídeo 2D para pruebas: `\\LEGION\Legion-IA` (ComfyUI/Ollama); documentación local y verificación en `dev/legion_ia.md`.
- Herramientas MCP: `opencode.json` de la raíz configura Godot MCP (KeeVeeG), Godot AI (hi-godot) y Blender MCP (`mcp-for-blender`); addons en `addons/` del proyecto Godot. Ver `dev/mcp.md`.
- Simulación con IA: arquitectura híbrida de capas (datos estructurados + capa cognitiva con LLM opcional + Amo del Calabozo como meta-agente). Los recursos de dominio están en `scripts/core/` y la capa de IA en `scripts/ai/`. Ver `docs/decisions/arquitectura_ia_simulacion.md` y `docs/roadmaps/roadmap_mvp_simulacion_ia.md`. Guardrails de conversación libre y arbitraje del Amo: `games/retro_rpg/docs/decisions/guardrails_conversacion_libre.md`; idea futura (no implementada) de quests generativas: `games/retro_rpg/docs/ideas_to_evaluate/amo_del_calabozo_quests_generativas.md`.
- El backend LLM está desacoplado en `LLMBackend` y por defecto hay fallback por reglas. El Amo del Calabozo solo propone acciones validadas (máximo 2 por tick) y el host las aplica.
- Entorno Godot, SDK de Android, plantillas y comandos de exportación: ver `dev/godot.md`. Entorno Android (Android Studio, NDK, ADB y conexión de dispositivos reales): ver `dev/android.md`. Toolchain C++/GDExtension: ver `dev/cpp.md`. MCP de Godot, Godot AI y Blender: ver `dev/mcp.md`.
- Motor de IA local basado en llama.cpp + GGUF detrás de `LLMBackend`: compilado y enlazado en Windows PC con wrapper C++/GDExtension; spike Fase 5 PC verificado con Qwen2.5-0.5B Q4 y contrato JSON C++23 (`docs/references/local_llm_phase5.md`); pendiente llama.cpp Linux/Android y benchmark en Ayn Thor. Ver `roadmaps/roadmap_motor_ia_local_android_steamdeck.md`.
- Skills locales del repo: `.opencode/skills/npc-memory-contract/SKILL.md` y `.opencode/skills/blender-to-godot-glb/SKILL.md`; ver `dev/HANDOFF.md`.

## Carpetas de un juego

```
games/<slug>/
├── .obsidian/            # Config Obsidian
├── docs/                 # Diseño y documentación de desarrollo
│   ├── roadmaps/         # Roadmaps y planes
│   ├── ideas_to_evaluate/# Ideas pendientes de validar
│   ├── possibilities/    # Posibilidades / ramas a explorar
│   ├── plots_consolidated/   # Tramas ya cerradas y coherentes
│   ├── plots_unconsolidated/ # Tramas en borrador / inconsistentes
│   ├── decisions/        # Decisiones de diseño tomadas
│   └── backlog/          # Tareas pendientes
├── mechanics/            # Mecánicas (city_builder, economy, legal_system)
├── world/                # Lore global (factions, institutions, history_timeline, characters)
├── characters/           # NPCs (companions, elites, citizens)
├── quests/               # Misiones (main_story, side_quests, dynamic_events)
├── templates/            # Plantillas YAML/Markdown
└── godot-projects/       # Proyectos jugables Godot (real-politics/)
```

## Convenciones de contenido

- Todo contenido es Markdown con YAML frontmatter (compatible con Obsidian/Dataview).
- Idioma principal: español.
- Cada entidad tiene un `id` único y estable.
- Las historias de personajes, facciones y grupos deben **encajar entre sí** (consistencia global).
- La memoria es **subjetiva**: la versión del NPC no tiene por qué coincidir con la realidad ni con
  la de otros personajes. Usar `subjective_memory` en `template_npc.md`.
- La **verdad objetiva** vive en `world/history_timeline/timeline_eventos.md`.
- Personalidades variadas: incluir las que propician sistemas socialistas "woke" (identitarios,
  clientelares) y también gente trabajadora y colaboradora.
- Los documentos deben enlazarse estilo Obsidian: usar `[[...]]` (wiki links) para referencias
  entre documentos, para que el vault sea navegable.

## Dónde apuntar cosas durante el desarrollo

- Roadmaps/planes → `docs/roadmaps/`
- Roadmaps generales y transversales del repositorio (nuevas iniciativas, IA generativa en apps web/Android) → `roadmaps/` en la raíz; mantener `roadmaps/INDEX.md` y enlazarlos desde `roadmaps/roadmap_general.md`
- Ideas a evaluar → `docs/ideas_to_evaluate/`
- Posibilidades/ramas → `docs/possibilities/`
- Tramas consolidadas → `docs/plots_consolidated/`
- Tramas en borrador → `docs/plots_unconsolidated/`
- Decisiones tomadas → `docs/decisions/`
- Tareas pendientes → `docs/backlog/`

Si una trama pasa de borrador a consolidada, mover el archivo y actualizar referencias.

## Plantillas

- `templates/template_npc.md` — NPCs (memoria subjetiva + verdad objetiva, relaciones, impacto city-builder).
- `templates/template_quest.md` — Misiones (relato político vs realidad, consecuencias).
- `templates/template_faction.md` — Facciones (poder, presupuesto, discurso vs interés real).
- `templates/template_mechanic.md` — Mecánicas (reglas, modifiers, inmunidad legal).

## Convención de NPCs (obligatoria)

Seguir `docs/decisions/convencion_npcs.md` y `templates/template_npc.md`. Campos YAML obligatorios:
`id`, `name`, `faction`, `social_class`, `ideology`, `public_role`, `hidden_agenda`,
`subjective_memory`, `relationships`, `city_builder_impact`. Campos recomendados: `objective_history`,
`evolution`, `work_activities`, `ideas`, `key_event`, `secret`, `relations_map`,
`trauma_fundacional`, `autoengaño`, `relaciones_familiares_cruzadas`, `anhelo_futuro`.

Secciones Markdown obligatorias: descripción pública, descripción privada/verdad oculta, historia
subjetiva, relaciones, impacto en simulación, verdad objetiva (línea temporal).

Reglas:
1. Toda nueva historia no debe contradecir tramas consolidadas salvo que se documente el cambio
   en `docs/decisions/`.
2. La memoria subjetiva no tiene por qué coincidir con la realidad ni con la de otros NPCs.
3. La verdad objetiva vive en `world/history_timeline/timeline_eventos.md`.
4. Cada NPC tiene un `id` único y estable.
5. Las relaciones deben ser bidireccionales cuando sea relevante.
6. Las facciones deben estar documentadas en `world/factions/` o `world/institutions/`.
7. Preferir editar archivos existentes a crear nuevos; no crear documentación extra no pedida.
8. Incluir vínculo especial (evento clave) y al menos un secreto con consecuencias mecánicas.
9. Actualizar el Mapa de Relaciones Dinámicas (`world/characters/relaciones_dinamicas.md`) por capítulo.

## Metodología de personajes (extraída de Dual)

Ver `docs/decisions/metodologia_personajes_desde_dual.md`. Perfil por capas (datos básicos,
personalidad, relaciones, ocupación, trasfondo/secreto, arco), mapa de relaciones dinámicas central,
vínculos especiales con eventos clave, secretos con consecuencias mecánicas, evolución por
capítulo, interacción con el mundo.

## Psicología de NPCs (trauma, autoengaño, familia, anhelo)

Ver `docs/ideas_to_evaluate/psicologia_npcs_desde_dual.md`. Trauma fundacional con el aparato
del Estado, discrepancia memoria subjetiva vs hechos (autoengaño, rencor disfrazado de idealismo),
redes familiares cruzadas por la grieta política (choque generacional, dependencia cruzada),
anhelos de futuro (escape a autonomía real o ascenso en la cúpula/la castuza).

## Principios y leyes prácticas (referencia para tramas)

Ver `docs/ideas_to_evaluate/principios_leyes_practicas.md` y `docs/roadmaps/roadmap_principios_leyes.md`.
11 principios: Navaja de Occam, Ley de Hofstadter, Navaja de Hanlon, Ley de Parkinson, Principio
de Peter, Ley de Hick, Ley de Goodhart, Efecto Dunning-Kruger, Principio de Pareto, Cerca de
Chesterton, Ley de Brooks. Cada uno debe estar presente en al menos una misión o quest.

## Hábitos cotidianos (referencia para psicología y diálogos)

Ver `docs/ideas_to_evaluate/habitos_cotidianos_poca_inteligencia.md`. 8 hábitos (nunca decir
no sé, primera respuesta, compartir sin leer, sesgo de confirmación, no escuchar, multitarea,
gratificación instantánea, no revisar errores) y hábitos que NO son señal (groserías, hablar
solo, desorden, procrastinar). Aplicación: diseño de NPCs, mecánicas de pensamiento crítico.

## Discurso de Bonifacio (ideas para tramas)

Ver `docs/ideas_to_evaluate/discurso_bonifacio_anti_socialista.md`. 5 capas del iceberg
socialista: corrupción, falta de gestión, ideas fallidas, daño a instituciones, corrupción moral.
Cada concepto debe tener sus propias tramas y misiones independientes.

## Economía y constitución

- Conceptos económicos: curva de oferta/demanda, control de precios, finanzas (personal/
  empresarial/pública), empresario real vs mito inhumano. Ver `mechanics/economy/`.
- Constitución putrefacta vs carta magna auténtica. Ver `mechanics/legal_system/constitucion_maliciosa.md`,
  `mechanics/legal_system/carta_magna_autentica.md`, `docs/plots_consolidated/conclusion_constitucion_putrefacta.md`.

## Coordinación entre agentes e instancias (regla del usuario)

- Antes de abrir un hilo/agente nuevo o tocar una parte del roadmap, consultar `python scripts/tools/agent_coord.py status` y documentación en `dev/coordination.md`.
- Cada agente se identifica (`start-agent --agent ...`, exportar `RP_AGENT_ID`) y **reclama su tarea y rutas** con `agent_coord.py claim` antes de editar; si hay `CLAIM_CONFLICT` no se tocan esas rutas. Se actualiza con `progress --note` y se libera con `release`/`stop-agent`. Las rutas compartidas (`AGENTS.md`, `README.md`, `dev/HANDOFF.md`, `run_tests`, CI, `project.godot`, `roadmaps/**`) requieren claim explícito.
- **Control de instancias**: todo programa abierto se registra en `agent_coord`/`ui_sessions.py`. No se abren instancias nuevas si ya hay una reutilizable para el mismo propósito; no se cierra/relanza una sesión de otro agente o del usuario sin permiso.
- Las pruebas visuales y de jugador en local reutilizan la ventana de juego abierta (`SessionControl` en `127.0.0.1:8766`): `player_simulate.py` y `visual_feedback.py` ejecutan y recargan escenas/scripts dentro de esa misma instancia, que permanece abierta. Solo CI o `--headless` usan workers efímeros registrados; `ui_sessions.py ensure` solo lanza si la ventana se cerró.

## Android Gradle/GDExtension (regla del usuario)

- La extensión Android debe llamarse `lib<nombre>...so` (Godot 4.8 lo exige en Gradle); no quitar el prefijo `lib` de `SConstruct`/`.gdextension`.
- Build/instalación/medición con `python scripts/tools/phase4_android_pipeline.py` (Gradle Build activado en el preset Android; plantilla `android/build` ignorada, se instala con `--install-android-build-template` si falta). Sin dispositivo ADB imprime `ANDROID_DEVICE_PENDING`; con Ayn Thor conectado instala, lanza, recoge logcat + `dumpsys meminfo` + JSONL y exige pico ≤6 GB y 0 errores.
- No versionar `builds/android`, `android/`, APK/AAB ni firmas release; la release Android queda pendiente de dispositivo/keystore.

## Web/WASM y Cloudflare (regla del usuario)

- Exportar Web solo con `python scripts/tools/phase3_web_regenerate.py` (Emscripten **6.0.12** en `E:\Programa\tools\emsdk`, extensión `threads=no`, preset Web con `extensions_support=true`). No compilar plantillas Godot si ya están las `web_dlink_nothreads_*` oficiales.
- El tool parchea temporalmente `project.godot`: retira los autoloads de desarrollo (`MCPRuntime`, `_mcp_game_helper`, `SessionControl`) y vacía `[editor_plugins]` porque el plugin MCP reinyecta `MCPRuntime` (falla en web por `EditorPlugin`); restaura el archivo en `finally`. Excluir `addons/*` y `scripts/dev/*` del PCK. No usar overrides `.web` de autoload.
- `/play/` en Cloudflare debe llevar COOP/COEP/CORP; `index.side.wasm` supera el límite de 25 MiB de Workers Assets: dividir en partes de 12 MiB y concatenarlas en streaming desde el Worker (`deploy/cloudflare/build.mjs` + `src/index.js`).
- Verificar con navegador visible (`agent-browser`) en local y en la URL privada del Worker: 0 errores de consola, petición del `.wasm` de la extensión y flujo de interacción. No commitear builds `builds/web` ni `deploy/cloudflare/public`.

## Pipeline 3D por capas (regla del usuario)

- No pedir a un LLM que «esculpa» anatomía o máquinas desde cero en Python: usar el pipeline por capas documentado en `games/retro_rpg/docs/decisions/pipeline_3d_comfyui_blender_godot.md` y `docs/references/godot_retargeting_3d_pipeline.md`.
- **ComfyUI/storyboard** para referencias y texturas 2D; **Blender** procedural para edificios/props/máquinas con piezas separadas y pivotes correctos (1 m = 1 unidad, base en el suelo); los objetos rígidos se animan por código en Godot, no con keyframes de Blender.
- **Personajes**: base limpia normalizada (pivote en pies), rig humanoid estándar y retargeting Godot con `SkeletonProfileHumanoid` + `BoneMap`; compartir una `AnimationLibrary` entre personajes en vez de duplicar keyframes. Ruta Image-to-3D local pendiente de instalar/validar: evaluar Hunyuan3D/TRELLIS/SF3D y el patrón imagen 2D → malla → Blender MCP → Godot con inferencia en la GPU de Legion (16 GB VRAM), según las pistas de `docs/references/image_to_3d_local_legion.md`; si se usa, pasa por limpieza en Blender y QA visual.
- Comparar licencias/fuentes antes de descargar recursos (preferir CC0; KayKit Adventurers elegido; Mixamo no apto para pipeline offline), fijar commit/SHA256 y conservar licencia/manifiesto. Un comando reproducible: `python scripts/tools/pipeline3d_regenerate.py`; smoke incluido en `run_tests`.
- Todo cambio 3D requiere captura visible + VLM local y, si procede, comparación con storyboard. Los personajes modelados desde storyboards (p. ej. `msh_char_marcelino_lod00.glb`) deben mantener nombres de huesos KayKit para reutilizar `res_rig_kaykit_humanoid.tres` y la librería filtrada `res_anim_humanoid_core.tres`.

## Sesiones UI persistentes (regla del usuario)

- Las sesiones gráficas de Blender y Godot se dejan abiertas para que el usuario pueda ver el avance; no se cierran al terminar una operación ni se relanzan para cada prueba.
- Antes de abrir una instancia UI, comprobar procesos/ventanas existentes con `scripts/tools/ui_sessions.py status` y reutilizar o conectar la sesión abierta (`ensure`); solo relanzar si el usuario la cerró.
- En Blender abierto, reutilizar su servidor MCP local (`localhost:9876`) para ejecutar código en la instancia visible; en Godot, reutilizar editor/ventana de juego abiertos: la ventana de juego expone `SessionControl` (`8766`) para autotest/captura/simulación de jugador y recarga fresca de escenas sin abrir otra instancia; las ejecuciones headless quedan solo para CI/tests efímeros.
- Trazas activas de UI/MCP: las sesiones lanzadas por `ui_sessions.py` escriben stdout/stderr en `games/retro_rpg/godot-projects/real-politics/builds/logs/` (ignorado por Git) y `python scripts/tools/ui_sessions.py trace` verifica puertos MCP y errores conocidos; ejecutarlo tras abrir/operar herramientas y antes de cerrar un turno con sesiones UI.

## Feedback visual, storyboards y simulación del jugador (regla del usuario)

- **Todo cambio visual debe verse y revisarse**: capturar la escena visible (`scripts/tools/visual_feedback.py`), revisarla con el VLM local de Legion-IA (`scripts/tools/vlm_review.py`; `qwen3-vl:8b-instruct-q8_0` en `http://legion:11434` o `http://192.168.1.136:11434`) y contrastar la observación con la captura y el código. No usar APIs de nube para QA visual. Insistir en preguntas concretas y no aceptar la salida del VLM como autoridad única.
- **Storyboards antes de modelar**: escenarios, personajes e interacciones parten de una referencia generada con ComfyUI (`scripts/tools/comfyui_storyboard.py`, FLUX.2 Klein) guardada en `games/retro_rpg/assets_src/storyboards/sb_<dominio>_<tema>_v<NN>.png`; comparar el render con el storyboard (`--preset storyboard_compare`).
- **Personajes humanamente expresivos**: no siempre simpáticos; la personalidad base y el estado de ánimo modulan rostro, postura, gestos, animación y comportamiento (alegría, decepción, melancolía, humillación, altivez, amabilidad, etc.). Revisar expresividad con VLM (`character`/`animation`) sin convertir a todos en caricaturas de una sola emoción.
- **Simulación del jugador**: los flujos de interacción se prueban con eventos sintéticos (`scripts/sim/player_input_simulator.gd`, `scripts/tools/player_simulate.py`, driver `tests/phase2_player_sim.gd`): toque, clic, arrastre, teclas y clic en controles UI; no basta con llamar métodos internos.
- **Logs y trazas**: logs de sesiones/tools en `builds/logs/` (ignorado); `ui_sessions.py` poda los de más de 24 h al ejecutarse y `trace` verifica salud/errores. Informes visuales en `builds/reviews/`. Ante duda, revisar primero logs/informes.
- Proceso completo y límites en `games/retro_rpg/docs/decisions/feedback_visual_expresividad_y_simulacion_jugador.md` y `docs/references/game_programming_vlm.md`.

## Herramientas reutilizables y referencias

- Antes de escribir código para una tarea repetitiva, buscar una tool existente en `scripts/tools/` y ampliarla si es posible; documentar cada tool nueva en `docs/tools/README.md` con parámetros, salidas y dependencias.
- Las tools con UI gráfica (Blender, Godot, navegador) se lanzan visibles para que el usuario pueda verlas; las opciones headless (`--background`, `--headless`) quedan para CI/automatización o petición expresa.
- Si se consulta documentación de internet o de una API relevante, guardar una referencia local en `docs/references/` e indexarla en `docs/references/README.md` (enlazada desde aquí y `dev/HANDOFF.md`).
- Reutilizar código, assets, plantillas y manifiestos existentes antes de duplicarlos.

## Reglas para la IA

1. Leer este archivo y el `README.md` antes de modificar contenido.
2. Mantener coherencia: nuevas historias no deben contradecir tramas consolidadas salvo que se
   documente el cambio en `docs/decisions/`.
3. No inventar URLs ni datos externos; usar solo el lore del repositorio.
4. Al crear archivos, seguir las plantillas y el frontmatter YAML.
5. Preferir editar archivos existentes a crear nuevos; no crear documentación extra no pedida.
6. Validar el resultado con Ollama (visión) cuando haya salida visual; una captura estática no
   basta para movimiento.
7. No commitear cambios salvo que el usuario lo pida explícitamente.
8. Mantener respuestas concisas; no añadir comentarios decorativos. Los contratos de clase y API exigidos por `docs/style/CODE_STYLE.md` (bloques `Para qué sirve`, `Quién la usa`, `Necesita`, `Límites`/`No hace`) son obligatorios y se validan con `python scripts/validate_style.py`.
20. Seguir la guía de estilo de `docs/style/` (`CODE_STYLE.md`, `ASSET_NAMING.md`, `DOC_CONTRACTS.md`); activar una vez por clon `git config core.hooksPath .githooks`. No renombrar assets legacy sin tarea explícita de migración.
21. Crear las tools repetitivas como scripts paramétricos reutilizables en `scripts/tools/` y documentarlas en `docs/tools/README.md`; no lanzar tools con UI gráfica en modo oculto.
22. Documentar hallazgos y APIs relevantes en `docs/references/` (índice en `docs/references/README.md`) para que otros hilos los encuentren a partir de `AGENTS.md`.
9. Al crear NPCs, seguir `docs/decisions/convencion_npcs.md` y `templates/template_npc.md`.
10. Los documentos deben enlazarse estilo Obsidian (`[[...]]`) para navegabilidad.
11. Usar `world/characters/relaciones_dinamicas.md` como mapa central de relaciones.
12. Mantener el índice actualizado: `games/retro_rpg/INDEX.md` y `dev/INDEX.md`.
13. Usar `E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe` para importar, ejecutar en headless y exportar; no quitar `builds/.gdignore` ni mezclar salidas de exportación con fuentes.
14. Mantener `export_presets.cfg` y comprobar que Web y Android siguen exportando tras cambios en scripts o escenas.
15. Si cambia la arquitectura de IA o el alcance del MVP, actualizar `docs/decisions/arquitectura_ia_simulacion.md` y `docs/roadmaps/roadmap_mvp_simulacion_ia.md`.
16. Crear en `roadmaps/` (raíz) los roadmaps generales o transversales que surjan y registrarlos en `roadmaps/INDEX.md`; los roadmaps específicos del juego permanecen en `games/<slug>/docs/roadmaps/`.
17. El núcleo nativo y la inferencia local se escriben en C++23 (GDExtension en `gdextension/`; MSVC `/std:c++23` con toolset 14.52+ o `/std:c++latest` fallback en 14.51; Clang/GCC `-std=c++23`); GDScript queda como pegamento de escenas/UI. Mantener la compilación Android aunque el foco actual sea PC y no versionar binarios de `gdextension/bin/` ni modelos `*.gguf`.
18. Mantener `opencode.json`, addons MCP y `dev/mcp.md` actualizados al cambiar versiones; reiniciar OpenCode/Godot/Blender tras instalar o actualizar addons.
19. Al iniciar un hilo nuevo o en otro entorno, leer `dev/HANDOFF.md` antes de tocar el proyecto; contiene estado, herramientas, comandos y pendientes.

## Herramientas

- Obsidian como editor visual del vault (abrir `games/<slug>`).
- Plugins: Obsidian Git, Dataview, Excalidraw/Canvas, Text Generator/Smart Connections.
- Git para control de versiones.
- Godot 4.8 en `E:\Programa\bin\Godot`; entorno y comandos en `dev/godot.md`.

## Índice de documentación

Ver `games/retro_rpg/INDEX.md` para el índice completo del juego, `dev/INDEX.md` para desarrollo, `dev/HANDOFF.md` para estado y arranque en otro entorno y `roadmaps/INDEX.md` para los roadmaps generales del repositorio.
