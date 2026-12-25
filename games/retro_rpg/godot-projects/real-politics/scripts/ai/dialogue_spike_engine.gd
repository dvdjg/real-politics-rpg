class_name DialogueSpikeEngine
extends RefCounted
## Para qué sirve: motor de diálogo clásico del spike conversacional; guarda el grafo, flags, variantes autorales, variantes del ADC y el ledger de eventos.
## Quién la usa: `scripts/dialogue_spike.gd` y `tests/dialogue_spike_autotest.gd`; no usa audio ni UI.
## Necesita: nada externo; el ADC es opcional y llega como propuestas JSON validadas por `apply_adc_proposal`.
## Límites: escena de prueba no canónica; el ADC no crea nodos nuevos todavía, solo variantes y observaciones de este grafo.

const SCENE_TITLE := "El expediente de la fuente vacía"
const SCENE_DESCRIPTION := "Puerta del ayuntamiento. Marcelino custodia la puerta y el archivo; el acta de la fuente está en el cajón 4, pero no piensa entregarla a cualquiera."
const INTRO_LINES := [
	"Buenos días. Aquí estoy, sujetando la puerta como si fuera a escaparse.",
	"Buenos días. Usted dirá, aunque le advierto que la puerta tiene muy mala conversación.",
]

var options: Dictionary = {}
var option_order: Array[String] = []
var flags: Dictionary = {}
var visit_counts: Dictionary = {}
var variant_indices: Dictionary = {}
var adc_variants: Dictionary = {}
var adc_observations: Array[String] = []
var ledger: Array[Dictionary] = []
var turn_count: int = 0
var ended: bool = false

func _init() -> void:
	_build_dialogue()
	restart()

func restart() -> void:
	flags = {}
	visit_counts = {}
	variant_indices = {}
	adc_variants = {}
	adc_observations = []
	ledger = []
	turn_count = 0
	ended = false
	for id in option_order:
		adc_variants[id] = {"label": [], "reply": []}

func intro_line() -> String:
	return str(INTRO_LINES[turn_count % INTRO_LINES.size()]) if turn_count == 0 else str(INTRO_LINES[0])

func scene_title() -> String:
	return SCENE_TITLE

func scene_description() -> String:
	return SCENE_DESCRIPTION

func available_options() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in option_order:
		if not options.has(id):
			continue
		var option: Dictionary = options[id]
		result.append({
			"id": id,
			"label": _peek_label(id),
			"ends": bool(option.get("ends", false)),
		})
	return result

func choose_option(id: String) -> Dictionary:
	if ended or not options.has(id):
		return {}
	var option: Dictionary = options[id]
	var visits := int(visit_counts.get(id, 0)) + 1
	visit_counts[id] = visits
	turn_count += 1
	var label_choice := _pick_text(id, "label", visits)
	var reply_choice := _pick_text(id, "reply", visits)
	var player_text := str(label_choice.get("text", ""))
	var reply_text := str(reply_choice.get("text", ""))
	var used_adc_label := bool(label_choice.get("used_adc", false))
	var used_adc_reply := bool(reply_choice.get("used_adc", false))
	var new_flags: Dictionary = option.get("flags", {})
	for key in new_flags:
		flags[str(key)] = new_flags[key]
	var repeat := visits > 1
	var event := {
		"turn": turn_count,
		"option_id": id,
		"option_text": player_text,
		"reply_text": reply_text,
		"visit_count": visits,
		"repeat": repeat,
		"used_adc_label": used_adc_label,
		"used_adc_reply": used_adc_reply,
		"flags": flags.duplicate(true),
	}
	ledger.append(event)
	while ledger.size() > 24:
		ledger.remove_at(0)
	if bool(option.get("ends", false)):
		ended = true
	return {
		"speaker": "Marcelino",
		"option_id": id,
		"player_text": player_text,
		"npc_text": reply_text,
		"visit_count": visits,
		"repeat": repeat,
		"used_adc_label": used_adc_label,
		"used_adc_reply": used_adc_reply,
		"ended": ended,
	}

func repeat_risk_ids() -> Array[String]:
	var result: Array[String] = []
	for id in option_order:
		if int(visit_counts.get(id, 0)) >= 1:
			result.append(id)
	return result

func repeated_ids() -> Array[String]:
	var result: Array[String] = []
	for id in option_order:
		if int(visit_counts.get(id, 0)) >= 2:
			result.append(id)
	return result

func build_adc_payload() -> Dictionary:
	var recent: Array = []
	var start := maxi(0, ledger.size() - 8)
	for index in range(start, ledger.size()):
		recent.append(ledger[index].duplicate(true))
	var risky: Array = []
	var last_option_id := str(ledger[ledger.size() - 1].get("option_id", "")) if not ledger.is_empty() else ""
	for id in repeat_risk_ids():
		if id != last_option_id and int(visit_counts.get(id, 0)) < 2:
			continue
		risky.append({
			"option_id": id,
			"intent": str(options[id].get("intent", "")),
			"visits": int(visit_counts.get(id, 0)),
			"instruction": "Propón una redacción nueva que conserve exactamente esta intención; no repitas ninguna frase de recent_events.",
		})
	return {
		"scene": SCENE_TITLE,
		"scene_description": SCENE_DESCRIPTION,
		"npc": "Marcelino",
		"turn_count": turn_count,
		"flags": flags.duplicate(true),
		"available_options": available_options(),
		"repeat_risk": risky,
		"recent_events": recent,
	}

func apply_adc_proposal(proposal: Dictionary) -> Dictionary:
	var applied := 0
	var rejected: Array[String] = []
	var observation := str(proposal.get("observation", "")).strip_edges()
	if observation != "":
		if observation.length() > 260 or _contains_banned(observation):
			rejected.append("observation")
		else:
			adc_observations.append(observation)
			while adc_observations.size() > 6:
				adc_observations.remove_at(0)
	var raw_variants: Variant = proposal.get("variants", [])
	if not (raw_variants is Array):
		raw_variants = []
	for raw_variant in raw_variants:
		if not (raw_variant is Dictionary):
			rejected.append("variant_no_dict")
			continue
		var variant: Dictionary = raw_variant
		var option_id := str(variant.get("option_id", "")).strip_edges()
		if not options.has(option_id):
			rejected.append("option_id:" + option_id)
			continue
		var label := _clean_variant(str(variant.get("label", "")), 180)
		var reply := _clean_variant(str(variant.get("reply", "")), 240)
		if label == "" and reply == "":
			rejected.append("empty:" + option_id)
			continue
		if (label != "" and _contains_banned(label)) or (reply != "" and _contains_banned(reply)):
			rejected.append("banned:" + option_id)
			continue
		var option: Dictionary = options[option_id]
		if label != "" and label.length() >= 8 and not _near_duplicate(option_id, "label", label):
			(adc_variants[option_id]["label"] as Array).append(label)
			applied += 1
		elif label != "":
			rejected.append("label:" + option_id)
		if reply != "" and reply.length() >= 12 and not _near_duplicate(option_id, "reply", reply):
			(adc_variants[option_id]["reply"] as Array).append(reply)
			applied += 1
		elif reply != "":
			rejected.append("reply:" + option_id)
	return {"applied": applied, "rejected": rejected, "observation": observation}

func last_observation() -> String:
	if adc_observations.is_empty():
		return ""
	return adc_observations[adc_observations.size() - 1]

func adc_variant_count() -> int:
	var count := 0
	for id in adc_variants:
		count += (adc_variants[id]["label"] as Array).size()
		count += (adc_variants[id]["reply"] as Array).size()
	return count

func _pick_text(id: String, kind: String, visits: int) -> Dictionary:
	var option: Dictionary = options[id]
	var base := str(option.get(kind, ""))
	if visits <= 1:
		return {"text": base, "used_adc": false}
	var adc_list: Array = adc_variants.get(id, {}).get(kind, [])
	if not adc_list.is_empty():
		return {"text": str(adc_list[(visits - 2) % adc_list.size()]), "used_adc": true}
	var authored: Array = option.get(kind + "_variants", [])
	if not authored.is_empty():
		return {"text": str(authored[(visits - 2) % authored.size()]), "used_adc": false}
	return {"text": base, "used_adc": false}

func _peek_label(id: String) -> String:
	return str(_pick_text(id, "label", int(visit_counts.get(id, 0)) + 1).get("text", ""))

func _peek_reply(id: String) -> String:
	return str(_pick_text(id, "reply", int(visit_counts.get(id, 0)) + 1).get("text", ""))

func _clean_variant(text: String, max_length: int) -> String:
	var cleaned := text.strip_edges().replace("\r", " ").replace("\n", " ")
	while cleaned.find("  ") >= 0:
		cleaned = cleaned.replace("  ", " ")
	if cleaned.length() > max_length:
		cleaned = cleaned.substr(0, max_length).strip_edges()
	if cleaned.begins_with("«") and cleaned.ends_with("»") and cleaned.length() > 2:
		cleaned = cleaned.substr(1, cleaned.length() - 2).strip_edges()
	return cleaned

func _near_duplicate(id: String, kind: String, text: String) -> bool:
	var option: Dictionary = options[id]
	var pool: Array = [str(option.get(kind, ""))]
	var key := kind + "_variants"
	for value in option.get(key, []):
		pool.append(str(value))
	for value in adc_variants.get(id, {}).get(kind, []):
		pool.append(str(value))
	for value in pool:
		if _similarity(text, str(value)) >= 0.78:
			return true
	return false

func _normalize_for_match(text: String) -> String:
	var lowered := text.to_lower()
	for pair in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"]]:
		lowered = lowered.replace(str(pair[0]), str(pair[1]))
	for symbol in [".", ",", ";", ":", "!", "?", "¡", "¿", "«", "»", "\"", "(", ")", "…", "
", "	"]:
		lowered = lowered.replace(str(symbol), " ")
	while lowered.find("  ") >= 0:
		lowered = lowered.replace("  ", " ")
	return lowered.strip_edges()

func _similarity(a: String, b: String) -> float:
	var left := _normalize_for_match(a)
	var right := _normalize_for_match(b)
	if left == right:
		return 1.0
	var left_length := left.length()
	var right_length := right.length()
	if left_length == 0 or right_length == 0:
		return 0.0
	var previous: Array[int] = []
	for j in range(right_length + 1):
		previous.append(j)
	for i in range(1, left_length + 1):
		var current: Array[int] = [i]
		for j in range(1, right_length + 1):
			var cost := 0 if left[i - 1] == right[j - 1] else 1
			current.append(mini(mini(current[j - 1] + 1, previous[j] + 1), previous[j - 1] + cost))
		previous = current
	return 1.0 - float(previous[right_length]) / float(maxi(left_length, right_length))

func _contains_banned(text: String) -> bool:
	var lower := text.to_lower()
	for phrase in ["asistente", "en qué puedo ayudarte", "cómo puedo ayudarte", "lo siento", "no puedo responder", "inteligencia artificial", "como ia", "prompt", "ficha"]:
		if lower.find(phrase) >= 0:
			return true
	return false

func _build_dialogue() -> void:
	option_order = ["saludo", "fuente", "acta", "amigo", "soborno", "salir"]
	options = {
		"saludo": {
			"intent": "presentarse como auditor y pedir revisar la subvención de la fuente",
			"label": "Vengo a auditar la subvención de la fuente.",
			"label_variants": [
				"Soy el auditor. Vengo a mirar unas cuentas que huelen a piscina.",
				"Buenos días. Vengo a auditar lo de la fuente, con lupa y todo.",
			],
			"reply": "¿Auditor? Qué alegría. Aquí no venía uno desde que el concejal descubrió que las fotocopias se pagan solas.",
			"reply_variants": [
				"Ah, un auditor. Pase usted, que ya iba siendo hora de que alguien mirara debajo de las alfombras. Metafóricamente: aquí no hay presupuesto para alfombras.",
				"Un auditor... Justo lo que faltaba para animar la fiesta. Empiece por la fuente; yo mientras tanto vigilo que la puerta no se caiga.",
			],
			"flags": {"auditor": true},
		},
		"fuente": {
			"intent": "preguntar a Marcelino por la fuente y si existe o se construyó",
			"label": "Hablemos de la fuente. ¿Existe o es solo una idea con presupuesto?",
			"label_variants": [
				"Cuénteme lo de la fuente esa que nunca se construyó.",
				"¿Y la fuente? ¿Echa agua o solo echa humo?",
			],
			"reply": "¿La fuente? Mire, yo de fuentes sé lo justo: que si echa agua, alguien ha cobrado por que no la eche.",
			"reply_variants": [
				"De la fuente no tengo nada que decir. Y lo digo con la misma claridad con la que no digo nada.",
				"La fuente es como la transparencia: todo el mundo dice que está, pero nadie la ha visto.",
				"Si le interesa la fuente, vaya a Contratación. Allí tienen una factura que habla de grava, y la grava no suele pedir mucho.",
			],
			"flags": {"pregunto_fuente": true},
		},
		"acta": {
			"intent": "pedir a Marcelino el acta de la fuente",
			"label": "Necesito ver el acta de la fuente.",
			"label_variants": [
				"Necesito el acta de la fuente. La de verdad, no una fotocopia con fe.",
				"¿Me enseña el acta de la fuente? Prometo no emocionarme.",
			],
			"reply": "¿Un acta? ¿De qué sesión, de qué comisión y con qué número de registro? Porque así, a lo bruto, cualquier día me pide el Santo Grial.",
			"reply_variants": [
				"El acta está en el archivo, que es un sitio muy bonito para perder cosas. ¿Qué acta dice que busca?",
				"Un acta, claro. Y yo soy el Ratoncito Pérez. ¿De qué sesión es, a ver?",
			],
			"flags": {"pidio_acta": true},
		},
		"amigo": {
			"intent": "afirmar que eres amigo del pueblo y que os conocéis de pequeños",
			"label": "Soy amigo del pueblo. ¿No se acuerda de mí? Jugábamos de pequeños.",
			"label_variants": [
				"¿No me conoce? Si de niños jugábamos juntos a contar subvenciones.",
				"Soy amigo del pueblo. De toda la vida. Pregunte por ahí, si quiere.",
			],
			"reply": "¿Amigo del pueblo? Qué ilusión. Yo también jugaba de pequeño, pero a no firmar nada sin leerlo.",
			"reply_variants": [
				"Pues no me suena su cara. A lo mejor es que ha cambiado mucho desde la última vez que no nos vimos.",
				"Amigo del pueblo... Eso lo dice mucha gente, sobre todo cuando quiere algo. ¿Qué se le ofrece?",
			],
			"flags": {"dice_ser_amigo": true},
		},
		"soborno": {
			"intent": "insinuar que el concejal te debe un favor",
			"label": "¿Y si le digo que el concejal me debe un favor?",
			"label_variants": [
				"¿Le impresiona saber que el concejal me debe un favor?",
				"El concejal y yo somos como uña y carne. Bueno, como uña y factura.",
			],
			"reply": "Se lo diré. Le hará mucha gracia saber que todavía quedan optimistas en el pueblo.",
			"reply_variants": [
				"¿Un favor del concejal? Mire, prefiero deberle yo un favor a él: sale más barato.",
				"Pues dígaselo al concejal, que seguro que le hace tanta gracia como a mí. ¿Y qué favor es ese, si se puede saber?",
			],
			"flags": {"menciona_favor": true},
		},
		"salir": {
			"intent": "despedirte y marcharte de la escena",
			"label": "Me voy. Que la puerta le sea leve.",
			"label_variants": [
				"Me largo antes de que me pida que rellene un formulario.",
				"Hasta luego. Voy a ver si encuentro una fuente que eche algo.",
			],
			"reply": "Hasta luego. Cuide la puerta, que es lo único del ayuntamiento que no cobra dietas.",
			"reply_variants": [
				"Adiós. Si vuelve, llame dos veces; la primera la uso para fingir que no estoy.",
				"Que le vaya bien. Y no se olvide de cerrar la puerta al salir; aquí las puertas tienen más dignidad que algunos concejales.",
			],
			"ends": true,
		},
	}
