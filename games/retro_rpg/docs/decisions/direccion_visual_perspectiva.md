---
id: "decision_direccion_visual_perspectiva"
title: "Dirección visual, perspectiva isométrica y decisiones abiertas"
status: "decision"
---

# Dirección visual, perspectiva isométrica y decisiones abiertas

## Decisiones confirmadas (2026-12-24)

- **Tipo de juego**: RPG político con simulación social/de gestión; foco actual en la versión PC (Windows/Linux low-spec y Steam Deck) manteniendo compilación y exportación Android preparadas. Navegador pospuesto.
- **Perspectiva**: isométrica con sensación pseudo-3D, pensada para escenarios complejos con edificios, exteriores e interiores.
- **Entrada**: debe ser fácil de manejar en pantallas táctiles Android; controles de ratón/teclado en PC.
- **Iluminación y render**: iluminación tradicional; **no** cel-shading.
- **Personajes/figuras**: graciosos, ligeramente infantilizados y llenos de personalidad (proporciones y expresión expresivas, no realismo).
- **Arquitectura de IA**: híbrida estructurada + LLM opcional local (llama.cpp/GGUF) + Amo del Calabozo como meta-agente, con fallback por reglas. Estado técnico en `dev/cpp.md` y `dev/HANDOFF.md`.
- **Pipeline de arte**: Blender + exportación `.glb`/`.gltf` hacia Godot; receta en `.opencode/skills/blender-to-godot-glb/SKILL.md`.
- **Utility de imágenes 2D para pruebas**: `\\LEGION\Legion-IA` (ComfyUI/Ollama en LAN); documentada en `dev/legion_ia.md`.

## Decisiones pendientes por tomar

### 1. Cámara y proyección
- Isométrico clásico (2:1) frente a dimétrico u ortofotográfico con ángulo ajustado; cámara fija o con rotaciones limitadas.
- Perspectiva ortográfica pura frente a ligera perspectiva para dar más volumen.
- Tratamiento de interiores: tejados/techos que se ocultan al entrar, muros en corte (cutaway), o vista de planta/interior separada.
- Representación de varias plantas/alturas y transición exterior-interior.
- Escala de tiles/cuadrícula (px por metro), tamaño de pantalla de referencia y zoom permitido.

### 2. Dirección de arte concreta
- Proporciones exactas de los personajes (2–4 cabezas, ojos/manos/cabeza exagerados, etc.) y nivel de detalle.
- Personajes 2D (sprites/billboards con direcciones), 3D low-poly estilizado o híbrido; cómo se integran con escenarios 3D pseudo-isométricos.
- Paleta de color, tratamiento de texturas y materiales; interior/exterior día-noche.
- Iluminación tradicional: tiempo real (luces/sombras), horneada (baked) o mixta; presupuesto de luces y sombras.
- Animación: número de direcciones/fotogramas, animaciones de diálogo/gesto, idle/walk.
- Tono visual del mapa: urbes administrativas, barrios, edificios oficiales y comercios; coherencia con la sátira política.

### 3. Jugabilidad y MVP
- Rol del protagonista (operador, candidato, periodista, funcionario, empresario, otro) y objetivos.
- Bucle principal exacto y si el tiempo es en pausa, por turnos o tiempo real con reloj de simulación.
- Alcance del MVP: un distrito, número de NPCs (10–20 propuesto), número de edificios, interiores jugables y misiones mínimas.
- Sistemas incluidos en el MVP: presupuesto/impuestos, decretos/leyes, elecciones o legitimidad, corrupción/aforamiento, facciones, investigación y rumores.
- Condiciones de victoria/derrota o final abierto.

### 4. Simulación y datos
- Separar macro-simulación (distritos, reloj, presupuestos, contratos) del spawn/burbuja local al entrar en una zona; definir qué se simula siempre y qué se activa cerca del jugador.
- Número de NPCs activos con LLM y cuántos por reglas; tick de simulación y frecuencia del Amo del Calabozo.
- Esquema de mapa: distritos, edificios, interiores, marcadores de interacción y colisiones.
- Formato de guardado/versionado y conversión de fichas Markdown del lore a `CharacterProfile`.
- Formato de assets: escala (1 m = 1 unidad), cuadrícula, kits modulares, LOD, convenciones de nombres `COL_*`/`MAT_*`/`GEO_*` (revisar `blender-to-godot-glb`).

### 5. IA local y rendimiento
- Modelo y cuantización por plataforma (GGUF Q4/Q5; 0.5B–1.5B móvil/PC baja y hasta 3B en PC/Steam Deck según memoria).
- Estrategia local pura o híbrida con fallback en la nube para tareas exigentes; cuándo usar reglas y cuándo LLM.
- Backend de embeddings/recuperación de memoria (no definido; hoy similitud léxica) y si el modelo genera embeddings.
- Inferencia asíncrona/worker, streaming, cancelación y timeouts (el wrapper actual es síncrono).
- Objetivos medibles de tokens/s, latencia, RAM/VRAM y térmica; tamaño de descarga y permiso de modelos.
- Seguridad/validación de salida y política de contenido generado.

### 6. UI/UX y controles
- Esquema de control táctil en Android (tap-to-move, joystick virtual, gestos, botones contextuales) y paridad con teclado/ratón.
- HUD de política/economía, pantalla de diálogo, ficha de personaje, gestión de edificios y notificaciones.
- Resoluciones y relación de aspecto objetivo; escalado de UI; accesibilidad y tamaño de toque.
- Idioma inicial y localización; cantidad de texto en pantalla.

### 7. Contenido y narrativa
- Qué personajes, facciones y tramas del lore entran en el MVP.
- Límites de tono/sátira y tratamiento de temas sensibles; contenido para todos los públicos o adulto.
- Uso de las tramas consolidadas existentes frente a nuevas; cómo se refleja la memoria subjetiva en diálogos.

### 8. Plataforma, publicación y legal
- Preset/export PC Windows y compilación Linux/Steam Deck; orden de pruebas y dispositivo Android real.
- Distribución (Steam, itch.io, APK/AAB directa), firma release y política de actualizaciones.
- Licencias de modelos GGUF, LoRAs, texturas, fuentes y assets; atribución; divulgación de uso de IA.
- Telemetría/privacidad (incluidos MCP/Blender y utilidades LAN) y datos que se recopilan.
- Criterios de aceptación de rendimiento y matriz de pruebas por dispositivo.

### 9. Utility de imágenes 2D
- Qué se generará con Legion-IA (conceptos, sprites de prueba, retratos, UI, fondos) y con qué modelo/plantilla.
- Flujo de revisión y paso a assets definitivos; no meter placeholders generados sin revisión.
- Cuotas/almacenamiento y respeto a licencias de modelos/LoRAs.
