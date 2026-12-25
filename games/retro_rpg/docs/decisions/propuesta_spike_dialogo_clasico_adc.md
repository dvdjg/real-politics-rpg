---
id: "propuesta_spike_dialogo_clasico_adc"
title: "Propuesta de spike: conversación clásica estilo LucasArts con ADC asíncrono"
status: "draft"
---

# Propuesta de spike: conversación clásica estilo LucasArts con ADC asíncrono

## Estado de implementación (2026-12-25, revisión 2)

El spike está implementado y verificado en la build `real-politics-v19.exe` (`105.923.432` bytes) con la quest conversacional de tres NPCs:

- `scripts/ai/dialogue_spike_engine.gd` (`DialogueSpikeEngine`), `scripts/dialogue_spike.gd`, `scenes/scn_dialogue_spike.tscn`, `tests/dialogue_spike_autotest.gd`, `scripts/tools/dialogue_spike_pc.py` y la entrada `real-politics.exe -- --dialogue-spike`.
- Quest «El acta fuera de sitio»: Marcelino (puerta), Nieves (Contratación) y Roque (tasca); flags y opciones encadenan presentarse, pedir el acta, presentar la factura, obtener el testimonio de Roque, volver con pruebas y elegir final (denunciar, negociar o publicar). Localizaciones navegables y escena con NPCs/objetos visibles.
- `DIALOGUE_SPIKE_AUTOTEST_OK npcs=3 quest=ok repeat=ok rewrites=ok staging=ok invalid=ok restart=ok` (sin LLM, en `run_tests`/CI). Comprueba reescrituras de ambos lados para los tres NPCs, rechazo de duplicados/fórmulas de asistente, staging de `factura_grava` y `nieves`, careo, recuperación del acta, final desbloqueado y propuestas inválidas.
- Autoplay visible de la build exportada: `DIALOGUE_SPIKE_UI_OK options=8 turns=9 staging=true careo=true acta_recuperada=true final_unlocked=true adc_llm=true adc_observations=1 adc_variants=1 used_adc=false model=Qwen3-1.7B-Q4_K_M.gguf`; captura `builds/reviews/dialogue_spike_selftest.png` revisada.
- Prueba de cambio de trama: tras cinco intentos de Nieves sin flag nuevo, el ADC (hilo `PRIORITY_LOW`) detecta estancamiento y el host aplica el staging validado: `factura_grava` pasa al mostrador de Marcelino y Nieves se traslada a la puerta; aparece `careo_factura`; al elegirla se activa `careo_abierto`, se ofrece `n_entregar_acta`, se obtiene `acta_recuperada` y se desbloquean los finales. Después, Nieves y Marcelino comparten escena y el jugador puede cerrar la investigación.
- El ADC recibe un ledger sin textos completos para evitar copias; sus reescrituras se validan por intención, información conservada, similitud, longitudes y fórmulas de asistente. En la sesión exportada propuso y se aplicó una paráfrasis de Nieves (`El expediente se encuentra en trámite...`) y se rechazaron copias; si el LLM falla o tarda más de 45 s, el ADC cancela y aplica el fallback determinista (staging + variantes autorales). La observación del panel se deriva del ledger.

## Objetivo

Probar la parte conversacional del nuevo enfoque sin STT/TTS ni chat libre: una escena de diálogo clásico con opciones fáciles de seleccionar, respuestas ingeniosas en la línea de las aventuras gráficas de LucasArts de los 90 y un **Amo del Calabozo (ADC)** que observa en segundo plano, entiende lo que está pasando y propone variaciones ligeras cuando detecta que una pregunta o una respuesta se va a repetir.

El spike es una prueba aislada de UX y arquitectura; la trama y los textos son ficción de prueba no canónica. No implementa todavía quests generativas ni sustituye al grafo oficial de diálogo.

## Alcance

- Escena de prueba con Marcelino en la puerta del ayuntamiento y el expediente de la fuente vacía.
- Opciones numeradas y navegables con ratón, teclado numérico (`1`–`6`), flechas y `Enter`; `R` reinicia.
- Guion base preconstruido con variantes autorales para preguntas y respuestas repetidas.
- ADC en un **hilo propio de baja prioridad** (`Thread.PRIORITY_LOW`), asíncrono y no bloqueante:
  - recibe un snapshot del ledger de la conversación (no la UI ni el estado vivo);
  - produce una observación breve de lo que entiende y variantes ligeras para opciones/respuestas con riesgo de repetición;
  - el hilo principal valida y aplica solo propuestas válidas; si el modelo falla o no hay modelo, siguen las variantes autorales y el ADC determinista.
- Panel visible de estado del ADC (trabajando / última observación / variantes aplicadas).
- Modo autoplay para QA visual y pruebas exportadas.

## Fuera de alcance

- Audio, STT, TTS y dispositivos de micrófono/altavoces.
- Escritura libre del jugador o chat libre con NPCs.
- Generación de quests completas, cambios de canon o publicación de contenido generado; eso corresponde a la siguiente fase del ADC.
- Persistencia entre lanzamientos del estado de la conversación.

## Experiencia y tono

- **Referencia:** aventuras gráficas de LucasArts (Monkey Island, Day of the Tentacle, Sam & Max): humor seco, comparaciones absurdas, réplicas rápidas, personajes con orgullo y mala leche, nada de explicaciones interminables ni tono de asistente.
- **Formato:** cada intervención de Marcelino ocupa una o dos frases; el jugador elige una opción entre 4–6 visibles, con la misma lógica que un árbol de diálogo clásico.
- **Reglas de escritura:** español natural de España, ironía y burocracia municipal, sin insultos gratuitos ni referencias meta; las variantes cambian el chiste o el giro, no el significado ni el efecto de juego.
- **Opciones:** cada opción tiene un `id` estable, una etiqueta principal, variantes autorales y una respuesta del NPC con variantes. Las opciones siempre indican con claridad qué acción/diálogo se va a ejecutar aunque cambie la redacción.
- **Repetición:** la primera visita usa la etiqueta y respuesta base; las siguientes rotan a variantes autorales. Cuando el ADC termina su análisis, puede añadir una variante nueva que se usará en la siguiente repetición sin bloquear la conversación.

## Interfaz

- **Cabecera:** título del spike, escena, estado del ADC (punto de color + texto «analizando en segundo plano» / «listo»), botón `Reiniciar (R)`.
- **Panel izquierdo (principal):**
  - transcripción con etiquetas de color (`Marcelino`, `Tú`, notas del sistema);
  - debajo, panel «¿Qué haces?» con botones grandes y numerados, alineados a la izquierda, con foco visible, autowrap y tamaño táctil; los botones se reconstruyen tras cada elección;
  - las opciones se pueden activar con clic/toque, `1`–`6`, flechas + `Enter`.
- **Panel derecho (ADC):**
  - explica que el ADC trabaja en un hilo de baja prioridad;
  - muestra la última observación (comprensión de la escena) y las variantes que haya propuesto/aplicado;
  - muestra el contador de turnos y repeticiones detectadas.
- **Estados:** si no hay modelo local, el ADC indica «modo local sin LLM» y las variantes autorales siguen funcionando; si el hilo está ocupado, las peticiones se coalescen en una sola pendiente.

## Arquitectura

### Motor de diálogo (`DialogueSpikeEngine`)

- Datos del grafo en GDScript: opciones con `id`, `label`, `label_variants`, `reply`, `reply_variants`, `flags`, `ends_scene`.
- Estado de sesión: opción actual, flags, contadores de visitas, historial, variantes propuestas por el ADC, ledger de eventos y observaciones.
- `choose_option(id)` devuelve la etiqueta del jugador, la respuesta del NPC, si es repetición, cuántas veces se ha visitado y si se usó una variante del ADC.
- `build_adc_payload()` entrega al hilo solo una copia serializable: escena, opciones disponibles, últimas eventos, opciones con riesgo de repetición y textos ya usados.
- `apply_adc_proposal(proposal)` valida y añade variantes/observaciones; rechaza IDs desconocidos, textos vacíos o demasiado largos, duplicados, fórmulas de asistente y cambios de efecto.

### ADC asíncrono

- Un único `Thread` por escena, iniciado con `Thread.PRIORITY_LOW`; nunca se crean hilos por turno.
- El hilo solo llama al backend LLM (`NativeLLMBackend.chat_free`) y devuelve un `Dictionary`; no toca nodos de UI ni el estado del motor.
- El hilo principal (`_process`) recoge el resultado, lo valida, lo aplica y actualiza el panel. Mientras tanto la conversación sigue respondiendo al instante.
- Disparadores: primera observación tras el primer turno, repetición de una opción (visita ≥ 2) o cada N turnos; si ya hay un análisis en curso se marca una sola petición pendiente con el snapshot más reciente.
- Cancelación/cierre: al salir se llama a `cancel_generation()` y se espera al hilo antes de liberar el backend.
- **Fallback:** si no hay modelo, el backend falla, tarda o devuelve JSON inválido, se usa una observación determinista y las variantes autorales; el juego nunca se bloquea.

### Contrato de propuesta del ADC

```json
{
  "variants": [
    {
      "option_id": "fuente",
      "label": "¿Es la fuente que el concejal nunca vio?",
      "reply": "La fuente es como la transparencia: todo el mundo dice que está, pero nadie la ha visto."
    }
  ]
}
```

- El LLM recibe el ledger reciente, la opción con riesgo de repetición y su intención; devuelve una sola variante por pasada. La `observation` que ve el jugador se calcula de forma determinista desde el ledger (última acción, visitas y repetición); el contrato admite una `observation` opcional si en el futuro se valida.
- Solo se aceptan `option_id` existentes; las variantes se añaden a las listas de esa opción y se usan en futuras repeticiones.
- Límites: 1 variante por propuesta, etiqueta 8–180 caracteres, respuesta 12–240 caracteres, sin fórmulas de asistente, sin cambios de flags/efectos y con rechazo de duplicados o casi duplicados (similitud ≥ 0,78).
- Las variantes generadas se guardan en el log de sesión y se marcan como `origin=adc`; las autorales son `origin=authored`.
- En la práctica el modelo de 1,7B puede proponer solo una etiqueta o una respuesta, o ser rechazado por parecerse demasiado; el flujo sigue siendo válido porque las variantes autorales cubren la repetición y la UI nunca se bloquea.

## Criterios de aceptación

- La escena arranca con `--dialogue-spike` en fuente y en el `.exe` exportado.
- Se puede jugar toda la escena solo con ratón, solo con teclado numérico y con flechas + Enter.
- Repetir una opción cambia la redacción de la pregunta o de la respuesta sin cambiar su efecto; el cambio es visible y no bloquea.
- El ADC trabaja en un hilo de baja prioridad: la UI sigue respondiendo mientras analiza y muestra una observación al terminar.
- Una propuesta válida del ADC se aplica a la siguiente repetición; una inválida se rechaza sin romper la escena.
- Si no hay modelo, la escena sigue siendo jugable con variantes autorales y el panel lo indica.
- `tests/dialogue_spike_autotest.gd` (sin LLM) y el autoplay visible de la build exportada pasan; captura revisada.

## Riesgos y decisiones abiertas

- El modelo local de 1,7B puede producir variantes poco graciosas o fuera de tono; por eso la validación es estricta y el guion autoral manda. Evaluar si hace falta un modelo mayor solo para el ADC en PC.
- La variación de etiquetas de opción no debe confundir al jugador; mantener el mismo `id` y un texto que conserve la intención.
- El coste de CPU del hilo de baja prioridad en Steam Deck/Ayn Thor está por medir; en este spike se prioriza que no bloquee la UI. En la build PC el ADC tardó ~8–18 s por análisis con Qwen3-1.7B; la conversación siguió respondiendo al instante.
- La calidad de las variantes del modelo de 1,7B es irregular: la validación elimina copias y fórmulas de asistente, pero no garantiza que el chiste sea bueno; el guion autoral sigue siendo la red de seguridad.
- El ADC todavía no altera tramas ni crea nodos nuevos; esta propuesta solo ensaya la capa conversacional y la variación por repetición.


## Revisión 2026-12-25: quest conversacional, reescritura por repetición y cambio de trama

La primera versión del spike sirvió para probar la UI y el ADC, pero el humor resultó demasiado indirecto y difícil de entender. Esta revisión mantiene la UI y la arquitectura asíncrona, pero cambia el contenido hacia una **quest conversacional clara** y añade una prueba en la que el ADC mueve un objeto y un NPC para forzar un cambio de trama.

### Tono corregido

- Nada de comparaciones absurdas porque sí ni chistes que oculten la información. El humor, si aparece, es seco y **situacional**: nace de la burocracia, del orgullo profesional y de la incomodidad de los personajes, no de una frase rara.
- Cada respuesta debe poder entenderse sin explicación y cumplir una función: saludar, negar, pedir un requisito, dar una pista, presionar o ceder.
- Frases cortas, español natural, verbos concretos; la ironía puntual no sustituye al contenido. El jugador siempre debe saber qué ha aprendido y qué opción nueva se ha abierto.

### Quest: «El acta fuera de sitio»

**Premisa:** se pagaron 48.000 € por una fuente recreativa que no existe. El jugador es auditor y necesita localizar el acta y la factura para saber quién firmó y adónde fue el dinero. Tres NPCs tienen piezas distintas y no se fían entre ellos.

- **Marcelino (conserje, puerta del ayuntamiento):** custodia el archivo. Sin una orden o una razón convincente no abre; dice que el acta de la fuente salió del cajón 4 hacia Contratación. Respeta el procedimiento y desconfía de quien llega con prisas.
- **Nieves (jefa de Contratación):** defiende el expediente y sostiene que todo se tramitó correctamente. Si el jugador le presenta la factura de grava, primero lo niega; si menciona que Roque vio el camión, admite que la factura no describe una fuente y señala a Urbanismo.
- **Roque (dueño de la tasca):** vio descargar adoquines frente a la casa del concejal. No confirma nada si el jugador llega con aires de superioridad; si se sienta, pide algo y menciona que viene de parte de Nieves o del archivo, cuenta lo que vio.

**Flujo de la conversación:**

1. Marcelino pide una razón para abrir el archivo. El jugador puede presentarse como auditor o pedir directamente el acta; si insiste sin aportar nada, Marcelino repite que el acta no está en el cajón 4 y remite a Contratación.
2. Nieves explica la versión oficial. Si el jugador menciona la factura de grava o el camión de Roque, se abre la pista de que la compra no era para una fuente.
3. Roque confirma el camión y el lugar si el jugador se gana su confianza con una opción clara y educada.
4. Con `testimonio_roque` y `declaracion_nieves`, el jugador vuelve a Marcelino o a Nieves y obtiene una nueva versión: el acta salió del archivo y alguien la tiene en Contratación o en Urbanismo.
5. Opciones finales: denunciar el expediente, negociar una corrección o publicar lo ocurrido. Cada final cambia al menos dos flags y la relación con dos NPCs.

**Opciones y efectos:** cada opción tiene `npc_id`, `option_id`, `intent` (p. ej. `pedir_acta_marcelino`, `presionar_nieves_factura`, `ganar_confianza_roque`), `requires_flags`, `effects` y `knowledge_scope`. Las respuestas de cada NPC solo pueden usar hechos que ese personaje conoce.

### ADC: reescritura de ambos lados y varios NPCs

- El motor registra repeticiones por `(npc_id, option_id)` y el tiempo desde el último flag nuevo. Cuando una opción se va a repetir o la escena lleva 3–4 turnos sin avanzar, encola una petición al ADC.
- El payload incluye el **ledger de todos los NPCs** de la escena, las opciones con riesgo de repetición, sus intents, flags, objetos y localizaciones actuales. El ADC puede devolver hasta 3 reescrituras en una pasada, cada una con `npc_id`, `option_id`, `label`, `reply` y `intent_preserved=true`.
- Se reescriben **los dos lados**: la frase que selecciona el jugador y la respuesta del NPC. Si el jugador repite la misma pregunta a Marcelino, Nieves o Roque, cada uno recibe una redacción nueva con su propia voz y su conocimiento, sin cambiar el efecto de la opción.
- Validación: mismo `npc_id`/`option_id`/intención/efectos, sin hechos nuevos, sin flags ni objetos inventados, sin fórmulas de asistente, sin duplicados ni casi duplicados (similitud < 0,78), longitud acotada. Las variantes autorales siguen siendo el fallback inmediato.
- La reescritura sirve para variar la forma, no para saltarse requisitos ni revelar secretos que el NPC no conoce.

### Prueba de cambio de trama: el careo forzado

**Objetivo:** demostrar que el ADC no solo retoca frases, sino que puede **mover un objeto y un NPC para desbloquear una situación** y cambiar la trama.

**Estado de estancamiento:** el jugador ha hablado dos veces con Marcelino sobre el acta y dos veces con Nieves sobre la factura; tiene `auditor`, `acta_desaparecida` y `nieves_defensiva`, pero no `testimonio_roque` ni ninguna opción que haga avanzar la investigación. Las mismas opciones se repiten.

**Disparo:** el ADC detecta 4 turnos sin flag nuevo o dos opciones con visita ≥ 2. En su siguiente análisis propone una intervención de staging además de las reescrituras:

```json
{
  "diagnosis": "El jugador está atrapado entre dos versiones y no tiene prueba para confrontarlas.",
  "staging": {
    "place_objects": [{"object_id": "factura_grava", "location_id": "mostrador_marcelino"}],
    "place_npcs": [{"npc_id": "nieves", "location_id": "puerta_ayuntamiento"}],
    "reason": "Forzar un careo entre Nieves y Marcelino delante del jugador."
  },
  "dialogue_patch": {
    "npc_id": "nieves",
    "option_id": "careo_factura",
    "label": "¿Esta es la factura de grava que firmó usted, Nieves?",
    "reply": "Sí, y no es la factura de ninguna fuente. Marcelino, ¿por qué está este papel en tu mostrador?",
    "requires_flags": ["factura_visible", "nieves_presente"],
    "effects": {"flags": {"careo_abierto": true}, "unlock_options": ["pedir_acta_a_nieves"]}
  }
}
```

**Lo que hace el host:**

1. Valida que `factura_grava`, `nieves`, `mostrador_marcelino` y `puerta_ayuntamiento` existen y pertenecen a la escena; rechaza IDs desconocidos o duplicados.
2. Aplica el staging: la factura pasa al mostrador de Marcelino y Nieves aparece en la puerta. La UI muestra una línea breve de dirección: «Nieves entra en la plaza y deja la factura de grava sobre el mostrador.»
3. Añade la opción nueva `careo_factura` al nodo actual, con una marca discreta de «nueva».
4. Si el jugador la elige, se abre el careo: Nieves encara a Marcelino, Marcelino reconoce que el acta salió del archivo y se activa `careo_abierto`; aparece la opción `pedir_acta_a_nieves`. La trama ha cambiado: hay dos NPCs en la misma escena, un objeto nuevo en el mostrador y un flag que antes no existía.
5. Si el jugador no elige la opción en los siguientes turnos, la intervención caduca y no se repite; el ADC no insiste.

**Comprobaciones automáticas de la prueba:**

- Antes del staging: `careo_factura` no está en `available_options()`; `factura_grava` no está en `mostrador_marcelino`; `nieves` no está en `puerta_ayuntamiento`; `careo_abierto` es falso.
- Después de una propuesta ADC válida: objeto y NPC colocados; opción `careo_factura` disponible; el log registra `origin=adc`.
- Al elegir `careo_factura`: `careo_abierto=true`; `pedir_acta_a_nieves` disponible; las respuestas de Nieves y Marcelino cambian y el contador de flags nuevos aumenta.
- Con una propuesta inválida (NPC inexistente, objeto duplicado o salto de flag): el host la rechaza y la escena sigue jugable sin cambios.
- Sin LLM: una intervención de staging determinista predefinida para el mismo estado de estancamiento produce el mismo careo; el test no depende del modelo.

### Reglas para que el ADC coloque objetos y NPCs

- Solo puede usar **entidades registradas** (IDs de personajes, objetos y localizaciones conocidas); para crear un objeto nuevo haría falta una `EntityProposal` validada aparte.
- En este spike las localizaciones son slots lógicos de la escena (mostrador, puerta, tasca, despacho); en el juego completo se validarán contra el mapa, la navegación y las reglas de propiedad/visibilidad.
- Límites por intervención: 1 objeto + 1 NPC como máximo, un staging por escena/capítulo, cooldown y caducidad de la opción nueva; nada de teletransportar al jugador ni de duplicar objetos únicos.
- El staging se guarda como datos (`origin=adc`, motivo, semilla, validación) y se puede revisar o deshacer en el editor; nunca se aplica una mutación directa del LLM.

### Mejoras concretas sobre la propuesta anterior

- Sustituir el humor por **claridad con carácter**: cada frase tiene una intención y deja una consecuencia visible.
- Modelar `intent` y `knowledge_scope` por opción/NPC para que las reescrituras no cambien el significado ni filtren secretos.
- Añadir un **ledger multi-NPC** y permitir reescrituras de varios personajes en una misma pasada; la repetición se detecta por NPC, no solo por escena.
- Convertir el estancamiento en un estado explícito (`stagnation_turns`) y dar al ADC una acción de staging validada; el careo es la primera prueba de que el director puede cambiar la trama sin escribir código.
- Mostrar en la UI la intervención del ADC como una línea de dirección y una opción nueva marcada, para que el jugador entienda por qué aparecen un objeto o un personaje.
- Mantener el ADC en su hilo de baja prioridad y con fallback determinista; el test de staging debe pasar sin LLM.

## Relacionados

- [[conclusion_spike_voz_dialogos_clasicos_adc|Conclusión del spike de voz: diálogos clásicos y Amo del Calabozo como director offline]]
- [[arquitectura_ia_simulacion|Arquitectura de IA para la simulación de dinámicas humanas]]
- [[../ideas_to_evaluate/amo_del_calabozo_quests_generativas|Idea: el Amo del Calabozo como creador de quests]]
