---
id: "roadmap_ia_generativa_web_android"
title: "Roadmap — IA generativa en aplicaciones web y Android con WebGPU"
status: "draft"
fecha_referencia: "2026-12"
---

# Roadmap — IA generativa en aplicaciones web y Android con WebGPU

## Objetivo

Añadir IA generativa a las aplicaciones web y Android usando modelos pequeños que se ejecutan localmente en el dispositivo cuando sea posible, con aceleración por GPU mediante WebGPU, y con degradación controlada a WASM o a un backend en la nube cuando no haya GPU o memoria suficiente.

## Nota de priorización (diciembre de 2026)

El foco actual de desarrollo es la **versión PC** (Windows/Linux low-spec y Steam Deck), manteniendo preparada y compatible la variante Android; la vía de navegador (WebGPU/WebLLM/Transformers.js) queda pospuesta y se replanteará más adelante. Este documento se conserva como referencia técnica para cuando se retome. El plan del motor local compartido está en [[roadmap_motor_ia_local_android_steamdeck|roadmap_motor_ia_local_android_steamdeck]].

## Estado de la técnica (diciembre de 2026)

A día de hoy es posible ejecutar modelos generativos pequeños en el propio navegador con aceleración por hardware (GPU) mediante **WebGPU**. WebGPU está estable en Chrome/Edge desde hace años, en Safari 26+ y con soporte creciente en Firefox. En Android (Chrome 121+ en muchos dispositivos con Android 12+) también funciona en buena parte de los móviles modernos.

Existen librerías maduras que hacen viable este enfoque:

| Librería | Enfoque | Backend | Notas |
|---|---|---|---|
| **WebLLM** (`@mlc-ai/web-llm`) | LLMs de chat | WebGPU (principal) | API estilo OpenAI, modelos precompilados (Llama 3.2 1B, Qwen, Gemma, Phi, SmolLM…). Buena velocidad en modelos pequeños. |
| **Transformers.js** (Hugging Face) | Texto, visión, audio, embeddings + generación | WebGPU + fallback WASM | Más versátil. Usa ONNX Runtime Web. |
| **wllama** | Modelos GGUF (llama.cpp) | WebGPU + WASM | Acceso a muchos modelos en formato GGUF. |
| Otras | Diffusers.js (imágenes/vídeo), qi-runtime, Kiln… | WebGPU | Especializadas en generación de imagen o runtimes más ligeros. |

### Modelos pequeños que funcionan bien

Los más realistas hoy son los de **0.3B–2B** cuantizados a 4 bits:

- SmolLM2 360M / Qwen 0.5B–0.6B: muy ligeros, descargas de cientos de MB.
- Llama 3.2 1B: buen equilibrio (≈700 MB cuantizado).
- Gemma 2B / variantes similares.
- Phi-3 / Phi-3.5 mini: más capaz pero más pesado (~2 GB).

Velocidades típicas en WebGPU (dependen mucho del hardware):

- Modelos de ~0.5–1B: 30–60+ tokens/s en GPUs decentes, incluso integradas de portátiles.
- En móviles la diferencia es grande: en gama alta puede ser usable; en gama media/baja suele ir más lento o quedarse corto de memoria.

Hay demos reales y apps (incluso en Play Store) que usan WebLLM dentro de WebView.

## Camino web

- Cargar el modelo la primera vez y cachearlo en IndexedDB/OPFS.
- Ejecutar la inferencia en un **Web Worker** para no bloquear la UI.
- Usar cuantización (q4f16 o similar) y detectar si el dispositivo tiene WebGPU y memoria suficiente.
- Ofrecer fallback a WASM (más lento) o a un servidor cuando no haya GPU usable.

## Camino Android

Hay dos caminos principales:

1. **WebView / híbrido** (Capacitor, etc.): se incrusta la misma lógica de WebLLM o Transformers.js. WebGPU funciona en Chrome WebView en muchos dispositivos Android recientes y hay apps publicadas que lo hacen.
2. **Nativo**: más control y mejor rendimiento potencial. Opciones: MediaPipe (Google) + WebGPU/WASM, ONNX Runtime Mobile, llama.cpp / MLC-LLM, TensorFlow Lite / LiteRT.

Para una experiencia tipo navegador (misma base de código web + Android), el camino WebView + WebGPU es el más directo hoy.

## Limitaciones reales

- **Descarga inicial**: 300 MB – 2 GB según el modelo. Hay que gestionarla bien (progreso, caché, permiso del usuario).
- **Memoria/VRAM**: los móviles y las GPUs integradas tienen límites estrictos. Un 1B–2B es el rango práctico para la mayoría de usuarios.
- **Calidad**: un modelo de 1B no compite con GPT-4o, Claude o Gemini grandes. Sirve para tareas concretas (resúmenes cortos, generación controlada, asistencia local, clasificaciones, etc.).
- **Soporte desigual**: no todos los Android tienen WebGPU bien implementado; hay que detectar y degradar con gracia.
- **Privacidad y offline**: una vez descargado el modelo, todo puede quedar 100 % local, lo que resulta muy interesante para privacidad y uso sin conexión.

## Recomendación práctica

- Empezar con **WebLLM** o **Transformers.js** y un modelo de ~0.5–1B (Llama 3.2 1B o un Qwen pequeño).
- Detectar WebGPU y memoria disponible.
- Ofrecer la opción de modelo local pequeño + fallback a API en la nube para tareas más exigentes.
- En Android, probar primero en WebView; si se necesita más rendimiento o control, pasar a nativo.

Es viable hoy para muchos casos de uso (asistentes ligeros, generación de texto controlada, resúmenes, features offline, privacidad). No es magia ni reemplaza a los modelos grandes en servidor, pero el salto de rendimiento con WebGPU respecto a solo CPU/WASM es muy notable (a menudo 10–40× más rápido según el caso).

## Roadmap por fases

### Fase 0 — Definir caso de uso y presupuesto

- Elegir la primera app y una tarea acotada (asistente ligero, resumen, generación controlada o clasificación).
- Fijar tamaño máximo de modelo, memoria objetivo, latencia aceptable y requisitos de privacidad/offline.
- Definir qué tareas requieren modelo local y cuáles pueden ir a API en la nube.

### Fase 1 — Prueba de concepto web

- Comparar WebLLM y Transformers.js con un modelo de 0.5B–1B cuantizado a 4 bits (q4f16 o similar).
- Ejecutar la inferencia en Web Worker, con pantalla de progreso y caché en IndexedDB/OPFS.
- Medir carga inicial, tiempo hasta el primer token, tokens/s, RAM/VRAM y tamaño en disco.

### Fase 2 — Detección de capacidades y degradación

- Detectar WebGPU, adaptador gráfico, memoria disponible y espacio de almacenamiento antes de descargar.
- Definir umbrales por gama de dispositivo y avisar del tamaño de descarga y del consumo.
- Implementar fallback a WASM y a API en la nube, con conmutación automática o elegida por el usuario.

### Fase 3 — Integración en aplicaciones web

- Integrar el modelo local y el fallback en la app web concreta.
- Gestionar versiones, actualizaciones y limpieza de caché del modelo.
- Probar en Chrome/Edge, Safari 26+ y Firefox con soporte WebGPU.

### Fase 4 — Android: WebView / híbrido

- Reutilizar la misma lógica de WebLLM o Transformers.js dentro de WebView (Capacitor u similar).
- Probar en Android 12+ con Chrome WebView 121+ y verificar disponibilidad real de WebGPU.
- Medir rendimiento, consumo de batería, temperatura y memoria en gama alta; preparar fallback para gama media/baja.

### Fase 5 — Benchmark en hardware objetivo

- Medir en Snapdragon 8 Gen 2 o superior con 8 GB o más, en Steam Deck/PC y en navegador de escritorio.
- Registrar tokens/s, latencia, memoria pico, descarga y almacenamiento.
- Decidir si el modelo local es suficiente o si hace falta nube para ciertas tareas.

### Fase 6 — Evaluar camino nativo en Android

- Si WebView no da rendimiento o control suficientes, evaluar MediaPipe, ONNX Runtime Mobile, llama.cpp/MLC-LLM o TensorFlow Lite/LiteRT.
- Comparar esfuerzo de mantenimiento frente a la base web compartida.

### Fase 7 — Producción y endurecimiento

- Versionado y distribución de modelos, caché y migraciones.
- Seguridad: validación de salidas, protección frente a prompt injection y límites de uso.
- Telemetría respetuosa con la privacidad y modo offline completo.
- Documentar licencias de los modelos antes de distribuirlos.

## Relación con el juego `retro_rpg`

La simulación de dinámicas humanas del juego tiene su propia arquitectura en `games/retro_rpg/docs/decisions/arquitectura_ia_simulacion.md` (capas estructuradas + LLM opcional + Amo del Calabozo). Este roadmap es transversal para aplicaciones web y Android; si más adelante se aplica al juego, habrá que decidir si la IA generativa del juego usa WebLLM/Transformers.js en web y WebView o un backend propio.

## Criterios de éxito

- Un modelo de 0.5B–1B se carga, se cachea y responde en WebGPU sin bloquear la UI.
- La app detecta dispositivos sin WebGPU o con poca memoria y degrada a WASM o a la nube sin romper la experiencia.
- La segunda carga usa la caché local y el modo offline funciona tras la primera descarga.
- Existen mediciones de rendimiento en hardware objetivo antes de fijar requisitos definitivos.

## Decisiones pendientes

- Librería principal en web: WebLLM, Transformers.js, wllama o combinación según tarea.
- Modelo y cuantización por gama de dispositivo.
- Proveedor y política del fallback en la nube.
- Android WebView frente a nativo.
- Licencias de modelos y condiciones de distribución.
