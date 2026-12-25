---
id: "decision_estrategia_modelos_locales_voz"
title: "Estrategia de modelos locales de voz y diálogo: tamaño, fine-tuning y límites"
status: "draft"
---

# Estrategia de modelos locales de voz y diálogo: tamaño, fine-tuning y límites

> **Actualización 2026-12-25:** tras cerrar el spike de voz, el juego no usará STT/TTS ni conversación libre con NPC; esta reflexión se conserva como criterio para el LLM del **Amo del Calabozo (ADC)** como director/guía offline y para futuras ampliaciones. La decisión de enfoque está en [[conclusion_spike_voz_dialogos_clasicos_adc|Conclusión del spike de voz: diálogos clásicos y Amo del Calabozo como director offline]].

Reflexión abierta (2026-12-25) a partir de las pruebas del laboratorio de voces ([[voz_dialogos_online_editor|Voz, diálogos, minijuegos comunitarios, editor y online]], `docs/references/voice_lab.md` y [[roadmap_motor_ia_local_android_steamdeck|Roadmap del motor de IA local]]). No es una decisión cerrada de modelo definitivo, sino el criterio para elegir tamaño, entrenamiento y qué se delega al LLM.

## Evidencia que motiva la reflexión

- **Qwen2.5-1.5B-Instruct Q4_K_M** (por defecto actual del laboratorio): respuestas conversacionales más naturales y ~4–6 s en el primer turno de un contexto (~825 tokens de prompt) y ~1–2 s después con prefijo KV reutilizado. Sigue siendo demasiado permisivo a veces (Marcelino deja pasar a la primera), puede filtrar hechos que su personaje callaría, contradecir su ficha y no siempre devuelve JSON en el turno autónomo.
- **Qwen3-1.7B-Instruct Q4_K_M** (alternativa): con `/no_think` y ejemplos sigue mejor algunas respuestas, pero es más lento (~8–17 s) y emite etiquetas de razonamiento que hay que limpiar. Con razonamiento activado algunas respuestas tardaron 17–28 s y otras agotaron tokens antes de cerrar; no es viable para voz en tiempo real.
- **Qwen2.5-3B-Instruct Q4_K_M**: ~3,28 GB de pico RSS, ~3 t/s y ~83 s de carga en la sonda; no cabe en el presupuesto de voz de 8 GB/Steam Deck/Ayn Thor con latencia aceptable. **Qwen3-4B** ocupa aún más.
- Los modelos grandes no son la única vía: el prompt compacto, los ejemplos de voz, la limpieza de salida, la validación de estado y el TTS por frases ya corrigieron parte de la naturalidad y la latencia.

## 1. No entrenar un LLM desde cero

No merece la pena entrenar desde cero un modelo solo para español e inglés y centrado en el videojuego:

- Un modelo bilingüe mínimamente útil exige miles de millones de tokens, datos curados y cómputo muy superior al presupuesto del proyecto; un modelo pequeño desde cero sería peor que los base actuales y costaría más mantenerlo.
- Qwen2.5/Gemma/Llama ya parten de un buen español e inglés; restringir el vocabulario a dos idiomas ahorra poco frente al coste de reentrenar y arriesga degradar el modelo.
- Un modelo minúsculo entrenado desde cero solo tendría sentido como especialista muy acotado (clasificador de intención, extracción de ranuras o generador de JSON de acciones), no para diálogo rico; incluso ahí suele ser más rentable un fine-tuning o un modelo base pequeño.

## 2. Fine-tuning: sí, después de datos y evaluación

Un **SFT/QLoRA ligero** sobre un modelo pequeño Apache-2.0 (por ejemplo Qwen2.5-1.5B-Instruct o un 1B–2B que salga mejor en las pruebas) es la inversión razonable si el modelo base no basta. El GGUF final ocupa lo mismo y no añade RAM ni latencia de inferencia.

- **Objetivo:** voz y carácter de cada NPC, respuestas naturales de una o dos frases, tolerancia a errores de STT, negativa en personaje, no revelar secretos, acciones autónomas en JSON y estilo del Amo del Calabozo. No hace falta enseñarle conocimiento del mundo ni hechos del lore que ya viven en la ficha/estado recuperables.
- **Datos:** 2.000–5.000 diálogos curados e sintéticos generados desde las fichas del lore, con contexto/estado, equilibrio ES/EN y negativos explícitos: repetir la pregunta, empezar copiando al jugador, filtrar secretos, ser demasiado permisivo, dejar etiquetas de razonamiento, romper el JSON o sonar a asistente genérico.
- **Proceso:** partir de una base con licencia compatible, entrenar QLoRA en PC/workstation, evaluar contra la base con el mismo conjunto, exportar GGUF, medir latencia/RAM en los dispositivos objetivo y conservar la base como fallback. Documentar dataset, versión, licencia y métricas.
- **Riesgos:** sobreajuste a las plantillas, pérdida de capacidad general, respuestas más rígidas, fuga de datos de entrenamiento y regresiones en JSON/acciones. El conjunto de evaluación debe incluir conversaciones reales del laboratorio, no solo ejemplos sintéticos.

## 3. Estrategia por niveles, no un único modelo para todo

- **Voz en tiempo real (Ayn Thor, Steam Deck, PC low-spec):** modelo pequeño local (0,5B–2B) para conversación y verbalización; reglas, estado, contrato JSON y validación de acciones en código C++/GDScript. El LLM no decide la verdad del mundo ni los permisos.
- **Razonamiento pesado, quests y revisión de trama:** modelo mayor (3B–4B o más) solo de forma opcional en PC con más RAM/GPU, editor o servidor futuro, y en modo asíncrono; si no hay recursos, fallback al modelo pequeño o a reglas. No usarlo para voz en vivo en 8 GB.
- **Especialistas:** evaluar modelos pequeños más nuevos (Gemma 3 1B/2B, Qwen3-1.7B, Llama 3.2 1B/3B u otros) antes de fijar el modelo; también un modelo minúsculo para JSON/clasificación si el generalista falla en estructura.
- **Aceleración:** en Steam Deck/PC, valorar Vulkan/GPU cuando el backend lo permita; en Android, CPU/OpenCL/Hexagon según el roadmap. El presupuesto de memoria (≤6 GB de pico de trabajo, LLM ≈1,5–2,5 GB) manda antes que el tamaño bruto.

## 4. Qué sacrificar y qué no

- **Sacrificable:** longitud de contexto e historial (mantener ventana corta y resumen), verbosidad (1–2 frases), autonomía libre (acciones/ubicaciones validadas por reglas), conocimiento general del modelo, y modelos mayores en dispositivos limitados.
- **No sacrificable:** offline-first y fallback determinista, presupuesto de memoria de 8 GB, seguridad/guardrails, estado autoritativo del mundo, licencias compatibles y capacidad de responder en español natural sin bloquear la UI.
- **No confundir tamaño con calidad:** antes de subir a 3B conviene exprimir el 1,5B con contexto compacto, ejemplos, recuperación de estado, TTS por frases y un buen conjunto de evaluación; el salto a 3B solo se justifica si las métricas de calidad superan claramente su coste de latencia/RAM.

## 5. Plan propuesto a corto plazo

1. Medir en Ayn Thor y Steam Deck reales el modelo de 1,5B (RAM, latencia, primer token, TTS/STT) y el coste de Vulkan/GPU si aplica.
2. Recopilar sesiones reales del laboratorio y crear un conjunto de evaluación ES/EN con casos como «¿cómo te llamas?», «¿qué es esto?», «¿me deja pasar?», preguntas fuera de trama y turnos autónomos.
3. Probar prompts/recuperación/validación hasta estabilizar el 1,5B; solo entonces preparar el primer QLoRA y compararlo contra la base.
4. Si el 1,5B sigue sin dar consistencia de personaje, evaluar un 3B asíncrono para texto/editor y un modelo pequeño nuevo para voz; mantener siempre la base actual como fallback.

## Decisiones abiertas

- Modelo base definitivo para voz y si conviene un LoRA por rol o un único adaptador multi-personaje.
- Tamaño máximo asumible en cada dispositivo y si el modelo mayor de escritorio se distribuye como descarga opcional.
- Licencia y origen exactos del modelo/GGUF elegido; el manifiesto y la licencia deben acompañar a cada versión.
- Criterios de aceptación de naturalidad y seguridad medibles con usuarios reales, no solo con autoplay.
