---
id: "dev_coordination"
title: "Coordinación entre agentes/IA e instancias de programas"
status: "reference"
---

# Coordinación entre agentes/IA e instancias de programas

Herramienta: `scripts/tools/agent_coord.py`. Estado local compartido (ignorado por Git): `builds/coordination/state.json`, con lock `builds/coordination/.lock`. Cada hilo/agente de IA debe identificarse con `RP_AGENT_ID` (o `--agent`) y usarlo también al abrir/reutilizar instancias.

## Qué se comparte

- **Agentes activos**: id, rol, PID de quien registra, último heartbeat y caducidad.
- **Tareas reclamadas**: id de tarea, título, agente, rutas/globs que va a tocar, estado, nota de progreso y lease con TTL (por defecto 2 h, renovable con `heartbeat`/`progress`).
- **Instancias de programas**: programa (`blender`, `godot-editor`, `godot-game`, worker headless), PID, dueño, propósito, comando, log, `reuse_key` y puerto de control (`8766` para la ventana de juego). Las instancias cuyo PID ya no existe pasan al historial al ejecutar cualquier comando.

## Flujo obligatorio para otros hilos/agentes

1. **Mirar antes de tocar**:
   `python scripts/tools/agent_coord.py status`
   Muestra agentes, tareas con rutas/notas y todas las instancias abiertas. `python scripts/tools/ui_sessions.py status` muestra además los procesos UI reales.
2. **Registrarse**:
   `python scripts/tools/agent_coord.py start-agent --agent <id-hilo> --role "<rol>"` y exportar `RP_AGENT_ID=<id-hilo>` en las tools que lancen/reutilicen instancias.
3. **Elegir una parte disjunta del roadmap y reclamarla**:
   `python scripts/tools/agent_coord.py claim --agent <id-hilo> --task <id-tarea> --title "<objetivo>" --paths "ruta1,otra/carpeta/**,scripts/tools/x*" --ttl 7200`.
   Si sale `CLAIM_CONFLICT`, no editar esas rutas: elegir otra tarea disjunta o coordinarse. Las rutas son relativas a la raíz; se admiten globs y directorios (`carpeta/**`). El claim comprueba prefijos/globs solapados con otras tareas activas.
4. **Progreso y heartbeat**:
   `python scripts/tools/agent_coord.py progress --agent <id-hilo> --task <id-tarea> --note "qué he hecho / qué falta"` renueva el lease y deja visible el estado para otros hilos. `heartbeat --agent <id-hilo>` renueva todos los leases del agente.
5. **Cerrar**:
   `release --agent <id-hilo> --task <id-tarea> --note "resultado/commit"` y `stop-agent --agent <id-hilo>`. Una tarea con lease caducado se libera automáticamente; no apropiarse de una tarea activa de otro agente sin avisar.

### Reparto de ejemplo (ampliar según necesidad)

| Línea de roadmap | Rutas típicas a reclamar | Notas |
|---|---|---|
| Fase 3 web/WASM + Cloudflare | `deploy/cloudflare/**`, `scripts/tools/web*`, `docs/references/**` | No tocar `project.godot`/`AGENTS.md` sin reclamarlos aparte. |
| Fase 4 Android (cuando el usuario configure dispositivo) | `games/retro_rpg/godot-projects/real-politics/gdextension/**`, `dev/android.md` | `SConstruct`/`project.godot` son compartidos: reclamar explícitamente y avisar. |
| Arte/expresividad/storyboards | `games/retro_rpg/assets_src/storyboards/**`, `games/retro_rpg/docs/decisions/feedback_visual_*`, `scripts/tools/comfyui_storyboard.py` | Reutilizar storyboard de referencia y VLM local. |
| Instancias/feedback/QA | `scripts/tools/agent_coord.py`, `scripts/tools/ui_sessions.py`, `scripts/tools/player_simulate.py`, `scripts/tools/visual_feedback.py`, `scripts/dev/**`, `docs/coordination.md` | Esta línea. |

Las rutas compartidas (`AGENTS.md`, `README.md`, `dev/HANDOFF.md`, `scripts/run_tests.*`, `.github/workflows/**`, `games/retro_rpg/godot-projects/real-politics/project.godot`, `roadmaps/**`) deben reclamarse de forma explícita; si otro hilo las tiene, dejar el cambio propuesto en el mensaje/nota en vez de editar en paralelo.

## Instancias: reutilizar, no multiplicar

- **Una sola ventana visible por propósito**: Blender (`blender`), editor Godot (`godot-editor`) y ventana de juego (`godot-game`). `ui_sessions.py ensure` reutiliza la existente; solo lanza si no hay ninguna.
- **Nunca cerrar ni reiniciar** una ventana abierta por otro hilo/usuario sin su permiso. Si una instancia está rota, avisar al dueño que aparece en `status`; el dueño puede relanzarla tras liberar/coordinar.
- **Reutilización en pruebas**: la ventana `godot-game` se lanza con `RP_SESSION_CONTROL=1` y escucha en `127.0.0.1:8766` (autoload `SessionControl`, solo activo con esa variable o `--session-control`). `player_simulate.py` y `visual_feedback.py` ejecutan simulación/captura/autotest **dentro de esa misma instancia**, recargan la escena y su script raíz desde disco y restauran la escena original; no abren una ventana nueva por prueba. Los scripts de lógica del propio `SessionControl`/simulador se cargan al abrir la ventana: si se cambian esos `.gd` concretos, hay que relanzar la ventana una vez (avisando al dueño); los cambios en escenas/scripts de escena se recargan solos.
- Los procesos headless de CI o `player_simulate.py --headless` son workers efímeros: se registran en `agent_coord` mientras duran y se dan de baja al terminar. No son instancias UI persistentes.
- `ui_sessions.py trace` comprueba los puertos de control/MCP y los logs; `ensure`/`trace` registran/refrescan instancias. La ventana de juego antigua sin `SessionControl` no puede reutilizarse: debe relanzarse una vez con `python scripts/tools/ui_sessions.py ensure godot-game`; después ya se reutiliza.
