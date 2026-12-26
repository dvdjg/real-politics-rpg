# Sistema de modelado Blender: estado e investigación

Fecha: 2026-12-26. Estado: **fase 0 (investigación) y primera versión de fase 1 (props sencillos)**; fases 2–6 pendientes.

## Decisiones provisionales

- Dos rutas complementarias: **procedural/paramétrico en Blender** (`bpy`, Geometry Nodes si aporta) para props, edificios modulares, esculturas y máquinas con control exacto de piezas/pivotes; **image-to-3D local en la GPU de Legion** para formas complejas, siempre con limpieza y optimización en Blender.
- La ruta local de image-to-3D se investiga con **ComfyUI nativo** (Legion ya ejecuta ComfyUI 0.42.0 con nodos `Trellis2*`, `Hunyuan3Dv2*`, `Save3DAdvanced`, `DecimateMesh`, `UnwrapMesh`, etc.). Primera candidata: **TRELLIS.2** con plantilla nativa y pesos int8; alternativa rápida sin color: **Hunyuan3D 2.1** (revisar su licencia restrictiva en la UE); **TripoSR** (MIT, rápido, colores de vértice) y **Modly** como alternativas. Los pesos aún no están instalados en Legion.
- La investigación web y las cifras de terceros están en `docs/references/image_to_3d_local_legion.md`; deben reproducirse en Legion antes de fijar el pipeline.
- Reglas de entrega: 1 m = 1 unidad, Z-up en Blender, origen/pivote en la base, nombres `GEO_*`/`MAT_*`, GLB, manifiesto con SHA-256, licencia y referencia de storyboard; nada de nube para generar assets del repo.

## Fase 1 implementada: props sencillos

- Script: `scripts/tools/blender_modeling_system.py` (se ejecuta dentro de Blender 5.3).
- Comando:

```text
"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase simple
```

- Reutiliza helpers de `scripts/tools/blender_pipeline3d_assets.py` para materiales y exportación glTF; no duplica el pipeline existente.
- Storyboard de referencia generado con ComfyUI FLUX.2 Klein: `games/retro_rpg/assets_src/storyboards/sb_props_simple_mercado_v01.png`.
- Lote generado (5 props, mid-poly caricaturizado, geometría fusionada en un solo mesh por prop con 2–3 materiales):

| GLB | Tris | Materiales | Base | Fuente |
|---|---:|---:|---|---|
| `msh_prop_crate_lod00.glb` | 2.268 | 3 | 0,62 × 0,54 × 0,48 m | Caja de mercado con listones |
| `msh_prop_bottle_green_lod00.glb` | 880 | 2 | 0,16 × 0,16 × 0,49 m | Botella verde con tapón |
| `msh_prop_lantern_lod00.glb` | 2.908 | 3 | 0,27 × 0,25 × 0,57 m | Farol metálico con cristal cálido |
| `msh_prop_signpost_lod00.glb` | 432 | 3 | 0,86 × 0,16 × 1,32 m | Cartel de madera con poste |
| `msh_prop_stool_lod00.glb` | 1.080 | 2 | 0,41 × 0,37 × 0,45 m | Taburete de madera |

- Manifiesto: `games/retro_rpg/assets_src/pipeline3d/modeling_manifest.json` (fase `simple`, hashes, partes fuente, bounds, materiales, referencia y licencia).
- Captura de revisión: `builds/reviews/modeling_simple_preview.png` (ignorada por Git). Revisión VLM local `qwen3-vl:8b-instruct-q8_0`: reconoce los cinco objetos y el orden; señala diferencias de proporción en farol/taburete, botella demasiado mate, cartel demasiado liso y orientación del farol. Son mejoras a abordar en la siguiente iteración.
- Validación: los 5 GLB pasan `gltf-transform validate` sin errores, avisos ni hints. No hay todavía smoke Godot ni integración en `run_tests` para este lote.

## Cómo se ejecuta la fase actual

```text
blender --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase simple
gltf-transform validate games/retro_rpg/godot-projects/real-politics/assets/models/msh_prop_crate_lod00.glb
```

## Próximos pasos

1. **Legion:** instalar pesos de TRELLIS.2 nativo y ejecutar una prueba con un prop sencillo; medir tiempo/VRAM, verificar GLB/textura y devolver resultado. El prompt está pedido por el usuario en la conversación; su resultado se incorporará aquí.
2. **Fase 1 (iteración):** corregir proporciones según VLM, añadir una referencia visual más limpia, medir draw calls y añadir un smoke reproducible de verificación (GLB, counts, bounds, SHA-256) sin red.
3. **Fase 2:** objetos complejos/ensamblajes (muebles, puesto de mercado, tasca) con piezas y pivotes correctos cuando corresponda.
4. **Fase 3:** edificios modulares con atlas compartido por tipología, draw calls medidos y LODs.
5. **Fase 4:** esculturas/relieves/monumentos.
6. **Fase 5:** máquinas/vehículos por piezas; evaluar `.tscn`/`.tres` y joints en Godot para mecanismos físicos.
7. **Fase 6:** personajes con rig KayKit/retargeting y librería compartida.
8. Añadir optimización con `gltf-transform` (dedup/prune/weld/Draco/Meshopt) cuando el soporte de Godot esté verificado, y extracción/compresión de texturas en el proyecto.
