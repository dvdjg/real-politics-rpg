---
id: "decision_conclusion_spike_voz_dialogos_clasicos_adc"
title: "Conclusión del spike de voz: diálogos clásicos y Amo del Calabozo como director offline"
status: "decision"
---

# Conclusión del spike de voz: diálogos clásicos y Amo del Calabozo como director offline

Decisión tomada por el usuario el 2026-12-25 tras probar el laboratorio de voces: **no usar síntesis ni reconocimiento de audio en el juego**. Se mantiene el LLM local, pero los NPC hablan mediante un **sistema clásico de diálogos preconstruidos** y el **Amo del Calabozo (ADC)** actúa como guía y director de partida, al estilo de un máster de rol entre humanos, siempre **offline**.

Esta decisión cierra la línea de voz iniciada el 2026-12-24 ([[voz_dialogos_online_editor|Voz, diálogos, minijuegos comunitarios, editor y online]]) y replantea la conversación libre de [[guardrails_conversacion_libre|Guardrails de conversación libre y papel del Amo del Calabozo]]. El código y las notas del spike se conservan como evidencia y banco de pruebas (`docs/references/voice_lab.md`, `docs/references/voice_spike_pc.md`), no como base del juego.

## Por qué no es práctico hoy usar IA conversacional local

La conclusión no es «el LLM no sirve»: es que **un NPC conversacional en tiempo real con voz local no alcanza la calidad, latencia y fiabilidad necesarias** en el hardware objetivo (PC low-spec, Steam Deck vía Proton, Ayn Thor/Android con 8 GB).

### Síntesis de voz (TTS)

- **Piper** (`es_ES-davefx-medium`, VITS medium, 22 kHz) pronuncia correctamente las interrogaciones: con `--input_file` UTF-8 el fonemizador genera los fonemas esperados (`¿Qué se le ofrece?` → `k e s e l e o f r e θ e ?`). El problema es la **prosodia**: la voz no marca de forma clara la entonación interrogativa, y no ofrece control de emociones ni SSML. El usuario lo describió como que «no lee bien las interrogaciones».
- **Kokoro-82M** se probó como alternativa aislada con las tres voces españolas (`ef_dora`, `em_alex`, `em_santa`): conserva el signo `?` en fonemas, pero al comparar 7 parejas de la misma frase como pregunta y como enunciado, el contorno de F0 final apenas cambia. Solo 1 de 7 parejas por voz mostró una subida específica de pregunta, con diferencia media de +1,8 Hz (`ef_dora`) y +3,9 Hz (`em_alex`). Tampoco ofrece control emocional real. No cumple el mínimo exigido.
- La latencia de generación TTS (Piper ~1–11 s según longitud y carga, incluida la carga del modelo) y la necesidad de caché, control de reproducción, evitar solapamientos y validar WAV añaden complejidad y fallos (se detectaron WAV vacíos de 44 bytes, voces superpuestas y desajustes texto/audio).
- Para preguntas, matices y emociones creíbles harían falta voces/ motores más expresivos (XTTS/Chatterbox u otros) o grabación humana, fuera del presupuesto de 8 GB/CPU de los dispositivos objetivo.

### Reconocimiento de voz (STT)

- Whisper.cpp con `small-q5_1` mejora la precisión frente a `base` (corrigió «acto»→«acta», «programar en Python», etc.), pero sigue cometiendo errores en palabras clave de la trama («auditar»/«olvidar», nombres, correcciones) y su latencia es variable (~3 s típicos, hasta 13 s bajo carga). Un error de una palabra puede cambiar una opción de diálogo o una prueba.
- El micrófono capta la voz sintetizada del propio juego (eco), lo que contamina el historial; exige detener el TTS, limpiar búferes, guardián de eco y depuración por dispositivo. En pruebas reales aparecieron transcripciones híbridas usuario+asistente.
- La selección de micrófono/altavoces, el silencio de entrada, WASAPI y los permisos del sistema añaden una superficie de fallos que no compensa para este juego.

### LLM conversacional local

- **Qwen2.5-1.5B-Instruct** es rápido (~4–6 s el primer turno, ~1–2 s después) pero vuelve al estilo asistente («¿Cómo puedo ayudarte hoy?», «Lo siento, no puedo responder…»), repite al jugador, concede cosas fuera de personaje y sigue mal el JSON.
- **Qwen3-1.7B-Instruct** con ChatML multiturno, recuperación por tema y ejemplos mejoró mucho la naturalidad (p. ej. «Estoy investigando lo de la fuente…» → «De la fuente no tengo nada que decir. Yo abro puertas, no doy explicaciones.»), pero tarda ~9–17 s el primer turno de cada contexto y ~1–4 s después; sigue siendo un modelo de 1,7B que puede desviarse en preguntas nuevas, copiar ejemplos o filtrar secretos.
- **Qwen2.5-3B Q4** midió ~3,28 GB de pico, ~3 t/s y 58–83 s de carga; no es viable para voz en vivo en 8 GB. **Qwen3-4B** queda aún más fuera.
- La conversación libre exigió una cadena frágil de prompts, ejemplos, historial, recuperación, limpieza de razonamiento y guardrails que aun así produjo respuestas incoherentes, temas filtrados (acta/cajón 4 sin venir a cuento) y repeticiones. Es demasiado frágil para ser el mecanismo principal de diálogo del juego.

### Conclusión operativa

El coste en latencia, memoria, errores de comprensión y síntesis, y complejidad de integración supera hoy el beneficio. **No se usará STT ni TTS en el juego**; los experimentos de voz quedan archivados. El juego será **texto primero**, con diálogos clásicos y el LLM reservado para la capa de dirección offline del ADC.

## Nuevo enfoque: diálogos preconstruidos + ADC director offline

### 1. Diálogos clásicos de NPC

- Los NPC usan un **grafo de diálogo preconstruido** (nodos, opciones del jugador, respuestas, condiciones, efectos, variables, flags de quest, reputación y conocimiento del personaje), almacenado como datos versionados (JSON/Recurso Godot) y editable sin LLM.
- El jugador elige entre opciones de texto; no hay entrada libre por voz ni chat libre con NPC en el MVP. Las opciones pueden estar condicionadas por atributos, relaciones, pistas, clase social, rol del protagonista y estado de la trama.
- El sistema es determinista, rápido, localizable ES/EN, testeable y depurable; el modo sin LLM sigue siendo plenamente jugable. Los NPC tienen personalidad y memoria porque el grafo, las condiciones y el estado las modelan explícitamente.
- El diseño clásico no impide que el ADC **proponga** nuevas ramas u opciones; simplemente no se generan en vivo durante la conversación.

### 2. Amo del Calabozo como guía y director

El ADC funciona como un máster de rol entre humanos: observa la partida, interpreta lo que hace el protagonista y decide si conviene introducir un rumor, un encuentro, un giro, una quest o una nueva opción de diálogo.

- **Qué recibe:** un **registro estructurado de eventos** de la partida (no audio ni transcripciones): acciones del protagonista, lugar, hora, interacciones, elecciones de diálogo, objetos, descubrimientos, relaciones, emociones, misiones activas, eventos de otros NPC y resumen del estado del mundo. Solo hechos relevantes y acotados; nunca conversaciones enteras sin filtrar.
- **Qué produce:** propuestas en borrador, no mutaciones directas:
  - `EventProposal`: rumor, encuentro, suceso, cambio de rutina o presión de una facción.
  - `QuestProposal`: nueva quest o evolución de una existente, con objetivo, conflicto, gancho, obstáculos, caminos alternativos, pistas, consecuencias y recompensas acotadas.
  - `DialoguePatchProposal`: nuevas opciones de diálogo para un NPC (frases seleccionables por el jugador y respuestas posibles del NPC), asociadas a un nodo existente o a un nodo nuevo declarado en la propuesta.
  - `DirectorNote`: explicación breve para el jugador o para el diseñador cuando actúa como guía.
- **Validación del host:** el núcleo comprueba esquema cerrado, IDs existentes, canon, conocimiento limitado del NPC, precondiciones, efectos permitidos, rutas alcanzables, presupuesto de tokens/acciones, duración, caducidad, recompensas, duplicados, spoilers y seguridad. Lo inválido se rechaza o se descarta; el ADC nunca escribe directamente en el estado del mundo.
- **Momento de ejecución:** el ADC procesa **offline y asíncrono**, entre escenas o durante pulsos/turnos de simulación, nunca bloqueando una conversación. Sus propuestas se pueden precalcular y quedar listas antes de que el jugador llegue al NPC. Si el modelo falla o tarda demasiado, se usan las propuestas ya validadas o el **director determinista** por reglas (estancamiento, ritmo, eventos planificados).
- **Guía de la partida:** el ADC puede ofrecer orientación diegética (un rumor, una pista, una llamada) o una nota de director en texto si el jugador la pide; no sustituye al jugador ni resuelve la trama por él.

### 3. Cómo se insertan las nuevas opciones de diálogo

- Las opciones del ADC son **datos**: nodo destino, texto ES/EN, condiciones de visibilidad, efectos, etiquetas (`origin=adc`, `quest_id`, `campaign_id`) y un ID estable.
- Se insertan en el grafo de diálogo como nodos/ramas **generados y validados** en una fase de preparación (al iniciar sesión, al cambiar de capítulo o durante un pulso del ADC), no a mitad de una frase. El jugador puede ver la conversación como siempre; las opciones nuevas deben llevar de vuelta a nodos escritos o a nodos generados válidos.
- Límites: como máximo 1–2 opciones nuevas por nodo y conversación, con caducidad y presupuesto; no pueden saltarse flags, entregar objetos únicos, abrir zonas bloqueadas, revelar secretos sin pista ni crear bucles infinitos.
- **Trazabilidad y reproducibilidad:** se guardan semilla, versión del modelo, prompt/resumen de entrada, propuesta original, validación y estado final. Se puede reproducir, desactivar o descartar una rama generada sin perder la partida.
- **Canon y propiedad:** el contenido oficial y el generado se separan por origen; el ADC no modifica la línea temporal objetiva sin aprobación del host/diseñador. En una primera fase, el contenido generado se revisa o se limita a un modo experimental.

## Mejoras propuestas sobre la idea original

1. **Separar tres capas de contenido:** canon oficial inmutable, contenido comunitario/descargable y contenido generado en partida (`campaign_id`). Las tres pasan por el mismo contrato, pero el generado es descartable y no contamina el canon.
2. **Contrato cerrado y validable en C++20:** `EventProposal`, `QuestProposal` y `DialoguePatchProposal` con JSON schema/GBNF y validador; el LLM no escribe código ni texto libre en el grafo sin validación.
3. **Qué ve el ADC:** un **ledger de eventos** y un grafo de conocimiento por NPC; no recibe toda la partida ni la ficha completa de todos los personajes. Así se evitan alucinaciones, spoilers y propuestas que un NPC no podría conocer.
4. **Presupuesto y ritmo:** límite de propuestas por capítulo/día, cooldown entre intervenciones, máximo de quests activas, tamaño de ramas y tokens; el ADC debe saber **no intervenir** y dejar respirar las tramas existentes.
5. **Opciones generadas acotadas:** máximo 1–2 por conversación, siempre conectadas a un nodo escrito o declarado, con condiciones y efectos limitados; el jugador no debe notar que son «de relleno» ni recibir muros de texto.
6. **Diálogo clásico primero, LLM como amplificador:** el grafo oficial debe ser jugable y completo sin ADC. El ADC añade variantes, reacciones a lo ocurrido y ramas nuevas, no sustituye la autoría base.
7. **Modo estricto y modo experimental:** interruptor para desactivar contenido generado, previsualizarlo en el editor o limitarlo a un perfil de jugador; auditoría y replay integrados en el editor PC.
8. **Memoria de campaña resumida:** el ADC mantiene un resumen de lo que ha hecho el protagonista (no un historial infinito), con eventos importantes, decisiones y relaciones; se actualiza por pulsos y se guarda en la partida.
9. **Guía sin chat libre:** la ayuda del ADC llega como notas de director, rumores o pistas diegéticas y opciones de diálogo; no hace falta un chatbot permanente. Si se ofrece un canal de texto, es offline, con respuestas prevalidadas y sin audio.
10. **Asincronía y latencia percibida:** el ADC trabaja mientras el jugador explora o en segundo plano; si no ha terminado, no bloquea. El modelo local puede ser pequeño (1–3B) porque no necesita responder en tiempo real ni voz.
11. **Evaluación:** conjunto de partidas de prueba con eventos, propuestas esperadas, comprobaciones de canon y rúbrica humana; medir tasa de propuestas útiles, incoherencias, spoilers y coste. Los tests de audio desaparecen del camino crítico.
12. **Localización y estilo:** las opciones nuevas se generan con variantes ES/EN y guía de estilo/voz por NPC; no se traduce en runtime.

## Fases de implementación propuestas

1. **Cierre de voz:** documentar el archivo del spike y retirar STT/TTS del flujo del juego; conservar `voice_lab`/`voice_spike` solo como herramientas de experimentación.
2. **Formato de diálogo clásico:** diseñar el grafo de nodos/opciones/condiciones/efectos, editor o formato de datos, validador y pruebas; portar una escena de prueba (Marcelino) sin LLM.
3. **Ledger del protagonista:** registrar acciones, interacciones y descubrimientos relevantes con IDs y resúmenes; interfaz de lectura para el ADC.
4. **Contratos y validador del ADC:** `EventProposal`, `QuestProposal`, `DialoguePatchProposal`, `DirectorNote`; validación de canon, conocimiento, presupuestos y seguridad.
5. **Prototipo offline:** el ADC lee el ledger cada N minutos de simulación y propone una rama de diálogo o evento; el host la valida y la inserta en el grafo; si falla, no pasa nada y sigue el director determinista.
6. **Evaluación y editor:** modo de revisión de propuestas, replay y métricas; después, ampliar a quests y tramas generadas.

## Decisiones abiertas

- Modelo local concreto para el ADC (1–3B, según memoria/latencia) y si se ejecuta en el arranque o por pulsos asíncronos.
- Esquema exacto de datos de diálogo y si el editor vive dentro del juego o como herramienta PC separada.
- Nivel de autonomía del ADC en el MVP: solo eventos/notas, o también ramas de diálogo desde el principio.
- Si el jugador puede activar/desactivar contenido generado y cómo se le informa de su origen.
- Cómo se valida la calidad narrativa del contenido generado y quién aprueba las propuestas antes de convertirlas en canon.

## Referencias

- [[voz_dialogos_online_editor|Voz, diálogos, minijuegos comunitarios, editor y online]]
- [[arquitectura_ia_simulacion|Arquitectura de IA para la simulación de dinámicas humanas]]
- [[guardrails_conversacion_libre|Guardrails de conversación libre y papel del Amo del Calabozo]]
- [[../ideas_to_evaluate/amo_del_calabozo_quests_generativas|Idea futura: el Amo del Calabozo como creador de quests, aventuras y tramas]]
- [[../roadmaps/roadmap_mvp_simulacion_ia|Roadmap del MVP de simulación con IA]]
- `docs/references/voice_lab.md`, `docs/references/voice_spike_pc.md` y `docs/decisions/estrategia_modelos_locales_voz.md` (evidencia del spike)
- [[propuesta_spike_dialogo_clasico_adc|Propuesta de spike: conversación clásica estilo LucasArts con ADC asíncrono]]
