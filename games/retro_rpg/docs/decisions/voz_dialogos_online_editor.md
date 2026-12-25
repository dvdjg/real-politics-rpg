---
id: "decision_voz_dialogos_online_editor"
title: "Voz, diálogos, minijuegos comunitarios, editor y online"
status: "decision"
---

# Voz, diálogos, minijuegos comunitarios, editor y online

> **Actualización 2026-12-25:** el spike de voz se cierra. El juego no usará STT ni TTS; los NPC usarán diálogos clásicos preconstruidos y el Amo del Calabozo será un director/guía offline con propuestas validadas. Ver [[conclusion_spike_voz_dialogos_clasicos_adc|Conclusión del spike de voz: diálogos clásicos y Amo del Calabozo como director offline]]. Las secciones de voz que siguen se conservan como historial de la exploración inicial.

## Voz y diálogos (decisión 2026-12-24)

Objetivo: muchos diálogos con texto siempre disponible y voz opcional local en español e inglés, funcionando en PC low-spec/Steam Deck y preparada para Android. La voz es una capa de presentación/entrada, nunca la única forma de jugar.

### Reconocimiento del habla (STT)

- **Elegido: `whisper.cpp`** (MIT, C/C++ GGML; integración Android oficial con NDK/JNI y soporte Vulkan/CPU). Es la opción más madura y coherente con nuestra pila C++/GDExtension, ya usada en Android con modelos `ggml-*` cuantizados.
- Modelos multilingües ES/EN: empezar con `ggml-base-q5_1` (~60 MB) y usar `ggml-small-q5_1` (~190 MB) para mejor precisión con acentos/ruido; el modelo se elige por dispositivo y se descarga/cachea aparte.
- Flujo: **push-to-talk / toque-para-hablar** con VAD (no escucha permanente); captura PCM 16 kHz mono; inferencia en hilo/worker para no bloquear UI; si falla o no hay modelo, se escribe texto.
- Alternativas evaluadas: motores en la nube (descartados por privacidad/offline); `sherpa-onnx` (Apache-2.0, también soporta ASR/TTS/VAD en Android/PC) queda como alternativa si se quiere un único runtime ONNX para voz.

### Síntesis de voz (TTS)

- **Opción principal: Piper** (`OHF-Voice/piper1-gpl`, GPL-3.0 — compatible con la licencia GPL-3.0 del repositorio; C/C++ con `libpiper`, espeak-ng para fonemas, voces ES/EN ligeras y rápidas en CPU). Adecuada para diálogo frecuente y PC low-spec/Steam Deck.
- **Opción de mayor calidad: Kokoro-82M** (Apache-2.0; runtime `kokopop` MIT en C++/GGUF con CPU/Vulkan/OpenCL/WebGPU, ~157 MiB F16 todas las voces; también disponible vía `sherpa-onnx`/MediaPipe en Android). Usarla para voces seleccionadas en PC/gama alta o para líneas pregrabadas/cacheadas; validar latencia y memoria antes de activarla por defecto.
- **Alternativa unificada a evaluar: `sherpa-onnx`** (Apache-2.0, C++/ONNX, Android/PC, TTS+ASR+VAD). No se adopta ahora para no sumar dos runtimes; se probará si Piper/Kokoro dan problemas de empaquetado.
- Reglas: revisar la licencia de cada voz/modelo; audio generado se cachea por texto/voz; fallback a subtítulos si falla; no bloquear el hilo de UI; ofrecer voces ES/EN y posiblemente gallego/catalán/valenciano más adelante solo si el lore lo pide.

### Selección de dispositivos de audio (regla 2026-12-24)

- **Todas las versiones de la app** (Windows PC, Linux/Steam Deck vía Proton y Android/móvil cuando exista capa de voz) deben ofrecer un menú visible para elegir **micrófono** (entrada) y **altavoces/salida** de audio; no se asume un único dispositivo por defecto ni se fijan nombres de dispositivo en código.
- En la primera ejecución se toman los **predeterminados del sistema operativo/Godot** (`AudioServer.get_input_device()`/`get_output_device()`); si no hay lista o el dispositivo guardado ya no existe, se vuelve al predeterminado sin bloquear la app.
- En la versión definitiva, la selección vive en **Ajustes → Audio** con opción de **restaurar predeterminados**, se aplica inmediatamente (captura de micrófono y reproducción TTS/audio) y se guarda como preferencia de usuario separada de las partidas; en el spike de voz está accesible en la propia pantalla de pruebas (`voice_spike.gd`, `user://voice_spike/audio_devices.cfg`).
- Requisito técnico de captura: el proyecto necesita `[audio] driver/enable_input=true` en `project.godot`; sin él `AudioEffectRecord`/`AudioEffectCapture` reciben silencio (detectado y corregido en el spike el 2026-12-24). El medidor de nivel debe leer `AudioEffectCapture` mientras se graba para dar feedback visual.
- Cambiar de dispositivo debe reabrir la captura/reproducción del audio sin perder la partida; si el dispositivo falla o no hay permiso, se indica y queda el modo texto/fallback. Los nombres de dispositivos no se registran en informes compartidos.
- Estado en el spike PC (2026-12-24): menús de micrófono y salida poblados con `AudioServer.get_input_device_list()`/`get_output_device_list()` en `scn_voice_spike.tscn`; en esta máquina se listaron 4 micrófonos y 4 salidas y el cambio de entrada y salida se aplicó y restauró en prueba visible (`mic_switched=true speakers_switched=true`). La captura real de micrófono funciona con `AudioEffectRecord`/`AudioEffectCapture` y `driver/enable_input=true`; queda pendiente probar con voz humana tuya y validar cada micrófono. La UI de Ajustes de la app definitiva aún no existe.

### Relación con la simulación

- El LLM produce texto/JSON (contrato `npc-memory-contract`); TTS solo locuta el diálogo ya validado. STT solo transcribe la intención del jugador; la interpretación sigue pasando por reglas/contrato del mundo.
- El Amo del Calabozo puede usar la misma voz o una variante narrador; no se requiere modelo de voz propio para el MVP.

## Minijuegos, editor comunitario y online (decisión 2026-12-24)

Principio: **offline-first y un solo núcleo de simulación**. El juego base debe funcionar sin conexión; el online y el contenido comunitario se añaden como capas posteriores sin bifurcar la lógica de juego.

### Núcleo y arquitectura

- El núcleo de simulación en C++ (GDExtension) debe ser determinista y no depender de la UI ni del transporte; el mismo núcleo corre en el cliente offline, en el servidor headless y en el editor de contenido.
- **Online autoritativo en servidor** más adelante: servidor headless de Godot usando el mismo GDExtension, con clientes que envían intenciones/inputs y reciben estado; sin confiar en el cliente. Transporte: ENet para nativo PC/Android y WebSocket para futuros clientes web, con un mismo protocolo de mensajes por encima; no decidir aún backend de cuentas/persistencia (Nakama u otro queda como opción a evaluar).
- Salas/sesiones persistentes o cooperativas para “convivir y resolver quests”; el MVP no incluye online, pero el modelo de datos (NPCs, quests, mundo) se diseña serializable y con IDs estables para permitirlo.

### Minijuegos y quests comunitarias

- **Datos primero**: quests, diálogos, eventos y minijuegos simples se definen en recursos/JSON versionados con manifiesto (id, versión, autor, dependencias, presupuesto, hash), separados de la lógica oficial.
- Minijuegos oficiales: escenas/componentes Godot curados, con contrato de entrada/salida (estado, resultado, recompensas) y sin acceso arbitrario al mundo.
- Contenido de la comunidad: empezar por **contenido declarativo/datos** (reglas, plantillas, tablas, diálogos, condiciones) validado por el mismo contrato que usa el juego; cualquier scripting de terceros debe ir en sandbox/entorno restringido y no ejecutarse con permisos del usuario. No permitir código nativo no firmado en el cliente.
- **Editor en PC** (tool/in-game o Godot editor plugin): crear/editar minijuegos y quests, previsualizar con el núcleo real, validar referencias/lore, presupuestar rendimiento, exportar paquete y probarlo offline. Publicación online con revisión/moderación y versionado; los paquetes inválidos se rechazan sin tocar el estado guardado.
- Seguridad: validar siempre en servidor; no confiar en recursos enviados por clientes; límites de tamaño/tiempo; separar mundos oficiales de contenido comunitario.

### Fases (ver `roadmaps/roadmap_online_minijuegos_editor.md`)

1. Juego base offline con núcleo determinista y guardado versionado.
2. Formato de quests/minijuegos declarativos + validador y editor PC básico.
3. Paquetes comunitarios locales (importar/exportar, tests y previsualización).
4. Servidor autoritativo y sesiones cooperativas; almacenamiento/cuentas; moderación.
5. Publicación comunitaria online y evaluación; posibles minijuegos multijugador.

## Decisiones abiertas

- Estrategia de tamaño, fine-tuning y límites de los modelos locales de voz: ver [[estrategia_modelos_locales_voz|Estrategia de modelos locales de voz y diálogo]].

- Transporte/backend concreto de online y autenticación (ENet/WebSocket + backend propio o Nakama).
- Si los minijuegos comunitarios permitirán scripting aislado o solo datos declarativos en la primera versión pública.
- Prioridad de voz por plataforma (TTS primero, luego STT; Piper vs Kokoro por gama).
- Licencias de voces concretas ES/EN y política de atribución/divulgación de IA.
- Cuándo entra el online respecto al MVP (no antes de que el bucle offline sea divertido y estable).
