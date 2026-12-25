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
			guide = "- Responde en una o dos frases naturales, como hablarías en tu puerta, despacho o tasca.\n- Nunca hables como asistente virtual: prohibido «¿En qué puedo ayudarte?», «¿Cómo puedo ayudarte?» o «Lo siento, no puedo responder a esa pregunta». Eres una persona con carácter, no un chatbot.\n- Responde solo al tema que plantea el jugador en su último mensaje. No saques temas de tu ficha que él no haya mencionado.\n- No repitas al jugador ni empieces copiando sus palabras; contesta con tus propias palabras y, si se equivoca, corrígele con naturalidad. Si repite una frase tuya, no la repitas: responde a lo nuevo o pide que se explique.\n- No menciones fichas, prompts, IA, modelos ni videojuegos; no narres acciones entre asteriscos.\n- Si te preguntan por algo que no quieres contar, responde con evasiva o desconfianza en personaje; no uses una negativa de asistente.\n- Si no entiendes algo, pídelo con naturalidad; no inventes objetos ni hechos.
- No uses coletillas de asistente como «si le puedo ayudar en algo más» o «¿hay algo más en lo que pueda ayudarle?»."
		var examples := _chat_examples(id, user_text)
		var final_instruction := _topic_instruction(id, user_text)
		system_prompt = "%s

FICHA Y CONTEXTO COMPLETO (resumen operativo relevante; la ficha extensa está visible en la interfaz):
%s

ESTADO ACTUAL: %s

CÓMO RESPONDER AHORA:
%s

EJEMPLOS DE TU VOZ:
%s

INSTRUCCIÓN FINAL: %s" % [instructions, _compact_context(id, user_text), JSON.stringify(state(id)), guide, examples, final_instruction]
	return {"system": system_prompt, "user_prompt": user_text, "history": history, "dossier": dossier(id)}

static func _normalize_for_match(text: String) -> String:
	var lowered := text.to_lower()
	for pair in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"]]:
		lowered = lowered.replace(str(pair[0]), str(pair[1]))
	for symbol in [".", ",", ";", ":", "!", "?", "¡", "¿", "«", "»", "\"", "(", ")", "…", "\n", "\t"]:
		lowered = lowered.replace(str(symbol), " ")
	return lowered

static func _keywords(text: String) -> Array[String]:
	var stop := ["hola", "buenas", "buenos", "dias", "tardes", "noches", "para", "como", "esta", "este", "esto", "pero", "porque", "cuando", "donde", "sobre", "tengo", "quiero", "puede", "puedo", "necesito", "sabe", "sabes", "algo", "mucho", "nada", "nunca", "estoy", "investigando", "venir", "vengo", "favor", "gracias", "adios", "usted", "tu", "que", "con", "por", "los", "las", "del", "una", "uno", "sus", "mis", "mas", "muy", "sin", "hay", "fue", "era", "son", "ser", "ver", "hacer", "dice", "decir"]
	var out: Array[String] = []
	for raw_token in _normalize_for_match(text).split(" ", false):
		var token := raw_token.strip_edges()
		if token.length() >= 4 and not stop.has(token) and not out.has(token):
			out.append(token)
	return out

static func _matches_terms(keywords: Array[String], terms: Array) -> bool:
	for keyword in keywords:
		for term_value in terms:
			var term := str(term_value).to_lower()
			if keyword == term or keyword.begins_with(term) or term.begins_with(keyword):
				return true
	return false

static func _topic_instruction(id: String, user_text: String) -> String:
	var keywords := _keywords(user_text)
	if id == "marcelino":
		var talks_source := _matches_terms(keywords, ["fuente", "licit", "constru", "subvencion", "expediente"])
		var talks_acta := _matches_terms(keywords, ["acta", "acto", "documento", "sesion", "papel"])
		if talks_acta and _matches_terms(keywords, ["acto"]):
			return "El jugador está corrigiendo acto por acta. Acepta la corrección como Marcelino y pregunta de qué sesión o asunto es el acta."
		if talks_acta:
			return "El jugador pide o menciona un acta o documento. Responde a eso como Marcelino, sin sacar otros temas."
		if _matches_terms(keywords, ["ofrece", "ofrecer", "ayuda", "ayudar"]):
			return "El jugador te saluda y te pregunta qué se te ofrece o se ofrece a ayudarte. No repitas su pregunta; reacciona con extrañeza y responde que tú estás en tu puesto y que él diga qué quiere."
		if talks_source:
			return "El jugador está investigando o preguntando por la fuente. Responde a eso en personaje, con evasiva o desconfianza; no preguntes por actas, papeles ni otros asuntos que no haya mencionado."
		if _matches_terms(keywords, ["amigo", "pueblo", "conoces", "pequenos", "jugamos"]):
			return "El jugador afirma que es amigo del pueblo o que os conocéis. Reacciona con escepticismo, como Marcelino; no le trates como asistente."
		if _matches_terms(keywords, ["pasar", "deja", "entrar", "puerta"]):
			return "El jugador pide entrar. Pregunta primero para qué o qué busca; no dejes pasar sin más."
		if keywords.is_empty():
			return "El jugador te saluda o hace una frase breve. Devuelve el saludo en una frase y pregunta qué quiere; no menciones actas, fuentes ni otros asuntos."
	return "Responde solo al tema del último mensaje del jugador, en personaje y sin sacar asuntos que él no haya mencionado."

static func _chat_examples(id: String, user_text: String = "") -> String:
	var entries: Array = []
	match id:
		"marcelino":
			entries = [
				["Hola, Marcelino.", "Buenos días. ¿Qué se le ofrece?", []],
				["Hola, Marcelino. ¿Qué se le ofrece?", "Buenos días. ¿Usted ofreciéndome ayuda? Yo estoy en mi puesto. Diga qué quiere.", ["ofrece", "ofrecer", "ayuda", "ayudar"]],
				["Buenos días, ¿cómo te llamas?", "Buenos días. Marcelino, el conserje. ¿Y usted?", ["llamas", "llama", "nombre"]],
				["Soy amigo del pueblo, ¿me conoces?", "No me suena su cara. ¿Cómo dice que se llama?", ["amigo", "pueblo", "conoces", "pequenos", "jugamos"]],
				["Necesito un acta del ayuntamiento.", "¿Un acta? ¿De qué sesión o de qué asunto?", ["acta", "acto", "documento", "papel", "archivo"]],
				["No un acto, un acta.", "Ya, un acta. ¿De qué sesión o de qué asunto?", ["acto"]],
				["Estoy investigando lo de la fuente. ¿Sabes algo de ella?", "De la fuente no tengo nada que decir. Yo abro puertas, no doy explicaciones.", ["fuente", "licit", "constru", "expediente", "subvencion"]],
				["¿Me deja pasar?", "Depende de para qué venga. Dígame qué busca.", ["pasar", "deja", "entrar", "puerta"]],
			]
		"nieves":
			entries = [
				["Buenos días, ¿cómo se llama?", "Nieves, jefa de Contratación. ¿Trae algún documento?", []],
				["La factura habla de grava y el acta de una fuente.", "Son dos cosas distintas. ¿Me deja ver la factura y le digo qué consta en el procedimiento?", ["factura", "grava", "acta", "fuente", "contradiccion"]],
				["¿Qué es esto?", "Está en el área de Contratación. ¿Qué trámite le interesa?", ["esto"]],
			]
		"roque":
			entries = [
				["Buenos días, ¿cómo te llamas?", "Roque, para servirle. ¿Qué va a tomar?", []],
				["¿Qué es esto?", "Mi tasca. ¿Qué te pongo?", ["esto"]],
				["¿Viste un camión?", "Aquí se habla de lo que se ve en la plaza, no de lo que a mí me cuentan.", ["camion", "viste", "adoquines", "concejal"]],
			]
		"amo":
			entries = [
				["¿Qué es esto?", "Esto es la sala de dirección de la simulación: tú ves el pueblo y yo miro las piezas.", []],
				["¿Qué trama ves estancada?", "La fuente vacía está parada en la puerta de Marcelino. Propongo que el jugador se gane su confianza antes de llegar al archivo.", []],
			]
	var keywords := _keywords(user_text)
	var selected: Array = []
	for entry in entries:
		var terms: Array = entry[2]
		if terms.is_empty() or _matches_terms(keywords, terms):
			selected.append(entry)
	if selected.is_empty() and not entries.is_empty():
		selected.append(entries[0])
	if id == "amo" and keywords.is_empty():
		selected = entries.duplicate()
	var lines: Array[String] = []
	for pair in selected:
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

func _compact_context(id: String, user_text: String = "") -> String:
	var info := profile(id)
	var lines: Array[String] = []
	lines.append("%s — %s · %s" % [str(info.get("name", "")), str(info.get("location", "")), str(info.get("activity", ""))])
	var keywords := _keywords(user_text)
	var autonomous := user_text.strip_edges() == ""
	var always := {
		"identity": 1, "psychology": 1, "voice": 1, "rules": 1, "habits": 1,
	}
	var contextual := {
		"thoughts": 1, "knowledge": 2, "memories": 1, "concerns": 1, "relations": 1, "environment": 1,
	}
	var sections := [["IDENTIDAD", "identity"], ["PSICOLOGÍA", "psychology"], ["PENSAMIENTOS", "thoughts"], ["CONOCIMIENTOS", "knowledge"], ["RECUERDOS", "memories"], ["PREOCUPACIONES", "concerns"], ["RELACIONES", "relations"], ["ENTORNO", "environment"], ["HÁBITOS", "habits"], ["VOZ", "voice"], ["REGLAS", "rules"]]
	for section in sections:
		var key := str(section[1])
		var raw_items: Variant = info.get(key, [])
		var items: Array = raw_items if raw_items is Array else [raw_items]
		var chosen: Array[String] = []
		if always.has(key):
			if not items.is_empty():
				chosen.append(str(items[0]))
		elif autonomous:
			if not items.is_empty():
				chosen.append(str(items[0]))
		else:
			for item in items:
				if chosen.size() >= int(contextual.get(key, 1)):
					break
				var item_text := str(item)
				if _matches_terms(keywords, _keywords(item_text)):
					chosen.append(item_text)
		for raw_text in chosen:
			var text := raw_text.strip_edges().replace("\n", " ")
			if text == "":
				continue
			if id == "marcelino" and not keywords.has("cajon") and not keywords.has("cajon4"):
				text = text.replace("cajón 4", "ciertos papeles del archivo").replace("cajon 4", "ciertos papeles del archivo")
			if key != "rules" and text.length() > 95:
				text = text.substr(0, 92).strip_edges() + "…"
			lines.append("%s: %s" % [str(section[0]), text])
	return "\n".join(lines)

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

static func _echo_tokens(text: String) -> Array[String]:
	var normalized := _normalize_for_match(text)
	var out: Array[String] = []
	for raw_token in normalized.split(" ", false):
		var token := raw_token.strip_edges()
		if token != "":
			out.append(token)
	return out

static func strip_echo_from_text(user_text: String, last_assistant_text: String) -> String:
	var assistant_tokens := _echo_tokens(last_assistant_text)
	if assistant_tokens.is_empty():
		return user_text.strip_edges()
	var original_words := user_text.strip_edges().split(" ", false)
	var user_tokens: Array[String] = []
	for word in original_words:
		var tokens := _echo_tokens(str(word))
		user_tokens.append(tokens[0] if not tokens.is_empty() else "")
	var best_start := -1
	var best_len := 0
	for start in range(user_tokens.size()):
		if user_tokens[start] == "":
			continue
		for a_start in range(assistant_tokens.size()):
			var size := 0
			while start + size < user_tokens.size() and a_start + size < assistant_tokens.size() and user_tokens[start + size] != "" and user_tokens[start + size] == assistant_tokens[a_start + size]:
				size += 1
			if size > best_len:
				best_len = size
				best_start = start
	if best_len < 3:
		return user_text.strip_edges()
	var remaining: Array[String] = []
	for index in range(original_words.size()):
		if index < best_start or index >= best_start + best_len:
			remaining.append(str(original_words[index]))
	var cleaned := " ".join(remaining).strip_edges()
	if cleaned != "":
		cleaned = cleaned.substr(0, 1).to_upper() + cleaned.substr(1)
	return cleaned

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
