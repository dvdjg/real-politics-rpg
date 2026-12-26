# Image-to-3D local con GPU de Legion para assets del juego

Fecha: 2026-12-26. Estado: **línea abierta de investigación/prototipado**, no instalada ni validada todavía. Este documento recoge las pistas aportadas por el usuario y las orienta al pipeline de Real Politics; las URLs y afirmaciones externas deben ser verificadas por el agente especializado antes de instalar o usar nada.

## Objetivo

Evaluar y, si procede, montar un pipeline **local** de generación de assets 3D a partir de una o varias imágenes 2D de referencia (storyboards de ComfyUI), ejecutando la inferencia en la **GPU de Legion** (NVIDIA GeForce RTX 5080 Laptop, 16 GB VRAM) y dejando en este PC la orquestación, la recepción del `.glb`/`.obj` y el postproceso en **Blender + MCP**. No usar APIs de nube para generar assets del repositorio.

La generación de malla debe separarse de la edición/escena: el modelo image-to-3D produce una malla base; Blender MCP/Blender la importa, escala, limpia, compone, asigna materiales, renderiza comprobaciones y exporta a Godot.

## Cómo funciona hoy el image-to-3D (resumen de las pistas)

Los pipelines modernos suelen seguir esta secuencia:

1. **Preprocesado y normalización:** aislar el sujeto (segmentación/eliminación de fondo), corregir orientación e iluminación y, con varias vistas, alinear cámaras.
2. **Inferencia de forma o vistas consistentes:**
   - **Multivista/difusores 3D:** sintetizan vistas coherentes desde ángulos no visibles o generan una representación latente 3D (campos de radiancia, *triplanes*, rejillas dispersas/vóxeles o *Gaussian splatting*).
   - **Feed-forward/latentes estructurados:** predicen geometría en una o pocas pasadas, priorizando velocidad o detalle estructural.
3. **Extracción de malla:** convierten la representación implícita o volumétrica en malla poligonal (triángulos o *quads* según el objetivo).
4. **Texturizado PBR y postproceso:** proyectan color/albedo, rugosidad, metalicidad y normales; en flujos avanzados hay *remeshing*, cierre de huecos (*watertight*) para impresión o esqueletos/*auto-rigging* para animación.

Pesos abiertos mencionados: **Hunyuan3D**, **TRELLIS / TRELLIS 2**, **SF3D**. Soluciones comerciales/API mencionadas: **Meshy**, **Tripo**, **Rodin** (solo como referencia/comparación; no usar en nube sin autorización expresa).

## Patrón recomendado para nuestro caso

- **Generación local en Legion:** los modelos image-to-3D pesados requieren GPU dedicada. Ejecutar allí la inferencia (servicio HTTP/CLI o app de escritorio como Modly) y devolver la malla a este PC por recurso compartido o API local.
- **Blender + MCP:** usar el servidor MCP local ya integrado para importar, transformar, limpiar topología, asignar materiales PBR, gestionar cámaras/renders y validar la escena. Mantener la ventana visible de Blender; reutilizarla, no cerrar ni relanzar la de otro hilo.
- **Patrón de integración:** referencia 2D (ComfyUI) → image-to-3D en Legion → `.glb`/`.obj` base → limpieza/retención/reescalado en Blender → exportación GLB final + manifiesto con hashes y licencia → smoke/QA visual local (VLM) en Godot.
- **Precaución operativa:** antes de conectar servidores MCP de terceros o ejecutar scripts generados, revisar permisos, sandboxing, límites de recursos y reproducibilidad. No instalar addons/MCP nuevos sin comparar con `mcp-for-blender` ya existente y sin coordinar; Legion comparte GPU con ComfyUI/Ollama y puede afectar al usuario u otros hilos.
- **VRAM:** 16 GB en Legion; comprobar requisitos de cada modelo, resolución/vistas de entrada, tiempo y pico de VRAM. No asumir que Hunyuan3D/TRELLIS/SF3D caben o son rápidos sin medirlo. Evitar lotes que dejen sin GPU a ComfyUI/Ollama.

## Proyectos, documentación y utilidades aportadas por el usuario

Pendientes de verificar disponibilidad, estado, licencia y requisitos por el agente investigador:

### Proyectos y documentación local/MCP

- **Modly (GitHub):** aplicación de escritorio open source para generar mallas 3D en local desde imágenes o prompts — <https://github.com/lightningpixel/modly>.
- **blender-mcp — Documentación de API (`API.md`):** referencia de herramientas MCP/Python para geometría, materiales PBR, rigging y renders — <https://github.com/sandraschi/blender-mcp/blob/main/docs/API.md>.
- **blender-mcp — Guía de uso (`USAGE.md`):** ejemplos de arranque (`stdio`/HTTP), construcción de escenas y procesamiento por lotes — <https://github.com/sandraschi/blender-mcp/blob/main/docs/USAGE.md>.
- **blender-mcp — PRD (`PRD.md`):** arquitectura, validación de scripts y enfoque de seguridad — <https://github.com/sandraschi/blender-mcp/blob/main/docs/PRD.md>.
- **GitHub Topic `image-to-3d`:** índice de repositorios y pipelines (TRELLIS.2, Hunyuan3D, SF3D, flujos con agentes) — <https://github.com/topics/image-to-3d>.

### Utilidades online y comparativas

- **Meshy (Image to 3D):** conversión web desde foto/boceto con PBR, auto-rigging, exportación multi-formato y soporte MCP — <https://www.meshy.ai/features/image-to-3d>.
- **SupaVoxel (comparativa):** diferencias entre Hunyuan3D, TRELLIS 2, Tripo y Meshy — <https://supavoxel.com/models>.
- **Hello 3D (comparativa 2026):** herramientas image-to-3D orientadas a juegos, assets y producción — <https://hello3d.ai/blog/best-ai-image-to-3d-tools>.
- **ImageTo3DApp (pruebas comparativas):** comparativa práctica sobre las mismas fotografías — <https://www.imageto3dapp.com/blog/ai-image-to-3d-models-compared>.

## Qué debe investigar y decidir el agente especializado

1. Verificar fuentes, licencias (pesos y código), requisitos de Python/CUDA/VRAM y si funcionan en la GPU RTX 5080 de Legion.
2. Comparar al menos dos alternativas locales (p. ej. Hunyuan3D, TRELLIS/TRELLIS 2 o SF3D; Modly si aporta orquestación) y medir tiempo, VRAM, calidad de malla, topología, UVs y PBR.
3. Decidir cuándo usar image-to-3D y cuándo modelado procedural en Blender: props/edificios modulares y máquinas rígidas probables candidatos procedurales; orgánicos/esculturas/personajes complejos candidatos a image-to-3D con limpieza posterior. La ruta image-to-3D no sustituye la regla de piezas separadas/pivotes en máquinas ni el rig KayKit en personajes.
4. Documentar comandos reproducibles, rutas de modelos (nunca versionar pesos grandes), manifiestos SHA-256, licencias y script de exportación/limpieza. Empezar por objetos sencillos y seguir el orden del briefing Blender antes de personajes.
5. Validar con captura visible + VLM local y comparar con el storyboard; medir que no se rompe el presupuesto de assets ni el pipeline Godot. No usar servicios comerciales en nube para el resultado del repo.
