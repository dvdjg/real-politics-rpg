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

## Recomendaciones de Gemini aportadas por el usuario (2026-12-26)

Nota: estas recomendaciones son una hipótesis de trabajo para el agente especializado, no especificaciones verificadas. El hardware indicado es RTX 5080 Laptop 16 GB VRAM, Ryzen 9 9955X3D y 64 GB RAM (la GPU ya estaba verificada; CPU/RAM deben confirmarse en Legion). El texto original de Gemini asume un motor genérico; la adaptación a nuestro caso es **Godot** y estilo **low-poly estilizado con iluminación realista**, no Unreal/Unity.

### Enfoque: cadena de herramientas, no un único modelo

Para juegos, encadenar **IA generativa (malla + PBR) → optimización geométrica (retopología + LODs) → rigging/animación → mecanismos/lógica**, todo orquestado desde **Blender + MCP**. No pedir a un solo modelo image-to-3D que entregue un asset game-ready completo.

| Fase | Herramientas/modelos locales recomendados | Rol en el juego |
|---|---|---|
| **Image-to-3D + PBR** | TRELLIS / TRELLIS 2, Hunyuan3D-2, SF3D | Generar high-poly o malla base y texturas PBR (albedo, roughness, metallic, normal). |
| **Optimización y retopología** | Blender (Decimate / Quadriflow / Remesh), Instant Meshes, MeshLab, UV automático (xatlas / Blender Smart UV) | Bajar de cientos de miles de triángulos a un presupuesto low-poly apto para tiempo real, baking de normales high→low y generación de LODs. |
| **Rigging y animación** | UniRig / RigAnything (pesos abiertos recientes), Blender Rigify automatizado por Python/MCP; Mixamo solo referencia (ver adaptación) | Detección de articulaciones, skinning y retargeting de animaciones. |
| **Mecanismos y piezas móviles** | Blender Python (`bpy`) + MCP, no image-to-3D puro | Separar sub-mallas, pivotes exactos, constraints, engranajes, puertas, pistones, torretas y shape keys. |

### Punto crítico para juegos: optimización y mecanismos

- Los modelos image-to-3D suelen producir **una sola malla orgánica fusionada**: no distinguen el marco de una puerta de la bisagra ni saben qué vértices deben deformarse en un codo.
- **Separación por piezas:** generar piezas por separado (base, tapa, cierre) o usar Blender MCP para separar islas, aplicar cortes booleanos y asignar el **origen/pivote** en el eje de giro exacto.
- **Mecanismos:** la cinemática (bielas, bisagras, palancas, torretas) puede apoyarse en scripts `bpy`/MCP con empties o huesos en ejes de giro, `Track To`, `Limit Rotation`, `Copy Rotation`, `IK` y drivers Python (p. ej. engranaje de 12 dientes que gira `X` y uno de 24 que gira `-X/2`). En nuestro proyecto la animación rígida definitiva corre por código GDScript en Godot; constraints/drivers de Blender sirven para autoría, validación y previsualización, no como dependencia de runtime.
- **Pipeline de optimización game-ready automatizable en Blender MCP:**
  1. Importar malla cruda `.glb`.
  2. Escalar a metros reales y respetar la convención de ejes de Godot/glTF (1 m = 1 unidad; Z-up en Blender, +Y Up en glTF).
  3. Conservar copia high-poly para bake y crear low-poly con retopología/Decimate preservando silueta.
  4. Crear UVs sin solapamiento y hornear **Normal Map** y **Ambient Occlusion** de high a low.
  5. Generar `LOD0`, `LOD1`, `LOD2` y malla de colisión simple (en Godot, sufijos `-col`/`-colonly`; `UCX_` es de Unreal, no aplica).
  6. Exportar `.glb` limpio (FBX solo si una herramienta intermedia lo exige; el asset de Godot debe ser GLB).

### Flujo con OpenCode/agente + Blender MCP

1. **Inferencia en Legion:** levantar un servidor local ligero (ComfyUI con nodos Hunyuan3D/TRELLIS, o Modly) escuchando en `localhost`/LAN privada de Legion. No exponer fuera de la LAN. La generación puede tardar de segundos a un par de minutos según resolución y pasos de textura; medirlo.
2. **Orquestación en Blender MCP:** el agente invoca la generación, importa la malla, ejecuta optimización/bake y aplica las reglas del proyecto (límite de triángulos, resolución de texturas, nomenclatura de huesos/colisiones, convención de ejes).
3. **Control iterativo:** capturas de viewport (alambre/wireframe, UVs, normales y poses extremas del rig) para detectar clipping/artefactos antes de exportar al motor.
4. **VRAM:** con 16 GB se pueden tener Blender, Godot y el backend 3D a la vez, pero vigilar que el servidor 3D descargue la VRAM al terminar si se va a probar el juego justo después; no dejar procesos GPU colgados ni bloquear ComfyUI/Ollama.

### Enlaces añadidos por Gemini (verificar antes de usar)

- ComfyUI (orquestación local de TRELLIS/Hunyuan3D/texturizado) — <https://github.com/comfyanonymous/ComfyUI>.
- Hunyuan3D-2 (Tencent, pesos abiertos + texturizado) — <https://github.com/Tencent/Hunyuan3D-2>.
- TRELLIS (Microsoft, generación 3D estructurada) — <https://github.com/microsoft/TRELLIS>.
- Modly (escritorio open source local image-to-3D) — <https://github.com/lightningpixel/modly>.
- Blender MCP (API y automatización de escenas/materiales/rigging) — <https://github.com/sandraschi/blender-mcp/blob/main/docs/API.md>.
- Instant Meshes (retopología open source rápida) — <https://github.com/wjakob/instant-meshes>.

### Adaptación a nuestras reglas

- **Motor:** Godot 4.8. Nada de `UCX_` (Unreal) ni FBX como formato de entrega; exportar GLB.
- **Personajes:** mantener rig humanoid KayKit + retargeting y librería compartida; **Mixamo está descartado** por licencia/offline. Evaluar UniRig/RigAnything/Rigify solo si respetan la nomenclatura KayKit o se remapean a ella.
- **Máquinas:** piezas separadas y pivotes correctos; sin armature/keyframes para máquinas; la animación se hace por código en Godot. El modelo image-to-3D puede aportar formas, pero las piezas y ejes se corrigen en Blender.
- **Presupuesto:** el agente debe proponer y medir presupuestos de triángulos, texturas y LODs antes de fijarlos; no asumir que la salida del modelo cabe en el juego.
- **Calidad:** captura visible + VLM local y comparación con el storyboard; wireframe/UVs/normales y poses extremas antes de exportar.

## Respuesta de Gemini sobre el proyecto (aportada por el usuario, 2026-12-26)

Contexto respondido: **Godot 4**, estética **mid-poly caricaturizada**, escenarios europeos contemporáneos, objetivos **Android + Steam Deck**. Recomendación: separar el pipeline en dos capas:
1. **Optimización de malla + texturas** (fuera del motor o en lote): remeshing/atlas/compresión.
2. **Restricciones físicas y mecanismos:** no delegarlas a la IA generativa ni esperar que image-to-3D las “adivine”; guardarlas en escenas/plantillas canónicas de Godot (`.tscn`/`.tres`) o mediante metadatos/extensiones en el intercambio desde Blender.

### 1. Optimización de modelos y texturas para Android + Steam Deck

- En Android (GPU Adreno/Mali con ancho de banda más estricto) y Steam Deck (APU compartida), el cuello de botella suele ser **draw calls + memoria de texturas**, no solo el conteo de triángulos.
- **Geometría y atlas (lote/CLI):**
  - **glTF-Transform**: automatizar dedup, prune, weld, compresión de mallas (Draco/Meshopt según soporte) y normalización de `.glb` antes de Godot.
  - **InstaLOD Pipeline** (comercial/estudio): remeshing por lotes, bake de normales/AO y fusión de materiales/atlas para bajar draw calls en pueblos/fábricas. Solo evaluar; no asumir licencia disponible.
  - **Blender + scripts (`bpy`) / MCP:** mid-poly de personajes y edificios, quads limpios en zonas de deformación, UV packing compartido por familia de edificios (p. ej. fachadas europeas) y bake de mapas.
- **Texturas en Godot 4:**
  - En importación de `.glb`/`.gltf`, activar **Extract Textures** para controlar compresión y resolución por recurso en lugar de dejarlas embebidas ciegamente.
  - Usar compresión GPU adecuada por plataforma (**ETC2/ASTC** en Android; **S3TC/BPTC** en escritorio/Steam Deck) y **mipmaps** activos.
  - Con `.ktx2`/Basis Universal en flujos externos, revisar el comportamiento real de nuestra versión de Godot 4 al importar/cargar contenedores KTX2 (en algunas versiones el soporte de carga directa/edición de parámetros es limitado o se convierte a imagen).

### 2. Dónde guardar las restricciones físicas de los mecanismos

- **No confiar en el `.glb` como almacén final de cinemática/motores:** el estándar base de glTF no cubre de forma universal todos los motores, límites blandos o drives de cada física.
- **Colisiones sí pueden viajar desde Blender:** sufijos de importación de Godot (`-col`, `-convcol`, `-convcolonly`) o extensiones como **OMI Physics** para cuerpos/formas básicas. Los **joints** (límites angulares, motores, rigidez, amortiguación) conviene fijarlos y probarlos en Godot.
- **Formato canónico recomendado (Prefab/Variant Scene):**
  1. Importar la malla limpia (`machine_base.glb`) como escena heredada o subescena.
  2. Crear una escena de juego (`MachineGrinder.tscn`) con `RigidBody3D`/`AnimatableBody3D`, `CollisionShape3D` y nodos `Joint3D` (`HingeJoint3D`, `SliderJoint3D`, `Generic6DOFJoint3D`).
  3. Guardar parámetros calibrados (límites, masas, damping, motor velocity) en un **`Resource` (`.tres`)** reutilizable (p. ej. `res://mechanics/presets/hinge_heavy_door.tres`). Re-exportar el `.glb` tras optimizar texturas no debe perder las restricciones.
- **Nota sobre Jolt Physics:** si se usa Jolt en Godot, no todos los parámetros heredados de `Joint3D` se comportan igual que en Godot Physics; ciertos límites blandos o resortes pueden requerir revisar su equivalencia en `Generic6DOFJoint3D` o ajustar el solver. Nuestra configuración actual de física debe verificarse antes de asumirlo.

### 3. Estrategia para pueblos, fábricas y comercios

- **Kits modulares por tipología:** agrupar fachadas, carpinterías, mobiliario urbano y señalética en atlases compartidos por distrito (p. ej. `EuroTown_Facade_Atlas`, `Factory_Props_Atlas`) en vez de un set PBR único por edificio.
- **Separación estética vs. mecánica:**
  - Decorado/fachadas: malla fusionada + LODs + occlusion culling.
  - Máquinas interactivas: piezas separadas con pivotes en el eje real + `Joint3D` + `.tres` de restricciones.
- **Personajes caricaturizados:** esqueleto limpio, `BoneMap` consistente para reutilizar animaciones y LOD de malla/textura sin tocar el rig base.

### Adaptación y estado en el proyecto

- La referencia a **mid-poly caricaturizado** es la respuesta del usuario a la pregunta de Gemini y queda registrada aquí. La decisión visual canónica actual (`direccion_visual_perspectiva.md` y `AGENTS.md`) habla de low-poly estilizado; no se modifica el canon sin decisión expresa.
- Nuestra regla actual para máquinas rígidas es piezas separadas/pivotes y animación por código GDScript. La propuesta de `Joint3D` + `.tres` + escenas prefab se añade como línea a evaluar para mecanismos con física real; si se adopta, las restricciones viven en escenas/recursos de Godot, nunca solo en el GLB.
- Todo está pendiente de validar en Godot 4.8/Android/Steam Deck reales: extracción y compresión de texturas, KTX2, draw calls/memoria, `glTF-Transform`, y comportamiento de joints/Jolt.

## Comprobación inicial en Legion y en el PC local (2026-12-26)

- ComfyUI de Legion responde en `http://legion:8000`: versión **0.42.0**, GPU NVIDIA GeForce RTX 5080 Laptop con 16 GB VRAM, cola vacía.
- `/object_info` ya expone nodos nativos de 3D: `Trellis2Conditioning`, `Trellis2ShapeStage`, `Trellis2TextureStage`, `EmptyTrellis2LatentStructure`, `VaeDecodeShapeTrellis`, `VaeDecodeStructureTrellis2`, `Hunyuan3Dv2Conditioning`, `EmptyLatentHunyuan3Dv2`, `VAEDecodeHunyuan3D`, `VoxelToMesh`, `Save3DAdvanced`, `MeshToFile3D`, `DecimateMesh`, `RemeshMesh`, `UnwrapMesh`, `PaintMesh`, `BakeTextureFromVoxel`, `ApplyTextureToMesh`, `GetMeshInfo`, `RenderMesh`, `MeshSmoothNormals`.
- `/models` muestra las categorías estándar y los modelos actuales de imagen/vídeo; en la primera comprobación no aparecían pesos de TRELLIS.2, Hunyuan3D ni TripoSR. **Actualización (misma fecha):** Legion instaló los 5 pesos de la rama TRELLIS.2 y completó la prueba real; ver “Resultado real de la prueba TRELLIS.2” más abajo.
- En el PC de desarrollo se instaló `@gltf-transform/cli` 4.5.1 (global, npm) y se validó con `gltf-transform validate` el GLB existente `msh_prop_official_car_lod00.glb` sin errores, avisos ni hints.

### Datos externos a verificar (no reproducidos aún en Legion)

- Documentación de ComfyUI: TRELLIS.2 nativo con plantilla `Pixal3D & TRELLIS.2: Image to Model` y pesos int8 de Comfy-Org (`https://docs.comfy.org/tutorials/3d/trellis2`); Hunyuan3D 2.0/2.1 nativo para forma sin textura (`https://docs.comfy.org/tutorials/3d/hunyuan3D-2`).
- Un benchmark de terceros con RTX 5080 de 16 GB en Windows reporta: TRELLIS.2 nativo ~11–15 GB de pico y ~3,5–4,5 min por imagen con ~700k caras y textura PBR (la textura de personajes anime puede salir oscura/colapsada); Hunyuan3D 2.1 solo forma ~9,7 GB y ~33–36 s, sin color; TripoSR ~5 GB y ~2 s con colores de vértice. Fuentes: `https://vram16.ullu-egg.com/en/feature/local-3d-16gb-2026-12` y `https://blog.comfy.org/p/trellis2-and-pixal3d-are-now-native`. Son cifras de terceros, no una medición propia.
- Licencias: TRELLIS.2 se cita como MIT; Hunyuan3D 2.0/2.1 tiene licencia comunitaria con restricciones regionales (UE/Reino Unido/Corea del Sur) y umbrales de servicio que deben revisarse antes de usarlo en el juego; TripoSR se cita como MIT. No asumir licencias sin leer los archivos oficiales de cada modelo/peso.
- Modly: app de escritorio open source (MIT) para Windows con modelos instalables por extensiones; puede ser alternativa si el flujo nativo de ComfyUI resulta frágil, pero requiere revisar licencias de cada extensión y pesos.

### Orden propuesto para la prueba en Legion

1. Actualizar/comprobar plantillas de ComfyUI 0.42.0 y localizar la plantilla nativa de TRELLIS.2.
2. Descargar solo los pesos int8 necesarios de TRELLIS.2 en las carpetas que indique la plantilla; registrar URL, tamaño, SHA-256 y licencia.
3. Probar con una imagen de un prop sencillo (fondo plano, 1024 px) y exportar GLB + preview; medir tiempo, pico de VRAM y calidad.
4. Si falla o consume demasiado, probar Hunyuan3D 2.1 (solo forma) o TripoSR como alternativas; no instalar servicios comerciales en nube.
5. Entregar GLB, preview, log y manifiesto para limpieza/optimización en Blender y QA local.

## Resultado real de la prueba TRELLIS.2 (2026-12-26)

Legion ejecutó la prueba con la plantilla nativa `3d_pixal3d_trellis2_image_to_model` (rama TRELLIS.2, `Boolean (Switch to Trellis2)=true`), ComfyUI 0.42.0, sin nodos personalizados ni cambios de Python/torch. Entregables en `\\LEGION\Legion-IA\image_to_3d_smoke\` (`report.md`, `workflow_api.json`, `input_crate.png`, `output_trellis2_crate.glb`, `preview.png`, `preview_back.png`, mapas PBR, `comfyui_log.txt`).

- **Pesos instalados (5, 8,34 GiB, MIT verificado):** `diffusion_models/trellis_2_int8_convrot.safetensors`, `vae/trellis_2_shape_vae_bf16.safetensors`, `vae/trellis_2_texture_vae_bf16.safetensors`, `clip_vision/dino_v3_L_naf_fp32.safetensors`, `background_removal/birefnet.safetensors`. No se instalaron Pixal3D UNet/MoGe (rama inactiva). No hace falta instalar nada más para repetir la ruta TRELLIS.2.
- **Entrada:** imagen FLUX.2 Klein 1024×1024 (`input_crate.png`, seed 20261226, prompt de una caja de mercado de madera aislada sobre gris); `pad_factor=1.1` de la plantilla (el tooltip de TRELLIS.2 recomienda 1.0: probar en la siguiente iteración).
- **Resultado crudo:** GLB válido; **463.398 vértices / 699.414 triángulos**, 1 material, 3 texturas PBR embebidas (Base Color 4096², ORM 4096², Normal 2048²), **51.244.736 B (48,87 MiB)**, SHA-256 `199583679b80d3c6e62c244ec5cb9f1d4b87c6ceb6d8a0b97de6d678b7f55804`. Forma fiel a la caja abierta con tablas/postes; aristas algo suavizadas y clavos pintados en textura; VLM local 8/10.
- **Tiempo y VRAM:** **952,2 s (15 min 52 s)** con los parámetros por defecto de la plantilla; pico **14.716 MiB** de 16.303 MiB (~14,4 GiB sobre línea base). Desglose aproximado: estructura ~4 s, forma 20 pasos ~16 s, upsample a 1536 ~9 min, textura ~4 min 45 s, postproceso/UV/bake ~1 min 15 s.
- **Hallazgo importante:** con el perfil por defecto (upsample 1536, remesh 768, decimate objetivo 700k, UV/bake 4096) el proceso tarda ~16 min y roza el límite de VRAM; el benchmark externo de 3,5–4,5 min no se cumple con este perfil. Hay que crear un perfil rápido (p. ej. upsample 1024, remesh 512, decimate 150–300k, texturas 2048) y comparar tiempo/VRAM/calidad antes de usarlo en lotes. El servidor queda estable y con cola vacía; Ollama debe descargarse (`keep_alive=0` + `/free`) antes de estos runs porque su VLM ocupa VRAM.
- **Optimización local aplicada:** copia cruda en `builds/downloads/image_to_3d/crate_trellis2_raw.glb` (ignorada por Git): `gltf-transform resize --width 1024 --height 1024` → `weld` → `simplify --ratio 0.02 --error 0.005` → `prune`; después Blender 5.3 con `scripts/tools/image_to_3d_cleanup.py` unió/escaló a **0,62 m de ancho**, colocó la base/pivote en `(0,0,0)`, renombró a `GEO_Prop_CrateTrellis2` / `MAT_Prop_Crate_Trellis2` y exportó `games/retro_rpg/godot-projects/real-politics/assets/models/msh_prop_crate_trellis2_lod00.glb`. Resultado: **24.571 triángulos, 35.161 vértices, 1 material, 3 texturas 1024², 4.590.828 B (~4,38 MiB, -90,9%), SHA-256 `1534690d75f950002b3b349002412f5ff96a67b73ad20ca3bfc5abfa7a348b57`**, `gltf-transform validate` sin errores/avisos/hints. Manifiesto en `games/retro_rpg/assets_src/pipeline3d/image_to_3d_manifest.json`.
- **Límites de la optimización:** el GLB final no lleva TANGENT (Blender exportó dos tangentes no unitarias al intentar generarlas; se descartaron para mantener validación limpia). Verificar en Godot que el normal map se ve bien y que el importador genera tangentes, o corregir la malla antes de dar por bueno el PBR completo. No se ha probado aún importación/render en Godot, ni draw calls, ni se ha comparado con la caja procedural (`msh_prop_crate_lod00.glb`, 2.268 tris, 3 materiales).
- **Revisión visual local del optimizado:** el VLM reconoce forma, tablas, postes y clavos, sin agujeros; critica color oscuro/iluminación y pérdida de detalle de textura respecto a la referencia, en parte por el render Workbench con textura base a 1024. Sirve como prop de prueba, pendiente pulir en Godot.
- **Importación Godot:** `Godot_v4.8 --headless --import` terminó sin errores con el GLB final; su `.glb.import` quedó con `gltf/embedded_image_handling=2` y `meshes/ensure_tangents=true` (Godot generará tangentes al importar; no se generaron PNG extraídos que rompan la convención de nombres). Falta cargarlo/renderizarlo en una escena y comparar draw calls con la caja procedural.

## Perfil rápido y tooling reproducible (2026-12-26)

- **Workflow versionado:** `docs/references/legion_ia/trellis2_image_to_3d_workflow.json` (48 nodos nativos del smoke, sin rutas personales). Lo consume el nuevo `scripts/tools/legion_image_to_3d.py`, que sube la imagen por `/upload/image`, aplica el perfil (`full` o `fast`), ajusta `LoadImage`, `Save3DAdvanced.filename_prefix`, ejecuta `/prompt`, espera `/history/{id}`, descarga el GLB por `/view` y guarda workflow ejecutado + `_run.json` con SHA-256 y tiempos. Soporta `--dry-run` y overrides por parámetro; no usa nube.
- **Perfil `fast` ejecutado** (misma imagen `input_crate.png`, mismos seeds): upsample **1024**, remesh **512**/smooth 10, decimate **200.000**, textura **2048**, normal **1024**, AO **512**, `pad_factor=1.0`.
  - Tiempo total: **302,8 s (5 min 03 s)** frente a 952,2 s del `full` → **-68,2%**.
  - Crudo: **199.978 triángulos / 118.856 vértices**, 3 texturas (2048² base/ORM, 1024² normal), **14.333.776 B (13,67 MiB)** frente a 48,87 MiB del `full` → **-72,0%**; GLB válido y con TANGENT incluidos. SHA-256 `9648ffa46d4db251e68c17172626292684f1101f0d5be6b046a58537f1343707`.
  - VRAM pico: **no medida** en esta corrida (el runner no muestrea `/system_stats` durante la espera; sí registra VRAM libre al terminar: 13.357 MiB). El perfil es más ligero que el `full` (14,7 GB pico), pero hay que medirlo antes de asumir margen.
- **Optimización local del `fast`:** `resize 1024` → `weld` → `simplify --ratio 0.123 --error 0.005` → `prune` → `image_to_3d_cleanup.py` (0,62 m de ancho, base en `(0,0,0)`, `GEO_Prop_CrateTrellis2Fast`). Resultado: `msh_prop_crate_trellis2_fast_lod00.glb`, **24.596 triángulos / 23.010 vértices**, 3 texturas 1024², **4.015.404 B (3,83 MiB)**, SHA-256 `2487f22a7e4d4636a57c27f3f2b28b17a106f79fb346621fa9a3d95c45f240b0`; `gltf-transform validate` limpio; `Godot --headless --import` sin errores tras fijar `embedded_image_handling=2` (sin PNG extraídos). Manifiesto actualizado en `assets_src/pipeline3d/image_to_3d_manifest.json` con ambas corridas.
- **Comparativa visual:** VLM local sobre los renders Workbench (textura base 1024) del `full` y del `fast` ya optimizados: “sin diferencias reales de forma, proporción, textura o defectos”. Es una comparación limitada (Workbench, sin PBR completo ni escena Godot); el `fast` es candidato razonable para props, pendiente de comparar normal map/roughness en Godot y de medir draw calls.
- **Resumen realista:** los 3,5–4,5 min del benchmark externo no se cumplieron con el perfil por defecto (15 min 52 s); con el perfil `fast` medido aquí se obtienen ~5 min y ~14 MB crudos para una caja. Sigue siendo un proceso lento para lotes grandes; usar `fast`, procesar por lotes pequeños y no depender de image-to-3D para todo (procedural para props simples sigue siendo más barato).

## Lote de 3 props variados y comparativa Godot (2026-12-26)

Se generaron 3 imágenes de referencia con FLUX.2 Klein (fondo gris, objeto único) y se pasaron por `legion_image_to_3d.py --profile fast`; después se optimizaron con `gltf-transform` (`resize 1024`, `weld`, `simplify --ratio 0.10 --error 0.005`, `prune`) + `image_to_3d_cleanup.py` (ancho real, base en `(0,0,0)`, nombres `GEO_*`/`MAT_*`). En los tres casos el crudo salió con ~200k triángulos y TANGENT; el optimizado final queda en ~20k triángulos y 1024².

| Prop | Tiempo | Crudo | Optimizado final | Dimensiones (ancho × fondo × alto) |
|---|---:|---|---|---|
| Taza cerámica crema/azul | 380,9 s | 199.964 tris, 11,36 MiB | 19.995 tris, 19.489 vértices, 2,20 MiB, `msh_prop_mug_trellis2_fast_lod00.glb` | 0,12 × 0,088 × 0,103 m |
| Farol metálico | 94,3 s | 199.962 tris, 12,21 MiB | 19.995 tris, 19.772 vértices, 2,95 MiB, `msh_prop_lantern_trellis2_fast_lod00.glb` | 0,24 × 0,273 × 0,554 m |
| Taburete de madera | 224,5 s | 199.968 tris, 14,35 MiB | 19.996 tris, 20.688 vértices, 3,97 MiB, `msh_prop_stool_trellis2_fast_lod00.glb` | 0,42 × 0,460 × 0,548 m |

- **Tiempos:** 699,7 s para los 3 props (media 233,2 s; rango 94–381 s). Con la caja `fast` (302,8 s) son 4 objetos en 1.002,5 s (~16 min 42 s, media 251 s). La varianza es alta (posible calentamiento/caché, carga de modelo y complejidad); no prometer 94 s por objeto. **Pico de VRAM no medido** en estas corridas; VRAM libre tras terminar: 13.355 MiB en farol/taburete y solo 2.257 MiB tras la taza (revisar si queda memoria retenida o coincidió con otro proceso).
- **Calidad y límites reales:** forma y proporciones buenas en los tres; la taza conserva asa y banda azul, el taburete conserva patas/travesaños, el farol conserva estructura y asa. El farol pierde la luz interior cálida y el vidrio real: en Godot se ve translúcido simple/rosado, no emisivo. Los VLM locales sobre Workbench fueron muy severos con color/iluminación (en gran parte por Workbench, no por el GLB); en Godot PBR la cerámica y la madera se ven correctas. Los `.glb.import` se dejaron con `gltf/embedded_image_handling=2` para evitar PNG extraídos con nombres fuera de convención.
- **Comparativa Godot PBR y draw calls:** nueva escena reutilizable `scenes/scn_asset_compare.tscn` + `scripts/dev/asset_compare.gd`. Ejecutada en ventana visible con `--path games/retro_rpg/godot-projects/real-politics --scene res://scenes/scn_asset_compare.tscn` (D3D12 12_0, Forward Mobile, `AMD Radeon(TM) Graphics`). Carga 6 props (3 cajas, taza, farol, taburete), mide triángulos/surfaces/materiales y draw calls incrementales por prop, y guarda captura e informe (`builds/reviews/asset_compare.png` y `.json`, ignorados por Git).
  - Resultado: **cada prop = 1 draw call incremental**; 6 props = **6 draw calls incrementales** (+1 base de la escena). Caja procedural: 2.268 tris, 4.536 vértices, 3 materiales/surfaces, 1 draw call. Caja TRELLIS.2 `full`: 24.571 tris, 35.387 vértices, 1 material, 1 draw call. Caja `fast`: 24.596 tris, 23.111 vértices, 1 material, 1 draw call. Taza: 19.995 tris / 19.489 vértices, 1 material, 1 draw call. Farol: 19.995 / 19.772, 1 material, 1 draw call. Taburete: 19.996 / 20.688, 1 material, 1 draw call.
  - La captura PBR en Godot se revisó con VLM local: todos los objetos visibles y distinguibles, PBR de madera/cerámica correcto, vidrio del farol translúcido simple; defectos menores en uniones y la taza se ve pequeña porque mide 0,12 m de verdad.
- **Conclusión de coste/calidad:** para una caja, el procedural (2.268 tris, 1 draw call, 3 materiales) es mucho más barato que TRELLIS.2 (~20–25k tris, 1 material/draw call) y no exige GPU de 16 GB; image-to-3D aporta valor en props con forma difícil (taza, farol, taburete) siempre que se acepte ~2–6 min por objeto, limpieza local y limitaciones de materiales transparentes/emisivos. No usar image-to-3D en masa para props simples.
- **Pendiente:** medir pico de VRAM en `fast` (añadir muestreo al runner o leer log), probar un edificio/escultura con el mismo perfil, generar LOD1/LOD2 y compresión de texturas para Android/Steam Deck, e integrar la escena comparativa o un smoke de assets en `run_tests` si se decide mantenerla.

## Revisión PBR individual y VLM pareado (2026-12-26)

Para comparar cada modelo con su referencia original se añadió `scripts/dev/asset_review.gd` + `scenes/scn_asset_review.tscn`: renderiza cada GLB solo, en Godot 4.8 Forward Mobile (D3D12, iluminación de estudio, encuadre 3/4 automático, 1024×1024, PBR real) y guarda `builds/reviews/pbr_individual/pbr_<id>.png` + `asset_review_report.json`. Después se lanzó `vlm_review.py --preset storyboard_compare` con cada referencia original y su render PBR (`builds/reviews/vlm_pbr_*.txt`).

| Modelo | Fidelidad observada en la captura PBR | Defectos reales / límites | Observaciones del VLM pareado |
|---|---|---|---|
| `crate_trellis2_full` | Alta: caja abierta, tablas, postes, textura de madera y clavos; buena iluminación | Aristas suavizadas por la decimación; clavos pintados, no geometría; ligeras irregularidades en uniones | Afirmó “falta de textura en esquinas” y “agujeros”; **no se corroboran** en la captura (hay madera y no se ven agujeros claros): falsos positivos |
| `crate_trellis2_fast` | Alta, muy parecida a `full` | Igual que `full`, ligeramente más suavizada | Afirmó falta de textura interior y agujeros; **no corroborado**; coincide en detalle de tornillos pintados |
| `mug_trellis2_fast` | Muy alta: cuerpo, asa, banda azul y crema; proporciones correctas | Unión asa-cuerpo algo suavizada; leve ruido en la banda azul; aceptable | “Muy fiel en forma y proporciones”; señala detalle del asa y ruido PBR leve (razonable) |
| `lantern_trellis2_fast` | Buena silueta: base, tapa, rejilla, asas; PBR metálico correcto | **Defecto real:** el vidrio es opaco/rosado, sin bombilla ni luz interior cálida; transparencia/emisión perdidas; base algo robusta | El VLM dijo que había luz interior como en la referencia; **falso positivo claro** (la captura no muestra bombilla ni luz) |
| `stool_trellis2_fast` | Muy alta: asiento, cuatro patas, travesaños, madera clara con veta | Patas ligeramente más finas; junta del asiento menos marcada; aceptable | Afirmó travesaños mal alineados y textura inconsistente; no se corrobora claramente; sí detecta diferencias menores de proporción/veta |

- **Conclusión:** los tres modelos opacos (caja, taza, taburete) son visualmente buenos para props mid-poly; el farol solo vale como prop apagado hasta resolver el material translúcido/emisivo o modelar bombilla y cristal aparte. La comparación VLM pareada es útil para generar hipótesis, pero **no es autoridad final**: en esta pasada produjo falsos positivos (textura inexistente, agujeros, luz interior en el farol) que se descartaron al contrastar con la captura PBR y el modelo. No hay métrica cuantitativa de similitud; la evaluación es cualitativa.

## Ajustes de QA tras el feedback VLM y decisión de parada (2026-12-26)

- **Cambios aplicados a scripts/QA:**
  - `scripts/tools/normalize_godot_glb_imports.py`: fuerza `gltf/embedded_image_handling=2` en los `.glb.import` que tienen el campo y borra sidecars `*_Image_*.png`/`.import`; evita que Godot extraiga texturas con nombres fuera de la convención de assets al importar GLBs con PBR embebido. Uso tras `Godot --import`.
  - `scripts/tools/legion_image_to_3d.py`: `wait_for_job` muestrea `/system_stats` cada 15 s durante la espera y añade `peak_vram_used_mib_sampled`/`vram_sampling` a `_run.json`; queda **pendiente de validar en una corrida nueva** (no se ha ejecutado aún con este cambio).
  - `scripts/dev/asset_review.gd` + `scn_asset_review.tscn`: render PBR individual reproducible para QA visual; capturas e informes ignorados en `builds/reviews/`.
- **Sin cambios de parámetros TRELLIS.2:** no se encontró que subir resolución/pasos o bajar decimación arregle los defectos reales restantes. Las quejas de “sin textura”, “agujeros” o “luz interior” eran falsos positivos del VLM; los defectos reales (clavos pintados en la caja, unión del asa algo suave, vidrio sin transparencia/emisión en el farol) son límites del formato de malla/material única de image-to-3D o requieren postproceso manual/partes separadas. Seguir subiendo tiempo de GPU o texeles no mejora de forma fiable la calidad de juego.
- **Decisión de parada para props simples:** se considera calidad suficiente para caja, taza y taburete (~20–25k tris, 1024², 1 material/draw call) con la salvedad de estilo low/mid-poly; no merece la pena más iteración VLM sobre ellos. El farol queda como caso conocido a resolver con material translúcido/emisivo o modelado procedural por partes. Para props con transparencia, emisión, mecanismos o control fuerte de piezas, usar **procedural en Blender**; para formas orgánicas/difíciles, image-to-3D con limpieza. El siguiente esfuerzo va al roadmap procedural (fase 2 complejos, luego edificios/esculturas/máquinas/personajes).
