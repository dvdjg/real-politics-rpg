# Referencia local — retargeting 3D en Godot 4.8 y pipeline Blender/ComfyUI

Resumen operativo de documentación oficial y pruebas del repo (2026-12-24). No sustituye a la documentación completa.

## Godot 4.8: `SkeletonProfileHumanoid`, `BoneMap` y retargeting

Fuentes:

- Tutorial oficial de retargeting: https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html (copia HTML de consulta en `builds/downloads/godot_retargeting.html`, ignorada).
- Clases: `SkeletonProfileHumanoid` (56 huesos, 17 requeridos), `BoneMap`, `Skeleton3D`, `ResourceImporterScene`.
- Código Godot 4.8 consultado en `modules/gltf/editor/editor_scene_importer_gltf.cpp` y plugins de post-importación (`post_import_plugin_skeleton_renamer`, `rest_fixer`).

### Lo que hace falta

1. Un `BoneMap` (.tres) que apunte a un `SkeletonProfileHumanoid` y asigne cada nombre del perfil (`Root`, `Hips`, `LeftUpperArm`...) al nombre de hueso de la malla origen (`root`, `hips`, `upperarm.l`...).
2. Configurar ese `BoneMap` en el import del GLB para el `Skeleton3D` concreto. En `.glb.import`, dentro de `[params]`, se expresa como subrecurso por ruta de nodo:

```ini
_subresources={
"nodes": {
"PATH:GEO_Char_Knight/Rig/Skeleton3D": {
"retarget/bone_map": Resource("res://assets/rigs/res_rig_kaykit_humanoid.tres")
}
}
}
gltf/embedded_image_handling=2
```

`PATH:` es relativa a la raíz de la escena importada (sin incluir el nombre del archivo); para el proyecto, `GEO_Char_Knight/Rig/Skeleton3D` y `GEO_Char_Mage/Rig/Skeleton3D`.
3. Tras reimportar, Godot renombra el nodo esquelético único a `GeneralSkeleton` y los huesos mapeados a los nombres del perfil. Las pistas de animación quedan apuntando a `%GeneralSkeleton:<Bone>` (nodo único), por lo que la misma `AnimationLibrary` puede aplicarse a otro personaje importado con el mismo perfil.
4. Para compartir clips: extraer/deduplicar las `Animation` de origen a una `AnimationLibrary`, asignarla con el mismo nombre a ambos `AnimationPlayer` (`add_animation_library("shared", lib)`) y reproducir `shared/idle`, `shared/walk`, `shared/talk`. La librería se construye una vez y se comparte como recurso.
5. `gltf/embedded_image_handling`: 0 = descartar, 1 = extraer PNG junto al GLB, 2 = incrustar como Basis Universal, 3 = incrustar sin comprimir. Usamos **2** para no generar PNG sidecar con nombres fuera de la convención del repo.
6. Si el rig está en A-pose puede requerir `retarget/rest_fixer/fix_silhouette`; los KayKit usados están en T-pose y el import con el `BoneMap` + renombrado por defecto funcionó sin pasos manuales.

### Mapa KayKit → perfil humanoid

`assets/rigs/res_rig_kaykit_humanoid.tres` mapea los huesos disponibles: `root→Root`, `hips→Hips`, `spine→Spine`, `chest→Chest`, `head→Head`, `upperarm.l/.r`, `lowerarm.l/.r`, `wrist.l/.r` (como manos), `upperleg.l/.r`, `lowerleg.l/.r`, `foot.l/.r`, `toes.l/.r`. KayKit no tiene `Neck`/clavículas/dedos separados; no son necesarios para el retargeting básico de los clips usados.

## KayKit Character Pack: Adventurers 1.0 (CC0)

- Fuente oficial: https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0 (commit `672074b73ba276876a19e8816ecdc5241817ab47`).
- Licencia: CC0 1.0 (`KAYKIT_ADVENTURERS_LICENSE.txt` copiado a `games/retro_rpg/assets_src/pipeline3d/`).
- Descargas usadas (se guardan en `builds/downloads/kaykit-adventurers-1.0/`, ignorado por Git; el pipeline las descarga/verifica si faltan):
  - `Knight.glb` 3.5 MB — SHA256 `60428e3abc09ba83e595d256e3af8c5c976b46cdae599f0802fc82b4a3445168`
  - `Mage.glb` 3.5 MB — SHA256 `cf898585da33fab50c724d31605fb931eb2912e6d2280092141e98ca81ad507d`
  - `LICENSE.txt` — SHA256 `ae322141814056dda0deea7540d74c41d87aee1da319977cd1bd84ee5a923629`
- Cada personaje trae 75–76 animaciones humanoides; el pipeline conserva `Idle`, `Walking_A` e `Interact` y los renombra `idle`, `walk` y `talk` (KayKit no tiene un clip llamado literalmente «Talk»; `Interact` es el gesto de conversación usado como `talk`).
- Los GLB originales se procesan en Blender: se eliminan accesorios de arma/escudo/libro y el objeto auxiliar de forma de hueso `Icosphere`, se normaliza altura a 1.75 m con pivote en pies, Mage se exporta sin animaciones y Knight con los 3 clips en pistas NLA. El resultado pesa ~375 KB + ~250 KB frente a ~7 MB de fuentes.

## Alternativas comparadas antes de descargar

| Fuente | Licencia | Contenido / acceso | Decisión |
|---|---|---|---|
| **KayKit Adventurers** | CC0 1.0 | 5 personajes riggeados y animados, 75+ clips compartidos, glTF, repo oficial GitHub accesible, sin cuenta | **Elegida** para el mini-reto: un solo repo y rig humanoide común, cero fricción de licencia/descarga |
| Quaternius Universal Animation Library / Universal Base Characters | CC0; 2 packs nuevos con QAL | 120+ clips (Standard gratuito ~43 visibles), personajes aparte; descarga por itch/Godot Asset Store o espejo comunitario | Muy buena opción futura para ampliar clips; no necesaria para esta prueba y con distribución menos directa que KayKit |
| Mixamo | Términos Adobe, sin redistribución | Auto-rigging + miles de clips, requiere cuenta/navegador | Rechazada para pipeline reproducible offline; útil solo como referencia manual |
| Kenney Animated Characters | CC0 | Muestra gratuita con 1 modelo/4 skins/3 clips | Insuficiente para 2 personajes + habla/gesto |
| glTF Sample Assets (Khronos) | Variada | Modelos de prueba y rigs, clips limitados | Útil para tests de formato, no para personajes estilizados del juego |

## Recursos de ComfyUI/3D locales

- ComfyUI Legion-IA (`http://legion:8000`) se usa para storyboards/texturas 2D con FLUX.2 Klein (`scripts/tools/comfyui_storyboard.py`, `comfyui_phase1_assets.py`).
- La ruta **Image-to-3D local** (Hunyuan3D, TripoSR, InstantMesh, ComfyUI-3D-Pack) **no está instalada ni validada todavía**; no se asume disponible. Cuando se añada, su salida deberá pasar por el mismo pipeline de limpieza/normalización de Blender y revisión VLM. No pedir a un LLM que «esculpa» anatomía desde cero en Python.

## Verificación local

- `python scripts/tools/pipeline3d_regenerate.py --background-blender` → `PIPELINE3D_OK`.
- `godot --headless --path games/retro_rpg/godot-projects/real-politics --scene res://scenes/scn_pipeline3d_smoke.tscn -- --autotest` → `PIPELINE3D_SMOKE_OK building_parts=34 atlas_materials=1 car_parts=13 wheels=4 wheels_spin=true beacon_spin=true humans=2 shared_clips=idle,walk,talk retarget=GeneralSkeleton`.
- Informes VLM: `builds/reviews/pipeline3d_scene_v1.md` (detectó texto cortado/solapamientos) y `pipeline3d_scene_v2.md` (sin defectos graves tras corregir composición).


## Marcelino: modelo propio con esqueleto compatible y animación filtrada

- `msh_char_marcelino_lod00.glb` usa un armature propio de 19 huesos con los nombres KayKit (`root, hips, spine, chest, head, upperarm.l/r, ...`) para reutilizar `res_rig_kaykit_humanoid.tres` y el mismo `retarget/bone_map` en `PATH:GEO_Char_Marcelino/Rig/Skeleton3D`. Godot lo reimporta como `GeneralSkeleton` con huesos renombrados (`Root`, `LeftUpperArm`, ...).
- Como el rig de Marcelino no tiene los huesos auxiliares/IK de KayKit, `tests/marcelino_setup.gd` filtra las pistas de `idle/walk/talk` a los 19 huesos presentes y guarda `assets/animations/res_anim_humanoid_core.tres` (51 pistas). Se asigna a un `AnimationPlayer` hijo con `root_node = ..` y se reproduce `shared/idle`.
- `scn_marcelino_showcase.tscn` valida el resultado (`MARCELINO_SHOWCASE_OK bones=19 clips=idle,walk,talk model=Marcelino`) y permite captura retrato con `MARCELINO_SCREENSHOT`.
