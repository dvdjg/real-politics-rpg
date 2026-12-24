---
name: npc-memory-contract
description: Use when designing, editing, validating or debugging NPC decisions, LLM prompts, memory/relationship mutations, JSON outputs, fallback rules or director interventions in Real Politics. Covers CharacterProfile, CharacterNeeds, CharacterRelation, MemoryItem, AgentDecisionCycle, DirectorAgent, LLMBackend and NativeLLMBackend.
---

# NPC memory contract

## Cuándo usar esta skill

Úsala cuando el trabajo afecte al contrato entre la simulación y un LLM o a la mutación del estado social de un NPC: esquema JSON de decisión, prompt comprimido, validación, memoria episódica, relaciones, necesidades, emociones, plan diario, director o fallback por reglas.

No la uses para equilibrar contenido narrativo puro ni para editar lore sin tocar código; en ese caso sigue las convenciones de `games/retro_rpg/docs/decisions/convencion_npcs.md` y `templates/template_npc.md`.

## Fuentes canónicas

- Recursos de dominio: `games/retro_rpg/godot-projects/real-politics/scripts/core/character_profile.gd`, `character_needs.gd`, `character_relation.gd`, `memory_item.gd`, `personality_profile.gd`, `plan_block.gd`.
- Ciclo de agente: `games/retro_rpg/godot-projects/real-politics/scripts/ai/agent_decision_cycle.gd`.
- Director: `games/retro_rpg/godot-projects/real-politics/scripts/ai/director_agent.gd`.
- Backends: `llm_backend.gd` (interfaz GDScript), `scripts/ai/native_llm_backend.gd` (adaptador al wrapper C++ `NativeLlamaBackend`).
- Wrapper nativo: `games/retro_rpg/godot-projects/real-politics/gdextension/src/native_llama_backend.cpp`.
- Decisión de arquitectura: `games/retro_rpg/docs/decisions/arquitectura_ia_simulacion.md`.
- Roadmap del runtime local: `roadmaps/roadmap_motor_ia_local_android_steamdeck.md`.

## Reglas del contrato

1. **Solo se muta estado después de validar.** Un LLM no escribe directamente `CharacterProfile`, relaciones ni banderas del mundo. `AgentDecisionCycle.validate_decision()` y `DirectorAgent.validate_actions()` son la frontera de confianza.
2. **La acción debe estar en la lista permitida.** El agente elige únicamente un `id` de `allowed_actions`; si llega otro, se usa el fallback permitido o la primera acción válida, nunca una acción inventada por el modelo.
3. **El fallback por reglas siempre existe.** Si no hay backend, el modelo falla, devuelve JSON inválido o no está cargado, `AgentDecisionCycle` debe seguir funcionando sin LLM.
4. **Memoria estática y memoria episódica están separadas.** `subjective_memory` guarda la versión de lore; `memory_stream` es la memoria episódica dinámica que crece durante la partida. No mezclarlas ni duplicar `MemoryItem` sin motivo.
5. **La verdad objetiva no se reescribe desde el LLM.** Los eventos consolidados viven en `world/history_timeline/timeline_eventos.md`. El director puede proponer `rewrite_seed` con `preserve_objective_history=true`, pero no alterar hechos objetivos.
6. **Relaciones bidireccionales cuando sea relevante.** Un cambio de `CharacterRelation` de A hacia B debe valorar actualizar la relación recíproca mediante el sistema de mundo; el episodio actual usa `get_or_create_relation(target_id)`.
7. **Los valores están acotados en código.** No confiar en que el modelo respete rangos: aplicar los `clamp` de `validate_decision()` y `apply_decision()`.
8. **La subjetividad puede contradecir.** Dos NPCs pueden recordar el mismo suceso de forma incompatible sin que el motor lo trate como error de validación; esa discrepancia es contenido, no un fallo del contrato. La verdad objetiva sigue viviendo en `world/history_timeline/timeline_eventos.md`.
9. **Lo institucional no se cambia desde el LLM.** El modelo no modifica por sí solo leyes, presupuestos, el timeline objetivo ni banderas de `quests/main_story`; debe existir una acción/regla de juego explícita que el host valide y aplique.

## Contrato de salida del agente

El modelo debe devolver un único objeto JSON con esta forma (los campos opcionales pueden omitirse, pero si aparecen deben respetar tipo y rango):

```json
{
  "action": "talk",
  "target_id": "lucia_varela",
  "dialogue": "Texto breve en personaje.",
  "emotion_delta": {"joy": 0.0, "fear": 0.0, "anger": 0.0, "sadness": 0.0, "trust": 0.0},
  "need_delta": {"hunger": 0, "rest": 0, "social": 0, "achievement": 0, "control": 0, "security": 0},
  "relation_deltas": [
    {"target_id": "lucia_varela", "trust": 0, "affection": 0, "familiarity": 0, "debt": 0, "rivalry": 0}
  ],
  "memory_summary": "Resumen breve si la acción merece recuerdo."
}
```

Límites actuales que no se deben relajar sin actualizar código y documentación:

| Campo | Tipo | Límite / regla |
|---|---|---|
| `action` | string | Debe coincidir con un `allowed_actions[].id`; máximo 8 acciones consideradas. |
| `target_id` | string | Opcional; si se usa, referencia a personaje/objetivo conocido. |
| `dialogue` | string | Máximo 500 caracteres. |
| `emotion_delta` | objeto | Claves `joy`, `fear`, `anger`, `sadness`, `trust`; cada delta entre -1 y 1. |
| `need_delta` | objeto | Claves `hunger`, `rest`, `social`, `achievement`, `control`, `security`; cada delta entre -25 y 25. |
| `relation_deltas` | array | Hasta 8; `target_id` obligatorio; claves `trust`, `affection`, `familiarity`, `debt`, `rivalry` entre -25 y 25 por delta. |
| `memory_summary` | string | Si no está vacío, se crea un `MemoryItem` nuevo (`kind="action"`). |

Reglas de recuerdo: la recuperación usa como máximo 8 recuerdos; se ordena por similitud (0.5), recencia con semivida de 1440 minutos (0.3) e importancia (0.2). Si cambias pesos, estados o claves, actualiza `memory_item.gd`, `agent_decision_cycle.gd` y la documentación de arquitectura.

## Contrato de salida del director (Amo del Calabozo)

El director propone como máximo **2 acciones por tick**:

```json
{
  "actions": [
    {
      "type": "nudge_goal",
      "character_id": "diego_varela",
      "goal": "Buscar un cliente para reabrir el taller",
      "priority": 7,
      "duration_minutes": 240,
      "reason": "Hilo estancado sin avance."
    }
  ]
}
```

Tipos permitidos actuales: `inject_event`, `nudge_goal`, `rewrite_seed`, `introduce_character`, `adapt_character`, `force_encounter`, `adjust_parameter`, `no_op`. Cada tipo tiene campos obligatorios y límites en `_validate_action()`; los parámetros de `adjust_parameter` salen de `ALLOWED_PARAMETERS` y duran entre 1 y 10080 minutos. No añadir tipos sin actualizar `DirectorAgent`, la documentación y una prueba de validación.

## Flujo de trabajo al cambiar el contrato

1. Leer `arquitectura_ia_simulacion.md` y el código de `scripts/ai/` implicado.
2. Actualizar primero la estructura GDScript/C++ y los límites; después el prompt (`build_prompt`) y el esquema esperado.
3. Mantener compatibilidad con `LLMBackend` (`request_decision(prompt)` y `request_director_actions(prompt)`); el adaptador nativo no debe cambiar la interfaz que consume `AgentDecisionCycle`.
4. Añadir o ajustar validación para entradas malformadas: JSON inválido, tipo incorrecto, acción no permitida, delta fuera de rango, target vacío y respuesta con texto alrededor del JSON.
5. Verificar el fallback sin modelo y con backend simulado o stub.
6. Ejecutar la comprobación de humo de Godot (`dev/godot.md`) y mantener la compilación Android aunque el foco sea PC (`dev/cpp.md`).
7. Si cambia el alcance o la arquitectura de IA, actualizar `games/retro_rpg/docs/decisions/arquitectura_ia_simulacion.md` y el roadmap correspondiente.

## Lista de comprobación

- [ ] ¿La salida se valida antes de aplicar cualquier cambio?
- [ ] ¿Se respetan las 8 acciones/8 recuerdos y los límites numéricos?
- [ ] ¿El fallback por reglas funciona sin LLM?
- [ ] ¿Se distingue memoria subjetiva de memoria episódica y verdad objetiva?
- [ ] ¿Las relaciones relevantes son bidireccionales?
- [ ] ¿El prompt sigue siendo compacto y sin volcar todo el estado?
- [ ] ¿El código compila en PC y Android?
- [ ] ¿Se actualizó la documentación de arquitectura si cambió el contrato?

## Extensiones evaluadas, no implementadas todavía

Estas ideas (propuestas externas/Gemini) son razonables como evolución, pero **no forman parte del contrato actual**; no añadirlas al prompt ni al código sin actualizar primero los recursos, la validación, la documentación y las pruebas:

- `dialogue_line` ↔ campo actual `dialogue`; `npc_id` ↔ `id`.
- `stance_shift` ↔ combinar `emotion_delta` y `relation_deltas` (`trust`, `affection`, `debt`, `rivalry`).
- `memory_update` ↔ `memory_summary` + `MemoryItem`; `distortion_tag` (`official_narrative`, `family_loyalty`, `scapegoat`, `witness`) y `confidence` (0..1) son metadatos futuros para la memoria subjetiva.
- `tone` (`neutral`, `loyalist`, `resentful`, `cynical`, `fearful`) y `rumor_generated` (texto, objetivo, canal) requerirían ampliar el esquema de decisión y/o una acción/tipo de memoria nuevo.
- `save_state`, `world_truth`, `argumentario_activo`, `district_state` **no existen** como identificadores en el código actual; no inventarlos en prompts ni validaciones.
- Buenas prácticas futuras a incorporar con código real: rechazo estricto de claves desconocidas (hoy se sanean las conocidas y se ignoran las demás), registro de `source_model`, cuantización y `prompt_hash` para reproducir playtests, y presupuesto de contexto con 2–3 recuerdos relevantes por caso (hoy el máximo es 8).

## Errores frecuentes a evitar

- Aceptar una acción no incluida en `allowed_actions` porque el modelo “tenía buenas intenciones”.
- Parsear texto libre como si fuera JSON sin extraer el objeto y comprobar tipo.
- Guardar el diálogo completo como memoria permanente sin resumen ni importancia.
- Hacer que el director modifique directamente `CharacterProfile` en vez de devolver acciones validadas al host.
- Cambiar nombres de claves YAML de lore y romper el mapeo documentado sin conversor.
- Activar un modelo en pruebas unitarias sin necesitarlo: la ausencia de modelo debe probar el fallback.
