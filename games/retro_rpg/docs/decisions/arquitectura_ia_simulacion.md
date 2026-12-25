---
id: "decision_arquitectura_ia_simulacion"
title: "Arquitectura de IA para la simulación de dinámicas humanas"
status: "decision"
---

# Arquitectura de IA para la simulación de dinámicas humanas

## Objetivo y plataformas

El objetivo refinado del repositorio es un CRPG cenital con simulación fuerte de dinámicas humanas mediante IA (conversaciones, relaciones, emociones, rutinas y comportamientos sociales) que combine narrativa densa, gestión/city-builder y crítica política, ejecutable en PC low-spec, consolas portátiles chinas de 8 GB de RAM o más con Snapdragon 8 Gen 2 o superior, Steam Deck, móvil Android y navegador.

El proyecto usa Godot 4.8 stable con renderer Mobile para PC, Steam Deck y Android, y override `gl_compatibility` para web. El proyecto ejecutable vive en `games/retro_rpg/godot-projects/real-politics/` y el entorno de herramientas se documenta en `dev/godot.md` ([[dev/godot|dev/godot.md]]).

## Decisión: híbrido estructurado + LLM + Amo del Calabozo

Se adopta un sistema híbrido de tres capas inspirado en *generative agents* y en el enfoque GARP (agentes generativos dentro de Godot con modelos locales pequeños): una capa de datos estructurados que resuelve la mayor parte del comportamiento sin LLM, una capa cognitiva que consulta al modelo solo cuando hace falta decidir o conversar, y una capa de Dirección (el Amo del Calabozo) que actúa como meta-agente con visión global.

La capa estructurada debe cubrir aproximadamente el 80-90 % del tiempo de simulación: necesidades que decaen, planes diarios, rutinas, relaciones, reglas de affordances y memoria episódica recuperable. El LLM no decide cada tick de cada personaje: solo interviene en personajes activos o cercanos al jugador, en interacciones y en decisiones que lo requieran.

El MVP no integraba todavía un modelo real en la primera fase: `LLMBackend` era una interfaz con implementación vacía y el ciclo de decisión cae a una decisión por reglas. Estado actual (2026-12-24): existe `NativeLlamaBackend` (C++/GDExtension con llama.cpp estático en Windows, API `load_model`/`generate`) y el adaptador GDScript `NativeLLMBackend` que extiende `LLMBackend`; se ha verificado la carga de clases sin modelo GGUF, pero falta probar generación real, rendimiento y los backends de Steam Deck/Linux y Android (OpenCL/Hexagon). Detalle operativo en `dev/cpp.md` y `dev/HANDOFF.md`.

## Actualización 2026-12-25: diálogo clásico + ADC offline

La conversación libre con LLM no será el mecanismo principal de diálogo del juego: el spike de voz mostró latencias altas, baja precisión de STT/TTS y respuestas poco fiables en modelos locales pequeños. El juego usará **diálogos clásicos preconstruidos** (nodos, opciones, condiciones y efectos) y reservará el LLM para el **Amo del Calabozo como director/guía offline**, que recibe un registro estructurado de eventos del protagonista y propone eventos, quests y ramas/opciones de diálogo validadas por el host. Ver [[conclusion_spike_voz_dialogos_clasicos_adc|Conclusión del spike de voz: diálogos clásicos y Amo del Calabozo como director offline]]. Este cambio no elimina el modelo estructurado, los contratos JSON ni el fallback por reglas.

## 1. Capa de datos estructurados: `CharacterProfile`

La estructura exacta está implementada como `Resource` en `scripts/core/character_profile.gd`. Los recursos auxiliares viven en `scripts/core/`: `personality_profile.gd`, `character_needs.gd`, `memory_item.gd`, `character_relation.gd` y `plan_block.gd`.

### Identidad y narrativa base

| Campo | Tipo | Procedencia / plantilla YAML | Uso |
|---|---|---|---|
| `id` | `String` | `id` | Identificador único y estable del NPC. |
| `display_name` | `String` | `name` | Nombre visible. |
| `faction` | `String` | `faction` | Facción o red a la que pertenece o se vende. |
| `social_class` | `String` | `social_class` | Clase social o sector de simulación. |
| `ideology` | `String` | `ideology` | Etiqueta ideológica pública. |
| `public_role` | `String` | `public_role` | Cargo o profesión visible. |
| `hidden_agenda` | `String` | `hidden_agenda` | Motivación real y agenda oculta. |
| `seed_narrative` | `String` | Guion base | Semilla textual que el LLM y el Amo del Calabozo pueden hacer evolucionar. |
| `seed_version` | `int` | Interno | Versión del guion base; se incrementa cuando el director lo reescribe. |
| `trauma_foundational` | `String` | `trauma_fundacional` | Trauma fundacional con el aparato del Estado. |
| `self_deception` | `String` | `autoengaño` | Discrepancia entre memoria subjetiva y hechos. |
| `crossed_family_relations` | `String` | `relaciones_familiares_cruzadas` | Red familiar fracturada por la grieta política. |
| `future_desire` | `String` | `anhelo_futuro` | Anhelo de futuro del personaje. |
| `evolution_arc` | `String` | `evolution` | Arco de evolución narrativa. |
| `work_activities` | `PackedStringArray` | `work_activities` | Trabajo y actividades cotidianas. |
| `ideas` | `PackedStringArray` | `ideas` | Creencias y discursos que profesa. |
| `objective_history` | `Array[Dictionary]` | `objective_history` | Eventos de la línea temporal objetiva que le afectaron. |
| `subjective_memory` | `Array[Dictionary]` | `subjective_memory` | Versión subjetiva de eventos pasados (memoria estática de lore). |
| `city_builder_impact` | `Dictionary` | `city_builder_impact` | Edificio, dependencia económica e impacto en simulación. |

`subjective_memory` guarda la memoria de lore de la plantilla; la memoria episódica dinámica que crece durante la partida vive en `memory_stream`.

### Personalidad: `PersonalityProfile`

Ejes graduados de 0.0 a 1.0 salvo el eje político, que va de -1.0 (mercado libre) a 1.0 (estatismo):

- Big Five: `openness`, `conscientiousness`, `extraversion`, `agreeableness`, `neuroticism`.
- Ejes propios: `ambition`, `loyalty`, `clientelism_tendency`, `impulsivity`, `statism_axis`.

### Necesidades: `CharacterNeeds`

Seis necesidades con valor de satisfacción entre 0 y 100, donde un valor bajo es urgente: `hunger`, `rest`, `social`, `achievement`, `control`, `security`. `advance(sim_minutes)` aplica un decaimiento por hora (`DECAY_PER_HOUR`) y `most_urgent()` devuelve la necesidad que exige atención antes.

### Emociones, metas y frustraciones

`emotions` es un `Dictionary` con `joy`, `fear`, `anger`, `sadness` y `trust` en rango -1.0 a 1.0. Las metas se separan en `goals_short_term` y `goals_medium_term` (`PackedStringArray`), y las frustraciones en `frustrations`.

### Memoria episódica: `MemoryItem`

Campos: `id`, `sim_minute`, `kind` (`episodic`, `action`, `dialogue`, `reflection`...), `content`, `importance` (1-10), `emotional_valence` (-1 a 1), `participants`, `embedding` (`PackedFloat32Array`) y `last_recalled_minute`.

La recuperación usa `retrieval_score(now_minute, query_similarity, half_life_minutes)` con peso 0.5 para similitud de consulta, 0.3 para recencia con semivida de 1440 minutos de simulación y 0.2 para importancia. Mientras no haya embeddings reales, la similitud se calcula de forma léxica en `AgentDecisionCycle`.

### Relaciones: `CharacterRelation`

`relationships` es un `Dictionary` de `target_id` a `CharacterRelation` con `trust` (-100 a 100), `affection` (-100 a 100), `familiarity` (0 a 100), `debt` (-100 a 100), `rivalry` (0 a 100), `public_perception`, `private_perception` y `last_updated_minute`. Deben mantenerse bidireccionales cuando el cambio sea relevante, actualizando también el recurso del NPC objetivo.

### Plan diario y estado de ejecución

Cada bloque de `daily_plan` es un `PlanBlock` con `start_minute`, `end_minute`, `activity`, `location_id`, `priority` (1-10) y `flexible`. El estado de ejecución se guarda en `CharacterProfile`: `current_location_id`, `current_activity`, `is_active` y `director_overrides` (ajustes temporales aplicados por el Amo del Calabozo).

## 2. Flujo del ciclo de decisión de un agente

El flujo está implementado en `scripts/ai/agent_decision_cycle.gd` (`AgentDecisionCycle.run`). Un ciclo completo sigue estos pasos:

1. **Disparador**: el mundo indica por qué se evalúa al personaje (`Trigger`: `SCHEDULED`, `NEED_THRESHOLD`, `INTERACTION`, `PLAN_BROKEN`, `DIRECTOR_NUDGE`).
2. **Percepción**: `perceive()` filtra las acciones disponibles en el contexto (`available_actions`) y deja como máximo 8 affordances. Si el contexto no aporta ninguna, usa acciones básicas (`wait`, `work`, `talk`, `rest`).
3. **Recuperación de memoria**: `retrieve_memories()` puntúa el `memory_stream`, selecciona como máximo 8 recuerdos y actualiza `last_recalled_minute`. Antes de consultar al modelo, el mundo ya ha reducido el espacio de decisión.
4. **Construcción del prompt comprimido**: `build_prompt()` devuelve un diccionario, no un texto gigante, con sistema, resumen del personaje, personalidad, metas/necesidades, líneas de memoria recuperada, relaciones resumidas, contexto de mundo, acciones permitidas y esquema de respuesta esperado.
5. **Consulta al backend**: si `LLMBackend.is_available()` es cierto, se llama a `request_decision(prompt)`; si falla o no hay backend, se usa `_fallback_decision()` basado en reglas y en la necesidad más urgente.
6. **Respuesta estructurada**: el modelo debe devolver JSON con `action`, `target_id` opcional, `dialogue`, `emotion_delta`, `need_delta`, `relation_deltas` y `memory_summary`.
7. **Validación**: `validate_decision()` comprueba que la acción elegida esté entre las permitidas; limita el diálogo a 500 caracteres; acota `emotion_delta` a -1..1, `need_delta` a -25..25 y cada delta de relación a -25..25; descarta claves y tipos inválidos.
8. **Aplicación**: `apply_decision()` actualiza emociones, necesidades, relaciones, ubicación y actividad, y añade una nueva `MemoryItem` si hay resumen de memoria.
9. **Trazabilidad**: `run()` devuelve backend usado, acciones consideradas, ids de memorias recuperadas, prompt y decisión final para depuración y UI.

En producción el paso 5 debe ser asíncrono y no bloquear el hilo principal. Solo los personajes activos o cercanos al jugador usan LLM completo; el resto usa necesidades, planes y reglas. Las decisiones pueden anticiparse y cachearse por estado, y el reloj de simulación es ajustable.

## 3. Modelado del Amo del Calabozo (`DirectorAgent`)

El Amo del Calabozo es un meta-agente de Dirección, no un NPC. Está implementado en `scripts/ai/director_agent.gd`.

### Qué ve

`collect_view()` construye un resumen acotado del mundo: minuto de simulación, capítulo, hilos narrativos con su estado, tensión y minutos sin avance, ids de hilos estancados, hasta 12 fichas resumidas de personajes relevantes, hasta 10 eventos clave recientes, contexto del jugador, motivo del disparo y cadencia de pulso y revisión profunda.

Cada ficha de personaje incluye solo `id`, nombre, ubicación, actividad actual, emociones, necesidad más urgente, frustraciones, hasta tres metas a corto plazo, agenda oculta, versión del guion base y último recuerdo. El director no recibe el `memory_stream` completo, la biografía completa ni el historial de decisiones de cada agente; trabaja con resúmenes para ahorrar contexto y latencia.

### Con qué frecuencia actúa

La cadencia por defecto es configurable: pulso cada 60 minutos de simulación, revisión profunda cada 360 minutos, y actuación inmediata si el mundo aporta un `trigger_reason` o si algún hilo activo lleva 240 minutos o más sin avanzar. Cada tick del director puede aceptar como máximo 2 acciones. Los valores viven como variables de `DirectorAgent` y deben ajustarse con pruebas en hardware objetivo.

### Qué acciones puede tomar

Todas las acciones entran por `validate_actions()` con lista blanca de tipos, referencias a personajes conocidos, límites de longitud y registro en `intervention_log`. El director propone acciones validadas y el host de simulación las aplica; no modifica el mundo directamente desde el modelo. Las acciones permitidas son:

- `inject_event`: inyecta un evento (`event_type`, `target_ids`, `severity` 0-3, `payload`, `duration_minutes`).
- `nudge_goal`: empuja una meta o prioridad de un personaje (`character_id`, `goal`, `priority` 1-10, `duration_minutes`).
- `rewrite_seed`: parchea el guion base de un personaje (`character_id`, `patch`, siempre con `preserve_objective_history=true`).
- `introduce_character`: añade un personaje nuevo con `character_seed` (id, nombre y `seed_narrative` obligatorios) y `location_id`.
- `adapt_character`: adapta un personaje existente mediante `changes` o `patch`.
- `force_encounter`: fuerza un encuentro entre al menos dos personajes conocidos en un `location_id`.
- `adjust_parameter`: ajusta temporalmente un parámetro de personalidad, necesidad o emoción de la lista blanca (`value` entre -100 y 100, duración 1-10080 minutos).
- `no_op`: no intervenir.

Reglas de salvaguarda: no contradecir hechos consolidados de `world/history_timeline/timeline_eventos.md`, no superar las 2 acciones por tick, no borrar el historial objetivo al reescribir una semilla y dejar rastro en el log de intervenciones.

### Conversación libre con el jugador y arbitraje

La conversación libre con el jugador se gobierna con un contrato por NPC (hilos de quest, anclas temáticas, estilo de reconducción, paciencia, límites de conocimiento y seguridad), filtros de entrada/salida y un evento `ConversationTurn` por intercambio. El Amo escucha todas las conversaciones mediante resúmenes y banderas (no manda cada línea al LLM), y solo arbitra en modos acotados: redirección suave con `nudge_goal`/ajustes pequeños, intervención diegética con `inject_event`/`force_encounter`, o árbitro duro ante contradicción de canon, seguridad o bloqueo; máximo 2 acciones por tick y sin reescribir la línea temporal objetiva. El rechazo a preguntas meta («eres un personaje de un videojuego») se hace en personaje, con humor breve y sin recompensar la insistencia; el abuso se corta con plantilla segura y moderación fuera de juego. Detalle completo y estado de implementación en [[guardrails_conversacion_libre|Guardrails de conversación libre y papel del Amo del Calabozo]].

## Estrategia de modelos y rendimiento

La referencia es GARP y los sistemas de *generative agents*: modelos pequeños cuantizados en Q4/Q5 para agentes normales (rango objetivo 0.5B-3B) y, para el Amo del Calabozo, el mismo modelo, uno algo mayor o un backend remoto si hace falta más calidad narrativa. En PC, Steam Deck y Android de gama alta se prioriza inferencia local; en navegador se puede usar backend remoto ligero o inferencia local futura con WebGPU, manteniendo siempre el modo estructurado como respaldo.

Las compensaciones de rendimiento que deben respetarse son: filtrar acciones antes de preguntar al modelo (de 50+ a 3-8), anticipar decisiones y ajustar el reloj de simulación, usar caché multinivel y compresión de prompts, y reservar el LLM completo para personajes activos o cercanos al jugador. Las cifras concretas de RAM y latencia se medirán en Snapdragon 8 Gen 2 con 8 GB y en Steam Deck; no se darán por buenas sin benchmark.

## Puntos abiertos

- Definir si el MVP usa backend remoto simulado o un modelo local concreto y medir su huella en 8 GB.
- Elegir la vía de integración local (GDExtension tipo llama.cpp/NobodyWho u Ollama en prototipo) y el formato de embeddings.
- El plan del motor local compartido (llama.cpp + GGUF, backends Vulkan/CPU en PC/Steam Deck y Hexagon/OpenCL/CPU en Android, con wrapper C++ y GDExtension; foco actual PC y compilación Android preparada) está en `roadmaps/roadmap_motor_ia_local_android_steamdeck.md` ([[roadmap_motor_ia_local_android_steamdeck|roadmap_motor_ia_local_android_steamdeck]]). El esqueleto C++ base está en `gdextension/` y su toolchain en `dev/cpp.md`.
- Definir el formato de guardado y el conversor de fichas Markdown del vault a `CharacterProfile` `.tres`/JSON.
- Ajustar cadencias del director y umbrales de estancamiento con pruebas de juego reales.
- **Idea futura a evaluar (no MVP)**: que el Amo del Calabozo genere quests, aventuras y tramas nuevas usando los personajes existentes del lore; ver [[../ideas_to_evaluate/amo_del_calabozo_quests_generativas|Idea futura: el Amo del Calabozo como creador de quests]]. Cualquier experimento exigirá canon primero, propuestas validadas por el host y control de autoría.

## Referencias externas evaluadas (2026-12-24)

Se revisaron propuestas de Gemini; se toman ideas, no dependencias:

- `Adriankhl/godot-llm` (C++, Godot, 252★, último push 2024-06): wrapper llama.cpp con nodos de generación, embeddings y `LlmDB`/RAG. Buena referencia para embeddings/base vectorial futura, pero anticuado frente a Godot 4.8/llama.cpp actual; nuestra vía es la GDExtension propia (`NativeLlamaBackend`/`NativeCore`).
- `code-forge-temple/local-llm-npc` (C#/Godot 4.4 Mono, 55★): NPC offline con Ollama/Gemma; patrón offline-first válido, pero C# y Ollama no encajan con nuestro stack C++/GDScript+llama.cpp; no se adopta.
- `pranav11024/GenAI-Text-Based-RPG-with-NPCs` (Python, 4★): lanza `llama-cli` como subproceso y guarda JSON; útil solo como ejemplo mínimo de estado/personalidad; no apto para producción ni rendimiento.
- `vossenwout/llm-rpg` (Python, 71★): LLM como juez/narrador en batallas con Ollama/Groq; conceptualmente cercano al director, pero sin nuestra puerta determinista; no se adopta.
- `subho004/llm-rpg-world-simulator` (Python/FastAPI/Gemini, 2★): el más alineado; el LLM emite intenciones/diffs JSON que pasan por `DiffApplier` con listas blancas/clamps, fallback determinista (`FakeLLMClient`), snapshots, rumores y “Why?” inspector (última razón/memorias del NPC). Se adoptan como ideas futuras: inspector de decisión/motivos, mapa de propagación de rumores, snapshot/restore y auto-tick; su lógica ya está cubierta en parte por `AgentDecisionCycle`/`DirectorAgent`.
- `WhiteGiverMa/godot-mcp` (TypeScript, 1★): variante personal de MCP; nuestros addons verificados (KeeVeeG/godot-mcp + hi-godot/godot-ai) son más maduros; no se añade.
- Tema `ai-npcs`: útil para muestrear ideas de throttling/caché/voz; sin adopción directa.

Patrón reforzado: el modelo nunca muta el estado directamente; toda salida pasa por validación determinista, con fallback por reglas y trazabilidad. El detalle de voz/online está en `docs/decisions/voz_dialogos_online_editor.md`.

Ver [[roadmap_mvp_simulacion_ia|Roadmap del MVP]] para el alcance mínimo y las fases.
