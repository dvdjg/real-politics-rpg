---
id: "roadmap_general"
title: "Roadmap general — repositorio y aplicaciones"
status: "draft"
---

# Roadmap general — repositorio y aplicaciones

## Visión

Este repositorio agrupa el CRPG `retro_rpg` (con su proyecto Godot en `games/retro_rpg/godot-projects/real-politics/`) y una línea creciente de capacidades de IA aplicables a aplicaciones Android y PC low-spec/Steam Deck. El foco actual de desarrollo es **Android y PC low-spec (Steam Deck)**; la opción de navegador queda pospuesta y se replanteará más adelante. La hoja de ruta general coordina ambas líneas y sirve de punto de entrada a los roadmaps específicos, que se guardan en esta misma carpeta `roadmaps/`.

## Estado actual (diciembre de 2026)

- Proyecto Godot 4.8 con renderer Mobile y override web `gl_compatibility`; exports de humo Web y Android debug verificados.
- Esqueleto de simulación social con IA creado: `CharacterProfile` y recursos de dominio, `AgentDecisionCycle`, `DirectorAgent` y backend LLM desacoplado con fallback por reglas.
- Entorno y comandos en `dev/godot.md`.
- Pendiente: integrar modelo real, mundo/tick de simulación, carga de NPCs desde el lore y pruebas en dispositivo Android real.
- Entorno Android (Android Studio 2026.2.3.7, NDK r29, ADB, driver USB) instalado y documentado en `dev/android.md`; sin dispositivo conectado todavía.

## Líneas de trabajo

| Línea | Estado | Roadmap |
|---|---|---|
| Juego `retro_rpg`: MVP de simulación social con IA y multiplataforma low-spec | Base técnica y arquitectura definidas | [[../games/retro_rpg/docs/roadmaps/roadmap_mvp_simulacion_ia\|roadmap_mvp_simulacion_ia]] |
| IA generativa local compartida para Android y PC low-spec/Steam Deck (llama.cpp + GGUF, Hexagon/OpenCL/CPU, Vulkan/CPU) | Foco actual; entorno Android instalado | [[roadmap_motor_ia_local_android_steamdeck\|roadmap_motor_ia_local_android_steamdeck]] |
| IA generativa en navegador (WebGPU) | Pospuesta; referencia técnica conservada | [[roadmap_ia_generativa_web_android\|roadmap_ia_generativa_web_android]] |
| Base técnica, toolchain Godot y publicación | Operativa para Web y Android debug | `dev/godot.md` |

## Fases generales

### Fase 0 — Base (completada)

- Repositorio de lore y documentación operativo.
- Proyecto Godot 4.8 creado, arquitectura de IA de simulación documentada y esqueleto ejecutable.
- Toolchain de Godot y SDK Android configurados; exports Web y Android debug verificados.

### Fase 1 — MVP de simulación y primera prueba de IA generativa

- Avanzar el MVP del juego: orquestador de mundo, tick, carga de NPCs, UI mínima y primer NPC social.
- Probar un modelo generativo pequeño con llama.cpp en PC/Steam Deck y en Android, y medir en hardware objetivo.
- Mantener el modo estructurado/por reglas como fallback en todo momento.

### Fase 2 — Integración y benchmark en hardware objetivo

- Integrar backend LLM real en el juego con llama.cpp/GGUF (local) y medir en Steam Deck y Snapdragon 8 Gen 2 con 8 GB.
- Definir detección de capacidades y fallback CPU/OpenCL/Hexagon en Android y Vulkan/CPU en PC; la opción web se replantea más adelante.
- Elegir plugin Android/Gradle o librería nativa y validar la integración con Godot mediante un plugin Android v2 / GDExtension.

### Fase 3 — Producto multiplataforma

- PC de escritorio, Steam Deck y Android con criterios de rendimiento cerrados.
- Firma release Android y empaquetado; la publicación web/PWA queda para cuando se replantee la opción web.
- Extensión de la IA generativa a las tareas y apps concretas que se prioricen.

## Decisiones pendientes

- Qué app Android/PC será la primera en recibir IA generativa y con qué caso de uso.
- Modelo y cuantización definitivos por gama (GGUF Q4/Q5) y estrategia de backend en Android (Hexagon/OpenCL/CPU) y Steam Deck (Vulkan/CPU).
- Decidir más adelante si se necesita QNN/QAIRT, LiteRT u otro runtime; la vía principal es llama.cpp.
- Integración de IA generativa en el propio juego frente a apps externas.
- Modelo LLM y vía de inferencia para la simulación del juego.

## Próximos pasos

1. Cerrar el alcance del MVP del juego y empezar el orquestador de mundo.
2. Compilar una prueba de llama.cpp con GGUF en PC/Steam Deck y en Android (CPU/OpenCL y, después, Hexagon).
3. Conectar un dispositivo Android real y medir tokens/s, latencia, RAM pico y temperatura en hardware objetivo.
4. Registrar en `roadmaps/` cualquier nuevo roadmap general o transversal que surja.
