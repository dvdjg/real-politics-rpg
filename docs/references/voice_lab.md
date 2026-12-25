# Laboratorio de voces — fichas completas, quests, Amo y autonomía (2026-12-25)

Ampliación del spike de voz PC para que cada NPC reciba una ficha psicológica completa, se pueda cambiar de contexto de quest, hablar con el Amo del Calabozo y con el modelo directo, y dejar que el LLM actúe como cerebro del personaje con turnos autónomos. Trama y fichas **no canónicas**; el lore oficial no se modifica.

## Contextos disponibles (botones en la parte superior)

- **Marcelino** — puerta del ayuntamiento; custodio del archivo y del cajón 4.
- **Nieves** — Contratación; defiende el informe de la fuente frente a la contradicción acta/factura.
- **Roque** — tasca de la plaza; vio el camión de adoquines frente a la casa del concejal.
- **Amo del Calabozo** — meta-agente de dirección; sabe que es un juego y habla como director de la ficción, propone eventos/quests y explica límites.
- **Modelo directo** — chat libre con Qwen3-1.7B sin rol de NPC ni trama (prueba de capacidad del modelo).

Cada botón cambia escena, ficha visible, historial propio y prompt; el estado de cada personaje (ubicación, actividad, pensamiento, notas de memoria) es independiente.

## Ficha psicológica completa y visible

`scripts/ai/voice_lab_profiles.gd` define para Marcelino, Nieves y Roque: identidad, psicología (rasgos, autoengaño, anhelo), pensamientos e inquietudes, conocimientos, recuerdos, preocupaciones, relaciones con los otros NPC, conocimiento del entorno, hábitos, voz/estilo y reglas de personaje; el Amo tiene ficha propia de director y el modelo directo una ficha mínima de asistente.

El panel derecho de `scn_voice_lab.tscn` muestra la ficha extensa, el estado actual, notas recientes y el último prompt resumido. El prompt que recibe el LLM incluye **todas las secciones en formato operativo compacto** (para caber en contexto y latencia), el estado actual y el historial reciente; la ficha extensa queda íntegra para lectura humana. El panel se actualiza al cambiar de contexto, al responder y tras cada turno autónomo.

## Conversación y autonomía

- **Chat libre**: cada intervención se envía al LLM con su ficha, estado, historial (6 mensajes), escena y objetivo; no hay lista blanca de acciones ni comparación de palabras para responder. Respuesta provisional en pantalla/voz SAPI mientras el modelo piensa; la respuesta final del LLM sustituye a la provisional y se locuta con Piper (caché por texto).
- **Turno autónomo (LLM)**: `Turno autónomo (LLM)` pide al modelo que decida `move/inspect/talk/wait/think`, lugar, actividad, pensamiento y diálogo; el resultado se parsea y actualiza el estado del personaje (visible en la ficha) y su memoria. Demuestra al LLM como cerebro que mueve e interactúa con el personaje, sin guion de acciones.
- **Amo del Calabozo**: recibe su ficha, el resumen del mundo y los estados de los NPC; su prompt le exige ser consciente de su papel de director, hablar de la ficción como juego cuando corresponde y no afirmar cambios de mundo no aplicados.
- **Modelo directo**: sin personaje; responde como asistente en español; sirve para medir capacidad bruta del modelo.
- **Voz y dispositivos**: PTT con micrófono/altavoces seleccionables, medidor de nivel, fallback a Predeterminado y STT Whisper con `-otxt`; `project.godot` mantiene `[audio] driver/enable_input=true`. En este laboratorio el TTS final usa Piper/caché y el provisional SAPI.

## Modelo, memoria y archivos

- Modelo por defecto: **Qwen3-1.7B-Instruct Q4_K_M** (GGUF en `builds/models/`, ignorado; manifiesto y licencia en `games/retro_rpg/assets_src/models/voice_llm_manifest.json` y `Qwen3-1.7B-GGUF.LICENSE`). En el lab: contexto **3072**, 192 tokens, 8 hilos; sonda de memoria pendiente de repetir con 3072 (la de 1024 fue 2.058 MB RSS; el aumento de KV es ~0,1–0,2 GB). `/no_think` se añade a system y user para Qwen3; `NativeLlamaBackend` tokeniza con `parse_special=true` para que ChatML y los tokens de fin de turno funcionen.
- Archivos: `scripts/voice_lab.gd`, `scenes/scn_voice_lab.tscn`, `scripts/ai/voice_lab_profiles.gd`, `scripts/ai/voice_lab_engine.gd`, `tests/voice_lab_autotest.gd`. `phase2_scene.gd` abre el laboratorio con `real-politics.exe -- --voice-spike` (el banco antiguo sigue en `--voice-spike-legacy`).
- Sesiones: `user://voice_lab/sessions/session_*.jsonl` (turnos, autonomía, STT/TTS); informes `user://voice_lab/voice_lab_*.json`.
- Lanzador: `python scripts/tools/voice_spike_pc.py --play` (la app abre el laboratorio; el selftest clásico usa el modo legacy).

## Pruebas

- `tests/voice_lab_autotest.gd` → `VOICE_LAB_AUTOTEST_OK profiles=5 contexts=5 dossier_sections=ok prompt=ok autonomous_move=ok` (sin LLM; añadido a `run_tests`/CI).
- Autoplay visible con Qwen3: `VOICE_LAB_UI_OK contexts=5 turns=4 llm=true autonomous=true location=Puerta del ayuntamiento activity=Vigilar la puerta y ordenar el archivo`; captura de la build exportada `builds/reviews/voice_lab_exported.png` (y `builds/reviews/voice_lab_v7.png` en desarrollo). En la sesión se ve al Amo respondiendo en español y al modelo directo describiendo el laboratorio; Marcelino responde en español aunque la acción de «¿Me deja pasar?» es irregular (limitación del 1.7B, no del prompt). Exportación actual: `builds/windows/real-politics-v11.exe` (`105.845.072` bytes).
- **Límites**: el 1.7B con contexto completo (~1.400 tokens) tarda ~8–17 s por respuesta final; el provisional tapa la espera. La calidad de razonamiento/acción aún varía; el turno autónomo puede proponer acciones fuera de la lista (p. ej. «inspeccionar el cajón 4») y se aplica el pensamiento/estado sin validación de juego. La memoria persiste solo en la sesión; no hay persistencia entre lanzamientos ni resumen automático de conversaciones largas.
