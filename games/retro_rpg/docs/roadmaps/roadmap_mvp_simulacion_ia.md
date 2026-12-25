---
id: "roadmap_mvp_simulacion_ia"
title: "Roadmap del MVP — simulación con IA y multiplataforma low-spec"
status: "draft"
---

# Roadmap del MVP — simulación con IA y multiplataforma low-spec

## Visión

CRPG cenital con simulación fuerte de dinámicas humanas (conversaciones, relaciones, emociones y comportamientos sociales) para PC low-spec, consolas portátiles chinas de 8 GB o más con Snapdragon 8 Gen 2 o superior, Steam Deck, móvil Android y navegador. La arquitectura de IA se decide en [[arquitectura_ia_simulacion|Arquitectura de IA para la simulación de dinámicas humanas]].

El objetivo técnico ya no es la Amiga de 16 bits: [[roadmap_crpg_amiga|Roadmap CRPG Amiga]] se conserva como referencia de la visión original de simulación ligera y cenital.

## MVP: qué se quiere simular como mínimo

- 10-20 NPCs con perfil estructurado (pasado, personalidad, necesidades, metas, frustraciones, relaciones, plan diario y memoria episódica) cargados desde el lore del repositorio.
- Un distrito o mapa de prueba con lugares y affordances básicas.
- Conversación 1 a 1 y en grupos pequeños (3-4 personajes) mediante **diálogos clásicos preconstruidos** con condiciones, memoria y estado; el ADC puede proponer ramas/opciones nuevas offline y validadas, con modo sin LLM por reglas.
- Relaciones y emociones que evolucionan por acciones y conversaciones; necesidades que decaen con el tiempo y planes que se rompen.
- Amo del Calabozo supervisando resúmenes por pulso, detectando estancamiento e inyectando eventos o ajustes limitados.
- Exportación y arranque en Web y Android (más PC de escritorio en cuanto se añada su preset), con presupuesto de rendimiento medido en hardware objetivo antes de ampliar contenido.

Fuera del MVP: mundo completo, cientos de NPCs simultáneos con LLM, voces, arte final, multijugador y modelo de negocio.

## Stack elegido

- Motor: Godot 4.8 stable con renderer Mobile para PC, Steam Deck y Android; override `gl_compatibility` para web.
- Proyecto: `games/retro_rpg/godot-projects/real-politics/`.
- Entorno y comandos: `dev/godot.md` ([[dev/godot|dev/godot.md]]).
- IA: híbrido estructurado + LLM + director; en el MVP el backend LLM es un stub con fallback por reglas y se integra después.
- Exportación: preset Web sin hilos para máxima compatibilidad y preset Android debug arm64-v8a.

## Decisión de voz y diálogo (2026-12-25)

El spike de voz concluye que hoy no es práctico usar STT/TTS ni IA conversacional local en el juego: latencias altas, baja precisión de comprensión y síntesis, prosodia pobre y respuestas frágiles en modelos de 1–2B. El juego será **texto primero**, con **diálogos clásicos preconstruidos**; el **Amo del Calabozo** será un director/guía offline que recibe un registro estructurado de lo que hace el protagonista y propone eventos, quests y opciones de diálogo validadas por el host. Ver [[../decisions/conclusion_spike_voz_dialogos_clasicos_adc|Conclusión del spike de voz: diálogos clásicos y Amo del Calabozo como director offline]].

## Fases

### Fase 0 — Toolchain y export (completada como humo técnico)

- Godot 4.8 stable instalado en `E:\Programa\bin\Godot`.
- Plantillas de exportación 4.8.stable instaladas en `%APPDATA%\Godot\export_templates\4.8.stable`.
- SDK de Android configurado (JDK 21, `platforms/android-36`, `build-tools/36.0.0` y `36.1.0`), keystore de depuración configurado.
- Export Web release y Android debug generados y verificados estáticamente; smoke test headless de la escena principal correcto.

### Fase 1 — Base de simulación estructurada (en curso; app nativa PC inicial)

- Completar el orquestador de mundo: tick de simulación, paso de tiempo, carga de NPCs desde Markdown a `CharacterProfile`, guardado/carga y relación bidireccional.
- Convertir una selección de NPCs existentes del vault en datos de prueba.
- Añadir UI mínima de juego/depuración que muestre estado, necesidades y relaciones.
- **Avance PC (2026-12-24)**: preset `Windows Desktop` y ejecutable nativo (`scripts/tools/phase6_pc_export.py`), tick con reloj/pausa/velocidad y decaimiento de necesidades, HUD de simulación con Marcelino (`CharacterProfile` + `AgentDecisionCycle`), guardado con reloj/necesidades/emociones/recuerdos/relación. Cargados 12 NPCs desde Markdown (`export_lore_npcs.py` + `NpcLoreLoader`, `NPC_LORE_LOADER_OK`); falta usarlos en el turno/selector, persistir su estado y el de la escena. Evidencia en `docs/references/pc_native_app.md`.

### Fase 2 — Agente social mínimo y benchmark

- Probar un NPC con estado emocional simple, memoria y reglas en el proyecto Godot.
- Integrar un backend local de prueba (Ollama primero, después GDExtension si procede) y medir RAM, tiempo de carga y latencia por decisión en Steam Deck y Android de gama alta.
- Comparar calidad y coste del modo reglas frente al modo LLM y fijar umbrales de cuándo se llama al modelo.
- **Avance PC (2026-12-24)**: `NativeLLMBackend` con Qwen2.5-0.5B Q4 integrado en el turno de Marcelino de la app nativa (ChatML + GBNF + contrato C++20, fallback por reglas), turno en `Thread` con cancelación atómica; 10/10 JSON válidos y ~21 t/s en el spike aislado; `PC_APP_SMOKE_OK ... async_tested=true` en el `.exe`. Falta benchmark en Steam Deck y umbrales de calidad/coste. Evidencia en `docs/references/local_llm_phase5.md` y `pc_native_app.md`.

### Fase 3 — Ampliación del MVP (avance PC 2026-12-24: Amo del Calabozo en HUD)

- Poblar el MVP con 10-20 NPCs y conversaciones 1 a 1 y en grupo pequeño.
- Activar la evolución de relaciones, emociones y memoria entre sesiones.
- Conectar el Amo del Calabozo a un backend y validar que no rompe hechos consolidados y que respeta el límite de 2 acciones por tick.
- **Avance PC (2026-12-24)**: `DirectorAgent.run_tick` añade fallback determinista `rule_based_fallback` (`nudge_goal`/`inject_event`) cuando hay hilo estancado y el LLM no devuelve acciones válidas; el HUD PC tiene `Pulso del Amo del Calabozo` y el autotest exige 1–2 acciones (`DIRECTOR_AGENT_SMOKE_OK`, `PC_APP_SMOKE_OK ... director_actions=1`). Los 12 NPCs del lore están cargados y validados; el Amo ya usa el LLM local con ChatML+GBNF y fallback (`PC_APP_SMOKE_OK ... director_actions=1 director_backend=llm`); falta usarlos en el turno/selector, pasar el contrato del Amo a C++20 y hacerlo asíncrono.

### Fase 4 — Endurecimiento multiplataforma (Steam Deck vía Proton con build Windows)

- Añadir preset y pruebas de PC de escritorio; revisar Steam Deck, Android de gama alta y navegador.
- **Decisión Steam Deck (2026-12-24)**: Steam Deck ejecuta la **versión Windows x86_64 mediante Proton** (Vulkan + CPU/AVX2); no se exige build Linux nativo. Pendiente: probar el `.exe`/DLL en la Steam Deck real y medir FPS/RAM/latencia; el preset Linux nativo queda opcional.
- Medir FPS, RAM pico, tamaño de descarga y arranque en cada plataforma; optimizar carga de recursos y prompts.
- Resolver firma release Android, PWA y publicación web.

## Criterios de éxito del MVP

- Los exports de Web y Android se generan sin errores y la escena principal arranca en ambos.
- El núcleo estructurado simula 20 NPCs sin LLM con un coste de tick que no comprometa los objetivos de FPS en hardware objetivo (objetivo a fijar tras la primera medición).
- Una conversación 1 a 1 responde en personaje, recupera al menos un recuerdo relevante y modifica una relación de forma visible.
- El Amo del Calabozo detecta un hilo estancado en una prueba controlada y propone una intervención válida sin superar las 2 acciones por tick.
- El uso de memoria y la latencia con modelo local caben en 8 GB de RAM y resultan jugables en Snapdragon 8 Gen 2 y Steam Deck (valores concretos a determinar en la Fase 2).

## Primeros pasos concretos

1. **Definir el MVP**: alcance acotado arriba; pendiente validar número exacto de NPCs y si el MVP se juega con LLM real o solo con reglas.
2. **Elegir stack multiplataforma**: Godot 4.8 Mobile + web `gl_compatibility`; decidido.
3. **Probar un agente social mínimo**: ya existe el esqueleto `CharacterProfile` + `AgentDecisionCycle` + `DirectorAgent`; falta conectarlo a un mundo con tick y a un modelo real.
4. **Definir arquitectura de IA**: documentada en [[arquitectura_ia_simulacion|Arquitectura de IA para la simulación de dinámicas humanas]]; pendiente benchmark y elección de backend.
5. **Crear la estructura base del proyecto**: proyecto Godot creado con recursos de dominio, ciclo de decisión, director, escena de humo y presets de exportación; pendiente mundo, UI y carga de datos.

## Riesgos y decisiones abiertas

- El coste de inferencia local en 8 GB y en navegador puede obligar a un modo híbrido con backend remoto para el director o para web.
- La calidad narrativa del Amo del Calabozo depende del modelo elegido; el modo sin LLM debe seguir siendo jugable.
- **Línea principal del ADC tras el cierre de voz (2026-12-25)**: que el Amo del Calabozo ejerza como director/guía offline y creador de eventos, quests y opciones de diálogo con personajes del lore; ver [[../decisions/conclusion_spike_voz_dialogos_clasicos_adc|Conclusión del spike de voz]] y [[../ideas_to_evaluate/amo_del_calabozo_quests_generativas|Idea: el Amo del Calabozo como creador de quests]]. Sigue sin implementarse hasta que existan el grafo de diálogo clásico, el ledger del protagonista y la validación de canon/autoría/seguridad.
- Mantener coherencia entre el lore Markdown y los recursos del juego exige un conversor y validaciones para no duplicar fuentes de verdad.
