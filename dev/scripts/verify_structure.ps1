$required = @(
  "games\retro_rpg\templates\template_npc.md",
  "games\retro_rpg\templates\template_quest.md",
  "games\retro_rpg\templates\template_faction.md",
  "games\retro_rpg\templates\template_mechanic.md",
  "games\retro_rpg\characters\companions\ejemplo_npc_acompanante.md",
  "games\retro_rpg\quests\side_quests\ejemplo_mision_el_paripe.md",
  "games\retro_rpg\mechanics\legal_system\ejemplo_constitucion_ambigua.md",
  "games\retro_rpg\docs\decisions\arquitectura_ia_simulacion.md",
  "games\retro_rpg\docs\roadmaps\roadmap_mvp_simulacion_ia.md",
  "roadmaps\INDEX.md",
  "roadmaps\roadmap_general.md",
  "roadmaps\roadmap_ia_generativa_web_android.md",
  "roadmaps\roadmap_motor_ia_local_android_steamdeck.md",
  "games\retro_rpg\godot-projects\real-politics\project.godot",
  "games\retro_rpg\godot-projects\real-politics\export_presets.cfg",
  "games\retro_rpg\godot-projects\real-politics\scenes\main.tscn",
  "games\retro_rpg\godot-projects\real-politics\scripts\core\character_profile.gd",
  "games\retro_rpg\godot-projects\real-politics\scripts\ai\agent_decision_cycle.gd",
  "games\retro_rpg\godot-projects\real-politics\scripts\ai\director_agent.gd",
  "dev\HANDOFF.md",
  "dev\android.md",
  "dev\cpp.md",
  "dev\godot.md",
  "dev\legion_ia.md",
  "dev\mcp.md",
  "games\retro_rpg\docs\decisions\direccion_visual_perspectiva.md",
  "opencode.json",
  ".opencode\skills\npc-memory-contract\SKILL.md",
  ".opencode\skills\blender-to-godot-glb\SKILL.md",
  "games\retro_rpg\godot-projects\real-politics\scripts\ai\native_llm_backend.gd",
  "games\retro_rpg\godot-projects\real-politics\gdextension\scripts\build_llama_windows.ps1",
  "games\retro_rpg\godot-projects\real-politics\gdextension\src\native_llama_backend.cpp",
  "games\retro_rpg\godot-projects\real-politics\gdextension\src\native_llama_backend.h",
  "games\retro_rpg\godot-projects\real-politics\gdextension\SConstruct",
  "games\retro_rpg\godot-projects\real-politics\gdextension\real_politics.gdextension",
  "games\retro_rpg\godot-projects\real-politics\gdextension\src\native_core.cpp",
  "README.md"
)
$ok = $true
foreach ($f in $required) {
  if (Test-Path -LiteralPath $f) { Write-Output "OK  $f" } else { Write-Output "MISSING  $f"; $ok = $false }
}
if ($ok) { Write-Output "Estructura verificada correctamente." } else { exit 1 }
