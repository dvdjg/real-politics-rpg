---
id: "decision_pipeline_3d_comfyui_blender_godot"
title: "Pipeline 3D por capas: ComfyUI/storyboard → Blender → Godot (mini-reto reproducible)"
status: "decision"
---

# Pipeline 3D por capas: ComfyUI/storyboard → Blender → Godot

## Decisión

Se adopta un pipeline **por capas** para pasar de 2D bonito en ComfyUI a 3D animable y coherente en Godot, sin pedir a un LLM que esculpa anatomía o máquinas desde cero en Python. La regla de oro de la propuesta de Gemini se adapta así:

1. **ComfyUI Legion-IA**: conceptos, storyboards, texturas y referencias visuales 2D; se elige antes de modelar (`scripts/tools/comfyui_storyboard.py`). No se usa como fuente de mallas 3D.
2. **Arquitectura y props (Ruta A)**: Blender scripting paramétrico con `bpy` (`scripts/tools/blender_pipeline3d_assets.py`): cajas, prismas, cilindros, UVs a celdas de un atlas único, pivote en la base y exportación `.glb`. El edificio del mini-reto es 100 % generado por script.
3. **Máquinas (Ruta A, cinemática rígida)**: piezas separadas con nombres estables (`body`, `wheel_fl/fr/rl/rr`, `beacon`) y pivotes en su eje; **sin keyframes ni armature** en Blender. La animación (giro de ruedas, desplazamiento del coche, rotación de baliza) se hace por código GDScript en Godot. No hace falta skinning para máquinas.
4. **Personajes (Ruta B)**: base riggeada CC0 de prueba (KayKit Adventurers) como sustituto controlado de un Image-to-3D local; se limpia y normaliza en Blender (altura 1.75 m, pivote en pies, sin accesorios de arma, sin `Icosphere` auxiliar), se exporta una malla base por personaje y se estandariza un único rig humanoid. La ruta Image-to-3D local (Hunyuan3D/TripoSR/InstantMesh/ComfyUI-3D-Pack) queda documentada como siguiente extensión, no instalada ni simulada en esta entrega.
5. **Animación compartida (seres vivos)**: no se generan animaciones con LLM. Se usa un set base humanoide (KayKit `Idle`, `Walking_A`, `Interact`→`talk`) y **retargeting de Godot 4.8** con `BoneMap` + `SkeletonProfileHumanoid`; el import renombra el esqueleto a `%GeneralSkeleton` y una única `AnimationLibrary` compartida se reproduce en Knight y Mage. Para variar multitudes se modulará velocidad/desfase/gestos en código, no copiando keyframes a mano.
6. **Validación**: smoke Godot headless con comprobaciones estructurales y de pose; captura visible y revisión VLM local (Legion-IA) según `feedback_visual_expresividad_y_simulacion_jugador.md`; sin APIs de nube.

## Selección de recursos (comparada antes de descargar)

Se eligió **KayKit Character Pack: Adventurers 1.0** (CC0, repo oficial GitHub, 5 personajes y ~76 clips compartidos, glTF) frente a:
- Quaternius Universal Animation Library/Base Characters (CC0, muy bueno para ampliar clips, distribución por itch/Godot Store/espejo; candidato futuro);
- Mixamo (cuenta Adobe y términos de redistribución; rechazado para pipeline offline);
- Kenney Animated Characters (muestra insuficiente);
- glTF Sample Assets (solo formato).

Comparativa, URLs, commit, SHA256 y detalles de import están en `docs/references/godot_retargeting_3d_pipeline.md`. La licencia CC0 se conserva en `games/retro_rpg/assets_src/pipeline3d/KAYKIT_ADVENTURERS_LICENSE.txt`. KayKit no tiene un clip llamado `Talk`: se usa `Interact` renombrado a `talk` (documentado, no oculto).

## Implementación en el repo

- `scripts/tools/pipeline3d_regenerate.py`: **un solo comando** (`python scripts/tools/pipeline3d_regenerate.py`; `--background-blender` para CI/headless) que descarga/verifica fuentes, ejecuta Blender (reutiliza la ventana visible vía MCP si existe o abre una), importa/configura Godot, crea el `BoneMap`, aplica el retargeting, ejecuta el smoke y escribe manifiestos. Evidencia local: `PIPELINE3D_OK elapsed≈34 s` con `--background-blender`.
- `scripts/tools/blender_pipeline3d_assets.py`:
  - **Edificio modular** (`msh_bldg_modular_townhall_lod00.glb` + `tex_bldg_townhall_atlas_256.png`): 34 piezas `GEO_Modular_*` (muros por piso/bahía, zócalo, ventanas, puerta, techo en 2 módulos, chimenea), un solo material `MAT_Bldg_Townhall_Atlas` con un único atlas 256×256 generado por píxeles en Blender (plaster/brick/roof/wood/glass/trim/stone), root `GEO_Bldg_Modular_TownHall` en el suelo.
  - **Coche oficial** (`msh_prop_official_car_lod00.glb`): 13 piezas separadas (`body`, `cabin`, ventanas, faros, `beacon`, `wheel_fl/fr/rl/rr`), sin animaciones de Blender; ruedas con pivote en su centro.
  - **Knight/Mage** (`msh_char_knight_lod00.glb` 3 clips; `msh_char_mage_lod00.glb` sin clips): limpieza de accesorios/auxiliares, altura 1.75 m, pivote en pies, atlas/textura incrustada; acciones KayKit exportadas con nombres `idle`, `walk`, `talk` en pistas NLA.
  - **Marcelino** (`msh_char_marcelino_lod00.glb`, ~443 KB): personaje procedural low-poly inspirado en el storyboard/retrato de ComfyUI; armature propio de 19 huesos KayKit y skinning rígido, sin animaciones embebidas.
- `games/retro_rpg/godot-projects/real-politics/assets/rigs/res_rig_kaykit_humanoid.tres`: `BoneMap` con `SkeletonProfileHumanoid` (19 huesos mapeados).
- `.glb.import` de ambos personajes: `_subresources` con `retarget/bone_map` por `PATH:.../Rig/Skeleton3D` y `gltf/embedded_image_handling=2` (sin PNG sidecar).
- `scenes/scn_pipeline3d_smoke.tscn` + `scripts/pipeline3d_smoke.gd`: escena visible/headless con edificio, coche, Knight y Mage; el coche se anima **por código** (`_advance_machine`: ruedas `rotation.z`, baliza `rotation.y`, posición). Humanoides: `_shared_library` con `idle/walk/talk` se añade a ambos `AnimationPlayer` (`shared/idle`, ...); se comparan poses por hueso entre personajes y clips.
- `tests/pipeline3d_setup.gd`: genera el `BoneMap` con `SkeletonProfileHumanoid`.
- Manifiestos: `assets_src/pipeline3d/blender_manifest.json` y `pipeline_manifest.json` (hashes, commit, salidas, smoke, licencia).

## Marcelino modelado desde el storyboard (2026-12-24)

- Referencia: `assets_src/storyboards/sb_town_marcelino_estados_v01.png` (seis emociones/poses) y retrato `tex_ui_portrait_npc_256.png` de ComfyUI. Modelado **procedural en Blender** dentro de `scripts/tools/blender_pipeline3d_assets.py::build_marcelino` (sin esculpir con LLM): óvalo grande de cabeza, ojos grandes con iris/brillo, cejas, nariz, mejillas, bigote, boca, orejas, pelo gris, gorra azul con banda/visera/placa dorada, traje azul marino, camisa blanca, corbata, botones dorados, puños, manos, pantalón y zapatos.
- Salida: `assets/models/msh_char_marcelino_lod00.glb` (~443 KB, 17 materiales PBR simples, malla `GEO_Marcelino_Body`). Armature propio de 19 huesos con nombres KayKit (`root, hips, spine, chest, head, upperarm.l/r, lowerarm.l/r, wrist.l/r, upperleg.l/r, lowerleg.l/r, foot.l/r, toes.l/r`) y skinning rígido por pieza; pivote en pies, altura ~1.78 m. Se importa con el mismo `BoneMap` `res_rig_kaykit_humanoid.tres` y `retarget/bone_map` en `PATH:GEO_Char_Marcelino/Rig/Skeleton3D` (`gltf/embedded_image_handling=2`).
- Animación compartida: `tests/marcelino_setup.gd` toma las animaciones `idle/walk/talk` del Knight retargeteado, filtra las pistas a los 19 huesos de Marcelino y guarda `assets/animations/res_anim_humanoid_core.tres` (3 clips, 51 pistas). En Fase 2 (`scripts/phase2_scene.gd`) el NPC `NPC_Marcelino` usa este GLB y reproduce `shared/idle`; el jugador sigue usando el peón provisional.
- QA: `scenes/scn_marcelino_showcase.tscn` + `scripts/marcelino_showcase.gd` (cámara retrato, luz suave, `MARCELINO_SCREENSHOT`); captura `builds/reviews/marcelino_model_v1.png` y hoja comparativa `marcelino_compare_sheet.png`. Revisión visual manual frente al storyboard: coinciden gorra azul con placa, bigote, ojos grandes, traje azul marino, camisa/corbata, complexión baja y expresión amable/sorprendida; el modelo es una interpretación low-poly simplificada (cabeza/proporciones algo más redondas y menos caricaturescas que el storyboard). Una consulta VLM comparativa quedó pendiente porque el modelo local de visión estaba ocupado; no se usa como evidencia.
- Smoke añadido a `run_tests`/CI: `scn_marcelino_showcase.tscn -- --autotest` → `MARCELINO_SHOWCASE_OK bones=19 clips=idle,walk,talk model=Marcelino` (comprueba esqueleto retargeteado, librería compartida y que idle/walk/talk cambian la pose). La fase 2 `PHASE2_SMOKE_OK` y `PLAYER_SIM_OK` siguen pasando con el nuevo NPC.

## Criterio de éxito y evidencia (2026-12-24)

`python scripts/tools/pipeline3d_regenerate.py --background-blender` termina `PIPELINE3D_OK`; el smoke headless emite:

```
PIPELINE3D_SMOKE_OK building_parts=34 atlas_materials=1 car_parts=13 wheels=4 wheels_spin=true beacon_spin=true humans=2 shared_clips=idle,walk,talk retarget=GeneralSkeleton
```

Comprueba: edificio ≥20 piezas `GEO_Modular_*`, un único material con textura de atlas, base en `y=0`; coche con 4 `wheel_*`, `body`, `beacon`, sin `AnimationPlayer`, con movimiento/giro por código; dos humanoides con `GeneralSkeleton`, huesos renombrados al perfil, clips `shared/idle|walk|talk` con pistas `%GeneralSkeleton`, poses equivalentes entre Knight y Mage y diferencias claras entre clips. Captura + VLM local: `builds/reviews/scn_pipeline3d_smoke.png`, `pipeline3d_scene_v1.md` y `pipeline3d_scene_v2.md` (texto superior, solapamientos y composición corregidos; revisión final sin defectos graves).

## Límites y próximos pasos

- Ruta Image-to-3D real pendiente de instalar/probar en Legion; estos personajes son base CC0 de prueba, no los definitivos de Marcelino/vecinos.
- `talk` es `Interact` de KayKit; para diálogo rico hará falta un set de gestos propio o ampliado.
- El blend de origen no se versiona; las fuentes son descargables por commit/SHA256 y todo el resultado se regenera con el comando. Los binarios derivados pequeños sí se versionan para que CI/test no requieran red.
- Añadir al pipeline, cuando exista contenido original: limpieza/decimación opcional, LODs y revisión de presupuesto de triángulos antes de MVP; mantener la regla de no esculpir anatomía con LLM a ciegas.
