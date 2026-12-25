---
id: "roadmap_motor_ia_local_android_steamdeck"
title: "Roadmap — motor de IA local compartido para Android y PC low-spec (Steam Deck)"
status: "draft"
fecha_referencia: "2026-12"
---

# Roadmap — motor de IA local compartido para Android y PC low-spec (Steam Deck)

## Prioridad actual

El foco actual de desarrollo es la **versión PC** (Windows/Linux low-spec y Steam Deck), manteniendo todo preparado y compilable para **Android** (consolas portátiles chinas con Snapdragon 8 Gen 2 o superior y 8 GB+ de RAM, y móviles). La opción de navegador (WebGPU/WebLLM) queda pospuesta y se replanteará más adelante; se conserva la nota técnica en [[roadmap_ia_generativa_web_android|roadmap_ia_generativa_web_android]].

## Decisión Steam Deck 2026-12-24: build Windows vía Proton

- El usuario confirmó que Steam Deck debe ejecutar la **versión Windows** del juego mediante **Proton** (Vulkan + CPU/AVX2), no un build Linux nativo obligatorio. El `.exe` release Windows ya existe (`builds/windows/real-politics.exe`, PCK incrustado + GDExtension con llama.cpp estático) y es el artefacto a probar en Steam Deck como juego no-Steam.
- El build Linux nativo de llama.cpp/GDExtension y el preset Linux quedan **opcionales y no bloqueantes**; las menciones a Linux en este roadmap se conservan como alternativa, pero la validación de Steam Deck se hace con Proton sobre el binario Windows.

## Decisión 2026-12-25: sin audio; el LLM se reserva para el ADC offline

El spike de voz concluye que no se usará STT ni TTS en el juego: la síntesis local no entona de forma fiable (Piper/Kokoro), el STT comete errores en palabras clave y las latencias/fallos de dispositivos no compensan. Los NPC usarán **diálogos clásicos preconstruidos**; el **Amo del Calabozo** usará el LLM local como director/guía offline, procesando un registro estructurado de eventos del protagonista y proponiendo eventos, quests y ramas/opciones de diálogo que el host valida. Al no ser conversación en tiempo real, el modelo puede ejecutarse de forma asíncrona y con presupuesto acotado en PC/Steam Deck/Android. Ver [[docs/decisions/conclusion_spike_voz_dialogos_clasicos_adc|Conclusión del spike de voz]] y [[docs/decisions/estrategia_modelos_locales_voz|Estrategia de modelos locales]].

## Decisión propuesta: un solo runtime portable basado en llama.cpp + GGUF

La vía recomendada para tener el mismo fuente y los mismos modelos en PC, Steam Deck y Android es usar **llama.cpp con modelos GGUF** detrás de una interfaz propia `LLMBackend` (ya existente en el esqueleto Godot), con un wrapper nativo común y selección de backend por plataforma en tiempo de ejecución.

- **PC low-spec / Steam Deck**: llama.cpp nativo para Windows/Linux con backend CPU + Vulkan (opcional CUDA si hay NVIDIA). Steam Deck es Linux x86_64 con GPU RDNA2 y memoria compartida; CPU/Vulkan con modelos Q4 de 0.5B–3B es el punto de partida razonable.
- **Android**: llama.cpp para `arm64-v8a` con backend **Hexagon NPU** (`ggml-hexagon`, HTP) como primera opción, **Adreno OpenCL** como segunda y **CPU** como fallback universal.
- **Mismo fuente**: no se bifurca el código. El mismo `llama.cpp` + wrapper C++ se compila con flags distintos por plataforma; el mismo GGUF, el mismo prompt y el mismo esquema JSON de decisión funcionan en todas. La detección de capacidades decide backend y tamaño de modelo.
- **Fallback por reglas**: si no hay backend disponible o falla la inferencia, el juego sigue funcionando con el modo estructurado/reglas de `AgentDecisionCycle`.

## llama.cpp y Hexagon: estado comprobado (diciembre de 2026)

- llama.cpp soporta oficialmente tres backends en dispositivos Snapdragon: CPU, GPU Adreno mediante **OpenCL** y NPU **Hexagon/HTP** (`ggml-hexagon`). No hace falta un plugin externo ni un puente propio sobre QNN para usar Hexagon en llama.cpp.
- El repositorio oficial de llama.cpp documenta compilación cruzada Android con `scripts/snapdragon/build.py --target adb --push`, usando imágenes de toolchain de Snapdragon que incluyen Android NDK, OpenCL SDK, Hexagon SDK 6.7 y compiladores cruzados; requiere Docker en el host.
- El backend Hexagon genera librerías `libggml-hexagon.so` y `libggml-htp-vNN.so` (por ejemplo v73, v75, v79, v81) que se empaquetan en la app; la sesión se asigna a `HTP0`/`HTP0:0` y puede usar varios núcleos/sesiones.
- En pruebas publicadas de llama.cpp con Llama 3.2 1B Q4_0 en HTP se ven del orden de decenas de tokens/s de generación; el rendimiento exacto en Snapdragon 8 Gen 2 debe medirse en hardware propio antes de fijar presupuesto.
- En Android moderno el backend OpenCL de llama.cpp permite usar la GPU Adreno sin configuración de NPU; sirve como camino intermedio si el toolchain Hexagon o el driver del dispositivo dan problemas.

## QNN / QAIRT: cuándo sí y cuándo no

- **No es necesario descargar QNN/QAIRT como primer paso.** El SDK Qualcomm AI Engine Direct (QNN) está integrado ahora en **QAIRT** (Qualcomm AI Runtime SDK), que también incluye GENIE; los enlaces directos de descarga exigen cuenta/aceptación en Qualcomm Software Center (la descarga anónima devuelve 403).
- QNN/QAIRT aporta valor si se decide usar modelos precompilados de Qualcomm AI Hub (bundles por chipset), el runtime **GENIE**, o se necesita control de bajo nivel del HTP fuera de llama.cpp. A cambio introduce compilación de grafos por chipset, binarios específicos de cada Snapdragon y más mantenimiento.
- Solo se plantearía como alternativa si llama.cpp Hexagon no alcanza los objetivos de rendimiento/calidad o si un modelo concreto no es viable en GGUF. Si se llega ahí, se haría un backend QNN detrás de la misma interfaz `LLMBackend`, sin cambiar el código de juego.
- El "intermediario/apaño" recomendado no es QNN: es un wrapper nativo común de llama.cpp compilado para Windows/Linux/Android con backends seleccionables (una sola API propia, implementaciones por plataforma debajo).

## Alternativas evaluadas

| Runtime | Uso recomendado | Motivos |
|---|---|---|
| **llama.cpp (elegido principal)** | LLM generativo en Android, Steam Deck y PC, con GGUF y un mismo fuente | Backends CPU/OpenCL/Hexagon en Android y CPU/Vulkan en PC/Steam Deck; modelos GGUF portables; sin dependencia obligatoria de QNN. |
| **QNN / QAIRT (+ GENIE)** | Optimización NPU avanzada o modelos precompilados de Qualcomm AI Hub | Potente y directo al HTP, pero por chipset, más complejo y requiere cuenta/descarga; no es la primera opción. |
| **LiteRT (antes TFLite)** | Clasificadores, visión, embeddings pequeños, tareas concretas | Buen soporte Android y algunos delegados NPU/GPU, pero para LLM generativo exige conversión y no cubre igual PC/Steam Deck. |
| **MediaPipe LLM Inference** | Prototipos rápidos en Android | Enfoque Android y APIs de alto nivel; menos directo para código común PC/Android y control de modelos GGUF. |
| **ExecuTorch** | Modelos PyTorch edge y futuras tareas específicas | Requiere exportación/lowering y backends por plataforma; más trabajo de integración para el MVP. |
| **ONNX Runtime Mobile** | ONNX, embeddings y modelos pequeños con EP CPU/QNN/NNAPI | Útil si ya hay modelos ONNX; añade tamaño y otra ruta de conversion; no es la vía principal para LLM GGUF. |
| **Puente propio QNN / QAIRT** | Último recurso si llama.cpp Hexagon no cumple | Mayor coste de desarrollo y mantenimiento; solo justificado por un cuello de botella medido. |

## Arquitectura de integración con Godot

- Mantener `LLMBackend` como contrato de GDScript: `is_available()`, `request_decision(prompt)`, `request_director_actions(prompt)` y futuras llamadas de generación con streaming/cancelación.
- Implementar un **wrapper C++ nativo** común (API propia: cargar/descargar modelo, tokenizar, generar, cancelar, liberar, consultar backend) que envuelva llama.cpp y se exponga a Godot como GDExtension o plugin Android v2 + GDExtension de escritorio.
- **Windows/Linux/Steam Deck**: compilar el wrapper y llama.cpp con CMake; cargar backends Vulkan/CPU (y CUDA opcional). Empaquetar en `bin/` o como addon GDExtension con librerías por plataforma.
- **Android**: compilar para `arm64-v8a` con NDK r29 y toolchain Snapdragon; incluir `libggml-cpu.so`, `libggml-opencl.so`, `libggml-hexagon.so`, librerías `libggml-htp-vNN.so` y librerías del wrapper; activar **Gradle Build** en el preset Android de Godot para empaquetar las librerías nativas.
- **Selección de backend en tiempo de ejecución**: en Android intentar Hexagon HTP (según arquitectura del SoC/driver) → OpenCL Adreno → CPU; en PC/Steam Deck Vulkan → CPU (CUDA opcional). Registrar en log el backend elegido y la memoria disponible.
- **Modelo y cuantización**: GGUF Q4/Q5; para móviles 0.5B–1.5B como rango inicial y hasta 3B en Steam Deck/PC según memoria; validar que el modelo quepa en el espacio de sesión HTP (~3,5 GB por sesión) y en RAM total de 8 GB.
- **Gestión de modelos**: descarga bajo demanda, caché local (sandbox de la app en Android, carpeta de usuario en PC), verificación de integridad, permiso/aviso de tamaño y borrado desde ajustes.
- **Estrategia de tamaño y fine-tuning**: no entrenar un LLM desde cero solo para ES/EN; el modelo pequeño local (0,5B–2B) resuelve voz en tiempo real y reglas/estado validan la simulación, mientras un 3B–4B queda como opción asíncrona de PC/editor y el fine-tuning QLoRA se plantea tras tener datos y evaluación. Reflexión completa en [[docs/decisions/estrategia_modelos_locales_voz|Estrategia de modelos locales de voz y diálogo]].

## Herramientas instaladas y pendientes

- Instalado: Android Studio `2026.2.3.7`, SDK Android (`platforms;android-36`, build-tools 36.1.0), NDK `29.0.14206865`, platform-tools/ADB 37.0.3, Google USB Driver, JDK 21; `adb` en PATH y variables `ANDROID_HOME`, `ANDROID_SDK_ROOT`, `ANDROID_NDK_ROOT`. Detalle y conexión de dispositivo real en [[dev/android|dev/android.md]].
- Instalado para C++: Visual Studio Community 2026 (MSVC 14.51), CMake 3.31.4, SCons 4.10.1, Ninja 1.13.2, `godot-cpp` 10.0.1-stable (submódulo, API 4.8) y `llama.cpp` (submódulo). GDExtension base `NativeCore` compilada con C++20 y cargada en Windows debug/release; `.so` Android debug arm64 compilada con NDK r29. `llama.cpp` compilado en Windows como librerías estáticas `/MT` y enlazado a `NativeLlamaBackend` + `NativeLLMBackend`, aún sin modelo/benchmark. Detalle en [[dev/cpp|dev/cpp.md]] y [[dev/HANDOFF|dev/HANDOFF.md]].
- Pendiente para Hexagon: Docker Desktop en Windows (las imágenes de toolchain Snapdragon se ejecutan con Docker), o bien Hexagon SDK 6.7 y compilación cruzada manual. QNN/QAIRT no descargado (requiere cuenta en Qualcomm Software Center).
- Pendiente de dispositivo: no hay ningún Android conectado a `adb`; falta probar la APK y la inferencia en un Snapdragon 8 Gen 2 real.

## Fases

### Fase 0 — Base Android y PC (completada como entorno)

- Android Studio, SDK, NDK r29, ADB, driver USB y variables de entorno configurados; foco de producto actual en PC/Steam Deck manteniendo la compilación Android.
- Proyecto Godot con export Android debug y Web de humo ya verificados (web queda congelada como objetivo de producto); GDExtension C++ base compilada para Windows y Android.
- Arquitectura `LLMBackend` y fallback por reglas definidos; `llama.cpp` y `godot-cpp` añadidos como submódulos; MCP de Godot, Godot AI y Blender conectados.

### Fase 1 — POC de llama.cpp en PC y Steam Deck

- Construir wrapper nativo y llama.cpp para Windows (CPU) y Linux (CPU/Vulkan) con un modelo GGUF de 0.5B–1.5B. En Windows ya están el wrapper `NativeLlamaBackend` y llama.cpp estático enlazados; falta Linux y el modelo.
- Integrarlo al proyecto Godot mediante GDExtension y validar generación asíncrona, cancelación y JSON (el adaptador `NativeLLMBackend` existe; `generate` es síncrono y aún no se ha probado con modelo).
- Medir tokens/s, tiempo hasta primer token, RAM pico y consumo en PC low-spec y Steam Deck.

### Fase 2 — POC Android CPU/OpenCL

- Compilar `libllama`/wrapper para `arm64-v8a` con NDK r29 y empaquetar con Gradle Build en el preset Android.
- Probar en dispositivo real Snapdragon 8 Gen 2 conectado por ADB; medir CPU y intentar OpenCL Adreno.
- Validar el ciclo de decisión de `AgentDecisionCycle` usando `NativeLlamaBackend` y fallback a reglas.

### Fase 3 — Hexagon NPU

- Instalar Docker Desktop y compilar con `scripts/snapdragon/build.py` (o toolchain equivalente) usando Hexagon SDK; empaquetar `libggml-htp-v*.so` y `libggml-hexagon.so`.
- Elegir `HTP0` y comparar frente a OpenCL y CPU en tokens/s, latencia, memoria, batería y temperatura.
- Definir estrategia de sesiones/virtualización y límites de modelo para 8 GB.

### Fase 4 — Producción Android/PC

- Descarga y caché de modelos, reintentos, verificación, cuota de almacenamiento y modo sin conexión.
- Despacho asíncrono por debajo del hilo de UI, cancelación y timeout; presupuesto térmico y de batería en Android.
- Añadir preset de escritorio (Windows) y probar exportación/instalación en dispositivo real; automatizar con ADB.
- Endurecer manejo de errores y trazas por backend.

### Fase 5 — Evaluación opcional de QNN/QAIRT o LiteRT

- Solo si las métricas de la Fase 3 no bastan: evaluar QAIRT/QNN o LiteRT para casos concretos detrás del mismo `LLMBackend`.
- Mantener siempre llama.cpp CPU como fallback y GGUF como formato base.

## Criterios de éxito

- Un mismo fuente y un mismo GGUF se ejecutan en Steam Deck/PC y Android sin ramas de código específicas de la app.
- La app Android arranca e infiere en un Snapdragon 8 Gen 2 real con backend HTP o, si falla, OpenCL/CPU sin bloquear la UI.
- La selección de backend y el fallback a reglas funcionan si no hay NPU/GPU o falta el modelo.
- Existen mediciones repetibles de tokens/s, latencia, RAM pico, batería/temperatura en los dispositivos objetivo.

## Riesgos y decisiones abiertas

- El toolchain Hexagon exige Docker y versiones concretas de SDK; puede haber fricción en Windows.
- La disponibilidad de HTP depende de SoC, driver y firmware; hay que probar en hardware real (Snapdragon 8 Gen 2, arquitectura objetivo v73/v75 según dispositivo).
- La integración de librerías nativas en Android requiere Gradle Build y APK/AAB; el export precompilado puede no bastar.
- Hay que confirmar licencias de modelos y del runtime antes de distribuir; medir tamaño de APK y de descarga de modelos.
- Alternativa a valorar si Hexagon no es estable: quedarse en OpenCL/CPU para Android y reservar NPU para dispositivos verificados.
