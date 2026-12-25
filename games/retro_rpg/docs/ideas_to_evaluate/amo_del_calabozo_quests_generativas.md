---
id: "idea_amo_del_calabozo_quests_generativas"
title: "Idea futura: el Amo del Calabozo como creador de quests, aventuras y tramas"
status: "to_evaluate"
---

# Idea futura: el Amo del Calabozo como creador de quests, aventuras y tramas

## Origen y estado

Idea planteada por el usuario el 2026-12-24 para experimentar **cuando el juego esté en un estado más avanzado**: que el Amo del Calabozo ejerza realmente como tal y pueda idear nuevas quests, aventuras y tramas usando los personajes de la historia, sin limitarse a las aventuras previamente sugeridas. Queda registrada como idea a evaluar; **no forma parte del MVP, no está implementada y no autoriza cambios de alcance todavía**.

> **Actualización 2026-12-25:** tras cerrar el spike de voz, esta idea pasa a ser la **línea principal de diseño del ADC** (director/guía offline con propuestas validadas de eventos, quests y opciones de diálogo). Sigue sin estar implementada en el MVP; el marco de decisión está en [[../decisions/conclusion_spike_voz_dialogos_clasicos_adc|Conclusión del spike de voz: diálogos clásicos y Amo del Calabozo como director offline]].

## Qué se imagina

El Amo del Calabozo deja de ser solo un supervisor que detecta estancamiento y ajusta parámetros, y pasa a ser un **showrunner generativo** dentro de un marco de canon y reglas. Podría:

- Detectar huecos narrativos, relaciones dormidas, secretos no usados o oportunidades entre facciones y proponer una aventura nueva.
- Reutilizar personajes existentes del lore (con sus perfiles, agendas, recuerdos y relaciones) y lugares ya definidos, en lugar de inventar personajes genéricos.
- Crear semillas de quest con objetivo, conflicto, gancho, obstáculos, posibles soluciones alternativas, consecuencias, recompensas y pistas; no solo una cadena de «trae X».
- Combinar hilos de distintas tramas: un favor de Marcelino, una denuncia de Bonifacio, una inspección municipal, un rumor en el bar.
- Hacer evolucionar una trama emergente a lo largo de varios días de simulación, con acontecimientos intermedios, no una misión aislada.
- Proponer giros cómicos o dramáticos coherentes con el tono del CRPG político: burocracia absurda, clientelismo, rivalidades familiares, ideales y autoengaño.

## Por qué encaja con la arquitectura

- El Amo ya es un meta-agente con visión resumida del mundo, lista blanca de acciones y límite de 2 acciones por tick; ver [[../decisions/arquitectura_ia_simulacion|Arquitectura de IA para la simulación de dinámicas humanas]].
- Los NPCs tienen perfiles estructurados, necesidades, emociones, memoria subjetiva y relaciones; el lore Markdown ya se carga a `CharacterProfile` en la app PC (12 NPCs en la prueba inicial).
- La dirección actual ya incluye `inject_event`, `nudge_goal`, `force_encounter`, `rewrite_seed` y otras intervenciones validadas; una quest nueva podría verse como una **propuesta de nivel superior** construida con esas piezas, no como código arbitrario.

## Guardrails imprescindibles antes de experimentar

- **Canon primero**: la verdad objetiva vive en `world/history_timeline/timeline_eventos.md`; una quest generada no puede contradecir hechos consolidados, la línea temporal ni los rasgos definitorios de un personaje sin aprobación explícita.
- **Propuesta, no mutación directa**: el Amo produce una `QuestProposal` en estado borrador; el host la valida (referencias existentes, edades/ubicaciones, conocimiento de los personajes, recompensas, presupuestos) y solo entonces la activa. Nada de quests activas por generación directa del modelo.
- **Registro de entidades**: el generador solo puede usar IDs estables de personajes, lugares, facciones, objetos y tramas ya registrados; si necesita un objeto o rumor nuevo, debe declararlo como entidad propuesta y pasar validación.
- **Conocimiento limitado**: los NPC solo saben lo que su perfil, su memoria y la simulación permiten; el Amo no puede hacer que un personaje conozca un secreto que no le corresponde.
- **Límites de autonomía**: presupuesto de acciones/eventos por tick, número máximo de quests activas, duración y caducidad, recompensas acotadas, sin bucles infinitos ni misiones imposibles.
- **Reproducibilidad y depuración**: semilla, versión del modelo, prompt/resumen de entrada, propuesta y validación guardados en el expediente de la quest; posibilidad de replay y de desactivar la generación.
- **Seguridad y moderación**: las nuevas quests pasan por los mismos filtros de contenido y seguridad que el contenido oficial; el Amo no genera acoso, contenido sexual, daño real ni instrucciones dañinas.
- **Autoría y control**: en una primera fase es un modo de experimentación/creador con supervisión; el jugador o el diseñador debe poder revisar, editar, aceptar o descartar propuestas. Distinguir claramente contenido oficial de contenido generado.
- **Evitar la trampa del sandbox**: no convertir cada conversación en una quest nueva ni premiar al troll con atención infinita; el Amo debe decir «no» y dejar que las tramas existentes respiren; esto conecta con [[../decisions/guardrails_conversacion_libre|Guardrails de conversación libre]].

## Formato posible de una propuesta

```json
{
  "quest_id": "q_amo_propuesta_001",
  "title": "El cajón que no existe",
  "thread_ids": ["hilo_licencia_obra"],
  "character_ids": ["npc_marcelino", "npc_bonifacio"],
  "location_ids": ["ayuntamiento_puerta"],
  "hook": "…",
  "objective": "…",
  "stakes": "…",
  "alternative_paths": ["…"],
  "clue_events": ["…"],
  "rewards": {"favor": 1},
  "canon_constraints": ["No altera la línea temporal oficial"],
  "origin": "director_generated",
  "status": "draft"
}
```

El esquema real debe vivir junto al contrato de quests y validarse en C++20; este bloque es solo una ilustración de la idea.

## Experimento futuro propuesto

1. Fijar un conjunto pequeño de 8–12 NPCs del lore, sus relaciones y 3–5 lugares.
2. Pedir al Amo que proponga 10 aventuras nuevas sin partir de quests predefinidas, con presupuesto de tokens y tiempo acotado.
3. Validar automáticamente referencias, canon, conocimiento y límites; revisar después calidad narrativa, originalidad, coherencia ideológica y diversión con una rúbrica humana.
4. Convertir solo las mejores propuestas en quests activas en una partida de prueba y comprobar que el jugador puede resolverlas por varias vías, que los NPC recuerdan lo ocurrido y que nada contradice la verdad objetiva.
5. Medir coste (RAM/latencia/tokens), tasa de propuestas válidas, repetición de patrones y capacidad de sorprender sin romper el mundo.

## Relacionados

- [[../decisions/guardrails_conversacion_libre|Guardrails de conversación libre y papel del Amo del Calabozo]]
- [[../decisions/arquitectura_ia_simulacion|Arquitectura de IA para la simulación de dinámicas humanas]]
- [[../roadmaps/roadmap_mvp_simulacion_ia|Roadmap del MVP de simulación con IA]]
- [[../decisions/voz_dialogos_online_editor|Voz, diálogos, minijuegos comunitarios, editor y online]]
