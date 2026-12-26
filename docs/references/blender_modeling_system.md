# Sistema de modelado Blender: estado e investigación

Fecha: 2026-12-26. Estado: **fase 0 (investigación), primera versión de fase 1 (props sencillos) y prueba real de image-to-3D local (TRELLIS.2) con una caja optimizada**; fases 2–6 pendientes.

## Decisiones provisionales

- Dos rutas complementarias: **procedural/paramétrico en Blender** (`bpy`, Geometry Nodes si aporta) para props, edificios modulares, esculturas y máquinas con control exacto de piezas/pivotes; **image-to-3D local en la GPU de Legion** para formas complejas, siempre con limpieza y optimización en Blender.
- La ruta local de image-to-3D se investiga con **ComfyUI nativo** (Legion ya ejecuta ComfyUI 0.42.0 con nodos `Trellis2*`, `Hunyuan3Dv2*`, `Save3DAdvanced`, `DecimateMesh`, `UnwrapMesh`, etc.). **TRELLIS.2** con plantilla nativa y pesos int8 ya está instalado y probado en Legion; alternativa rápida sin color: **Hunyuan3D 2.1** (revisar su licencia restrictiva en la UE); **TripoSR** (MIT, rápido, colores de vértice) y **Modly** como alternativas no instaladas.
- La investigación web, las cifras de terceros y **el resultado real medido en Legion** están en `docs/references/image_to_3d_local_legion.md`.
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

## Integración image-to-3D TRELLIS.2 (prueba real en Legion)

- El 2026-12-26 Legion ejecutó la plantilla nativa `3d_pixal3d_trellis2_image_to_model` (rama TRELLIS.2 int8) con una caja de mercado generada por FLUX.2 Klein. Entregables en `\\LEGION\Legion-IA\image_to_3d_smoke\`: crudo de 699.414 triángulos / 48,87 MiB, PBR 4096/2048, éxito en el primer intento, 952,2 s y pico de 14.716 MiB de VRAM. Detalle en `docs/references/image_to_3d_local_legion.md`.
- Pipeline local aplicado sobre copia cruda (ignorada en `builds/downloads/image_to_3d/`): `gltf-transform resize --width 1024 --height 1024`, `weld`, `simplify --ratio 0.02 --error 0.005`, `prune`; después `scripts/tools/image_to_3d_cleanup.py` (Blender 5.3) une mallas, escala a 0,62 m de ancho, coloca base/pivote en `(0,0,0)`, renombra y exporta.
- Asset resultante: `assets/models/msh_prop_crate_trellis2_lod00.glb`, 24.571 triángulos, 3 texturas 1024², 4,38 MiB (**-90,9%** frente al crudo), SHA-256 `1534690d…348b57`; `gltf-transform validate` limpio. Manifiesto: `assets_src/pipeline3d/image_to_3d_manifest.json`.
- Límites: sin TANGENT en el GLB final (los tangentes exportados tenían dos vectores no unitarios; hay que verificar el normal map en Godot), sin render en escena Godot todavía, sin comparación de draw calls con la caja procedural; el perfil `full` tarda ~16 min y va justo de VRAM.
- **Perfil rápido y tooling (mismo día):** `docs/references/legion_ia/trellis2_image_to_3d_workflow.json` + `scripts/tools/legion_image_to_3d.py` parametrizan el workflow nativo (perfiles `full`/`fast`, overrides, subida, espera, descarga y metadatos). El perfil `fast` (upsample 1024, remesh 512/smooth 10, decimate 200k, textura 2048, normal 1024, AO 512, pad 1.0) tardó **302,8 s** y produjo un crudo de **199.978 tris / 13,67 MiB** (-68,2% tiempo y -72,0% tamaño frente al `full`); el pico de VRAM no se midió. Optimizado localmente (`resize 1024`, `weld`, `simplify --ratio 0.123 --error 0.005`, `prune`, cleanup) quedó en `assets/models/msh_prop_crate_trellis2_fast_lod00.glb`: **24.596 tris, 3,83 MiB, 1024²**, validado, importado en Godot sin errores. VLM comparó los renders Workbench de ambos perfiles y no vio diferencias apreciables; falta comparar PBR en Godot.

- **Lote variado + comparativa Godot (mismo día):** 3 referencias FLUX.2 Klein (taza, farol, taburete) pasadas por `legion_image_to_3d.py --profile fast`: 380,9 s / 94,3 s / 224,5 s (total 699,7 s, media 233,2 s; mucha varianza). Optimizadas a ~20k tris y 1024²: `msh_prop_mug_trellis2_fast_lod00.glb`, `msh_prop_lantern_trellis2_fast_lod00.glb`, `msh_prop_stool_trellis2_fast_lod00.glb`. En Godot Forward Mobile (D3D12, ventana visible) con `scn_asset_compare.tscn` + `scripts/dev/asset_compare.gd`: los 6 props (3 cajas + taza + farol + taburete) se ven correctamente con PBR y cada uno consume **1 draw call incremental** (6 en total; base 1). La caja procedural gana en coste (2.268 tris vs ~24,6k; 3 materiales vs 1), mientras TRELLIS.2 aporta valor en formas difíciles; el farol pierde luz interior/vidrio real (translúcido simple). Captura/informe en `builds/reviews/asset_compare.png` y `.json` (ignorados). Pico de VRAM del perfil `fast` sigue sin medirse.

- **Revisión PBR individual + VLM pareado (mismo día):** `scripts/dev/asset_review.gd` + `scenes/scn_asset_review.tscn` renderizan cada GLB TRELLIS.2 solo en Godot PBR (1024², encuadre 3/4 automático) y se comparan con `vlm_review.py --preset storyboard_compare` contra la referencia original. Resultado contrastado con las capturas: caja, taza y taburete son fieles y válidos como props mid-poly; el farol conserva silueta pero el vidrio es opaco/rosado y sin luz interior (defecto real). El VLM pareado produjo falsos positivos (textura ausente/agujeros en las cajas, luz interior en el farol), así que se descartaron tras revisar la imagen. Sin métrica cuantitativa; informes en `builds/reviews/vlm_pbr_*.txt` (ignorados). Detalle en `docs/references/image_to_3d_local_legion.md`.

## Próximos pasos

1. **Siguiente ampliación del pipeline:** añadir muestreo de pico de VRAM al runner (`/system_stats` durante la espera) y probar 1 edificio/escultura con `--profile fast`; generar LOD1/LOD2 y probar compresión de texturas/Draco o Meshopt antes de fijar el pipeline. No depender de image-to-3D para todo: comparar coste con procedural.
2. **Fase 1 (iteración):** corregir proporciones según VLM, añadir una referencia visual más limpia, medir draw calls, añadir smoke reproducible (GLB, counts, bounds, SHA-256) sin red y decidir si `scn_asset_compare.tscn` entra en `run_tests` o queda como QA de desarrollo.
3. **Fase 2:** objetos complejos/ensamblajes (muebles, puesto de mercado, tasca) con piezas y pivotes correctos cuando corresponda.
4. **Fase 3:** edificios modulares con atlas compartido por tipología, draw calls medidos y LODs.
5. **Fase 4:** esculturas/relieves/monumentos.
6. **Fase 5:** máquinas/vehículos por piezas; evaluar `.tscn`/`.tres` y joints en Godot para mecanismos físicos.
7. **Fase 6:** personajes con rig KayKit/retargeting y librería compartida.
8. Texturas/optimización: extraer texturas de GLB, compresión ETC2/ASTC y S3TC/BPTC, probar Draco/Meshopt y KTX2 antes de fijar el pipeline; revisar tangentes en Godot.
