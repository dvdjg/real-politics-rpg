---
id: "roadmap_general"
title: "Roadmap general — repositorio y aplicaciones"
status: "draft"
---

# Roadmap general — repositorio y aplicaciones

## Visión

Este repositorio agrupa el CRPG `retro_rpg` (con su proyecto Godot en `games/retro_rpg/godot-projects/real-politics/`) y una línea creciente de capacidades de IA aplicables a aplicaciones web y Android. La hoja de ruta general coordina ambas líneas y sirve de punto de entrada a los roadmaps específicos, que se guardan en esta misma carpeta `roadmaps/`.

## Estado actual (diciembre de 2026)

- Proyecto Godot 4.8 con renderer Mobile y override web `gl_compatibility`; exports de humo Web y Android debug verificados.
- Esqueleto de simulación social con IA creado: `CharacterProfile` y recursos de dominio, `AgentDecisionCycle`, `DirectorAgent` y backend LLM desacoplado con fallback por reglas.
- Entorno y comandos en `dev/godot.md`.
- Pendiente: integrar modelo real, mundo/tick de simulación, carga de NPCs desde el lore y pruebas en navegador/dispositivo.

## Líneas de trabajo

| Línea | Estado | Roadmap |
|---|---|---|
| Juego `retro_rpg`: MVP de simulación social con IA y multiplataforma low-spec | Base técnica y arquitectura definidas | [[../games/retro_rpg/docs/roadmaps/roadmap_mvp_simulacion_ia\|roadmap_mvp_simulacion_ia]] |
| IA generativa local en aplicaciones web y Android (WebGPU, modelos pequeños, WebView/nativo) | Nota técnica y plan inicial | [[roadmap_ia_generativa_web_android\|roadmap_ia_generativa_web_android]] |
| Base técnica, toolchain Godot y publicación | Operativa para Web y Android debug | `dev/godot.md` |

## Fases generales

### Fase 0 — Base (completada)

- Repositorio de lore y documentación operativo.
- Proyecto Godot 4.8 creado, arquitectura de IA de simulación documentada y esqueleto ejecutable.
- Toolchain de Godot y SDK Android configurados; exports Web y Android debug verificados.

### Fase 1 — MVP de simulación y primera prueba de IA generativa

- Avanzar el MVP del juego: orquestador de mundo, tick, carga de NPCs, UI mínima y primer NPC social.
- Probar un modelo generativo pequeño en web con WebLLM o Transformers.js y medir en hardware objetivo.
- Mantener el modo estructurado/por reglas como fallback en todo momento.

### Fase 2 — Integración y benchmark en hardware objetivo

- Integrar backend LLM real en el juego (local y/o híbrido) y medir en Steam Deck, Snapdragon 8 Gen 2 con 8 GB y navegador.
- Definir detección de capacidades, caché de modelos y fallback local/nube para las apps web y Android.
- Elegir WebView o nativo en Android según resultados de rendimiento.

### Fase 3 — Producto multiplataforma

- PC de escritorio, Steam Deck, Android y web con criterios de rendimiento cerrados.
- Publicación web/PWA, firma release Android y empaquetado.
- Extensión de la IA generativa a las tareas y apps concretas que se prioricen.

## Decisiones pendientes

- Qué app web/Android será la primera en recibir IA generativa y con qué caso de uso.
- Modelo y librería definitivos en web (WebLLM, Transformers.js, wllama u otros) y estrategia de modelos por gama de dispositivo.
- Estrategia híbrida local + API en la nube y proveedor de fallback.
- Integración de IA generativa en el propio juego frente a apps externas.
- Modelo LLM y vía de inferencia para la simulación del juego.

## Próximos pasos

1. Cerrar el alcance del MVP del juego y empezar el orquestador de mundo.
2. Elegir primer caso de uso de IA generativa en web y ejecutar una prueba de concepto con modelo 0.5B–1B cuantizado.
3. Medir tokens/s, tiempo de carga, RAM/VRAM y caché en hardware objetivo.
4. Registrar en `roadmaps/` cualquier nuevo roadmap general o transversal que surja.
