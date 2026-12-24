---
id: "decision_direccion_visual_perspectiva"
title: "Dirección visual, perspectiva isométrica y decisiones abiertas"
status: "decision"
---

# Dirección visual, perspectiva isométrica y decisiones abiertas

## Decisiones confirmadas (2026-12-24)

- **Tipo de juego**: RPG político con simulación social/de gestión; foco actual en la versión PC (Windows/Linux low-spec y Steam Deck) manteniendo compilación y exportación Android preparadas. Navegador pospuesto.
- **Perspectiva**: isométrica moderna con sensación pseudo-3D, pensada para escenarios complejos con edificios, exteriores e interiores; geometría libre, con rotación y zoom.
- **Entrada**: fácil de manejar en pantallas táctiles Android; en PC puede haber más opciones de teclado/ratón.
- **Iluminación y render**: iluminación realista tradicional sobre un mundo visual de animación infantil; **sin cel-shading**.
- **Personajes/figuras**: 3D low-poly, graciosos, ligeramente infantilizados y llenos de personalidad, con animaciones expresivas y cómicas.
- **Protagonista**: rol elegible al empezar, para mostrar aristas de la política desde quien la provoca, quien la sufre, el estómago agradecido, el adversario y quien pasa de todo pero sufre consecuencias.
- **MVP**: pequeño pueblo en miniatura con elementos básicos de poderes políticos, económicos, sociales, familiares, judiciales, fuerzas del orden, funcionariado y empresas.
- **Arquitectura de IA**: híbrida estructurada + LLM opcional local (llama.cpp/GGUF) + Amo del Calabozo como meta-agente, con fallback por reglas. Estado técnico en `dev/cpp.md` y `dev/HANDOFF.md`.
- **Tiempo real** confirmado para preparar la futura expansión online; pausa y velocidad ajustable quedan como opciones de diseño de UI.
- **Presupuesto de dispositivo**: Ayn Thor con 8 GB de RAM; ~1 GB para el sistema, 7 GB disponibles para el juego. El plan de validación por spikes y el reparto orientativo están en `roadmaps/roadmap_spikes_validacion.md`.
- **Pipeline de arte**: Blender + exportación `.glb`/`.gltf` hacia Godot; receta en `.opencode/skills/blender-to-godot-glb/SKILL.md`.
- **Utility de imágenes 2D para pruebas**: `\\LEGION\Legion-IA` (ComfyUI/Ollama en LAN); documentada en `dev/legion_ia.md`.
- **Voz, minijuegos, editor comunitario y online**: decisiones y fases en `docs/decisions/voz_dialogos_online_editor.md` y `roadmaps/roadmap_online_minijuegos_editor.md`.

## Decisiones técnicas propuestas como base (2026-12-24)

Son la opción por defecto salvo que prueba o diseño indiquen otra cosa:

### Cámara y proyección
- `Camera3D` en **perspectiva suave** (FOV ~30–35°), inclinación fija de ~50–55° respecto a la horizontal, yaw orbitando alrededor del foco con rotación libre (con snap opcional a 45°) y zoom con límites; paneo por arrastre/gesto.
- La geometría no se ata a una cuadrícula estricta: posiciones y tamaños pueden ser libres; la legibilidad táctil manda sobre dimensiones realistas (puertas, pasillos y objetos interactivos más grandes de lo real; hitboxes/toque mínimos ~48 dp / áreas de selección generosas).
- Selección e interacción por raycast físico/screen-space con objetivos amplios; en táctil: toque para seleccionar/interactuar, arrastrar para mover/arrastrar objetos o la cámara según contexto, pinza para zoom y gesto de dos dedos para pan/rotación; botones contextuales para acciones. En PC: ratón/teclado con más atajos, rueda de zoom y clic derecho para contexto u orbitar.

### Cutaway de interiores
- Solo se muestra la **habitación activa** donde ocurre la acción; al entrar se ocultan tejado y muros que miran a cámara, dejando un borde/chaflán visible o marca de corte (por ejemplo remate oscuro/rayado o contorno fantasma) que indique claramente que el muro/tejado está cortado, no que falta geometría.
- Transición breve (fade/deslizamiento ~0,2 s); al salir se restauran tejado/muros. Las colisiones y la lógica de la habitación siguen activas aunque la malla esté oculta. Las habitaciones se agrupan por volumen/room id para activar/desactivar visibilidad y contenido.
- Se puede mantener contexto de pasillo/umbral exterior, pero no se renderizan simultáneamente todas las estancias interiores.

### Personajes, animación e iluminación
- Personajes y props **3D low-poly** con proporciones exageradas (cabezas/manos/ojos grandes), siluetas legibles desde la cámara isométrica y animaciones con rebote, anticipación y gestos cómicos; idle, caminar, hablar, reaccionar y emociones fuertes.
- Shading PBR tradicional (albedo/metal/roughness/normal) con luces y sombras realistas; nada de toon/cel-shading. Para PC low-spec/Steam Deck/Android: luz direccional con sombras + ambiente/relleno y horneado de luz estática donde sea posible; presupuesto de luces dinámicas reducido.
- Estética general de mundo infantil/animado, pero con iluminación y materiales creíbles (contraste deliberado con la sátira política).

### Protagonista y MVP
- Roles jugables iniciales propuestos (5): **operador político**, **funcionario**, **empresario/autónomo**, **ciudadano trabajador** y **periodista/disidente**. Juez, policía u otros poderes quedan como NPCs o roles futuros; la lista exacta por facción se puede ampliar por datos.
- Pueblo miniatura MVP con lugares que cubran los poderes básicos: plaza/ayuntamiento (político y funcionariado), juzgado (judicial), comisaría (fuerzas del orden), banco o empresa local (económico/empresas), mercado/comercios (autónomos/clase media), barrio residencial con 2–3 casas (familia/redes), sede de partido/sindicato/ONG o centro social (poder social/ideológico) y bar/plaza de rumores. Los interiores se resuelven por habitación activa con cutaway.

### Voz
- **STT**: `whisper.cpp` (MIT), modelos multilingües ES/EN cuantizados (`base-q5_1` ~60 MB como base y `small-q5_1` ~190 MB para más precisión), con push-to-talk/toque-para-hablar y VAD; integración nativa GDExtension/NDK. No siempre-escuchando por privacidad y batería.
- **TTS**: **Piper** (`OHF-Voice/piper1-gpl`, GPL-3.0, compatible con el LICENSE GPL-3.0 del repo) como opción principal por velocidad y baja huella en CPU, con voces ES/EN y API C/C++; **Kokoro-82M** (Apache-2.0, vía `kokopop` MIT u otra integración) como opción de mayor calidad para PC/gama alta o audio pregenerado. `sherpa-onnx` (Apache-2.0) queda como alternativa unificada a evaluar. Revisar siempre la licencia de cada voz concreta.
- Fallback a texto si falla TTS/STT; audio y texto siempre desacoplados del LLM.

## Decisiones pendientes por tomar

### 1. Jugabilidad y alcance del MVP
- Bucle principal exacto y si habrá pausa/velocidad ajustable en el tiempo real confirmado.
- Qué sistemas entran en la primera versión del pueblo: presupuesto/impuestos, decretos/leyes, elecciones/legitimidad, corrupción/aforamiento, facciones, investigación, rumores.
- Número y detalle de NPCs del MVP (referencia 10–20), misiones iniciales y condiciones de victoria/derrota o final abierto.
- Cómo se representan los roles jugables (plantillas de inicio, recursos y objetivos distintos) y si el jugador puede cambiar de personaje o solo de partida.

### 2. Arte y contenido
- Proporciones exactas, paleta, materiales y nivel de detalle; cuánta personalidad/expresión facial puede sostener el presupuesto low-poly.
- Lenguaje de animación (keyframes, rigs, procedimental) y cantidad de direcciones/animaciones por personaje.
- Qué personajes, facciones y tramas del lore entran en el MVP; límites de sátira/temas sensibles y calificación de edad.
- Idioma inicial y localización; tono del texto y cantidad de texto en pantalla.

### 3. Simulación y datos
- Separación macro-simulación (distritos, reloj, presupuestos, contratos) y burbuja local de spawn; qué se simula siempre y qué se activa al acercarse.
- Formato de mapa/edificios/interiores, escala de cuadrícula o libertad total, marcadores de interacción y colisiones; kit modular y LOD.
- Formato de guardado/versionado y conversión de fichas Markdown del lore a `CharacterProfile`.
- Número de NPCs con LLM frente a NPCs por reglas; frecuencia del Amo del Calabozo y presupuesto de tokens/CPU.

### 4. IA local y rendimiento
- Modelo y cuantización por plataforma (GGUF Q4/Q5; 0.5B–1.5B móvil/PC baja y hasta 3B en PC/Steam Deck según memoria).
- Estrategia local pura o híbrida con nube para tareas exigentes; backend de embeddings/recuperación de memoria (hoy similitud léxica).
- Inferencia asíncrona/worker, streaming, cancelación y timeouts (el wrapper actual es síncrono).
- Objetivos medibles de tokens/s, latencia, RAM/VRAM, térmica y tamaño de descarga; prueba con GGUF real.

### 5. Voz y diálogos
- Prioridad de integración (primero texto, luego TTS, luego STT) y si el TTS será por defecto o opcional.
- Si se usará Piper, Kokoro o una combinación por dispositivo; voces concretas ES/EN y licencias.
- Flujo de conversación con voz: push-to-talk, respuestas completas o streaming, cancelación, subtítulos siempre.
- Captura de micrófono en Godot/Android (permisos, AudioRecord/JNI), VAD y gestión de ruido.

### 6. Online, minijuegos y editor
- Transporte y backend (ENet/WebSocket, servidor headless Godot, autenticación, persistencia y moderación) — ver roadmap específico.
- Formato de minijuegos y quests comunitarias: datos declarativos frente a scripting aislado; presupuesto de seguridad para contenido de terceros.
- Flujo de publicación/revisión y si habrá editor dentro del juego o herramienta PC separada.

### 7. Plataforma, publicación y legal
- Preset/export PC Windows, compilación Linux/Steam Deck y orden de pruebas; matriz de dispositivos Android.
- Distribución (Steam, itch.io, APK/AAB), firma release y actualizaciones.
- Licencias de modelos GGUF/LoRAs/texturas/fuentes/voces; atribución y divulgación de IA; telemetría/privacidad (MCP, Blender, Legion-IA).
- Criterios de aceptación de rendimiento y matriz de pruebas por dispositivo.
