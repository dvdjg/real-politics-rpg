extends SceneTree
## Para qué sirve: smoke sin UI del cargador de NPCs Markdown del lore a CharacterProfile.
## Quién la usa: `scripts/run_tests.ps1`/`.sh` y CI; detecta frontmatter roto o campos imprescindibles vacíos.
## Necesita: `res://data/lore_npcs/*.md` generados por `scripts/tools/export_lore_npcs.py`.
## Límites: no ejecuta LLM ni valida coherencia narrativa; solo el mapeo estructural y recuentos.

func _initialize() -> void:
	var profiles := NpcLoreLoader.load_directory("res://data/lore_npcs")
	var errors: Array[String] = []
	if profiles.size() < 10:
		errors.append("se esperaban al menos 10 NPCs, hay %d" % profiles.size())
	var total_memories := 0
	var total_relations := 0
	var found_bonifacio := false
	for profile in profiles:
		if profile == null:
			errors.append("perfil nulo")
			continue
		for field_name in ["id", "display_name", "faction", "ideology", "public_role", "hidden_agenda"]:
			if str(profile.get(field_name)).strip_edges() == "":
				errors.append("%s sin %s" % [profile.id, field_name])
		if profile.id == "npc_bonifacio":
			found_bonifacio = true
			if profile.subjective_memory.is_empty() and profile.memory_stream.is_empty():
				errors.append("Bonifacio sin memoria subjetiva")
		total_memories += profile.memory_stream.size()
		total_relations += profile.relationships.size()
	if not found_bonifacio:
		errors.append("no se cargó npc_bonifacio")
	if total_memories == 0 or total_relations == 0:
		errors.append("no se cargaron memorias o relaciones del lore")
	if errors.is_empty():
		print("NPC_LORE_LOADER_OK count=%d memories=%d relations=%d sample=npc_bonifacio" % [profiles.size(), total_memories, total_relations])
		quit(0)
		return
	push_error("NPC_LORE_LOADER_FAIL: " + "; ".join(errors))
	quit(1)
