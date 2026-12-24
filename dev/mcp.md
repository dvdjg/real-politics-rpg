---
id: "dev_mcp"
title: "MCP — Godot MCP, Godot AI y Blender MCP"
status: "reference"
---

# MCP — Godot MCP, Godot AI y Blender MCP

## Configuración de OpenCode

El proyecto usa `opencode.json` en la raíz con el formato v2 (`mcp.servers`). Añade tres servidores locales:

- `godot`: `npx -y @keeveeg/godot-mcp@1.1.0-a`, con `cwd` en `games/retro_rpg/godot-projects/real-politics`, timeout 60 s.
- `godot-ai`: `uvx.exe --link-mode copy --from godot-ai==4.6.2 godot-ai attach --port 8642 --ws-port 9500`, `protocol: legacy`, timeout 60 s.
- `blender`: `uvx.exe --from mcp-for-blender==2.7.0 mcp-for-blender`, `BLENDER_HOST=localhost`, `BLENDER_PORT=9876`, timeout 60 s.

La configuración se lee al arrancar OpenCode; hay que reiniciar la sesión/el cliente para que las herramientas MCP nuevas aparezcan en el agente (el estado actual del servidor es `godot`, `godot-ai` y `blender` conectados). No guardar credenciales en `opencode.json`.

## Godot MCP (KeeVeeG/godot-mcp)

- Versión instalada: addon `1.1.0` desde release oficial; servidor npm `@keeveeg/godot-mcp@1.1.0-a` (386 herramientas verificadas por handshake MCP).
- Archivos: `addons/godot_mcp/` dentro del proyecto Godot; plugin habilitado en `project.godot` y autoload `MCPRuntime` (`res://addons/godot_mcp/services/mcp_runtime.gd`).
- Puerto: escanea 6505-6514 y negocia automáticamente; el panel **MCP** aparece en el dock inferior del editor.
- Uso: crear/editar escenas con undo/redo, inspeccionar árbol de escena, tocar nodos y propiedades, simular input, capturas y pruebas de gameplay/runtime.
- Requiere el editor Godot abierto (no headless: el plugin se desactiva en headless) y reiniciarlo si se añadió el addon con el editor ya abierto.

## Godot AI (hi-godot/godot-ai)

- Versión instalada: addon `4.6.2` desde release oficial (`addons/godot_ai/`); servidor Python `godot-ai==4.6.2` gestionado con `uv` 0.14.0; 47 herramientas verificadas por handshake MCP.
- Configuración: `protocol: legacy`; puertos HTTP `8642` y WebSocket `9500`; capacidades en `%LOCALAPPDATA%\godot-ai\capabilities\http-8642.json`.
- Uso: dock **Godot AI** en el editor para inspeccionar escenas, modificar propiedades y ejecutar pruebas; también escuchas de sesión y logs.
- Requiere `uv/uvx` 0.14.0 (winGet Links) y el editor Godot abierto con el plugin activo; el backend se inicia al conectar el bridge. Reiniciar Godot si estaba abierto antes de instalar el addon.

## Blender MCP (mcp-for-blender)

- Blender `5.3.1` instalado en `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`.
- Addon instalado con `uvx --from mcp-for-blender==2.7.0 mcp-for-blender install-addon` en `C:\Users\David\AppData\Roaming\Blender Foundation\Blender\5.3\scripts\addons\blender_mcp.py`; habilitado en las preferencias de usuario (`Interface: MCP for Blender`).
- Servidor MCP: `uvx --from mcp-for-blender==2.7.0 mcp-for-blender` (14 herramientas verificadas por handshake MCP); socket local en `localhost:9876`.
- Uso previsto: bloquear mapas, nombrar colecciones, aplicar materiales base y exportar `.glb`/`.gltf` hacia Godot (`execute_blender_code`, `get_scene_info`, `look`, etc.).
- Si Blender ya estaba abierto antes de instalar el addon, hay que reiniciarlo; después abrir el panel lateral `N` en el viewport 3D, pestaña **MCP for Blender**, y pulsar **Start MCP Server** si no está iniciado.

## Sesiones UI persistentes y trazas activas (2026-12-24)

- Regla del usuario: las ventanas visibles de Blender y Godot se dejan abiertas para observar el avance; antes de abrir otra instancia se comprueban procesos/ventanas existentes y se reutilizan o conectan. Solo se relanza si el usuario cerró la ventana.
- Herramienta: `scripts/tools/ui_sessions.py` (`status`, `ensure blender|godot-editor|godot-game|all`, `trace`, `exec-blender --code|--file`). Cada sesión lanzada guarda stdout/stderr en `games/retro_rpg/godot-projects/real-politics/builds/logs/` (ignorado por Git) y `ensure`/`trace` verifican los puertos MCP y buscan errores conocidos en el log.
- **Causa y corrección del error de Godot AI**: el `PATH` del editor heredaba primero `C:\Python313\Scripts`, donde vive un `uvx 1.0.3` antiguo que no acepta `--from` ni `--link-mode`; Godot AI fallaba con `Usage: uvx [OPTIONS] COMMAND [ARGS]...` y `No such option`. `ui_sessions.py` antepone `C:\Users\David\AppData\Local\Microsoft\WinGet\Links` al `PATH` del proceso hijo; al reabrir el editor el log muestra `MCP | using uvx (godot-ai==4.6.2)` y los puertos `8642/9500` responden. Si se abre Godot fuera de la tool, el mismo orden de `PATH` debe aplicarse.
- Verificación: `python scripts/tools/ui_sessions.py trace` → `TRACE_OK` con `blender=True`, `godot_ai_http=True`, `godot_ai_ws=True`; logs en `builds/logs/blender_ui.log`, `godot_editor.log`, `godot_game.log` (si la ventana de juego está abierta).

## Verificación realizada

- `opencode mcp list`: `godot`, `godot-ai` y `blender` conectados.
- Tras reiniciar el editor Godot con el `PATH` corregido por `ui_sessions.py`, `godot_ai` arrancó con `MCP | using uvx (godot-ai==4.6.2)` y `trace` verificó `8642/9500`; Blender MCP `9876` sigue respondiendo (`UI_EXEC_OK`).
- Handshake MCP directo: godot 386 herramientas, godot-ai 47 herramientas, blender 14 herramientas.
- Limitación actual: el editor Godot y Blender que estaban abiertos antes de instalar los addons deben reiniciarse para cargarlos; hasta entonces las herramientas MCP de escena responderán que no hay editor/Blender conectado aunque el servidor MCP sí esté conectado.

## Seguridad y mantenimiento

- Los tres servidores ejecutan código local con permisos del usuario; usar solo los repositorios oficiales indicados y revisar cambios antes de actualizar.
- `mcp-for-blender` expone ejecución de Python en Blender; usarlo con escenas bajo control y sin datos sensibles.
- Para actualizar addons/servidores, fijar una versión concreta en `opencode.json` y en los addons en lugar de usar `latest`; actualizar este documento tras verificar de nuevo el handshake.
