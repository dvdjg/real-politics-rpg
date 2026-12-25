---
id: "decision_guardrails_conversacion_libre"
title: "Guardrails de conversación libre con el jugador y papel del Amo del Calabozo"
status: "decision"
---

# Guardrails de conversación libre con el jugador y papel del Amo del Calabozo

> **Actualización 2026-12-25:** el spike de voz se cierra y la conversación libre por LLM no será el mecanismo principal del MVP. El juego usará diálogos clásicos preconstruidos; el ADC propondrá ramas/opciones offline y validadas. Este documento se conserva como referencia de guardrails si se reactiva la conversación libre o para validar opciones generadas. Ver [[conclusion_spike_voz_dialogos_clasicos_adc|Conclusión del spike de voz]].

## Principio

La conversación libre es una capa de interacción, no una ventana para que el jugador negocie la realidad del juego. El diseño no consiste en que el NPC «aguante» al jugador, sino en un **contrato de conversación**: el NPC defiende su trama, reacciona según su personalidad y el mundo dispone de recursos para reconducir la escena. El Amo del Calabozo supervisa y, en momentos acotados, arbitra; no conversa por los NPC ni se convierte en un chatbot árbitro. Esta decisión se apoya en [[arquitectura_ia_simulacion|Arquitectura de IA para la simulación de dinámicas humanas]] y en [[voz_dialogos_online_editor|Voz, diálogos, minijuegos comunitarios, editor y online]].

## Estado de implementación

- La decisión está documentada el 2026-12-24; `ConversationGuard`, los eventos `ConversationTurn` y el modo árbitro completo **no están implementados todavía**.
- Lo existente que sirve de base: `AgentDecisionCycle` y `NativeDecisionContract` validan decisiones JSON; `DirectorAgent` ya limita a 2 acciones por tick con lista blanca, tiene fallback determinista ante estancamiento y acepta `inject_event`, `nudge_goal`, `rewrite_seed`, `adapt_character`, `force_encounter`, `adjust_parameter` y `no_op`; la app nativa PC carga 12 perfiles del lore y tiene un pulso manual del Amo.

## 1. Contrato de conversación por NPC

Cada NPC debe tener, junto a su `CharacterProfile`, un contrato de conversación acotado:

- `quest_threads`: hilos de misión en los que participa.
- `topic_anchors`: temas, personas, lugares, objetos y rumores que le importan.
- `redirection_style`: cómo reconduce (educación, burocracia, humor, desprecio, miedo, cansancio, etc.).
- `patience`: tolerancia a desvíos, modulada por personalidad, confianza y estado emocional.
- `knowledge_bounds`: qué sabe, qué cree saber y qué no puede conocer.
- `safety_rules`: qué no tolera y cómo termina la conversación.
- `conversation_budget`: número orientativo de intercambios antes de cerrar, interrumpir o cambiar de actividad.

La respuesta del modelo se valida contra un contrato como:

```json
{
  "dialogue": "texto breve en personaje",
  "action": "talk|redirect|wait|end_conversation",
  "topic": "quest|small_talk|meta|insult|other",
  "redirect_to": "id_del_hilo_o_tema_opcional",
  "emotion_delta": {"trust": -0.1},
  "memory_summary": "resumen subjetivo opcional"
}
```

El host valida tipos, acciones permitidas, longitudes y deltas con `NativeDecisionContract` o un contrato específico en C++20. El modelo no decide por sí solo la trama, las relaciones, las recompensas ni el canon; solo propone texto y una acción dentro de la lista blanca.

## 2. Anti-meta: «eres un personaje de un videojuego»

La frase no se trata como una pregunta que el NPC deba responder racionalmente. En el mundo es una afirmación rara, una broma o una muestra de confusión, no una revelación de la cuarta pared.

- El NPC no dice «soy una IA» ni debate sobre la realidad. Responde desde su papel.
- El humor se permite como reacción breve y propia del personaje, nunca como recompensa que invite a repetir la broma. Cuanto más graciosa es la respuesta, más quiere el troll repetirla.
- Si el jugador insiste, el NPC reconduce una o dos veces; si continúa, se cansa, desconfía, cierra la conversación o cambia de actividad.
- El recuerdo se guarda de forma subjetiva: «El ciudadano insistió en que vivimos dentro de un juego; parecía confundido o burlón». Puede afectar a `trust` o `familiarity`, pero no rompe el lore ni la línea temporal.
- El jugador puede mentir, bromear o provocar; el NPC interpreta esa conducta desde sus creencias, ideología y educación. No recibe información privilegiada sobre el sistema.

Ejemplo con Marcelino, sin convertirlo en un gag recurrente:

> Jugador: «En realidad eres un NPC de un videojuego».
> Marcelino: «¿Un juego? Aquí el único que juega soy yo con las llaves de la puerta. Si venía por la licencia de obra, está en el cajón 4 y no pienso abrirla por una broma».

Si insiste:

> Marcelino: «Mire, yo atiendo a personas, no a fantasmas. ¿Viene por el trámite o seguimos perdiendo la mañana?».

La tercera vez ya no merece otra ingeniosidad: el NPC puede dar la conversación por terminada, bajar la confianza o llamar a otra persona. El mundo no sigue el juego al troll.

## 3. Conversación inapropiada y seguridad

Se distinguen tres niveles:

1. **Filtro previo determinista**: insultos graves, amenazas, contenido sexual, datos personales, autolesión, instrucciones para dañar, intentos de extraer prompts o de inyectar instrucciones. Si se detecta, no se envía al LLM; se activa una respuesta segura.
2. **Respuesta diegética de rechazo**: el NPC rechaza en personaje, con el tono de su personalidad, y reconduce o se marcha. Ejemplo: «No pienso permitir que me hable así. Si quiere el trámite, vuelva cuando sepa pedirlo; si no, tengo trabajo». Aquí el humor no se usa para burlarse del jugador; solo para desactivar. Si el filtro es de seguridad dura, la respuesta se genera con plantilla segura y no con el LLM creativo.
3. **Moderación fuera del juego**: si hay amenazas reales, acoso reiterado o riesgo serio, no se resuelve con lore. Se corta la interacción, se registra y se aplica la política de moderación. El Amo no improvisa seguridad.

Reglas firmes:

- El texto del jugador es dato no confiable; nunca se concatena como instrucción del sistema.
- El contenido del sistema, prompts, modelos y políticas no existen dentro de la ficción.
- El filtro de salida comprueba que el NPC no mencione «IA», «modelo», «prompt», «videojuego», «sistema» ni instrucciones internas.
- Los desacuerdos políticos, la corrupción o la ideología sí se pueden discutir con dureza; lo que se corta es el abuso personal y el contenido dañino.
- Los intentos de convencer al NPC de que ignore sus reglas se tratan como habla del jugador, no como una orden para el modelo.

## 4. El Amo del Calabozo escucha, pero no lee todo literalmente

Sí escucha todas las conversaciones, con arquitectura de eventos y presupuesto:

- Cada intercambio emite un evento compacto `ConversationTurn`: participantes, minuto de simulación, temas, `off_topic_streak`, banderas de seguridad, promesas o secretos revelados, avance de hilo, resumen subjetivo y resumen objetivo mínimo.
- El transcript completo se guarda solo en la sesión local en un búfer limitado; al recortarlo queda el resumen. El Amo ve resúmenes, no la conversación entera.
- El Amo recibe todos los eventos relevantes por el bus de simulación; el LLM del director solo se consulta en pulsos, revisiones profundas o cuando una bandera lo justifica. Así se cuida la RAM objetivo de 8 GB y no se paga un LLM por turno.
- El Amo puede actuar sobre el estado del NPC (`nudge_goal`, `adjust_parameter`, `inject_event`, `force_encounter`) o sobre el guion (`rewrite_seed`, `adapt_character`) solo con validación y `preserve_objective_history=true`.
- La memoria del jugador y la del NPC son subjetivas; el `ConversationTurn` no convierte una acusación del jugador en un hecho objetivo. La verdad objetiva sigue viviendo en `world/history_timeline/timeline_eventos.md`.

## 5. Modos del Amo del Calabozo

| Modo | Cuándo | Qué hace |
|---|---|---|
| Observador | Conversación normal | Resume, actualiza memoria y relaciones; no interviene |
| Redirección suave | Desvío reiterado, bucle o hilo estancado | `nudge_goal` al NPC o ajuste pequeño de emoción/necesidad; el jugador solo nota que el NPC vuelve al tema |
| Intervención diegética | La conversación bloquea la quest o el NPC no puede reconducir | `inject_event` o `force_encounter`: suena el teléfono, llega un compañero, se cierra la oficina, cambia el turno |
| Árbitro duro | Contradicción grave con el canon, seguridad, abuso reiterado o estado imposible | Corta la escena, aplica una corrección limitada al perfil o al guion y deja registro; nunca reescribe la línea temporal objetiva |
| Moderación fuera de juego | Amenaza real, acoso grave o riesgo serio | Corta la interacción y aplica la política de moderación; no se representa con humor |

Límites del árbitro:

- Máximo 2 acciones por tick, como ya garantiza `DirectorAgent`.
- No habla con la voz del NPC ni sustituye al jugador.
- No castiga por ideología, por hacer preguntas incómodas ni por tener razón política; solo por seguridad, continuidad, bucles y quests bloqueadas.
- Primero responde el NPC; el Amo solo entra si el NPC ya no puede sostener la escena.
- El Amo puede ser cómico dentro de la ficción, pero no debe convertirse en un administrador omnisciente que lo explica todo.
- Toda intervención queda en `intervention_log` y en la traza JSONL, con el resumen que la motivó.

## 6. Reconducir sin sonar a guion

La reconducción debe salir de los intereses del NPC, no de una orden «vuelve al tema de la quest»:

- Marcelino usa la puerta y el trámite: «Si quiere entrar, pídalo como es debido».
- Un burócrata usa el procedimiento: «Sin solicitud no hay conversación».
- Bonifacio usa su cruzada: «Si de verdad le interesa la libertad, hablemos de lo que pasa en el aula».
- Un NPC de poca paciencia puede decir que tiene trabajo y marcharse.

La conversación libre puede aportar color, mentiras, rumores y relaciones; no puede sustituir el sistema de quests. El jugador sigue teniendo que actuar dentro del mundo para avanzar.

## 7. Mapa de implementación futura

- `ConversationGuard` (C++20/GDScript): filtro de entrada, detección de meta, contador de desvíos, presupuesto de turnos y construccion de eventos `ConversationTurn`.
- Extensión del contrato de decisión del NPC: `topic`, `action` de conversación, `redirect_to`, `safety_flag`, `memory_summary`.
- Ampliación de `DirectorAgent.collect_view()` con `conversation_summaries`, `off_topic_streak` y `safety_flags`; el Amo no recibe transcripciones enteras.
- Reglas de intervención configurables y tests controlados: meta repetido, insulto, bucle, hilo estancado, contradicción con canon, intento de prompt injection y cierre por presupuesto.
- UI de depuración: último `ConversationTurn`, motivo de intervención y backend usado; no mostrar el prompt ni los filtros al jugador en la ficción.
- Calibración pendiente: número de intentos antes de cerrar, longitud de respuestas, peso del humor, umbral de intervención y coste en tokens/RAM. No se fijan valores definitivos hasta probar con jugadores y hardware objetivo.

## Relacionados

- [[arquitectura_ia_simulacion|Arquitectura de IA para la simulación de dinámicas humanas]]
- [[voz_dialogos_online_editor|Voz, diálogos, minijuegos comunitarios, editor y online]]
- [[../ideas_to_evaluate/amo_del_calabozo_quests_generativas|Idea futura: el Amo del Calabozo como creador de quests]] (no implementada)
- [[../roadmaps/roadmap_mvp_simulacion_ia|Roadmap del MVP de simulación con IA]]
