---
id: "propuesta_spike_dialogo_clasico_adc"
title: "Propuesta de spike: conversación clásica estilo LucasArts con ADC asíncrono"
status: "draft"
---

# Propuesta de spike: conversación clásica estilo LucasArts con ADC asíncrono

## Estado de implementación (2026-12-25)

El spike está implementado y verificado en la build `real-politics-v18.exe` (`105.900.248` bytes):

- `scripts/ai/dialogue_spike_engine.gd` (`DialogueSpikeEngine`), `scripts/dialogue_spike.gd`, `scenes/scn_dialogue_spike.tscn`, `tests/dialogue_spike_autotest.gd`, `scripts/tools/dialogue_spike_pc.py` y la entrada `real-politics.exe -- --dialogue-spike`.
- `DIALOGUE_SPIKE_AUTOTEST_OK options=6 variants=ok repeat=ok adc_apply=ok adc_reject=ok restart=ok` (sin LLM, en `run_tests`/CI).
- Autoplay visible de la build exportada: `DIALOGUE_SPIKE_UI_OK options=6 turns=4 repeats=2 distinct_labels=3 distinct_replies=3 adc_llm=true adc_observations=1 adc_variants=1 used_adc=true model=Qwen3-1.7B-Q4_K_M.gguf`; captura `builds/reviews/dialogue_spike_selftest.png` revisada; 15,6 s de ejecución con el ADC en hilo de baja prioridad.
- En la sesión, la opción «fuente» se repite tres veces: la segunda usa una variante autoral y la tercera usa una variante propuesta por el ADC (`¿Es la fuente que el concejal nunca vio?`), con la respuesta autoral correspondiente; la validación rechazó una respuesta casi idéntica a la existente.
- La observación del panel se deriva del ledger (última acción, visitas y repetición) para que sea fiable; el LLM propone las variantes. Si el modelo falla o no hay modelo, el panel muestra la observación determinista y las variantes autorales.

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

## Relacionados

- [[conclusion_spike_voz_dialogos_clasicos_adc|Conclusión del spike de voz: diálogos clásicos y Amo del Calabozo como director offline]]
- [[arquitectura_ia_simulacion|Arquitectura de IA para la simulación de dinámicas humanas]]
- [[../ideas_to_evaluate/amo_del_calabozo_quests_generativas|Idea: el Amo del Calabozo como creador de quests]]
