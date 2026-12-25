# Laboratorio de voces — fichas completas, quests, Amo y autonomía (2026-12-25)

Ampliación del spike de voz PC para que cada NPC reciba una ficha psicológica completa, se pueda cambiar de contexto de quest, hablar con el Amo del Calabozo y con el modelo directo, y dejar que el LLM actúe como cerebro del personaje con turnos autónomos. Trama y fichas **no canónicas**; el lore oficial no se modifica.

## Contextos disponibles (botones en la parte superior)

- **Marcelino** — puerta del ayuntamiento; custodio del archivo y del cajón 4.
- **Nieves** — Contratación; defiende el informe de la fuente frente a la contradicción acta/factura.
- **Roque** — tasca de la plaza; vio el camión de adoquines frente a la casa del concejal.
- **Amo del Calabozo** — meta-agente de dirección; sabe que es un juego y habla como director de la ficción, propone eventos/quests y explica límites.
- **Modelo directo** — chat libre con el modelo local (Qwen2.5-1.5B por defecto; Qwen3-1.7B alternativo) sin rol de NPC ni trama (prueba de capacidad del modelo).

Cada botón cambia escena, ficha visible, historial propio y prompt; el estado de cada personaje (ubicación, actividad, pensamiento, notas de memoria) es independiente.

## Ficha psicológica completa y visible

`scripts/ai/voice_lab_profiles.gd` define para Marcelino, Nieves y Roque: identidad, psicología (rasgos, autoengaño, anhelo), pensamientos e inquietudes, conocimientos, recuerdos, preocupaciones, relaciones con los otros NPC, conocimiento del entorno, hábitos, voz/estilo y reglas de personaje; el Amo tiene ficha propia de director y el modelo directo una ficha mínima de asistente.

El panel derecho de `scn_voice_lab.tscn` muestra la ficha extensa, el estado actual, notas recientes y el último prompt resumido. El prompt que recibe el LLM incluye **todas las secciones en formato operativo compacto** (para caber en contexto y latencia), el estado actual, el historial reciente, reglas de respuesta y ejemplos de voz por personaje; la ficha extensa queda íntegra para lectura humana. El panel se actualiza al cambiar de contexto, al responder y tras cada turno autónomo.

## Conversación y autonomía

- **Chat libre**: cada intervención se envía al LLM con su ficha, estado, historial (6 mensajes), escena y objetivo; no hay lista blanca de acciones ni comparación de palabras para responder. Respuesta provisional breve solo en pantalla mientras el modelo piensa (la voz SAPI provisional está **desactivada por defecto** para que el audio final coincida con el texto; se puede activar en la casilla); la respuesta final del LLM sustituye a la provisional y se locuta con Piper (caché por texto). Antes de mostrar o locutar se limpian bloques de razonamiento, etiquetas de plantilla, `/no_think` ecoado y prefijos del tipo «Marcelino:».
- **Turno autónomo (LLM)**: `Turno autónomo (LLM)` pide al modelo que decida `move/inspect/talk/wait/think`, lugar, actividad, pensamiento y diálogo; el resultado se parsea y actualiza el estado del personaje (visible en la ficha) y su memoria. Demuestra al LLM como cerebro que mueve e interactúa con el personaje, sin guion de acciones.
- **Amo del Calabozo**: recibe su ficha, el resumen del mundo y los estados de los NPC; su prompt le exige ser consciente de su papel de director, hablar de la ficción como juego cuando corresponde y no afirmar cambios de mundo no aplicados.
- **Modelo directo**: sin personaje; responde como asistente en español; sirve para medir capacidad bruta del modelo.
- **Voz y dispositivos**: PTT con micrófono/altavoces seleccionables, medidor de nivel, fallback a Predeterminado y STT Whisper con `-otxt`; `project.godot` mantiene `[audio] driver/enable_input=true`. En este laboratorio el TTS final usa Piper con `--input_file`/`--output_file` directos, sin `cmd.exe` ni tuberías, valida que el WAV generado supere la cabecera de 44 bytes y regenera cachés vacías; si falla, cae a SAPI con el texto final limpio. El provisional SAPI está desactivado por defecto.

## Modelo, memoria y archivos

- Modelo por defecto: **Qwen2.5-1.5B-Instruct Q4_K_M** (1.117.320.736 bytes, SHA-256 `6a1a2eb6…e434e9407e`; Apache-2.0; GGUF ignorado en `builds/models/`; manifiesto `voice_lab_manifest.json` y licencia `Qwen2.5-1.5B-Instruct-GGUF.LICENSE` en `games/retro_rpg/assets_src/models/`). Alternativas: Qwen3-1.7B-Q4_K_M y Qwen2.5-0.5B; `RP_VOICE_MODEL` permite forzar otro GGUF. En el lab: contexto **3072**, 160 tokens de chat (192 en turno autónomo), 8 hilos, temperatura 0.35 y sampler con top_k 20, top_p 0.80 y penalización de repetición 1.12. La sonda de RSS de Qwen2.5-1.5B a 3072 está pendiente (la de Qwen3-1.7B a 1024 fue 2.058 MB RSS). `NativeLlamaBackend` tokeniza con `parse_special=true` para que ChatML y los tokens de fin de turno funcionen. Criterio de tamaño, fine-tuning y límites en `games/retro_rpg/docs/decisions/estrategia_modelos_locales_voz.md`.
- Archivos: `scripts/voice_lab.gd`, `scenes/scn_voice_lab.tscn`, `scripts/ai/voice_lab_profiles.gd`, `scripts/ai/voice_lab_engine.gd`, `tests/voice_lab_autotest.gd`. `phase2_scene.gd` abre el laboratorio con `real-politics.exe -- --voice-spike` (el banco antiguo sigue en `--voice-spike-legacy`).
- Sesiones: `user://voice_lab/sessions/session_*.jsonl` (turnos, autonomía, STT/TTS); informes `user://voice_lab/voice_lab_*.json`.
- Lanzador: `python scripts/tools/voice_spike_pc.py --play` (la app abre el laboratorio; el selftest clásico usa el modo legacy).

## Pruebas

- `tests/voice_lab_autotest.gd` → `VOICE_LAB_AUTOTEST_OK profiles=5 contexts=5 dossier_sections=ok prompt=ok autonomous_move=ok` (sin LLM; añadido a `run_tests`/CI).
- Autoplay visible con Qwen2.5-1.5B (por defecto): `VOICE_LAB_UI_OK contexts=5 turns=4 llm=true autonomous=true location=Puerta del ayuntamiento activity=Vigilar la puerta y ordenar el archivo`; captura `builds/reviews/voice_lab_exported.png`. En la sesión: «¿Me deja pasar?» → «¡Por supuesto! Pase por favor.», el Amo describe la trama estancada y el modelo directo resume el laboratorio; el turno autónomo se parsea también desde líneas `clave: valor` cuando el modelo no devuelve JSON (`parsed=true`). En sonda con Qwen2.5: «Buenos días, como te llamas.» → «Buenos días, soy Marcelino. ¿Cómo puedo ayudarte hoy?». Exportación actual: `builds/windows/real-politics-v13.exe` (`105.851.216` bytes). En la build exportada v13 el laboratorio usó Qwen2.5-1.5B sin variables de modelo y generó tres WAV Piper reales (107.052–496.172 bytes, 2,43–11,25 s).
- **TTS final (corregido 2026-12-25)**: el síntoma «suena el provisional SAPI pero no la respuesta del LLM» era un fallo de `_tts_worker`: ejecutaba Piper con `cmd.exe` + tubería y creaba WAV de 44 bytes (cabecera sin muestras); el autoplay solo miraba código de salida y existencia del archivo. Ahora se llama directamente a `piper.exe --model ... --input_file ... --output_file ...`, se fija `PYTHONPATH` para el entorno hijos y se rechazan/regeneran WAV vacíos. Verificado en dev y en v13 exportada (`107.052–496.172` bytes, `2,43–11,25 s`); el selftest del banco antiguo también volvió a generar WAV no vacíos (`200–510 KB`).
- **Límites**: Qwen2.5-1.5B tarda ~4–6 s en el primer turno de cada contexto (~825 tokens de prompt, carga incluida) y ~1–2 s con prefijo KV reutilizado; Qwen3-1.7B alternativo tarda ~8–17 s. La naturalidad mejora con instrucciones y ejemplos, pero el 1.5B aún puede ser demasiado permisivo (Marcelino dejó pasar a la primera), filtrar hechos que su personaje callaría o contradecir su ficha; el turno autónomo no valida acciones/ubicaciones contra el juego y la memoria persiste solo en la sesión. Sin persistencia entre lanzamientos ni resumen automático de conversaciones largas.
