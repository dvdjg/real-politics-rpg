---
id: "decision_feedback_visual_expresividad_simulacion_jugador"
title: "Feedback visual permanente, storyboards, expresividad y simulación del jugador"
status: "decision"
---

# Feedback visual permanente, storyboards, expresividad y simulación del jugador

## Principio: no publicar ni avanzar a ciegas

Todo cambio visual (escena, UI, modelo, textura, animación) debe **verse** y **revisarse** antes de darlo por bueno. El pipeline de desarrollo incorpora feedback continuo sin gastar tokens de nube: captura visible de Godot + revisión con VLM local en Legion-IA + contraste con la captura y los storyboards + pruebas de interacción simulando al jugador. Las capturas y los informes viven en `builds/reviews/` y los logs en `builds/logs/` (ignorados por Git); las evidencias resumidas se documentan en el commit/HANDOFF.

### Herramientas del pipeline

| Tool | Para qué |
|---|---|
| `scripts/tools/visual_feedback.py` | Ejecuta la escena visible con `--autotest`, guarda captura en `builds/reviews/`, log en `builds/logs/visual_feedback.log` y lanza la revisión VLM. |
| `scripts/tools/vlm_review.py` | Revisión VLM local (`qwen3-vl:8b-instruct-q8_0`, presets `detailed`, `scene`, `character`, `animation`, `storyboard_compare`, `ui`); admite imágenes sueltas, GIF y vídeo (hoja de contactos con fotogramas numerados). |
| `scripts/tools/player_simulate.py` + `scripts/sim/player_input_simulator.gd` | Simula al jugador con eventos sintéticos: toque, clic de ratón, arrastre táctil, teclas y clic en controles UI. Driver de ejemplo: `tests/phase2_player_sim.gd`. |
| `scripts/tools/ui_sessions.py` | Reutiliza ventanas abiertas de Blender/Godot, captura logs activos, verifica puertos MCP y poda logs con más de 24 h. |
| `scripts/tools/comfyui_storyboard.py` | Genera storyboards/reference sheets con ComfyUI (FLUX.2 Klein en Legion-IA) antes de modelar. |
| `scripts/run_tests.ps1`/`.sh` | Ejecuta tests C++, smokes, simulación de jugador y `ui_sessions.py trace`. |

### Bucle obligatorio ante un cambio visual

1. **Referencia**: si es escenario, personaje o interacción nueva, partir de un storyboard generado con ComfyUI (`assets_src/storyboards/sb_*_vNN.png`) y documentar el prompt/intención.
2. **Implementar** en Godot/Blender/ComfyUI reutilizando assets y tools existentes.
3. **Pruebas automáticas**: `run_tests` (headless) y `player_simulate.py` cuando haya flujo de jugador.
4. **Captura + VLM local**: `python scripts/tools/visual_feedback.py --scene ... --context ... --focus ...`; preguntar de forma concreta por solapamientos, recortes, etiquetas, objetos flotantes, legibilidad, proporciones, expresividad y affordances.
5. **Insistir y contrastar**: si el VLM duda o da una descripción vaga, repetir con preguntas cerradas y `--focus`; comprobar la captura/código porque el VLM puede equivocarse. No aceptar un cambio visual solo porque el VLM diga «ok».
6. **Corregir y repetir** la captura/VLM hasta que la escena sea legible y coherente. Guardar el informe final en `builds/reviews/` y resumir la evidencia en la documentación.
7. **Trazas**: ejecutar `python scripts/tools/ui_sessions.py trace` con sesiones abiertas; los logs con más de 24 h se eliminan automáticamente al llamar a `ui_sessions.py`.

## Storyboards antes de modelar

- **Siempre** plantear un storyboard/reference sheet antes de modelar escenarios, personajes o interacciones. Sirve de guía de diseño y de referencia de comparación visual; no es un asset final de runtime.
- Generación: `scripts/tools/comfyui_storyboard.py --name <dominio>_<tema> --prompt "..."` con FLUX.2 Klein en Legion-IA. Guarda `games/retro_rpg/assets_src/storyboards/sb_<dominio>_<tema>_v<NN>.png` y actualiza `storyboard_manifest.json` (prompt, semilla, modelo, fecha).
- Los storyboards pueden ser tiras de personaje (poses/emociones), de escenario (composición/iluminación) o de interacción (viñetas jugador↔NPC↔objeto). Se versionan si son referencia activa.
- Al modelar, comparar el render con el storyboard usando `vlm_review.py --preset storyboard_compare imagen_referencia.png render.png`; anotar qué se aleja y decidir si se corrige el modelo, la referencia o ambos.
- Primera referencia generada: `games/retro_rpg/assets_src/storyboards/sb_town_marcelino_estados_v01.png` (seis emociones/poses de Marcelino: amable, altivo, decepcionado, melancólico, humillado, alegre).

## Expresividad y estado de ánimo de personajes

- Los personajes son **humanamente expresivos**, no permanentemente simpáticos ni caricaturas de una sola emoción. Deben poder mostrar alegría, decepción, melancolía, humillación, altivez, amabilidad, enfado, envidia, resignación, miedo, culpa, orgullo herido, indiferencia, complicidad, cansancio, etc., según contexto, relación, necesidades y consecuencias.
- Hay personajes manifiestamente altivos, otros amables, cínicos, tímidos o serviles; la **personalidad base** (rasgos, historia, estatus) define su tendencia, y el **estado de ánimo** (eventos, necesidades, relación con el jugador, presión política) modula:
  - rostro y mirada (cejas, párpados, boca, sudor, rubor);
  - postura, hombros, manos y gestos;
  - idle, caminar, ritmo y anticipación/rebote;
  - comportamiento social y elección de respuestas (distancia, cortesía, evasivas, desprecio, ayuda).
- No usar una sonrisa fija ni infantilizar las emociones negativas: la estética graciosa/low-poly no impide mostrar decepción o humillación con claridad. La animación debe leerse desde la cámara isométrica (silueta y gestos amplios) y en táctil.
- Revisar expresiones con `vlm_review.py --preset character` sobre retratos/storyboards y con `--preset animation` sobre GIF/vídeo/hoja de contactos; comparar con el storyboard de estados. Documentar la emoción esperada y la observada.

## Simulación del jugador

- Un test que solo llama métodos internos no demuestra que el jugador real pueda jugar. Los flujos de interacción deben probarse con eventos sintéticos de entrada (`PlayerInputSimulator`): toque para mover, clic de ratón, arrastre táctil, teclas y clic sobre botones/controles UI.
- `scripts/tools/player_simulate.py` en local **reutiliza la ventana de juego abierta** mediante `SessionControl` (`127.0.0.1:8766`, autoload `scripts/dev/session_control.gd`): ejecuta la simulación dentro de esa misma instancia, recarga la escena y su script raíz desde disco y restaura la escena; no abre ventanas nuevas ni cierra/relanza la sesión. Los scripts internos del control/simulador se cargan al abrir la ventana (si se cambian, relanzar esa ventana una vez con aviso al dueño); los cambios de escena/script de escena se recargan solos. El driver por defecto es `tests/phase2_player_sim.gd` / `Phase2PlayerSimulation`; `--headless` queda para CI con workers efímeros registrados en `agent_coord`.
- Evidencia de la Fase 2: `player_simulate.py --headless` → `PLAYER_SIM_OK actions=touch_move,mouse_move,click_talk,click_ask,click_close,drag_move favor=1 door=open data=revelado`; la versión visible reutilizando `godot-game` (PID constante) produce el mismo marcador y `PLAYER_SIMULATE_OK driver=instance-reuse reused=true`. La simulación detectó un fallo real: el `Control` raíz de la UI consumía los clics de suelo e impedía mover al jugador; se corrigió con `mouse_filter = MOUSE_FILTER_IGNORE` en fondos/etiquetas/retratos y se mantuvo la interacción solo en botones/paneles.
- `visual_feedback.py` también reutiliza la ventana de juego abierta (`run_autotest` por `SessionControl`), guarda la captura y restaura la escena original; no abre una ventana de autotest desechable. `ui_sessions.py` registra Blender, editor Godot y ventana de juego en `agent_coord` y solo lanza una instancia si no hay ninguna abierta.
- Para que otros hilos/agentes no colisionen, cada uno se registra y reclama tarea/rutas con `scripts/tools/agent_coord.py` (`claim`/`progress`/`release`); no se cierran ni relanzan instancias de otro dueño. Detalle en `dev/coordination.md`.
- Límites explícitos: eventos sintéticos dentro de Godot; no mueven el cursor real del SO ni cubren IME, multitoque avanzado o permisos nativos. Para gestos reales de dispositivo usar pruebas Android/ADB en Fase 4. `SessionControl` solo se activa en la ventana lanzada por `ui_sessions.py` (env `RP_SESSION_CONTROL=1`); CI/headless usa workers efímeros registrados.

## Logs y retención

- Los logs de sesiones UI/MCP y de tools se guardan en `games/retro_rpg/godot-projects/real-politics/builds/logs/` (ignorado por Git); las revisiones VLM en `builds/reviews/`.
- `ui_sessions.py` poda al ejecutarse los logs con más de **24 h** (no borra logs de sesiones abiertas) e imprime `TRACE_PRUNE`; `trace` verifica puertos MCP (Blender `9876`, Godot AI `8642/9500`) y errores conocidos en logs.
- Ante duda de si algo falló, revisar primero los logs y el informe VLM antes de relanzar ventanas o repetir generaciones.
