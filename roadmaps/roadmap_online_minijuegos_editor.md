---
id: "roadmap_online_minijuegos_editor"
title: "Roadmap — minijuegos comunitarios, editor PC y online"
status: "draft"
fecha_referencia: "2026-12"
---

# Roadmap — minijuegos comunitarios, editor PC y online

## Objetivo

Añadir más adelante, sin romper el juego offline, un ecosistema de minijuegos y quests comunitarias con editor en PC y, posteriormente, un modo online para que varias personas convivan y resuelvan quests juntas. Decisiones de base en `games/retro_rpg/docs/decisions/voz_dialogos_online_editor.md`.

## Principios

- Offline-first: el MVP y el modo un jugador no dependen de red.
- Núcleo determinista en C++ compartido por cliente, servidor headless y editor.
- Servidor autoritativo en online; el cliente envía intenciones, nunca estado final.
- Contenido comunitario como datos versionados y validados; scripting aislado solo si se define un sandbox seguro.
- Separar mundo oficial, partidas guardadas y contenido de terceros.

## Fases

### Fase 0 — Base offline (actual)

- Núcleo de simulación C++/GDExtension, NPCs, memoria, director y combate/gestión básica por definir.
- Guardado versionado y contenido del pueblo MVP.
- Voz local opcional: whisper.cpp (STT) y Piper/Kokoro (TTS) tras el texto.

### Fase 1 — Formato de contenido y validador

- Definir manifiesto de paquete (id, versión, autor, dependencias, hash, licencia, presupuesto de rendimiento).
- Quest/minijuego declarativo con contrato de entrada/salida y validador que reutilice las reglas del juego.
- Tests automáticos y vista previa con el núcleo real; rechazo de referencias rotas o datos fuera de rango.

### Fase 2 — Editor PC

- Herramienta separada (Godot editor plugin y/o editor dentro del juego en PC).
- Crear/editar quests, diálogos, eventos, tablas y minijuegos; colocar props/zonas con convenciones de mapa.
- Exportar paquete `.zip`/carpeta validada; importar y probar en local; no requiere conexión.
- Documentación para creadores y ejemplos en el repo.

### Fase 3 — Contenido comunitario local

- Importar/exportar paquetes, colecciones y evaluación local; gestión de versiones y dependencias.
- Sandbox para scripting de terceros si se decide permitirlo; por defecto contenido declarativo.
- Telemetría/errores locales para el creador; sin ejecución de código no confiable.

### Fase 4 — Online cooperativo autoritativo

- Servidor headless con el mismo núcleo; protocolo de mensajes versionado.
- Transporte ENet para nativo y WebSocket para web futuro; lobby, salas, invitaciones y reconexión.
- Cuentas, persistencia y moderación (evaluar Nakama u otro backend); límites de ancho de banda y tick.
- Sincronización de NPCs/quests y resolución conjunta de objetivos; anti-cheat por autoridad del servidor.

### Fase 5 — Publicación y minijuegos multijugador

- Flujo de subida/revisión/aprobación de paquetes comunitarios; categorías y búsqueda.
- Minijuegos multijugador con resultados validados en servidor y recompensas dentro de reglas.
- Métricas de rendimiento y seguridad; política de contenido y retirada.

## Criterios de éxito

- Un paquete comunitario inválido nunca modifica el guardado ni el mundo oficial.
- El mismo núcleo produce el mismo resultado con los mismos inputs en cliente offline y servidor.
- El editor permite crear y probar una quest/minijuego sencillo sin tocar código del juego.
- El online tolera latencia/reconexión sin dar autoridad de estado al cliente.

## Riesgos y decisiones pendientes

- Complejidad de un sandbox de scripts frente a contenido solo declarativo.
- Coste de backend/cuentas frente a empezar con servidor autoalojado.
- Moderación de contenido comunitario y licencias de assets.
- Presupuesto de red/servidor y tamaño de paquetes en Android.
