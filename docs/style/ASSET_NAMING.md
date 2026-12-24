# Convención de nombres de assets

## Regla general

Siempre minúsculas, ASCII, `snake_case`, prefijo de dominio y sin sufijos tipo `_final`, `_v2`, `_copia`. Los nombres describen el asset, no el estado de trabajo. Los archivos importados/generados por Godot (`.import`, `.uid`) conservan su nombre derivado.

| Tipo | Patrón | Ejemplo |
|---|---|---|
| Escena Godot | `scn_<dominio>_<nombre>.tscn` | `scn_town_plaza_rumors.tscn` |
| Fuente Blender | `blend_<categoria>_<nombre>.blend` | `blend_bldg_courthouse.blend` |
| Modelo exportado | `msh_<categoria>_<nombre>_lod<NN>.glb` | `msh_bldg_courthouse_lod00.glb` |
| Textura / atlas | `tex_<dominio>_<uso>_<res>.png` | `tex_ui_portrait_npc_256.png` |
| Shader | `shd_<estilo>_<uso>.gdshader` | `shd_realistic_glass.gdshader` |
| Audio (SFX/TTS/STT/música) | `aud_<tipo>_<id>_<lang>.ogg` | `aud_tts_clerk_greeting_es.ogg` |
| Material Godot | `mat_<familia>_<acabado>.tres` | `mat_concrete_base.tres` |
| Datos / definiciones | `res_<dominio>_<nombre>.<ext>` | `res_town_courthouse.tres` |
| Storyboard / referencia visual | `sb_<dominio>_<tema>_v<NN>.png` en `assets_src/storyboards/` | `sb_town_marcelino_estados_v01.png` |

## Reglas Blender → Godot

- Pivote en la base (`z = 0` en el suelo del edificio/prop), escala aplicada `(1, 1, 1)` y transformaciones aplicadas antes de exportar.
- 1 unidad Blender = 1 metro (salvo excepciones de legibilidad táctil documentadas); exportar glTF con `+Y Up`.
- Un material/atlas por malla siempre que sea posible; materiales PBR compatibles con glTF; sin nodos procedurales no exportables.
- Colecciones de trabajo: `COL_*`; materiales `MAT_*`; objetos internos `GEO_*` (el archivo exportado usa `msh_*`). No exportar `COL_Blockout`, `COL_Trash` ni referencias.
- `assets_src/storyboards/` es la referencia previa al modelado (personajes, escenarios e interacciones); los storyboards usan `sb_<dominio>_<tema>_v<NN>.png` y `storyboard_manifest.json` registra prompt, semilla y modelo. El render final debe compararse contra el storyboard con QA visual (VLM local + revisión de la captura).
- Los `.blend`, workflows de ComfyUI y scripts de exportación viven en `games/retro_rpg/assets_src/`; los assets importados, en `games/retro_rpg/godot-projects/real-politics/assets/`.
- Ver la receta operativa en `.opencode/skills/blender-to-godot-glb/SKILL.md`.

## Excepciones legacy

No renombrar sin una tarea explícita de migración:

- `games/retro_rpg/godot-projects/real-politics/scenes/main.tscn` y `scripts/main.gd` (escena/script de humo).
- `icon.svg` del proyecto Godot.
- Archivos de lore existentes en `games/retro_rpg/characters/`, `world/`, `quests/` y `mechanics/`: siguen la convención descriptiva actual y su `id` estable está en el frontmatter; no se fuerza prefijo `npc_`/`quest_` retroactivamente.
- `addons/` (código de terceros) queda fuera de esta convención.

## Validación

`scripts/validate_style.py` comprueba las extensiones y rutas anteriores en `assets_src/`, `assets/`, `scenes/`, `shaders/` y `audio/`; los archivos que no cumplen hacen fallar el pre-commit y el CI.
