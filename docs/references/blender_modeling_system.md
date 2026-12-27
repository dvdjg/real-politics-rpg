# Sistema de modelado Blender: estado e investigación

Fecha: 2026-12-27. Estado: **fases 0–8 con contenido**: investigación, 5 props sencillos, image-to-3D TRELLIS.2 + QA PBR/Godot, 3 objetos complejos, edificio modular eurotown con atlas/LODs, 2 esculturas/monumentos, vehículo y máquina por piezas, personajes Nieves, Roque y Protagonista con rig KayKit, kit de mobiliario urbano con atlas compartido y textura de suelo empedrado 512 sin costuras para el mapa de navegación.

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

## Fase 2 implementada (arranque): objeto complejo procedural

- Añadida la fase `complex` a `scripts/tools/blender_modeling_system.py`; genera tres ensamblajes estáticos desde dos storyboards:
  - **Puesto de mercado** (`sb_props_market_stall_v01.png`): mostrador con listones frontales, postes, cartel frontal con clavos, laterales, travesaños y toldo a dos aguas con 12 paneles alternos rojo/crema.
  - **Mesa de tasca** (`sb_props_tasca_muebles_v01.png`): tablero redondo de madera y pedestal de fundición con base, anillos y capitel.
  - **Estantería** (`sb_props_tasca_muebles_v01.png`): cuerpo de madera con laterales, fondo, tres baldas, techo con corona, zócalo y remates frontales.
- Assets (geometría fusionada en una malla estática por prop, root en el origen, base z=0):
  - `assets/models/msh_prop_market_stall_lod00.glb` — **3.996 triángulos / 7.992 vértices**, 5 materiales, 279 KB, 2,36 × 1,61 × 2,49 m.
  - `assets/models/msh_prop_cafe_table_lod00.glb` — **1.732 triángulos**, 3 materiales, 111 KB, 0,84 × 0,84 × 0,79 m.
  - `assets/models/msh_prop_shelf_lod00.glb` — **1.944 triángulos**, 3 materiales, 136 KB, 0,98 × 0,40 × 1,90 m.
  - Los tres pasan `gltf-transform validate` limpio; importación Godot sin errores; manifiesto `phases.complex` en `modeling_manifest.json`.
- QA: `builds/reviews/modeling_complex_preview.png` + previews PBR individuales de Godot (`asset_review.gd`/`scn_asset_review.tscn`). Tras revisar los PBR se oscurecieron/ajustaron los materiales procedurales (madera cálida más rica, metal oscuro, rojo/crema del toldo) para acercarlos a los storyboards; también se corrigió el conteo real del puesto (3.996 tris, no 7.992: 7.992 son vértices). El VLM sobre Workbench exageró diferencias de proporción/color; en PBR Godot los tres se leen correctamente.
- **Ajuste QA de importación:** `scripts/tools/normalize_godot_glb_imports.py` normaliza `gltf/embedded_image_handling=2` en los `.glb.import` y elimina sidecars `*_Image_*.png`; se aplicó tras detectar que Godot extraía PNG con nombres fuera de convención al importar GLBs textured. Uso: `python scripts/tools/normalize_godot_glb_imports.py` después de `Godot --import`.

## Fase 3 implementada: edificio modular eurotown con atlas y LODs

- Añadida la fase `--phase buildings` a `scripts/tools/blender_modeling_system.py`, con storyboard `sb_bldg_euro_townhouse_v01.png` (casa de pueblo europea: ladrillo abajo, crema arriba, tejado de teja a dos aguas, buhardilla, chimenea, contraventanas, balcón y ventanas laterales).
- **Atlas compartido de tipología `eurotown`:** `assets/textures/tex_bldg_eurotown_atlas_512.png` (512², 12 celdas usadas: yeso crema/ocre, ladrillo, piedra, teja, teja oscura, maderas, cristal, marcos, hierro). Un solo material `MAT_Bldg_EuroTown_Atlas` para todo el edificio.
- **Modularidad:** 3 calles × 2 plantas + ático; el LOD0 ensambla 90 piezas nombradas (`GEO_Module_*`: muros, forjados, tejado, buhardilla, ventanas, puertas, contraventanas, balcón, gabletes laterales). Se exporta cada LOD como una malla fusionada del mismo atlas.
- **LODs reales** (todos con 1 material / 1 primitiva, base z=0, pivote root en el origen):

| GLB | Tris | Piezas fuente | Bytes | Uso |
|---|---:|---:|---:|---|
| `msh_bldg_euro_townhouse_lod00.glb` | 9.402 | 90 | 681.856 | Cerca: marcos, parteluces, contraventanas, barandilla completa, buhardilla con gablete |
| `msh_bldg_euro_townhouse_lod01.glb` | 5.730 | 56 | 424.816 | Medio: sin parteluces/contraventanas/barras; balcón simplificado y buhardilla básica |
| `msh_bldg_euro_townhouse_lod02.glb` | 1.732 | 18 | 144.884 | Lejos: masas, tejado, chimenea, puerta y ventanas planas |

- Bounds: 5,25 × 4,29 × 7,885 m (LOD0/LOD1); 5,25 × 3,98 × 7,885 m (LOD2). Los tres pasan `gltf-transform validate` limpio y se importaron en Godot sin errores.
- **QA PBR y draw calls:** `asset_review.gd`/`scn_asset_review.tscn` renderiza los 11 assets (8 props + 3 LODs) y mide draw calls incrementales por asset: **2 draw calls incrementales por LOD** en la escena de revisión (1 primitiva / 1 material; el contador de Godot incluye el pase de sombra/estado de la escena). Capturas en `builds/reviews/pbr_individual/pbr_bldg_euro_lod0{0,1,2}.png` y preview conjunta en `modeling_buildings_preview.png` (ignorados).
- **Correcciones QA aplicadas:** se cerraron los gabletes laterales del tejado (antes se veía el interior del ático desde un lateral), se corrigió la orientación del tejado de la buhardilla y se ajustó el atlas/paleta para distinguir ladrillo, teja y muros. VLM sobre LOD0: reconoce estructura, materiales y proporciones; no ve agujeros ni texturas rotas; sus quejas de detalle (tejado “plano”, ladrillo uniforme) son propias de un mid-poly con atlas 512 y no se persiguen más.

## Fase 4 implementada: esculturas y monumentos

- Añadida la fase `--phase sculptures` con storyboard `sb_sculpt_civic_monuments_v01.png`; dos piezas procedurales mid-poly caricaturizadas:
  - **Busto de alcalde** (`msh_sculpt_bust_mayor_lod00.glb`, `GEO_Sculpt_BustMayor`): pedestal de piedra escalonado con pilastras y relieve de dos aros, busto de bronce con cabeza, nariz grande, cejas, ojos oscuros, bigote y pelo, corbata y medalla dorada. **4.316 tris**, 29 piezas fuente, 5 materiales (`MAT_Sculpt_Bronze`, `MAT_Sculpt_Bronze_Dark`, `MAT_Sculpt_Gold`, `MAT_Sculpt_Stone`, `MAT_Sculpt_Stone_Dark`), ~215 KB, bounds 0,84 × 0,84 × 2,13 m.
  - **Obelisco memorial** (`msh_sculpt_obelisk_memorial_lod00.glb`, `GEO_Sculpt_ObeliskMemorial`): base escalonada, pedestal con placa de bronce y corona/aro, fuste piramidal de 4 caras y pyramidion de bronce. **1.174 tris**, 10 piezas, 4 materiales, ~82 KB, bounds 1,15 × 1,15 × 4,13 m.
- Ambos con base z=0, root en el origen, `gltf-transform validate` limpio e importación Godot sin errores; manifiesto en `modeling_manifest.json` (`phases.sculptures`).
- **QA:** preview Workbench `builds/reviews/modeling_sculptures_preview.png`; PBR individuales en `builds/reviews/pbr_individual/pbr_sculpt_*.png` con `asset_review.gd` (ya 13 assets). VLM comparó el render con el storyboard: reconoce ambos monumentos y estructura; pidió más expresión y detalles. Se añadieron ojos oscuros y se ajustó la paleta (piedra más sobria, bronce más oscuro y oro para la medalla); las diferencias restantes (vetas de mármol, placa grabada, ropa tallada) son detalle artístico no bloqueante para el objetivo game-ready. Sin problemas de escala: el busto mide 2,13 m con pedestal y el obelisco 4,13 m.

## Fase 5 implementada: vehículo y máquina por piezas con pivotes

- Añadida la fase `--phase machines` con storyboard `sb_prop_civic_van_pump_v01.png`; dos assets con cuerpo estático fusionado y piezas móviles separadas, **sin armature ni keyframes**:
  - **Furgoneta de reparto** (`msh_prop_delivery_van_lod00.glb`, root `GEO_Prop_DeliveryVan`, cuerpo `GEO_Van_Body`): 6.096 tris, 8 materiales, ~408 KB, bounds 3,48 × 1,96 × 2,09 m. Nodos móviles: `wheel_fl`, `wheel_fr`, `wheel_rl`, `wheel_rr` (origen en cada centro de rueda: x ±1,05, y ±0,82, z 0,33 en Blender) y `beacon` (origen en 0,55, 0, 2,02). Ruedas con neumático, buje y radios; faros, parrilla, parachoques, ventanas, espejos, puertas traseras y baliza ámbar.
  - **Bomba de agua de fundición** (`msh_prop_civic_pump_lod00.glb`, root `GEO_Prop_CivicPump`, cuerpo `GEO_Pump_Body`): 4.308 tris, 5 materiales, ~265 KB, bounds 0,95 × 0,98 × 1,65 m. Nodo móvil: `flywheel` (origen en 0, -0,34, 1,06), con llanta, radios, buje y manivela con pomo rojizo; cuerpo con base de piedra, anillos, caño y cúpula.
- Verificado en el GLB: nodos con nombres y traslaciones/rotaciones correctas (en glTF Y-up: ruedas en y=0,33, z=±0,82; baliza en y=2,02; flywheel en y=1,06, z=0,34). `gltf-transform validate` limpio en ambos, importación Godot y `normalize_godot_glb_imports.py` sin errores.
- **QA PBR/draw calls:** `asset_review.gd` ya cubre 15 assets. La furgoneta mide **6 draw calls incrementales** (cuerpo + 4 ruedas + baliza) y la bomba **2** (cuerpo + flywheel), coherente con sus piezas separadas. Capturas: `builds/reviews/pbr_individual/pbr_delivery_van.png` y `pbr_civic_pump.png`; preview Workbench `modeling_machines_preview.png` (ignorados).
- **Mecanismos/animación:** se mantiene el patrón de código GDScript para objetos rígidos (igual que el coche oficial: girar `wheel_*.rotation.z` y `beacon.rotation.y`; para la bomba girar `flywheel` en su eje local). No se crean todavía `.tscn`/`.tres` con `Joint3D`: se evaluará cuando una máquina necesite física interactiva real (puertas con bisagra, pistones, engranajes); estos nodos y pivotes ya son compatibles con ese salto.

## Fase 6 implementada: personaje Nieves con rig KayKit y retargeting

- Añadida `--phase characters` con storyboard `sb_char_nieves_v01.png`: funcionaria de ayuntamiento caricaturesca (moño castaño, gafas doradas, gesto severo, cardigan verde azulado, blusa crema, falda azul marino, medias/tacón bajo marrón), modelada por esferas/cubos/conos fusionados con vertex groups.
- Asset: `assets/models/msh_char_nieves_lod00.glb` — **10.100 triángulos**, 15 materiales, ~430 KB, 19 huesos, bounds 1,79 × 0,55 × 1,78 m, pies en z=0, pivote root en origen. Rig `Rig` con huesos KayKit (`root`, `hips`, `spine`, `chest`, `head`, `upperarm/lowerarm/wrist.l/r`, `upperleg/lowerleg/foot/toes.l/r`) y `GEO_Nieves_Body` con modificador Armature + pesos rígidos por hueso. **Sin keyframes en Blender.**
- **Retargeting Godot:** `.glb.import` lleva `_subresources` con `PATH:GEO_Char_Nieves/Rig/Skeleton3D -> retarget/bone_map = res://assets/rigs/res_rig_kaykit_humanoid.tres`. Tras reimportar, el esqueleto se expone como `GeneralSkeleton` con nombres del perfil humanoid (`Root`, `Hips`, `LeftUpperArm`, …).
- **Verificación:** nuevo `scripts/dev/character_rig_check.gd` (SceneTree headless) devuelve `CHARACTER_RIG_CHECK_OK model=res://assets/models/msh_char_nieves_lod00.glb skeleton=GeneralSkeleton bones=19 clips=["idle", "talk", "walk"] min_y=0.0000 height=1.7750`: 19 huesos esperados, librería compartida `res://assets/animations/res_anim_humanoid_core.tres` con idle/talk/walk y pies a y=0. `gltf-transform validate` limpio; `asset_review.gd` ya renderiza 16 assets (Nieves 1 draw call incremental, captura `pbr_individual/pbr_char_nieves.png`).
- **QA VLM:** reconoce silueta, ropa, moño, gafas y expresión; se corrigieron pies demasiado grandes y boca excesiva tras la primera revisión. Brazos en T-pose son la pose de reposo del rig (se animan con la librería compartida), no un defecto de malla. Las diferencias de proporción caricaturesca y simplificación de manos son deliberadas para el estilo mid-poly.

## Integración en la escena principal (2026-12-27)

- `games/retro_rpg/godot-projects/real-politics/scripts/phase2_scene.gd` consume ya los assets generados en la escena jugable principal (`scn_town_phase2_smoke`): edificio `msh_bldg_euro_townhouse_lod00/01/02.glb` como casa principal, vecina y lejana; `msh_char_nieves_lod00.glb` y `msh_char_roque_lod00.glb` como `NPC_Nieves` y `NPC_Roque` con la librería compartida `res_anim_humanoid_core.tres`; y 19 props/esculturas/máquinas mediante `ADVANCED_PROPS` (los 14 anteriores más 2 farolas, banco y fuente del kit urbano; el árbol provisional se sustituyó por la jardinera generada).
- La puerta interactiva superpuesta se alineó con la puerta del townhouse; el peón del jugador, el árbol y la textura `tex_town_ground_tile_256.png` siguen siendo provisionales. No existe todavía asset generado de Roque ni del protagonista.
- **Diálogo, lore y medición:** el panel `DialoguePanel` de la escena principal usa `DialogueSpikeEngine` (Marcelino, Nieves y Roque, viaje entre ubicaciones, flags, staging/ADC en el motor y persistencia JSON con `to_dict`/`from_dict`); `LoreButton`/`LorePanel` listan los **12 NPCs** cargados desde `res://data/lore_npcs`. `PLAYER_SIM_OK ... dialogue_ui` cubre el panel y la opción inicial; `DIALOGUE_SPIKE_AUTOTEST_OK` cubre la quest completa y el staging. Medición visible en la ventana PC de Godot (autotest): `load_ms≈673–703`, `FPS≈35,5–38,9`, `draw_calls=56`, `render_objects=268`, RAM≈397–408 MB; pendiente medir en Steam Deck/Ayn Thor y regenerar Web/Worker.
- Verificación: `PHASE2_SMOKE_OK favor=1 interactions=1 data=true door=true` y `PLAYER_SIM_OK actions=touch_move,mouse_move,click_talk,click_ask,click_close,drag_move,click_obstacle,f3_nav_overlay,dialogue_ui favor=1 door=open data=revelado` en headless; capturas visibles con `visual_feedback.py` en `builds/reviews/phase2_nav_collisions.png`, `phase2_protagonist_ground.png`, `phase2_dialogue_panel.png` y `phase2_lore_selector.png`, con revisión VLM local.

## Fase 7 implementada: kit de mobiliario urbano y Roque

- **Roque** (`--phase character_roque`): tabernero de pueblo, corpulento, pelo gris, bigote, camisa blanca arremangada, chaleco oscuro, pañuelo rojo, delantal beige y pantalón oscuro; mismo rig KayKit de 19 huesos y `res_rig_kaykit_humanoid.tres`, sin keyframes en Blender. Asset `assets/models/msh_char_roque_lod00.glb`: **9.828 tris**, 17 materiales, 432.056 B, bounds 1,81 × 0,55 × 1,75 m, pies en z=0; storyboard `sb_char_roque_v01.png`; `gltf-transform validate` limpio. Se importó en Godot con BoneMap y comparte `res_anim_humanoid_core.tres`; en la escena principal aparece como `NPC_Roque` con idle.
- **Kit urbano** (`--phase street`): 4 assets procedurales con un **atlas compartido de 512²** (`assets/textures/tex_props_street_atlas_512.png`, 12 celdas de piedra, madera, hierro, hojas, agua y cristal cálido) y UV por celda en todas las caras; material único `MAT_Props_Street_Atlas`. Storyboard `sb_props_street_nav_v01.png`.
  - `msh_prop_street_lamp_lod00.glb` — 988 tris, 101.680 B, 0,68 × 0,68 × 4,00 m.
  - `msh_prop_street_bench_lod00.glb` — 1.728 tris, 154.528 B, 1,80 × 0,66 × 1,045 m.
  - `msh_prop_street_planter_lod00.glb` — 196 tris, 45.480 B, 1,83 × 1,83 × 3,13 m (jardinera de piedra + árbol).
  - `msh_prop_street_fountain_lod00.glb` — 180 tris, 44.624 B, 2,88 × 2,88 × 2,37 m (fuente con agua en el atlas).
- Previews: `builds/reviews/modeling_roque_preview.png` y `builds/reviews/modeling_street_preview.png`; los 5 GLB pasan `gltf-transform validate`, se importaron con `Godot --headless --import`, `normalize_godot_glb_imports.py` (sin sidecars) y se revisaron con captura visible + VLM en la escena principal (`builds/reviews/phase2_nav_collisions.png`).
- **Colisiones y navegación en la app:** `scripts/phase2_scene.gd` crea por cada modelo estático un `StaticBody3D` con transformación exacta de la malla: los **edificios** usan `ConcavePolygonShape3D` (`Mesh.create_trimesh_shape`) para ajustarse a la arquitectura real; el resto de props usa un **`ConvexPolygonShape3D` por malla** (`Mesh.create_convex_shape`). Los personajes usan `StaticBody3D` con cápsula y el jugador es `CharacterBody3D` (cápsula, capa 2, colisión con capa 1) que se mueve con `move_and_collide`. El mapa de navegación es una rejilla `AStarGrid2D` de 40×40 celdas de 0,5 m sobre el mundo de 20×20 m (radio de agente 0,34 m), con la huella de cada malla proyectada a un **polígono convexo 2D** en coordenadas de mundo; estado actual: **32 huellas** y **451 celdas bloqueadas** de 1600. `F3` (o `RP_NAV_DEBUG=1` / `--nav-debug`) muestra la rejilla bloqueada como overlay rojo; el autotest incluye prueba física contra el edificio, ruta que evita su huella y el test de jugador simulado añade clic contra obstáculo y alternancia de `F3`.

## Fase 8 implementada: protagonista y suelo empedrado

- **Protagonista** (`--phase character_protagonist`): auditor municipal con abrigo beige, gafas redondas, camisa azul, pantalón oscuro y bolsa bandolera; mismo rig KayKit de 19 huesos, sin keyframes. Asset `assets/models/msh_char_protagonist_lod00.glb`: **9.080 tris**, 18 materiales, 405.000 B, bounds 1,77 × 0,52 × 1,72 m, pies en z=0; storyboard `sb_char_protagonist_v01.png`; `gltf-transform validate` limpio e importación con BoneMap. En la escena principal sustituye al peón como `Player` (`CharacterBody3D`), reproduce `shared/idle`/`shared/walk` y conserva una cápsula de colisión de 0,32 × 1,70 m.
- **Suelo empedrado:** `scripts/tools/generate_ground_texture.py` (Pillow, semilla fija 27122026) genera `assets/textures/tex_town_ground_tile_512.png` (512², adoquines irregulares, musgo y ruido con envolvimiento toroidal, sin costuras) y la escena lo usa como albedo del plano de 24 m con `uv1_scale = 10`; `TEXTURE_SIZES` valida 512² para el tile y 256² para icono/retrato.

## Cómo se ejecutan las fases actuales

```text
blender --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase simple
blender --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase complex --preview builds/reviews/modeling_complex_preview.png
blender --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase buildings --preview builds/reviews/modeling_buildings_preview.png
blender --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase sculptures --preview builds/reviews/modeling_sculptures_preview.png
blender --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase machines --preview builds/reviews/modeling_machines_preview.png
blender --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase characters --preview builds/reviews/modeling_characters_preview.png
blender --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase character_roque --preview builds/reviews/modeling_roque_preview.png
blender --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase street --preview builds/reviews/modeling_street_preview.png
blender --background --factory-startup --python-exit-code 1 --python scripts/tools/blender_modeling_system.py -- --phase character_protagonist --preview builds/reviews/modeling_protagonist_preview.png
python scripts/tools/generate_ground_texture.py
gltf-transform validate games/retro_rpg/godot-projects/real-politics/assets/models/msh_char_nieves_lod00.glb
Godot_v4.8 --headless --path games/retro_rpg/godot-projects/real-politics --script res://scripts/dev/character_rig_check.gd
python scripts/tools/normalize_godot_glb_imports.py
ASSET_REVIEW_DIR=... Godot_v4.8 --path games/retro_rpg/godot-projects/real-politics --scene res://scenes/scn_asset_review.tscn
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

1. **Roadmap de assets completado (fases 0–6):** siguiente trabajo de producción es ampliar variedad con el sistema existente (más personajes como Roque reutilizando el rig KayKit, más tipologías con atlas `eurotown`, LODs de props/escenas) y medir coste real en pueblo/Android/Steam Deck; no hace falta seguir iterando los assets base.
2. **Cierre QA:** unificar smoke sin red de GLB/counts/bounds/SHA-256 para todas las fases; decidir si `scn_asset_compare.tscn`/`scn_asset_review.tscn` y `character_rig_check.gd` entran en `run_tests` o quedan como QA de desarrollo; probar en Godot el giro de `wheel_*`/`beacon` y `flywheel` con código (mismo patrón que `pipeline3d_smoke.gd`); si una máquina necesita física real, crear `.tscn` + `.tres` con `Joint3D` y validar antes de adoptarlo.
3. **Cierre fase 4/QA:** si hace falta, un relieve con relieve tallado o una escultura con image-to-3D + limpieza; decidir si `scn_asset_compare.tscn`/`scn_asset_review.tscn` entran en `run_tests` o quedan como QA de desarrollo y añadir un smoke sin red de GLB/counts/bounds/SHA-256.
4. **Cierre fase 2/3:** si hace falta, segunda tipología de edificio usando el mismo atlas `eurotown` o un kit de módulos exportables, una pieza con pivote (puerta/estante móvil) y decidir si los LODs se configuran con `visibility_range` en escena; decidir si `scn_asset_compare.tscn`/`scn_asset_review.tscn` entran en `run_tests` o quedan como QA de desarrollo y añadir un smoke sin red de GLB/counts/bounds/SHA-256.
5. **Image-to-3D:** el runner ya muestrea VRAM durante la espera (`peak_vram_used_mib_sampled`), pendiente de validarlo en una corrida nueva; probar 1 edificio/escultura con `--profile fast` y generar LOD1/LOD2; compresión de texturas/Draco/Meshopt/KTX2 antes de fijar el pipeline. No invertir más en afinar los props simples: calidad suficiente y el resto son límites del modelo/render o falsos positivos del VLM.
