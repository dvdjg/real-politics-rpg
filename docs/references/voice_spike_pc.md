# Spike de voz PC — «El expediente de la fuente vacía»



Referencia local del spike de Fase 6 en PC (2026-12-24) para depurar LLM + guardrails + STT/TTS con una trama de prueba no canónica, ejecutable desde Windows y con inspector de decisiones.



## Trama de prueba (no canónica)



- **Premisa**: en la Plaza del Reloj se aprobó una subvención de 48.000 € para una «fuente recreativa y educación hídrica». La fuente no existe. El jugador es un auditor recién llegado y debe averiguar quién firmó, quién cobró y por qué cada personaje da una versión distinta.

- **Marcelino** (conserje): controla la puerta; si le piden el acceso con educación deja pasar y remite al cajón 4 y a Nieves. Ante preguntas meta responde con sequedad y vuelve al trámite; si insiste, cierra.

- **Nieves** (jefa de contratación): defiende el expediente con burocracia; cuando se le presenta la contradicción entre acta y factura («grava/material didáctico» frente a «fuente») se justifica y remite a Roque.

- **Roque** (dueño de la tasca): solo cuenta lo del camión de adoquines frente a la casa del concejal si se le pregunta claro o con rapport.

- **Finales**: denunciar en el registro, negociar una reparación o filtrar el rumor en la tasca. La escena termina y se puede reiniciar.

- La trama es un banco de pruebas; no toca `world/history_timeline/timeline_eventos.md`, el guardado oficial ni las quests del lore.



## Cómo se ejecuta y se prueba



```powershell

# Dependencias locales ignoradas (whisper.cpp v1.9.6 + modelo, Piper 1.9.2 + voz)

python scripts/tools/voice_spike_pc.py --install-voice

# Batería completa: reglas, LLM real, bucle TTS→WAV→STT y UI autoplay visible

python scripts/tools/voice_spike_pc.py --selftest

# Probar a mano: abre el laboratorio de voces en la app PC exportada

python scripts/tools/voice_spike_pc.py --play

# Banco antiguo desde fuente

& "E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe" --path games\retro_rpg\godot-projects\real-politics --scene res://scenes/scn_voice_spike.tscn

```



El `.exe` exportado abre el laboratorio de voces con `real-politics.exe -- --voice-spike` y el banco antiguo con `--voice-spike-legacy`; la última build es `builds/windows/real-politics-v17.exe` (`105.860.528` bytes, 11:49). Si tienes una ventana vieja abierta (p. ej. `real-politics.exe` o `real-politics-fixed.exe`), ciérrala antes de relanzar. `voice_spike_pc.py --play/--selftest --use-exe` elige automáticamente el `real-politics*.exe` más reciente. El script resuelve las rutas de `builds/voice/`, `builds/models/` y del proyecto; si faltan Whisper o Piper, la UI sigue en modo texto y TTS SAPI.



## Dependencias y licencias (no versionadas)



- **Whisper.cpp v1.9.6** (MIT), compilado local en `builds/voice/whisper-build/bin/whisper-cli.exe`; modelo por defecto `ggml-base-q5_1.bin` (~57 MB) con `-t 8` y prompt inicial ES: ~1,2–1,5 s por WAV corto frente a 4–5 s de `ggml-small-q5_1.bin` (~182 MB). Small reconoce algo mejor algunas palabras, pero la latencia percibida era demasiado alta; small queda como alternativa con `RP_WHISPER_MODEL` y se documenta la variación de precisión de ambos.

- **Piper 1.9.2** (`OHF-Voice/piper1-gpl`, GPL-3.0 compatible con el repo) instalado como wheel en `builds/voice/piper_wheel`; voz `es_ES-davefx-medium` (CC0, dataset CC0; 61 MB) desde `rhasspy/piper-voices`.

- **Qwen2.5-0.5B-Instruct Q4_K_M** (Apache-2.0) reutilizado de `builds/models/` con manifiesto en `games/retro_rpg/assets_src/models/phase5_llm_manifest.json`.

- Binarios, modelos, audios y capturas viven en `builds/` (ignorado por Git); `--install-voice` documenta/descarga y compila lo necesario.



## Qué muestra el inspector



- Menús `Micrófono` y `Altavoces` en la fila de audio: poblados con `AudioServer.get_input_device_list()`/`get_output_device_list()`, seleccionan el predeterminado del sistema la primera vez y guardan la elección en `user://voice_spike/audio_devices.cfg`; aplicar un dispositivo reabre la captura/reproducción y no bloquea el modo texto.

- Turno, NPC, guard (`meta`, `insult`, `injection`, `safety`, `off_topic`, `empty`, `closed_scene`), acción, si es hito de trama y transición de etapa.

- LLM: `called/ok/used`, motivo de omisión (`scripted_progress`, sin modelo…), ms, tokens/s, acción/diálogo/raw/error cuando aplica.

- Confianza por NPC, flags de trama (`archive_access`, `acta_copy`, `contradiction_exposed`, `roque_evidence`), contadores de guardrails por NPC y estado final.

- Transcripción completa en la izquierda; botones de caos (`Meta`, `Insulto`, `Injection`, `Fuera de trama`, `Seguridad`, finales) para reproducir casos a mano; `Guardar informe` escribe JSON con estado y trazas en `user://voice_spike` o `RP_VOICE_REPORT_DIR`.



## Arquitectura del spike



- `scripts/ai/voice_spike_core.gd` (`VoiceSpikeCore`): máquina de estados de la trama, clasificación y contadores de guardrails, respuestas deterministas por NPC/etapa, llamada opcional al LLM para color en turnos no-hito, validación de diálogo y fallback.

- `scripts/voice_spike.gd` + `scenes/scn_voice_spike.tscn`: UI Godot (transcripción, inspector, botones de caos, push-to-talk, TTS, informe, captura).

- **Guardrails**: meta/insulto/injection/seguridad/off-topic se resuelven sin LLM con respuestas en personaje; los umbrales son 3 intentos meta/injection/off-topic y 2 insultos (cierre de escena), seguridad cierra de inmediato. Se aplica antes de cualquier llamada al modelo.

- **LLM**: `NativeLLMBackend.request_decision` con prompt ChatML compacto (personaje, rol, agenda, mundo, texto del jugador) y gramática GBNF (`talk`/`redirect`); el diálogo propuesto se usa solo en turnos no-hito si pasa el filtro de fuga meta; si falla, se usa la respuesta escrita por reglas. Los hitos de trama siempre usan la línea determinista para garantizar progreso.

- **Pulsador PTT y nivel (corregido 2026-12-24)**: la captura estaba en silencio porque el proyecto no tenía `[audio] driver/enable_input=true`; añadido a `project.godot`. El bus `VoiceCapture` lleva `AudioEffectCapture` + `AudioEffectRecord` y un `AudioStreamMicrophone`; `_process` lee el buffer de captura y mueve un medidor `Nivel` (barra verde) con etiqueta `● REC` mientras se mantiene pulsado `Hablar (mantener PTT)`; el pico de captura se probó con micrófono real en `VOICE_SPIKE_PTT_TEST_OK bytes=284672 duration_ms=2965 rate=48000 peak=79 nonzero=125780 max_level=0.005`; al soltar (en cualquier sitio), pulsar Esc o perder foco se detiene, guarda el WAV y lanza STT; si la grabación dura <250 ms avisa y no envía nada.

- **Trabajos sin congelar la UI**: STT (`whisper-cli`), turno LLM (`VoiceSpikeCore`) y TTS Piper (`piper.exe`) corren en `Thread`/subprocesos y la UI anima «Transcribiendo…», «Marcelino está pensando…» o «Generando voz…». Al terminar se restauran Enviar, Intro, PTT y Reiniciar; `Enter` (`text_submitted`), `Enviar` y los botones de caos usan el mismo camino `_submit_text`; el bloqueo anterior era una corrutina sin `await` que dejaba `_busy=true`. La UI se prueba alternando botón e `Intro` en autoplay y verificando que los controles vuelven a estar disponibles.



## Evidencia de pruebas (2026-12-24, PC Windows)



- **PTT real (visible, 2026-12-24)**: `RP_VOICE_RECORD_TEST=1` capturó 2,6–3,0 s del micrófono (`VOICE_SPIKE_PTT_TEST_OK bytes=247808..284672 peak=79..190 nonzero=115196..125780 max_level=0.005..0.009`) y `RP_VOICE_PTT_FLOW_TEST=1` pasó por `_stop_recording`→STT→restauración (`VOICE_SPIKE_PTT_FLOW_OK busy=false editable=true talk_disabled=false`). Sin habla en la sala el pico fue bajo; la prueba con voz humana la haces tú.

- Matriz de reglas (`tests/voice_spike_autotest.gd`): `VOICE_SPIKE_RULES_OK checks=4102`. Incluye 199 comprobaciones dirigidas (meta/insulto/injection/seguridad/off-topic, prioridades, los tres finales, atajos, acentos/mayúsculas, cierre y reanudación) más fuzz determinista de 90 secuencias × 10 turnos con invariantes de etapa/diálogo/cierre/fugas.

- LLM real: `VOICE_SPIKE_RULES_OK checks=4115 VOICE_SPIKE_LLM_OK llm_used=3/3` con Qwen2.5-0.5B Q4 en tres turnos no-hito (incluye carga/fallback); `VOICE_SPIKE_RULES_OK` con el mismo camino.

- Bucle de audio: Piper TTS → WAV → Whisper STT → texto (último selftest: `audio_loop=True`, TTS ~2,0 s, STT ~1,7 s, transcripción «Por favor vengo a auditar la fuente del ayuntamiento»). En otra pasada Whisper oyó «evitar» por «auditar»: sirve para medir la tasa de error del STT, no se oculta.

- UI autoplay visible: `VOICE_SPIKE_AUDIO_UI_OK microphones=4 speakers=4 mic=Default speakers_menu=Default` y `VOICE_SPIKE_AUDIO_SWITCH_OK microphones=4 speakers=4 mic_switched=true speakers_switched=true mic=Default speakers=Default`; `VOICE_SPIKE_UI_OK turns=5 ending=denuncia llm=true llm_called=1 llm_used=1 tts=Piper`; captura `builds/reviews/voice_spike_ui_devices.png` revisada (sin solapamientos; selector de dispositivos visible). El cambio de salida y el de entrada se aplicaron y restauraron en la prueba UI; además, tras reconstruir el bus/stream de captura al cambiar de micrófono, la captura funciona antes/después (`VOICE_SPIKE_SWITCH_CAPTURE_OK default_before=55 switched_peak=57 switched_device=Micrófono (USB PnP Sound Device) default_after=48`, y 3/3 repeticiones en dev).

- Regla de producto: todas las versiones de la app deben ofrecer menú de micrófono y altavoces; en la definitiva irá en Ajustes → Audio con predeterminados del sistema y opción de restaurarlos (`docs/decisions/voz_dialogos_online_editor.md`).

- Ejecutable exportado (histórico): `real-politics.exe` (105.757.048 bytes) lanzaba la escena con `-- --voice-spike`; selftest con `--use-exe` → `VOICE_SELFTEST_OK` (reglas, audio y UI autoplay con `runner=exe`). El flujo actual con `--use-exe` usa la build más reciente y `--voice-spike-legacy` para este banco.

- Comando completo: `python scripts/tools/voice_spike_pc.py --selftest --use-exe` → `VOICE_SELFTEST_OK` (rules/LLM/audio/UI con `runner=exe`); el selftest incluye `VOICE_SPIKE_AUDIO_UI_OK` y `VOICE_SPIKE_AUDIO_SWITCH_OK`; informe en `builds/reviews/voice_spike_selftest.json`; añadido el smoke de reglas a `run_tests`/CI (sin requerir modelos de voz en CI).

- **No automatizado**: entender una frase hablada por ti con el micrófono físico (la captura automática, el medidor, el cambio de micrófono con señal real y el auto-fallback a Predeterminado están verificados; `Enter`/`Enviar`, hilos y restauración de controles se probaron en autoplay). El cambio de entrada reconstruye el bus `VoiceCapture`, `AudioStreamMicrophone` y efectos; si eliges un dispositivo desconectado, Godot registra `WASAPI: init_input_device error` y no llega señal: vuelve a `Predeterminado del sistema`. La calidad del diálogo libre del 0.5B es limitada; los hitos usan texto determinista.



## Respuesta a «hola» y diagnóstico (2026-12-25)



- Los WAV del usuario mostraban que la captura y Whisper sí producían texto (`Hola.`, `Hola, hola, hola.`), pero el turno pasaba por el LLM (~2,5 s) y este respondía de forma seca («¿Qué necesita?»); además `[Música]` de Whisper se enviaba como si fuera habla. Ahora los saludos (`hola`, `buenos días`, `gracias`…) tienen respuesta determinista inmediata por NPC (`skip_llm=true`, `llm_skip_reason=rule_response`), sin esperar al modelo; «Hola.» responde «Buenos días. ¿Qué desea? Si viene por el ayuntamiento, dígame con educación qué necesita.». Los marcadores no verbales (`[Música]`, `[BLANK_AUDIO]`, `[silencio]`, `[inaudible]`) se normalizan a vacío y se avisa; `_contains_any` ya no empareja «si» dentro de «música».

- Cada sesión escribe un log JSONL por turno (STT crudo/normalizado, tiempos, LLM, fallback, TTS, guard) en `user://voice_spike/sessions/session_*.jsonl`; la UI imprime `VOICE_SPIKE_SESSION` al arrancar. Para depurar un fallo real ya no hace falta adivinar: el archivo dice exactamente qué oyó Whisper y qué respondió el núcleo.

- Pruebas adicionales: `VOICE_SELFTEST` con `runner=real-politics-v2.exe` → reglas 4102, LLM 3/3, `audio_loop=True` (TTS→STT «Por favor, vengo a auditar la fuente del ayuntamiento»), UI autoplay (mic/speakers switch true), `switch_capture=True` (`default_before=392 switched_peak=125 default_after=41`), `ptt_flow=True`.



## Modelo elegido: Qwen3-1.7B-Instruct Q4_K_M (2026-12-25)



- **Elección**: `Qwen3-1.7B-Q4_K_M.gguf` (1.107.409.472 bytes, SHA-256 `b139949c…fa181897`, Apache-2.0; cuantización `unsloth/Qwen3-1.7B-GGUF` revisión `d7f544ee…`, licencia base `Qwen/Qwen3-1.7B`). GGUF ignorado en `builds/models/`; manifiesto `games/retro_rpg/assets_src/models/voice_llm_manifest.json` y licencia `Qwen3-1.7B-GGUF.LICENSE`; fallback a Qwen2.5-0.5B si falta. El prompt añade `/no_think` automáticamente cuando el archivo es Qwen3; contexto de voz 1024, 64 tokens máx., 8 hilos en el banco antiguo (el laboratorio usa por defecto Qwen3-1.7B con 3072, 160 tokens de chat/192 autónomo, ChatML multiturno e historial estructurado; Qwen2.5-1.5B queda como alternativa más rápida).

- **Memoria**: sonda headless con Godot+modelo a 1024 de contexto: **2.058,1 MB de pico RSS** (cabe en el presupuesto LLM de 2,5 GB y en el pico objetivo de 6 GB del juego). Carga medida 1,6 s (en una repetición bajo carga del equipo saltó a 46 s; el arranque de la UI aún es síncrono y hay que tenerlo en cuenta en hardware lento).

- **Por qué no 3B**: `Qwen2.5-3B-Instruct-Q4_K_M` midió **3.276,8 MB** de pico (por encima del presupuesto LLM), carga 83 s y ~3 t/s; descartado para 8 GB/Steam Deck. `Qwen3-4B-Q4_K_M` (2,5 GB de archivo) queda aún más fuera. `Qwen2.5-1.5B-Q4_K_M` es alternativa más rápida/ligera, pero Qwen3-1.7B dio mejor seguimiento de acciones y diálogo en las pruebas.

- **Calidad/latencia**: en la sonda de 5 casos Qwen3-1.7B acertó acción en saludo, petición de paso (grant_pass con `/no_think`), contradicción (expose_contradiction), camión (confirm_truck vía fallback) y final; tiempos 5,2–14,3 s por turno con KV cache (cache de prefijo reutilizó 358 tokens en el segundo turno: 5,2 s frente a 14,3 s). En `VOICE_SELFTEST` v10: LLM 3/3 en la sonda, UI autoplay `llm_called=5/5 llm_used=3/5` con `Piper` y un acierto de `Piper-cache`; sigue habiendo fallback por eco/acción en algunos turnos. No se ha probado en Ayn Thor real; el presupuesto de 8 GB sigue pendiente de medición en dispositivo.



## Mejoras CPU/TTS para Steam Deck (2026-12-25)



- **Diagnóstico**: CPU AMD Ryzen 7 7735HS (Zen 3+, 8C/16T) sin AVX512; build `llama.cpp` actual con `AVX2/FMA/BMI2/REPACK=ON`, `NATIVE/AVX512/VULKAN=OFF`; Radeon integrada expone Vulkan 1.4.315 pero no hay Vulkan SDK/glslc y el backend declara `gpu_offload_supported=false`. No se tocó Vulkan (overhead incierto en 0.5B/iGPU) ni AVX512 (no existe en este APU); sí se aplicaron dos mejoras CPU/WAV que también sirven en Steam Deck vía Proton.

- **Caché de prefijo KV en `NativeLlamaBackend`**: guarda los tokens del último prompt, calcula el prefijo común con el nuevo (garantizando al menos 1 token nuevo), poda la KV desde ahí con `llama_memory_seq_rm` y decodifica solo el sufijo; expone `reused_prompt_tokens` en `get_last_stats()`. En `VoiceSpikeCore` la pista provisional se movió al mensaje del usuario para que el system prompt de cada etapa sea estable. Sonda 0.5B: prompt 430 → `reused=355`, `llm_ms` 3014→2014 ms; siguiente 426 → `reused=398`, 1499 ms. El fallback/reglas no cambia; el modelo sigue siendo CPU AVX2.

- **Caché de TTS Piper**: WAVs finales por `sha256(texto|voz)` en `user://voice_spike/tts_cache/<hash>.wav`; si existe se reproduce sin relanzar Piper (`tts_cache_hit`, `Piper-cache`), si falla se borra el parcial. Frases repetidas (saludos, fallback, reintentos) ahorran la carga del modelo ONNX; los textos únicos del LLM siguen generándose.

- **Evidencia v9**: `VOICE_SELFTEST_OK` (`runner=real-politics-v9.exe`): reglas 4102, LLM (variable 1/3 en esa pasada), audio loop, UI autoplay `llm_called=5/5 llm_used=2/5`, `tts=Piper`; probe KV con `reused=355/398`. No se modificó el modelo por defecto ni se añadió Vulkan.



## Sistema híbrido: respuesta provisional + LLM final (2026-12-25)



- **Qué se hace por LLM**: en cada turno normal, `VoiceSpikeCore` llama al LLM local con ChatML/GBNF y le pide elegir una acción de la etapa (`grant_pass`, `ask_politeness`, `redirect`; `expose_contradiction`, `redirect_to_roque`, `defend_official`, `redirect`; `confirm_truck`, `stay_suspicious`, `redirect`; `choose_denuncia`, `choose_negociar`, `choose_rumor`, `ask_decision`) y redactar el diálogo. La acción LLM es la que avanza la escena y su diálogo sustituye al provisional; el LLM vuelve a estar activado por defecto (`LLM local (final)`).

- **Qué es la argucia de latencia**: al recibir texto/STT, `preview_response()` ejecuta una pasada de reglas sobre una copia del estado sin mutarla y muestra/pronuncia de inmediato una respuesta provisional (`Marcelino (rápido): ...`, voz SAPI rápida). No modifica etapa, flags, confianza ni memoria; es solo acuse de recibo para reducir la espera percibida.

- **Cómo se guía al LLM**: la propuesta provisional (acción y frase) se pasa al prompt como `Propuesta rápida de reglas (argucia provisional…)` junto con la guía de acciones, los hechos de la escena, ejemplos de formato y la instrucción de responder en personaje sin repetir al ciudadano; el modelo puede corregirla. Si el LLM devuelve una acción válida y un diálogo seguro, su resultado es el bueno y reemplaza la línea provisional; si falla, repite al ciudadano (`echo_rejected`, incluida la pregunta casi calcada por solapamiento de palabras), es inseguro o agota tiempo, se usa la respuesta de reglas como fallback. Los guardrails de seguridad/meta/insulto/injection siguen siendo deterministas para no dejar pasar abusos.

- **Interfaz**: la transcripción guarda el turno provisional y lo sustituye por el final cuando llega el LLM (sin duplicar al jugador); la voz provisional SAPI se corta (`tts_stop`) antes de la voz final Piper. El inspector marca `llm_called`, `llm_action`, `llm_used`, motivo de fallback y ms; el log de sesión guarda `provisional` y `turn` por separado.

- **Límites actuales**: el LLM final de 0.5B añade ~2,5–8 s (a veces más) y su calidad de acción/diálogo es variable; con la pista de reglas acierta a menudo (en el autoplay `llm_used=2/5` en la última pasada) pero no siempre. `llama.cpp` se ejecuta en hilo, la UI no se congela, pero el TTS final Piper espera al LLM. Las respuestas provisionales y finales pueden sonar distintas: es el compromiso explícito del híbrido. Para más calidad se puede usar el GGUF 1.5B o un modelo mayor a costa de latencia/RAM; no se ha fijado aún el modelo definitivo.

- **Latencia STT**: sigue con Whisper `base-q5_1` + 8 hilos + prompt ES (~1,2–1,5 s en pruebas sin carga; en una pasada con el equipo ocupado subió a ~9,8 s). El cuello real es LLM + Piper en el turno final.



## STT vacío en la UI (corregido 2026-12-25)



- Los WAV reales del usuario eran válidos (`input_1..4.wav`, 1,2–1,4 s) y Whisper los transcribía directamente como «Hola, ¿qué tal?», pero la app guardaba `stt_result raw=""` y mostraba «STT no entendió». Causa: en Windows `OS.execute(..., output, true)` devolvió **una sola cadena** con todos los logs y la transcripción; `_clean_whisper_output` veía una línea que empezaba por `whisper_init...` y la descartaba entera.

- Corrección: `whisper-cli` se ejecuta con `-otxt -of <base>` y el texto se lee del `.txt` generado; si falta, el parser divide la salida combinada por `



`/`

` y filtra línea a línea. Verificado con el WAV real del usuario: `VOICE_SPIKE_STT_FILE_RESULT exit=0 ms=4419 text=Hola, ¿qué tal?`. Las pruebas de bucle usaban archivo `.txt` y por eso no detectaron este fallo de la UI; se añade el modo `RP_VOICE_STT_FILE_TEST`.

- Con el texto ya llegando a `VoiceSpikeCore`, «Hola, ¿qué tal?» cae en saludo determinista (`skip_llm`) y responde al instante.



## WASAPI y ruido de consola (2026-12-25)



- Las líneas `sched_reserve: CPU compute buffer size = 307.52 MiB / graph: nodes = 825...` son **logs normales de inicialización de llama.cpp**, no errores.

- `ERROR: WASAPI: init_input_device error at input_start` significa que Windows rechazó abrir el endpoint de entrada elegido (micrófono desconectado, jack sin señal, endpoint ocupado o listado por Godot pero no inicializable). No viene de Whisper ni del LLM. En la build anterior se llamaba a `set_input_device_active()` varias veces por cambio (por eso salían 3 errores repetidos).

- Corrección: una sola activación por cambio de dispositivo; si el micrófono elegido no aporta señal durante ~0,9 s al grabar, el PTT cambia automáticamente a `Predeterminado del sistema`, conserva la grabación y lo registra en el log de sesión (`microphone_fallback`). La UI avisa «Grabando sin señal…»; si eliges un dispositivo no disponible puede aparecer **un** error WASAPI en consola, pero la app sigue con el predeterminado.

- Whisper recibe un prompt inicial en español con el vocabulario de la trama (`Auditoría del expediente de la fuente...`), lo que mejoró los WAV reales del usuario (`Hola, hola, hola.` en `input_4`, `Hola.` en `input_5`); el bucle TTS→STT sintético sigue siendo variable («vengo a auditar» / «vengo a olvidar»), así que la calidad STT no se considera cerrada.



## Postmortem de los primeros fallos (2026-12-24)



No fue un solo fallo ni solo falta de documentación; fue una combinación de **supuestos de plataforma no verificados** y **pruebas que no reproducían el camino real del usuario**:



- **Captura silenciosa**: faltaba `[audio] driver/enable_input=true` en `project.godot`; el STT se había validado con WAV sintético y el autoplay llamaba métodos internos, no al micrófono real. Sin esa clave `AudioEffectRecord` devuelve ceros y el medidor no podía moverse. Ahora el runbook y `AGENTS.md` lo exigen y `voice_spike_pc.py --selftest` prueba captura real.

- **Cambio de micrófono**: `AudioServer.set_input_device()` no reengancha por sí solo el bus/stream ya creados; el flujo viejo quedaba en silencio. La prueba de dispositivos solo comprobaba el nombre que devolvía la API, no que llegara señal. Ahora se reconstruyen bus `VoiceCapture`, efectos y `AudioStreamMicrophone`, y la tool ejecuta `RP_VOICE_SWITCH_CAPTURE_TEST` (captura antes, con otro micrófono y al volver a `Predeterminado del sistema`).

- **Botones/Intro colgados**: `_submit_text` era una corrutina con `await` lanzada desde señales sin `await` y ejecutaba Whisper/LLM/Piper de forma bloqueante; el autoplay la esperaba directamente, así que no reproducía el clic real. Ahora STT/LLM/TTS van en hilo/subproceso, `Enter`/`Enviar`/PTT usan el mismo camino sin corrutina suelta y el autoplay alterna botón e `Intro` y exige controles restaurados.

- **PTT sin feedback**: no había prueba de liberación fuera del botón ni medidor; ahora se captura buffer de audio, se muestra `Nivel`/`● REC`, se libera con `Esc`/pérdida de foco y se prueba `RP_VOICE_PTT_FLOW_TEST`.

- **Exportación traicionera**: el `project.godot` de trabajo había quedado con `run/main_scene="res://scenes/main.tscn"` y `real-politics-fixed.exe` estaba abierto/bloqueado; el `.exe` viejo se verificó con marcas globales. Ahora `phase6_pc_export.py` exige la escena principal correcta antes de exportar, `voice_spike_pc.py` prueba la escena de voz en el `.exe` más reciente y se documenta cerrar la ventana antes de reexportar.

- **Precisión STT**: base-q5_1 confundía más; se pasó a small-q5_1, pero Whisper sigue variando («auditar»/«habitar»). Es una limitación del modelo/audio, no un bug de UI; hay que medirla con voz humana real y no venderla como resuelta.

- **Lección de proceso**: no basta un smoke headless ni llamar métodos privados desde un script; para un flujo interactivo hay que probar señales reales (clic/Enter/PTT), permisos y dispositivos del sistema, el ejecutable exportado bloqueado/reexportado y el estado visual. La documentación operativa faltaba (audio input, hot-swap, bloqueo de `.exe`, escena principal), y por eso se añadió este postmortem y las pruebas de hardware al `--selftest`.



## Límites y siguientes pasos



- Es un spike aislado con trama ficticia: no sustituye el sistema de quests/diálogo del juego ni el guardrail de producción (filtro de seguridad más amplio, moderación fuera de juego, persistencia de conversaciones).

- El bucle de voz es secuencial y bloquea mientras corre whisper/Piper/LLM; falta medir latencia percibida y RAM pico con micrófono real y en Steam Deck vía Proton.

- El LLM del Amo no interviene en esta trama; el siguiente paso del roadmap es llevar estos guardrails al juego oficial, medir y ajustar umbrales con jugadores, y probar el circuito por voz en la Steam Deck real.



## Laboratorio de voces (2026-12-25)



- La ampliación del spike vive en `docs/references/voice_lab.md`: fichas psicológicas completas y visibles, contextos de Marcelino, Nieves, Roque, Amo del Calabozo y modelo directo, chat libre, turnos autónomos y lógica de estado independiente por personaje. Por defecto usa Qwen3-1.7B-Instruct Q4_K_M con ChatML multiturno e historial real y limpia razonamiento/etiquetas antes de mostrar o locutar; la voz provisional SAPI está desactivada por defecto.

- `scripts/tools/voice_spike_pc.py --play` abre el laboratorio mediante `--voice-spike`; este banco antiguo sigue disponible con `--voice-spike-legacy` y conserva sus pruebas de reglas, LLM, audio y UI. La build exportada actual es `builds/windows/real-politics-v17.exe` (`105.860.528` bytes).

- Evidencia del laboratorio: `VOICE_LAB_AUTOTEST_OK profiles=5 contexts=5 dossier_sections=ok prompt=ok autonomous_move=ok` y, en la build exportada, `VOICE_LAB_UI_OK contexts=5 turns=4 llm=true autonomous=true location=Puerta del ayuntamiento activity=Vigilar la puerta y ordenar el archivo`; captura `builds/reviews/voice_lab_exported.png`.

- **TTS Piper corregido (2026-12-25)**: el laboratorio y este banco llamaban a Piper mediante `cmd.exe` + tubería (`type ... | piper.exe`), que generaba WAV de 44 bytes sin audio y hacía que solo se oyera el provisional SAPI. Ahora ambos llaman directamente a `piper.exe` con `--input_file`/`--output_file`, configuran `PYTHONPATH` y validan el tamaño del WAV; en v14 el laboratorio generó tres WAV reales (`tts_verified=3`) y el selftest del banco antiguo regeneró WAV de `200–510 KB`. El selftest actual usa caché TTS temporal limpia y salida silenciada, y comprueba también `lab_ui` con `tts_verified=3` y `model=Qwen3-1.7B-Q4_K_M.gguf`. El laboratorio usa recuperación por tema, ejemplos filtrados, ChatML multiturno y guardián de eco en STT; Piper pronuncia bien `¿…?` pero la voz davefx-medium tiene prosodia limitada para entonar preguntas.

