class_name NpcLoreLoader
extends RefCounted
## Para qué sirve: carga perfiles de NPC desde Markdown con frontmatter del lore a CharacterProfile.
## Quién la usa: la aplicación nativa PC y el smoke de lore; permite pasar del vault a la simulación sin duplicar datos a mano.
## Necesita: archivos `.md` con frontmatter entre `---` (id, name, faction, social_class, ideology, public_role, hidden_agenda y campos opcionales).
## Límites: parser YAML deliberadamente mínimo (mapas, listas, escalares y bloques anidados del frontmatter); no interpreta el cuerpo Markdown ni valida reglas del lore.

static func load_directory(dir_path: String) -> Array[CharacterProfile]:
	var profiles: Array[CharacterProfile] = []
	var bundle_path := dir_path.path_join("profiles.json")
	if FileAccess.file_exists(bundle_path):
		var parsed_bundle: Variant = JSON.parse_string(FileAccess.get_file_as_string(bundle_path))
		if parsed_bundle is Dictionary:
			var bundle_entries: Variant = (parsed_bundle as Dictionary).get("npcs", [])
			if bundle_entries is Array:
				for entry in bundle_entries:
					if not (entry is Dictionary):
						continue
					var frontmatter_value: Variant = (entry as Dictionary).get("frontmatter", {})
					if not (frontmatter_value is Dictionary):
						continue
					var profile := _profile_from_data(frontmatter_value)
					if profile != null and profile.id.strip_edges() != "":
						profiles.append(profile)
	if not profiles.is_empty():
		return profiles
	var file_paths: Array[String] = []
	var directory := DirAccess.open(dir_path)
	if directory != null:
		for file_name in directory.get_files():
			if file_name.ends_with(".md"):
				file_paths.append(dir_path.path_join(file_name))
	if file_paths.is_empty():
		var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir_path.path_join("manifest.json")))
		if manifest is Dictionary:
			var manifest_entries: Variant = (manifest as Dictionary).get("npcs", [])
			if manifest_entries is Array:
				for entry in manifest_entries:
					if entry is Dictionary:
						var relative_file := str((entry as Dictionary).get("file", ""))
						if relative_file != "":
							file_paths.append("res://" + relative_file)
	file_paths.sort()
	for path in file_paths:
		var profile := load_file(path)
		if profile != null:
			profiles.append(profile)
	return profiles

static func load_file(path: String) -> CharacterProfile:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	var data := parse_frontmatter(text)
	if data.is_empty() or str(data.get("id", "")).strip_edges() == "":
		return null
	return _profile_from_data(data)

static func parse_frontmatter(markdown_text: String) -> Dictionary:
	var clean := markdown_text.replace("\r\n", "\n").replace("\r", "\n")
	if clean.begins_with("\ufeff"):
		clean = clean.substr(1)
	if not clean.begins_with("---"):
		return {}
	var first_newline := clean.find("\n")
	if first_newline < 0:
		return {}
	var end_index := clean.find("\n---", first_newline)
	if end_index < 0:
		return {}
	var yaml_text := clean.substr(first_newline + 1, end_index - first_newline - 1)
	var tokens: Array[Dictionary] = []
	for line in yaml_text.split("\n"):
		var stripped := line.strip_edges()
		if stripped == "" or stripped.begins_with("#"):
			continue
		var indent := line.length() - line.lstrip(" ").length()
		tokens.append({"indent": indent, "text": line.substr(indent)})
	if tokens.is_empty():
		return {}
	var position := [0]
	var parsed: Variant = _parse_block(tokens, position)
	return parsed if parsed is Dictionary else {}

static func _parse_block(tokens: Array[Dictionary], position: Array) -> Variant:
	var base_indent := int(tokens[position[0]]["indent"])
	var first_text := str(tokens[position[0]]["text"])
	if first_text.begins_with("- "):
		return _parse_list(tokens, position, base_indent)
	return _parse_map(tokens, position, base_indent)

static func _parse_map(tokens: Array[Dictionary], position: Array, indent: int) -> Dictionary:
	var result: Dictionary = {}
	while position[0] < tokens.size():
		var token: Dictionary = tokens[position[0]]
		var token_indent := int(token["indent"])
		var text := str(token["text"])
		if token_indent < indent:
			break
		if token_indent > indent:
			position[0] += 1
			continue
		if text.begins_with("- "):
			break
		var colon := text.find(":")
		if colon < 0:
			position[0] += 1
			continue
		var key := _clean_scalar(text.substr(0, colon))
		var value_text := text.substr(colon + 1).strip_edges()
		position[0] += 1
		if value_text != "":
			result[key] = _clean_scalar(value_text)
		elif position[0] < tokens.size() and int(tokens[position[0]]["indent"]) > indent:
			result[key] = _parse_block(tokens, position)
		elif position[0] < tokens.size() and int(tokens[position[0]]["indent"]) == indent and str(tokens[position[0]]["text"]).begins_with("- "):
			result[key] = _parse_block(tokens, position)
		else:
			result[key] = ""
	return result

static func _parse_list(tokens: Array[Dictionary], position: Array, indent: int) -> Array:
	var result: Array = []
	while position[0] < tokens.size():
		var token: Dictionary = tokens[position[0]]
		var token_indent := int(token["indent"])
		var text := str(token["text"])
		if token_indent < indent or not text.begins_with("- "):
			break
		if token_indent > indent:
			position[0] += 1
			continue
		var item_text := text.substr(2).strip_edges()
		position[0] += 1
		var colon := item_text.find(":")
		if colon < 0:
			result.append(_clean_scalar(item_text))
			continue
		var item_map: Dictionary = {}
		var key := _clean_scalar(item_text.substr(0, colon))
		var value_text := item_text.substr(colon + 1).strip_edges()
		if value_text != "":
			item_map[key] = _clean_scalar(value_text)
		elif position[0] < tokens.size() and int(tokens[position[0]]["indent"]) > indent:
			item_map[key] = _parse_block(tokens, position)
		else:
			item_map[key] = ""
		if position[0] < tokens.size() and int(tokens[position[0]]["indent"]) > indent:
			var extra = _parse_block(tokens, position)
			if extra is Dictionary:
				for extra_key in extra:
					item_map[extra_key] = extra[extra_key]
		result.append(item_map)
	return result

static func _profile_from_data(data: Dictionary) -> CharacterProfile:
	var profile := CharacterProfile.new()
	profile.id = str(data.get("id", "")).strip_edges()
	profile.display_name = str(data.get("name", "")).strip_edges()
	profile.faction = str(data.get("faction", "")).strip_edges()
	profile.social_class = str(data.get("social_class", "")).strip_edges()
	profile.ideology = str(data.get("ideology", "")).strip_edges()
	profile.public_role = str(data.get("public_role", "")).strip_edges()
	profile.hidden_agenda = str(data.get("hidden_agenda", "")).strip_edges()
	profile.trauma_foundational = str(data.get("trauma_fundacional", "")).strip_edges()
	profile.self_deception = str(data.get("autoengaño", "")).strip_edges()
	profile.crossed_family_relations = str(data.get("relaciones_familiares_cruzadas", "")).strip_edges()
	profile.future_desire = str(data.get("anhelo_futuro", "")).strip_edges()
	profile.evolution_arc = str(data.get("evolution", "")).strip_edges()
	profile.seed_narrative = str(data.get("seed_narrative", profile.evolution_arc)).strip_edges()
	profile.work_activities = _split_text_list(str(data.get("work_activities", "")))
	profile.ideas = _split_text_list(str(data.get("ideas", "")))
	profile.seed_version = 1
	profile.current_location_id = "pueblo"
	profile.current_activity = str(profile.work_activities[0]) if not profile.work_activities.is_empty() else ""
	profile.is_active = false
	var objective_value: Variant = data.get("objective_history", [])
	if objective_value is Array:
		for entry in objective_value:
			if entry is Dictionary:
				profile.objective_history.append((entry as Dictionary).duplicate(true))
	var subjective_value: Variant = data.get("subjective_memory", {})
	if subjective_value is Dictionary:
		var past_events: Variant = (subjective_value as Dictionary).get("past_events", [])
		if past_events is Array:
			var memory_index := 0
			for entry in past_events:
				if not (entry is Dictionary):
					continue
				var content := str((entry as Dictionary).get("perceived_truth", "")).strip_edges()
				var bias := str((entry as Dictionary).get("emotional_bias", "")).strip_edges()
				if content == "":
					continue
				var memory := MemoryItem.new()
				memory.id = "mem_%s_%d" % [profile.id, memory_index]
				memory.kind = "episodic"
				memory.content = content if bias == "" else "%s (%s)" % [content, bias]
				memory.importance = 5
				memory.emotional_valence = _bias_valence(bias)
				profile.add_memory(memory)
				memory_index += 1
	var relations_value: Variant = data.get("relationships", [])
	if relations_value is Array:
		for entry in relations_value:
			if not (entry is Dictionary):
				continue
			var target_id := str((entry as Dictionary).get("target_npc", "")).strip_edges()
			if target_id == "":
				continue
			var relation := profile.get_or_create_relation(target_id)
			relation.public_perception = str((entry as Dictionary).get("perceived_relation", (entry as Dictionary).get("public_status", ""))).strip_edges()
			relation.private_perception = str((entry as Dictionary).get("private_status", "")).strip_edges()
	var impact_value: Variant = data.get("city_builder_impact", {})
	if impact_value is Dictionary:
		profile.city_builder_impact = (impact_value as Dictionary).duplicate(true)
	return profile

static func _split_text_list(raw_text: String) -> PackedStringArray:
	var items := PackedStringArray()
	if raw_text.strip_edges() == "":
		return items
	for part in raw_text.replace(";", ",").split(",", false):
		var cleaned := part.strip_edges()
		if cleaned != "":
			items.append(cleaned)
	return items

static func _bias_valence(bias: String) -> float:
	var lower := bias.to_lower()
	for positive in ["orgullo", "gratitud", "lealtad", "esperanza", "alegría"]:
		if lower.find(positive) >= 0:
			return 0.25
	for negative in ["rencor", "indignación", "odio", "miedo", "vergüenza", "culpa"]:
		if lower.find(negative) >= 0:
			return -0.25
	return 0.0

static func _clean_scalar(raw_value: String) -> String:
	var value := raw_value.strip_edges()
	if value.length() >= 2 and ((value.begins_with("\"") and value.ends_with("\"")) or (value.begins_with("'") and value.ends_with("'"))):
		value = value.substr(1, value.length() - 2)
	return value
