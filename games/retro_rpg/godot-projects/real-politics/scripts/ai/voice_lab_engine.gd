class_name VoiceLabEngine
extends RefCounted
## Para qué sirve: estado, historiales, contexto completo y prompts del laboratorio de voz con varios NPC, Amo del Calabozo y modelo directo.
## Quién la usa: `voice_lab.gd`; construye prompts libres para `NativeLLMBackend.chat_free` y actualiza estado autónomo de cada personaje.
## Necesita: `VoiceLabProfiles` y un backend con `chat_free`; no muta el mundo oficial.
## Límites: trama de laboratorio no canónica; el historial se guarda en memoria de sesión; no hace validación de acciones de juego (es chat libre).

var profiles: Dictionary = {}
var states: Dictionary = {}
var histories: Dictionary = {}
var active_id: String = "marcelino"

func _init() -> void:
	profiles = VoiceLabProfiles.get_profiles()
	for id in profiles:
		var profile: Dictionary = profiles[id]
		states[id] = {
			"location": str(profile.get("location", "")),
			"activity": str(profile.get("activity", "")),
			"thought": str(profile.get("thought", "")),
			"memory_notes": [],
		}
		histories[id] = []

func context_ids() -> Array[String]:
	return ["marcelino", "nieves", "roque", "amo", "modelo"]

func select_context(id: String) -> bool:
	if not profiles.has(id):
		return false
	active_id = id
	return true

func profile(id: String = "") -> Dictionary:
	var key := id if id != "" else active_id
	return profiles.get(key, {})

func state(id: String = "") -> Dictionary:
	var key := id if id != "" else active_id
	return states.get(key, {})

func dossier(id: String = "") -> String:
	var key := id if id != "" else active_id
	return VoiceLabProfiles.format_dossier(profile(key), state(key))

func history_lines(id: String, max_messages: int = 10) -> String:
	var history: Array = histories.get(id, [])
	var lines: Array[String] = []
	var start := maxi(0, history.size() - max_messages)
	for index in range(start, history.size()):
		var entry: Dictionary = history[index]
		var speaker := "Jugador" if str(entry.get("role", "")) == "user" else str(profile(id).get("name", "NPC"))
		lines.append("%s: %s" % [speaker, str(entry.get("content", ""))])
	return "\n".join(lines)

func history_entries(id: String, max_messages: int = 6) -> Array:
	var out: Array = []
	var history: Array = histories.get(id, [])
	var start := maxi(0, history.size() - max_messages)
	for index in range(start, history.size()):
		var entry: Dictionary = history[index]
		out.append({"role": str(entry.get("role", "user")), "content": str(entry.get("content", ""))})
	return out

func world_summary() -> String:
	var parts: Array[String] = []
	for id in ["marcelino", "nieves", "roque"]:
		var st := state(id)
		parts.append("%s en %s, %s; piensa: %s" % [str(profile(id).get("name", id)), str(st.get("location", "")), str(st.get("activity", "")), str(st.get("thought", ""))])
	return "Estado del laboratorio (no canónico): " + " | ".join(parts)

func build_chat_prompt(id: String, user_text: String) -> Dictionary:
	var info := profile(id)
	var kind := str(info.get("kind", "npc"))
	var history := history_entries(id, 6)
	var system_prompt := ""
	if kind == "direct":
		system_prompt = "Eres un asistente de IA local. No interpretas ningún personaje. Estás en un laboratorio de voz de un CRPG político que prueba reconocimiento de voz (STT), síntesis de voz (TTS) y diálogo con NPCs. Responde en español, de forma clara, natural y breve, en una o dos frases. Contesta exactamente a lo que se te pregunta, sin repetir la pregunta ni empezar copiando las palabras del usuario. No menciones etiquetas, fichas ni razonamiento. Si no sabes algo, dilo con naturalidad."
	else:
		var speaker := "Amo del Calabozo" if kind == "amo" else str(info.get("name", id))
		var instructions := ""
		var guide := ""
		if kind == "amo":
			instructions = "Eres el Amo del Calabozo, meta-agente de dirección de este CRPG político, y eres plenamente consciente de tu papel. Hablas desde fuera de la ficción con el jugador/desarrollador: puedes analizar la escena, los NPC, las tramas, proponer quests o eventos y explicar qué validaría el host. No afirmes que has cambiado el mundo si no consta."
			guide = "- Responde en español, en primera persona, en dos o tres frases claras y concretas.\n- Contesta directamente a lo que se te pregunta; no repitas ni devuelvas la pregunta.\n- Puedes hablar del juego y de tu papel de director, pero no inventes cambios de estado que no consten.\n- Si faltan datos, dilo o pregúntalos."
		else:
			instructions = "Eres %s, una persona real de este mundo (no un asistente). Hablas en español, en primera persona, con tu voz, tus sesgos, tus recuerdos y tus límites." % speaker
			guide = "- Responde en una o dos frases naturales, como hablarías en tu puerta, despacho o tasca.\n- Nunca hables como asistente virtual: prohibido «¿En qué puedo ayudarte?», «¿Cómo puedo ayudarte?» o «Lo siento, no puedo responder a esa pregunta». Eres una persona con carácter, no un chatbot.\n- No repitas al jugador ni empieces copiando sus palabras; contesta con tus propias palabras y, si se equivoca, corrígele con naturalidad.\n- No menciones fichas, prompts, IA, modelos ni videojuegos; no narres acciones entre asteriscos.\n- Si te preguntan por algo que no quieres contar, responde con evasiva o desconfianza en personaje; no uses una negativa de asistente.\n- Si no entiendes algo, pídelo con naturalidad; no inventes objetos ni hechos."
		var examples := _chat_examples(id)
		system_prompt = "%s\n\nFICHA Y CONTEXTO COMPLETO (resumen operativo de todas las secciones; la ficha extensa está visible en la interfaz):\n%s\n\nESTADO ACTUAL: %s\n\nCÓMO RESPONDER AHORA:\n%s\n\nEJEMPLOS DE TU VOZ:\n%s" % [instructions, _compact_context(id), JSON.stringify(state(id)), guide, examples]
	return {"system": system_prompt, "user_prompt": user_text, "history": history, "dossier": dossier(id)}

static func _chat_examples(id: String) -> String:
	var exchanges: Array = []
	match id:
		"marcelino":
			exchanges = [
				["Buenos días, ¿cómo te llamas?", "Buenos días. Marcelino, el conserje. ¿Y usted?"],
				["Hola, Marcelino.", "Buenos días. ¿Qué se le ofrece?"],
				["Soy amigo del pueblo, ¿me conoces?", "No me suena su cara. ¿Cómo dice que se llama?"],
				["Necesito un acta del ayuntamiento.", "¿Un acta? ¿De qué sesión o de qué asunto?"],
				["No un acto, un acta.", "Ya, un acta. ¿De qué sesión o de qué asunto?"],
				["Es sobre la fuente esa que se mandó construir. ¿Sabes algo de ella?", "De la fuente no tengo nada que decir. Si busca un acta, primero dígame cuál."],
				["¿Me deja pasar?", "Depende de para qué venga. Dígame qué busca."],
			]
		"nieves":
			exchanges = [
				["Buenos días, ¿cómo se llama?", "Nieves, jefa de Contratación. ¿Trae algún documento?"],
				["La factura habla de grava y el acta de una fuente.", "Son dos cosas distintas. ¿Me deja ver la factura y le digo qué consta en el procedimiento?"],
				["¿Qué es esto?", "Está en el área de Contratación. ¿Qué trámite le interesa?"],
			]
		"roque":
			exchanges = [
				["Buenos días, ¿cómo te llamas?", "Roque, para servirle. ¿Qué va a tomar?"],
				["¿Qué es esto?", "Mi tasca. ¿Qué te pongo?"],
				["¿Viste un camión?", "Aquí se habla de lo que se ve en la plaza, no de lo que a mí me cuentan."],
			]
		"amo":
			exchanges = [
				["¿Qué es esto?", "Esto es la sala de dirección de la simulación: tú ves el pueblo y yo miro las piezas."],
				["¿Qué trama ves estancada?", "La fuente vacía está parada en la puerta de Marcelino. Propongo que el jugador se gane su confianza antes de llegar al archivo."],
			]
	var lines: Array[String] = []
	for pair in exchanges:
		lines.append("Jugador: %s" % str(pair[0]))
		lines.append("%s: %s" % [str(status_name(id)), str(pair[1])])
	return "\n".join(lines) if not lines.is_empty() else "(responde con naturalidad y sin repetir la pregunta)"

static func status_name(id: String) -> String:
	if id == "amo":
		return "Amo del Calabozo"
	var info: Dictionary = VoiceLabProfiles.get_profiles().get(id, {})
	return str(info.get("name", id))

static func strip_speaker_prefix(name: String, text: String) -> String:
	var cleaned := text.strip_edges()
	var labels: Array[String] = [name, "Asistente", "Modelo directo", "Jugador", "Usuario", "Marcelino", "Nieves", "Roque", "Amo del Calabozo"]
	for _pass in range(3):
		var changed := false
		for label_value in labels:
			for separator_value in [":", " :"]:
				var prefix: String = str(label_value) + str(separator_value)
				if cleaned.to_lower().begins_with(prefix.to_lower()):
					cleaned = cleaned.substr(prefix.length()).strip_edges()
					changed = true
		if not changed:
			break
	if cleaned.begins_with("«") and cleaned.ends_with("»") and cleaned.length() > 2:
		cleaned = cleaned.substr(1, cleaned.length() - 2).strip_edges()
	return cleaned

func _compact_context(id: String) -> String:
	var info := profile(id)
	var lines: Array[String] = []
	lines.append("%s — %s" % [str(info.get("name", "")), str(info.get("scene_title", ""))])
	lines.append("Escena: %s" % str(info.get("scene_description", "")))
	var limits := {
		"identity": 1, "psychology": 1, "thoughts": 1, "knowledge": 1, "memories": 1,
		"concerns": 1, "relations": 1, "environment": 1, "habits": 1, "voice": 1, "rules": 1,
	}
	for section in [["IDENTIDAD", "identity"], ["PSICOLOGÍA", "psychology"], ["PENSAMIENTOS", "thoughts"], ["CONOCIMIENTOS", "knowledge"], ["RECUERDOS", "memories"], ["PREOCUPACIONES", "concerns"], ["RELACIONES", "relations"], ["ENTORNO", "environment"], ["HÁBITOS", "habits"], ["VOZ", "voice"], ["REGLAS", "rules"]]:
		var key := str(section[1])
		var raw: Variant = info.get(key, [])
		var items: Array = raw if raw is Array else [raw]
		var count := 0
		for item in items:
			if count >= int(limits.get(key, 2)):
				break
			var text := str(item).strip_edges().replace("
", " ")
			if text == "":
				continue
			if key != "rules" and text.length() > 85:
				text = text.substr(0, 82).strip_edges() + "…"
			lines.append("%s: %s" % [str(section[0]), text])
			count += 1
	return "
".join(lines)

func build_autonomous_prompt(id: String) -> Dictionary:
	var info := profile(id)
	var compact := _compact_context(id)
	var kind := str(info.get("kind", "npc"))
	var instructions := ""
	if kind == "amo":
		instructions = "Eres el Amo del Calabozo, consciente de tu papel de director. Decide una intervención autónoma (propose_event, propose_quest, review, observe o no_op). Responde SOLO con JSON válido, sin markdown, con action, location, activity, thought y dialogue; el dialogue es tu propuesta breve para el registro."
	elif kind == "direct":
		instructions = "Canal directo del modelo. Elige una acción autónoma de prueba (think, observe o wait). Responde SOLO con JSON válido, sin markdown: action, location, activity, thought, dialogue."
	else:
		instructions = "Eres %s y actúas por tu cuenta, como un jugador controlado por IA. Decide una acción autónoma coherente con tu personalidad, conocimientos, hábitos, relaciones y estado actual: move, inspect, talk, wait o think. Responde SOLO con un objeto JSON válido, sin markdown, con las claves: action, location, activity, thought, dialogue (frase breve o vacío)." % str(info.get("name", id))
	var system_prompt := "%s

TU FICHA Y CONTEXTO:
%s

HISTORIAL RECIENTE:
%s" % [instructions, compact, history_lines(id, 6)]
	var user_prompt := "Estado actual: %s
Toma una decisión autónoma y responde solo con el JSON." % JSON.stringify(state(id))
	return {"system": system_prompt, "user_prompt": user_prompt, "dossier": dossier(id)}

func record_exchange(id: String, user_text: String, assistant_text: String) -> void:
	var history: Array = histories.get(id, [])
	history.append({"role": "user", "content": user_text})
	history.append({"role": "assistant", "content": assistant_text})
	while history.size() > 12:
		history.remove_at(0)
	histories[id] = history
	if states.has(id):
		var notes: Array = states[id].get("memory_notes", [])
		var short_user := user_text.substr(0, 90)
		var short_reply := assistant_text.substr(0, 120)
		notes.append("Dijo «%s» → respondí «%s»" % [short_user, short_reply])
		while notes.size() > 8:
			notes.remove_at(0)
		states[id]["memory_notes"] = notes

func apply_autonomous_result(id: String, raw_text: String) -> Dictionary:
	var cleaned := raw_text.strip_edges()
	var first := cleaned.find("{")
	var last := cleaned.rfind("}")
	if first >= 0 and last > first:
		cleaned = cleaned.substr(first, last - first + 1)
	var result := _parse_first_json_object(cleaned)
	if result.is_empty():
		result = _parse_key_value_lines(raw_text)
	var action := str(result.get("action", "think")).strip_edges()
	var location := str(result.get("location", "")).strip_edges()
	var activity := str(result.get("activity", "")).strip_edges()
	var thought := str(result.get("thought", "")).strip_edges()
	var dialogue := str(result.get("dialogue", "")).strip_edges()
	var valid_locations := ["Puerta del ayuntamiento", "Despacho de Contratación", "Tasca de la plaza", "Sala de dirección", "Canal directo"]
	if location == "" or not (location in valid_locations):
		location = str(state(id).get("location", ""))
	if activity == "":
		activity = str(state(id).get("activity", ""))
	if thought == "":
		thought = "Voy a %s." % location if action == "move" else "Decido %s desde %s." % [action, location]
	if states.has(id):
		states[id]["location"] = location
		states[id]["activity"] = activity
		states[id]["thought"] = thought
		var notes: Array = states[id].get("memory_notes", [])
		notes.append("Acción autónoma (%s): %s" % [action, (dialogue if dialogue != "" else thought).substr(0, 140)])
		while notes.size() > 8:
			notes.remove_at(0)
		states[id]["memory_notes"] = notes
	var history: Array = histories.get(id, [])
	history.append({"role": "assistant", "content": "[turno autónomo %s] %s" % [action, dialogue if dialogue != "" else thought]})
	while history.size() > 12:
		history.remove_at(0)
	histories[id] = history
	return {"action": action, "location": location, "activity": activity, "thought": thought, "dialogue": dialogue, "parsed": not result.is_empty(), "raw": raw_text}

func _parse_key_value_lines(text: String) -> Dictionary:
	var parsed := {}
	for raw_line in text.replace("
", "").split("
"):
		var line := raw_line.strip_edges()
		while line.begins_with("-") or line.begins_with("*"):
			line = line.substr(1).strip_edges()
		var separator := line.find(":")
		if separator <= 0:
			continue
		var key := line.substr(0, separator).strip_edges().to_lower()
		if not (key in ["action", "location", "activity", "thought", "dialogue"]):
			continue
		var value := line.substr(separator + 1).strip_edges()
		if value.begins_with("\"") and value.ends_with("\"") and value.length() >= 2:
			value = value.substr(1, value.length() - 2)
		parsed[key] = value
	return parsed

func _parse_first_json_object(text: String) -> Dictionary:
	var start := text.find("{")
	if start < 0:
		return {}
	for index in range(start + 1, text.length()):
		if text[index] != "}":
			continue
		var candidate := text.substr(start, index - start + 1)
		var parsed: Variant = JSON.parse_string(candidate)
		if parsed is Dictionary:
			return parsed
	return {}

func report_data() -> Dictionary:
	var profile_texts := {}
	for id in profiles:
		profile_texts[id] = dossier(id)
	return {
		"active": active_id,
		"states": states.duplicate(true),
		"histories": histories.duplicate(true),
		"dossiers": profile_texts,
		"world": world_summary(),
	}
