---
name: blender-to-godot-glb
description: Use when creating or exporting 3D assets, map blockouts, collections, materials or GLB/GLTF files from Blender to Godot for Real Politics, especially through Blender MCP. Covers naming, scale, pivots, collections, materials, export validation and MCP safety.
---

# Blender to Godot GLB

## Cuándo usar esta skill

Úsala para pasar de bloqueo y modelado en Blender a assets importables en Godot: mapas/distritos en blockout, props, edificios, colecciones, materiales base y exportación `.glb`/`.gltf`. Es la receta del pipeline previsto con **Blender 5.3.1 + `mcp-for-blender` 2.7.0**; no sustituye el diseño de mecánicas ni el lore.

No la uses para generar arte final procedural sin validación visual ni para ejecutar scripts de Blender sin revisar antes el estado de la escena.

## Requisitos y estado del entorno

- Blender `5.3.1` en `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`.
- Addon de comunidad `mcp-for-blender` (`blender_mcp.py`) instalado en `%APPDATA%\Blender Foundation\Blender\5.3\scripts\addons\` y habilitado en preferencias de usuario.
- Servidor MCP local `uvx --from mcp-for-blender==2.7.0 mcp-for-blender`, socket en `localhost:9876`; configuración en `opencode.json`.
- Si Blender estaba abierto antes de instalar el addon o el servidor no responde, reiniciar Blender y activar el servidor desde el panel lateral `N` → **MCP for Blender** → **Start MCP Server**.
- No mezclar con el addon/servidor oficial de Blender Lab (otro puerto y otro protocolo) sin retirar antes el actual. Detalle en `dev/mcp.md`.

## Seguridad MCP antes de tocar la escena

`execute_blender_code` ejecuta Python arbitrario en Blender con los permisos del usuario. Antes de una operación destructiva o masiva:

1. Guardar el `.blend` y conservar una copia de seguridad.
2. Confirmar qué escena/colección está activa; no asumir que es el proyecto del juego.
3. Preferir operaciones pequeñas y verificables frente a scripts largos; inspeccionar primero con `get_scene_info`/`look`.
4. No borrar objetos ajenos al bloqueo sin autorización; no cerrar la ventana de Blender del usuario.
5. No usar generadores externos de activos ni telemetría de terceros sin decisión explícita.

## Convención propuesta para este proyecto

Aplicar salvo que el usuario indique otra:

- Unidades métricas, `scale_length = 1.0`, 1 unidad Blender = 1 metro. Aplicar escala y rotación antes de exportar (`Apply > All Transforms`).
- Blender trabaja con Z arriba; exportar glTF con `+Y Up` activado (valor por defecto de glTF 2.0) y verificar orientación en Godot.
- Pivote en la base y centro del objeto/suelo para props y edificios; para piezas modulares, pivote en el punto de encaje acordado.
- Colecciones con prefijo: `COL_Blockout`, `COL_Layout`, `COL_Modular`, `COL_SetDressing`, `COL_Collision`, `COL_Lights`, `COL_Reference`, `COL_Trash`. No exportar `COL_Blockout`, `COL_Trash` ni referencias temporales.
- Mallas: `GEO_<sector>_<elemento>_<variante>` o nombre claro y estable; un objeto por pieza reutilizable, sin nombres `Cube.001` en el export.
- Materiales: `MAT_<familia>_<acabado>` (por ejemplo `MAT_Hormigon_Base`, `MAT_Metal_Base`, `MAT_Asfalto_Base`). Reutilizar materiales; no crear duplicados por objeto.
- Materiales base: Principled BSDF con metallic/roughness compatibles con glTF (PBR metallic-roughness). Las texturas procedurales complejas de Blender no se exportan como nodos: hornear a textura o usar color/roughness simples si no hay bake.
- Presupuesto: priorizar mallas ligeras y un solo material por pieza siempre que sea posible; el objetivo es PC low-spec/Steam Deck con compatibilidad Android. No añadir LODs ni subdivisiones altas sin necesidad medida.

## Flujo de trabajo

1. **Definir alcance**: qué distrito/edificio/prop se bloquea, escala de referencia y colecciones de destino.
2. **Preparar escena**: colecciones de trabajo, referencia de escala y nombres antes de modelar.
3. **Blockout**: volúmenes simples, sin detalle; validar proporciones contra el mapa o el diseño del distrito.
4. **Limpieza**: eliminar geometría auxiliar, unir/revisar normales, aplicar transformaciones, comprobar pivotes y materiales base.
5. **Asignación**: materiales `MAT_` reutilizables; UVs básicas si va a haber textura; colisiones simples en `COL_Collision` si el asset las necesita.
6. **Exportar**: exportar solo los objetos/colecciones seleccionados a `.glb` (un archivo por prop/edificio o por kit modular acordado); si se necesitan texturas editables, usar `.gltf` + carpeta de texturas.
7. **Validar en Godot**: importar con el proyecto Godot abierto o `--headless --import`, revisar escala, orientación, pivote, jerarquía, nombres de mallas/materiales y ausencia de materiales rosa/errores de importación.
8. **Registrar**: anotar ruta de exportación, convención usada y cualquier limitación en la documentación o roadmap correspondiente.

## Pipeline 3D reproducible del mini-reto (2026-12-24)

- Decisión y comparativa de fuentes en `games/retro_rpg/docs/decisions/pipeline_3d_comfyui_blender_godot.md`; referencia de retargeting/import en `docs/references/godot_retargeting_3d_pipeline.md`.
- Comando único: `python scripts/tools/pipeline3d_regenerate.py` (CI/headless con `--background-blender`). Scripts: `scripts/tools/blender_pipeline3d_assets.py` y `scripts/tools/pipeline3d_regenerate.py`; smoke `scenes/scn_pipeline3d_smoke.tscn` + `scripts/pipeline3d_smoke.gd`.
- **Arquitectura/props**: Blender procedural; edificio modular con piezas `GEO_Modular_*` y un solo material/atlas generado por script; pivote del root en base (y=0). **Máquinas**: piezas rígidas separadas (`wheel_*`, `beacon`, `body`) con pivote en su eje, sin animaciones en Blender; animar por código en Godot.
- **Personajes**: base CC0 KayKit Adventurers procesada en Blender (limpieza, 1.75 m, pivote en pies, clips `idle`/`walk`/`talk`); import Godot con `BoneMap` (`assets/rigs/res_rig_kaykit_humanoid.tres`) + `SkeletonProfileHumanoid` en `_subresources` por `PATH:.../Rig/Skeleton3D`, `gltf/embedded_image_handling=2` para no dejar PNG sidecar. El import renombra a `GeneralSkeleton`; crear una `AnimationLibrary` compartida y añadirla a ambos `AnimationPlayer` (`shared/idle`, `shared/walk`, `shared/talk`).
- No esculpir anatomía con LLM; si se añade Image-to-3D local (Hunyuan3D/TripoSR/InstantMesh) pasará por la misma limpieza Blender + retargeting + VLM.

## Ajustes de exportación GLB/GLTF

Punto de partida; comprobar en Blender 5.3.1 antes de fijar valores exactos:

- Formato por defecto: **glTF Binary (`.glb`)**.
- `+Y Up` activado; no rotar manualmente el modelo para compensar ejes.
- Exportar selección (`Selection`) o colección filtrada, no toda la escena.
- Aplicar modificadores en la exportación final (o aplicar antes si el resultado debe ser estable en Godot).
- Incluir solo materiales/texturas necesarios; no incrustar texturas enormes si se puede usar `.gltf` con texturas externas versionables.
- Animaciones solo si el asset las necesita; nombrar clips de forma estable.
- Cámaras y luces de Blender fuera del GLB salvo que sean parte intencional del asset.
- Colisiones: si se usan proxies, exportarlos como mallas hijas con nombre `COL_` o gestionar la colisión en Godot; no mezclar proxies invisibles con mallas visibles.

## Validación en Godot y criterios de aceptación

- El archivo importa sin errores ni advertencias de materiales rotos.
- Escala esperada: 1 m = 1 unidad; un edificio de 10 m mide 10 unidades.
- Orientación: frente del edificio/prop coincide con la convención acordada en el mapa; sin rotaciones raras de 90°.
- Nombres: colecciones y objetos mantienen la convención y son localizables en la escena.
- Pivote: colocar el objeto en el suelo no lo hunde ni lo deja flotando.
- Materiales: PBR básico visible; sin texturas rosas; shaders compatibles con Godot Mobile/`gl_compatibility` si el asset va a web futura.
- Rendimiento: sin mallas ocultas de alta densidad; revisar número aproximado de triángulos y tamaño del `.glb`.
- Documentación: ruta del `.glb`, escena de origen y pasos de importación quedan enlazados.

## Selección de skills de terceros (referencia)

El pack `arjun988/blender-skills` (94 skills, MIT) es real y popular, pero no se instala completo para no inflar el contexto. Candidatos revisados para incorporar más adelante, de forma selectiva y tras probar con nuestro `mcp-for-blender`: `godot-export`, `export-pipeline`, `materials`, `asset-optimization` (y `lod-pipeline`/`scene-assembly` si el mapa lo necesita). Todos dependen de ejecutar Python en Blender vía MCP y presuponen que el addon/servidor esté activo; revisar su contenido antes de copiarlos a `.opencode/skills/`.

## Lista de comprobación

- [ ] ¿Se guardó el `.blend` antes de la operación MCP?
- [ ] ¿La escena y colección de destino son correctas?
- [ ] ¿Unidades, escala, pivote y orientación están verificados?
- [ ] ¿Se exportan solo colecciones/objetos destinados a Godot?
- [ ] ¿Materiales PBR simples y nombres `MAT_` reutilizables?
- [ ] ¿El `.glb`/`.gltf` importa en Godot sin errores y la escala es correcta?
- [ ] ¿Se registró la ruta y la convención usada?
