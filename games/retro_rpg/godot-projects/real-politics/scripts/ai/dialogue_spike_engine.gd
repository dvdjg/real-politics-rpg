class_name DialogueSpikeEngine
extends RefCounted
## Para qué sirve: motor de la quest conversacional «El acta fuera de sitio»; gestiona tres NPCs, localizaciones, flags, variantes autorales/ADC, estancamiento y staging de objetos/NPCs.
## Quién la usa: `scripts/dialogue_spike.gd` y `tests/dialogue_spike_autotest.gd`; no usa audio ni UI.
## Necesita: nada externo; el ADC es opcional y llega como propuestas JSON validadas por `apply_adc_proposal`.
## Límites: escena de prueba no canónica; el staging usa slots lógicos de la escena y solo entidades registradas; el ADC no crea quests ni entidades nuevas.

const SCENE_TITLE := "El acta fuera de sitio"
const LOCATIONS := {
	"puerta": {"name": "Puerta del ayuntamiento"},
	"contratacion": {"name": "Despacho de Contratación"},
	"tasca": {"name": "Tasca de la plaza"},
}
const LOCATION_ORDER := ["puerta", "contratacion", "tasca"]
const NPC_NAMES := {"marcelino": "Marcelino", "nieves": "Nieves", "roque": "Roque"}
const OBJECT_NAMES := {"factura_grava": "Factura de grava", "acta_fuente": "Acta de la fuente"}
const OBJECT_LOCATIONS := {
	"mostrador_nieves": {"name": "mostrador de Nieves", "location": "contratacion"},
	"mostrador_marcelino": {"name": "mostrador de Marcelino", "location": "puerta"},
	"mostrador_roque": {"name": "barra de Roque", "location": "tasca"},
	"archivo": {"name": "archivo municipal", "location": ""},
}
const DERIVED_FLAGS := ["factura_visible", "nieves_presente", "marcelino_presente"]

var options_by_npc: Dictionary = {}
var flags: Dictionary = {}
var npc_locations: Dictionary = {}
var object_locations: Dictionary = {}
var current_location: String = "puerta"
var visit_counts: Dictionary = {}
var adc_variants: Dictionary = {}
var adc_observations: Array[String] = []
var ledger: Array[Dictionary] = []
var turn_count: int = 0
var stagnation_turns: int = 0
var staging_used: bool = false
var ended: bool = false

func _init() -> void:
	restart()

func restart() -> void:
	current_location = "puerta"
	npc_locations = {"marcelino": "puerta", "nieves": "contratacion", "roque": "tasca"}
	object_locations = {"factura_grava": "mostrador_nieves", "acta_fuente": "archivo"}
	flags = {}
	visit_counts = {}
	adc_variants = {}
	adc_observations = []
	ledger = []
	turn_count = 0
	stagnation_turns = 0
	staging_used = false
	ended = false
	_build_dialogue()
	_refresh_derived_flags()

func to_dict() -> Dictionary:
	return {
		"version": 1,
		"current_location": current_location,
		"flags": flags.duplicate(true),
		"npc_locations": npc_locations.duplicate(true),
		"object_locations": object_locations.duplicate(true),
		"visit_counts": visit_counts.duplicate(true),
		"adc_variants": adc_variants.duplicate(true),
		"adc_observations": adc_observations.duplicate(true),
		"ledger": ledger.duplicate(true),
		"turn_count": turn_count,
		"stagnation_turns": stagnation_turns,
		"staging_used": staging_used,
		"ended": ended,
		"options_by_npc": options_by_npc.duplicate(true),
	}

func from_dict(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != 1:
		return false
	var location := str(data.get("current_location", ""))
	if not LOCATIONS.has(location):
		return false
	var saved_options: Variant = data.get("options_by_npc")
	var saved_flags: Variant = data.get("flags")
	var saved_npc_locations: Variant = data.get("npc_locations")
	var saved_object_locations: Variant = data.get("object_locations")
	if not (saved_options is Dictionary) or not (saved_flags is Dictionary) or not (saved_npc_locations is Dictionary) or not (saved_object_locations is Dictionary):
		return false
	var observations: Array[String] = []
	var raw_observations: Variant = data.get("adc_observations", [])
	if raw_observations is Array:
		for item in raw_observations:
			observations.append(str(item))
	var loaded_ledger: Array[Dictionary] = []
	var raw_ledger: Variant = data.get("ledger", [])
	if raw_ledger is Array:
		for item in raw_ledger:
			if item is Dictionary:
				loaded_ledger.append((item as Dictionary).duplicate(true))
	restart()
	current_location = location
	flags = (saved_flags as Dictionary).duplicate(true)
	npc_locations = (saved_npc_locations as Dictionary).duplicate(true)
	object_locations = (saved_object_locations as Dictionary).duplicate(true)
	options_by_npc = (saved_options as Dictionary).duplicate(true)
	var saved_visits: Variant = data.get("visit_counts", {})
	visit_counts = (saved_visits as Dictionary).duplicate(true) if saved_visits is Dictionary else {}
	var saved_variants: Variant = data.get("adc_variants", {})
	adc_variants = (saved_variants as Dictionary).duplicate(true) if saved_variants is Dictionary else {}
	adc_observations = observations
	ledger = loaded_ledger
	turn_count = int(data.get("turn_count", 0))
	stagnation_turns = int(data.get("stagnation_turns", 0))
	staging_used = bool(data.get("staging_used", false))
	ended = bool(data.get("ended", false))
	_refresh_derived_flags()
	return true

func scene_title() -> String:
	return SCENE_TITLE

func location_name(location_id: String = "") -> String:
	var id := current_location if location_id == "" else location_id
	return str(LOCATIONS.get(id, {}).get("name", id))

func npcs_here() -> Array[String]:
	var result: Array[String] = []
	for npc_id in ["marcelino", "nieves", "roque"]:
		if str(npc_locations.get(npc_id, "")) == current_location:
			result.append(npc_id)
	return result

func objects_here() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for object_id in object_locations:
		var slot := str(object_locations[object_id])
		var slot_info: Dictionary = OBJECT_LOCATIONS.get(slot, {})
		if str(slot_info.get("location", "")) == current_location:
			result.append({"object_id": object_id, "name": str(OBJECT_NAMES.get(object_id, object_id)), "slot": slot, "slot_name": str(slot_info.get("name", slot))})
	return result

func available_options() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for npc_id in npcs_here():
		var npc_options: Dictionary = options_by_npc.get(npc_id, {})
		for option_id in npc_options:
			if _option_available(npc_id, str(option_id)):
				var key := "%s:%s" % [npc_id, str(option_id)]
				result.append({
					"id": key,
					"npc_id": npc_id,
					"option_id": str(option_id),
					"target": str(NPC_NAMES.get(npc_id, npc_id)),
					"label": _peek_text(npc_id, str(option_id), "label"),
					"kind": "dialogue",
				})
	for location_id in LOCATION_ORDER:
		if location_id == current_location:
			continue
		result.append({
			"id": "travel:" + location_id,
			"npc_id": "",
			"option_id": "",
			"target": "",
			"label": "Ir a %s" % location_name(location_id),
			"kind": "travel",
			"destination": location_id,
		})
	return result

func choose_option(option_key: String) -> Dictionary:
	if ended or option_key == "":
		return {}
	if option_key.begins_with("travel:"):
		var destination := option_key.substr(7)
		if not LOCATIONS.has(destination) or destination == current_location:
			return {}
		current_location = destination
		_refresh_derived_flags()
		turn_count += 1
		var travel_text := "Vas a %s." % location_name(destination)
		var travel_event := {"turn": turn_count, "kind": "travel", "destination": destination, "player_text": travel_text, "npc_text": "", "repeat": false, "progressed": false, "stagnation_turns": stagnation_turns}
		ledger.append(travel_event)
		_trim_ledger()
		return {"kind": "travel", "player_text": travel_text, "npc_text": "", "speaker": "", "destination": destination, "ended": false, "repeat": false, "used_adc_label": false, "used_adc_reply": false, "new_flags": [], "progressed": false, "stagnation_turns": stagnation_turns}
	var separator := option_key.find(":")
	if separator <= 0:
		return {}
	var npc_id := option_key.substr(0, separator)
	var option_id := option_key.substr(separator + 1)
	if not options_by_npc.has(npc_id) or not (options_by_npc[npc_id] as Dictionary).has(option_id):
		return {}
	if not _option_available(npc_id, option_id):
		return {}
	var option: Dictionary = options_by_npc[npc_id][option_id]
	var before_flags := flags.duplicate(true)
	var visits := int(visit_counts.get(option_key, 0)) + 1
	visit_counts[option_key] = visits
	turn_count += 1
	var label_choice := _pick_text(npc_id, option_id, "label", visits)
	var reply_choice := _pick_text(npc_id, option_id, "reply", visits)
	var player_text := str(label_choice.get("text", ""))
	var reply_text := str(reply_choice.get("text", ""))
	var effects: Dictionary = option.get("effects", {}) if option.get("effects", {}) is Dictionary else {}
	var effect_flags: Dictionary = effects.get("flags", {}) if effects.get("flags", {}) is Dictionary else {}
	for flag_key in effect_flags:
		flags[str(flag_key)] = effect_flags[flag_key]
	_refresh_derived_flags()
	var new_flags: Array[String] = []
	for flag_key in flags:
		if not before_flags.has(flag_key) or before_flags[flag_key] != flags[flag_key]:
			if not DERIVED_FLAGS.has(str(flag_key)):
				new_flags.append(str(flag_key))
	var progressed := not new_flags.is_empty()
	stagnation_turns = 0 if progressed else stagnation_turns + 1
	if bool(option.get("ends_scene", false)):
		ended = true
	var event := {
		"turn": turn_count,
		"kind": "dialogue",
		"npc_id": npc_id,
		"option_id": option_id,
		"option_key": option_key,
		"option_text": player_text,
		"reply_text": reply_text,
		"visit_count": visits,
		"repeat": visits > 1,
		"progressed": progressed,
		"new_flags": new_flags,
		"stagnation_turns": stagnation_turns,
		"used_adc_label": bool(label_choice.get("used_adc", false)),
		"used_adc_reply": bool(reply_choice.get("used_adc", false)),
		"flags": flags.duplicate(true),
	}
	ledger.append(event)
	_trim_ledger()
	return {
		"kind": "dialogue",
		"speaker": str(NPC_NAMES.get(npc_id, npc_id)),
		"npc_id": npc_id,
		"option_key": option_key,
		"option_id": option_id,
		"player_text": player_text,
		"npc_text": reply_text,
		"visit_count": visits,
		"repeat": visits > 1,
		"used_adc_label": bool(label_choice.get("used_adc", false)),
		"used_adc_reply": bool(reply_choice.get("used_adc", false)),
		"new_flags": new_flags,
		"progressed": progressed,
		"stagnation_turns": stagnation_turns,
		"ended": ended,
	}

func build_adc_payload() -> Dictionary:
	var recent: Array = []
	var start := maxi(0, ledger.size() - 10)
	for index in range(start, ledger.size()):
		var event: Dictionary = ledger[index]
		if str(event.get("kind", "")) == "dialogue":
			recent.append({
				"kind": "dialogue",
				"npc_id": str(event.get("npc_id", "")),
				"option_id": str(event.get("option_id", "")),
				"repeat": bool(event.get("repeat", false)),
				"visit_count": int(event.get("visit_count", 1)),
				"progressed": bool(event.get("progressed", false)),
				"stagnation_turns": int(event.get("stagnation_turns", 0)),
				"new_flags": event.get("new_flags", []),
			})
		else:
			recent.append({"kind": str(event.get("kind", "")), "destination": str(event.get("destination", ""))})
	var last_event: Dictionary = {}
	if not ledger.is_empty():
		var last_ledger: Dictionary = ledger[ledger.size() - 1]
		last_event = {
			"kind": str(last_ledger.get("kind", "")),
			"npc_id": str(last_ledger.get("npc_id", "")),
			"option_id": str(last_ledger.get("option_id", "")),
			"visit_count": int(last_ledger.get("visit_count", 1)),
			"repeat": bool(last_ledger.get("repeat", false)),
			"intent": str(options_by_npc.get(str(last_ledger.get("npc_id", "")), {}).get(str(last_ledger.get("option_id", "")), {}).get("intent", "")),
		}
	var risky: Array = []
	for npc_id in ["marcelino", "nieves", "roque"]:
		var npc_options: Dictionary = options_by_npc.get(npc_id, {})
		for option_id in npc_options:
			var key := "%s:%s" % [npc_id, str(option_id)]
			var visits := int(visit_counts.get(key, 0))
			if visits < 1:
				continue
			var option: Dictionary = npc_options[option_id]
			risky.append({
				"option_key": key,
				"npc_id": npc_id,
				"option_id": str(option_id),
				"intent": str(option.get("intent", "")),
				"visits": visits,
				"existing_label": str(option.get("label", "")),
				"existing_reply": str(option.get("reply", "")),
				"instruction": "Parafrasea ligeramente existing_label y existing_reply conservando la misma información y los mismos efectos; no añadas ni quites nombres, lugares, fechas, objetos o hechos.",
			})
	var npcs_payload: Array = []
	for npc_id in ["marcelino", "nieves", "roque"]:
		npcs_payload.append({"npc_id": npc_id, "name": str(NPC_NAMES[npc_id]), "location_id": str(npc_locations.get(npc_id, ""))})
	return {
		"scene": SCENE_TITLE,
		"current_location": current_location,
		"location_name": location_name(),
		"npcs": npcs_payload,
		"objects": object_locations.duplicate(true),
		"flags": flags.duplicate(true),
		"turn_count": turn_count,
		"stagnation_turns": stagnation_turns,
		"staging_used": staging_used,
		"allow_staging": _can_stage(),
		"available_options": available_options(),
		"repeat_risk": risky,
		"recent_events": recent,
		"last_event": last_event,
	}

func build_staging_test_proposal() -> Dictionary:
	if not _can_stage() or stagnation_turns < 4:
		return {}
	return {
		"diagnosis": "El jugador repite preguntas sin conseguir un dato nuevo; conviene forzar un careo con la factura delante de Marcelino.",
		"staging": {
			"place_objects": [{"object_id": "factura_grava", "location_id": "mostrador_marcelino"}],
			"place_npcs": [{"npc_id": "nieves", "location_id": "puerta"}],
			"reason": "Forzar un careo entre Nieves y Marcelino delante del jugador.",
		},
		"dialogue_patch": {
			"npc_id": "nieves",
			"option_id": "careo_factura",
			"label": "¿Esta es la factura de grava que firmó usted, Nieves?",
			"reply": "Sí, y no es la factura de ninguna fuente. Marcelino, ¿por qué está este papel en tu mostrador?",
			"intent": "confrontar a Nieves con la factura de grava delante de Marcelino",
			"requires_location": "puerta",
			"requires_flags": ["factura_visible", "nieves_presente"],
			"hide_if_flags": ["careo_abierto"],
			"effects": {"flags": {"careo_abierto": true}},
		},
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
	var rewrites: Variant = proposal.get("rewrites", proposal.get("variants", []))
	if rewrites is Array:
		for raw in rewrites:
			if not (raw is Dictionary):
				rejected.append("rewrite_no_dict")
				continue
			var rewrite: Dictionary = raw
			var npc_id := str(rewrite.get("npc_id", "")).strip_edges()
			var option_id := str(rewrite.get("option_id", "")).strip_edges()
			if not options_by_npc.has(npc_id) or not (options_by_npc[npc_id] as Dictionary).has(option_id):
				rejected.append("option:" + npc_id + ":" + option_id)
				continue
			var key := "%s:%s" % [npc_id, option_id]
			var label := _clean_variant(str(rewrite.get("label", "")), 180)
			var reply := _clean_variant(str(rewrite.get("reply", "")), 240)
			var option: Dictionary = options_by_npc[npc_id][option_id]
			var base_label := str(option.get("label", ""))
			var base_reply := str(option.get("reply", ""))
			if label != "" and label.length() >= 8 and not _contains_banned(label) and not _near_duplicate(npc_id, option_id, "label", label) and _preserves_content(base_label, label, 0.35):
				if not adc_variants.has(key):
					adc_variants[key] = {"label": [], "reply": []}
				(adc_variants[key]["label"] as Array).append(label)
				applied += 1
			elif label != "":
				rejected.append("label:" + key)
			if reply != "" and reply.length() >= 12 and not _contains_banned(reply) and not _near_duplicate(npc_id, option_id, "reply", reply) and _preserves_content(base_reply, reply, 0.4):
				if not adc_variants.has(key):
					adc_variants[key] = {"label": [], "reply": []}
				(adc_variants[key]["reply"] as Array).append(reply)
				applied += 1
			elif reply != "":
				rejected.append("reply:" + key)
	var staging: Variant = proposal.get("staging", null)
	if staging is Dictionary:
		var staging_result := _apply_staging(staging)
		applied += int(staging_result.get("applied", 0))
		for item in staging_result.get("rejected", []):
			rejected.append(str(item))
	var patch: Variant = proposal.get("dialogue_patch", null)
	if patch is Dictionary:
		var patch_result := _apply_dialogue_patch(patch)
		applied += int(patch_result.get("applied", 0))
		for item in patch_result.get("rejected", []):
			rejected.append(str(item))
	return {"applied": applied, "rejected": rejected, "observation": observation}

func last_observation() -> String:
	if adc_observations.is_empty():
		return ""
	return adc_observations[adc_observations.size() - 1]

func adc_variant_count() -> int:
	var count := 0
	for key in adc_variants:
		count += (adc_variants[key]["label"] as Array).size()
		count += (adc_variants[key]["reply"] as Array).size()
	return count

func staging_summary(staging: Dictionary) -> String:
	var parts: Array[String] = []
	var objects: Array = staging.get("place_objects", []) if staging.get("place_objects", []) is Array else []
	for item in objects:
		if item is Dictionary:
			var object_id := str(item.get("object_id", ""))
			var slot := str(item.get("location_id", ""))
			parts.append("%s queda en %s" % [str(OBJECT_NAMES.get(object_id, object_id)), str(OBJECT_LOCATIONS.get(slot, {}).get("name", slot))])
	var npcs: Array = staging.get("place_npcs", []) if staging.get("place_npcs", []) is Array else []
	for item in npcs:
		if item is Dictionary:
			var npc_id := str(item.get("npc_id", ""))
			var location_id := str(item.get("location_id", ""))
			parts.append("%s se traslada a %s" % [str(NPC_NAMES.get(npc_id, npc_id)), location_name(location_id)])
	if parts.is_empty():
		return ""
	return "El ADC interviene: " + "; ".join(parts) + "."

func _build_dialogue() -> void:
	options_by_npc = {
		"marcelino": {
			"m_presentarse": {
				"intent": "presentarse como auditor y pedir revisar la subvención de la fuente",
				"label": "Soy el auditor. Vengo a revisar la subvención de la fuente.",
				"label_variants": [
					"Buenos días. Soy el auditor de la subvención de la fuente.",
					"Vengo a auditar la subvención de la fuente. ¿Puedo pasar?",
				],
				"reply": "De acuerdo. Puede pasar, pero el acta de la fuente no está en el cajón 4: se la llevó Contratación hace semanas. Pregunte allí.",
				"reply_variants": [
					"Un auditor, claro. El acta de la fuente ya no está en el cajón 4; se la llevó Contratación. Pregunte en su despacho.",
					"Puede pasar. Le ahorro tiempo: el acta salió del cajón 4 hace semanas y la tiene Contratación.",
				],
				"effects": {"flags": {"auditor": true, "acta_desaparecida": true, "pista_contratacion": true}},
				"hide_if_flags": ["auditor"],
			},
			"m_pedir_acta": {
				"intent": "pedir a Marcelino el acta de la fuente",
				"label": "Necesito ver el acta de la fuente.",
				"label_variants": [
					"¿Me deja consultar el acta de la fuente?",
					"Vengo a por el acta de la fuente.",
				],
				"reply": "No está aquí. Se la llevó Nieves, de Contratación. Si quiere el acta, hable con ella.",
				"reply_variants": [
					"El cajón 4 está vacío. El acta se la llevó Nieves; tendrá que pedírsela en Contratación.",
					"Ya le digo: el acta no está en el archivo. La tiene Contratación.",
				],
				"effects": {"flags": {"pidio_acta": true, "pista_contratacion": true}},
			},
			"m_volver_con_pruebas": {
				"intent": "contar a Marcelino que Roque vio el camión y Nieves admite la discrepancia",
				"label": "Roque vio el camión y Nieves dice que el acta salió de aquí. ¿Qué pasó con ella?",
				"label_variants": [
					"Roque vio descargar adoquines y Nieves dice que el acta salió del archivo. ¿Se la entregó usted?",
					"Tengo el testimonio de Roque y la versión de Nieves. ¿Qué pasó con el acta?",
				],
				"reply": "Se la entregué a Nieves cuando vino a buscarla. Si ahora dice que no está, que enseñe el registro de salida.",
				"reply_variants": [
					"Nieves vino a por ella y se la di. Si dice que no la tiene, que firme un papel diciendo dónde la dejó.",
					"Yo se la entregué a Nieves. El acta salió de aquí con ella y con recibo.",
				],
				"requires_flags": ["testimonio_roque", "declaracion_nieves"],
				"effects": {"flags": {"marcelino_confirma_entrega": true, "pista_acta_nieves": true}},
				"hide_if_flags": ["marcelino_confirma_entrega"],
			},
			"m_final_denunciar": {
				"intent": "decidir denunciar el expediente en el registro",
				"label": "Voy a denunciar el expediente en el registro.",
				"label_variants": ["Voy a presentar una denuncia formal por el expediente.", "Esto lo denuncio en el registro."],
				"reply": "Haga lo que deba. Yo declararé que el acta salió de aquí con Nieves.",
				"reply_variants": ["Si lo lleva al registro, yo diré lo mismo que le he dicho: el acta se la llevó Nieves.", "Denúncielo. Yo no tengo nada que esconder."],
				"requires_any_flags": ["marcelino_confirma_entrega", "acta_recuperada"],
				"effects": {"flags": {"final_denuncia": true}},
				"ends_scene": true,
			},
			"m_final_negociar": {
				"intent": "decidir corregir el expediente sin escándalo",
				"label": "Vamos a corregir el expediente sin escándalo.",
				"label_variants": ["Propongo arreglar el expediente sin llevarlo a los tribunales.", "¿Y si lo corregimos por dentro?"],
				"reply": "Si Nieves devuelve el acta y queda registrada, yo firmo la entrega.",
				"reply_variants": ["Si el acta vuelve al archivo con un registro, yo lo doy por bueno.", "Tráigame el acta y un papel firmado por Nieves; el resto lo arreglamos."],
				"requires_any_flags": ["marcelino_confirma_entrega", "acta_recuperada"],
				"effects": {"flags": {"final_negociacion": true}},
				"ends_scene": true,
			},
			"m_final_publicar": {
				"intent": "decidir contar lo ocurrido a todo el pueblo",
				"label": "Esto tiene que saberlo todo el pueblo.",
				"label_variants": ["Voy a contar lo de la fuente en la plaza.", "Esto se tiene que saber en el pueblo."],
				"reply": "Empiece por la tasca de Roque. Allí se entera uno de todo antes que el alcalde.",
				"reply_variants": ["Cuéntelo en la tasca de Roque; en una hora lo sabrá todo el pueblo.", "Hable con Roque. Si él lo cuenta, nadie le pedirá un papel."],
				"requires_any_flags": ["marcelino_confirma_entrega", "acta_recuperada"],
				"effects": {"flags": {"final_publicacion": true}},
				"ends_scene": true,
			},
		},
		"nieves": {
			"n_preguntar_acta": {
				"intent": "preguntar a Nieves dónde está el acta de la fuente",
				"label": "¿Dónde está el acta de la fuente?",
				"label_variants": [
					"Necesito ver el acta de la fuente. ¿La tiene usted?",
					"Marcelino dice que el acta salió del archivo. ¿Dónde está?",
				],
				"reply": "El expediente está tramitado. Si el acta no está en el archivo, no es un asunto de mi departamento.",
				"reply_variants": [
					"Yo tramité el expediente que me llegó. Si falta el acta, pregunte en el archivo.",
					"El acta no está en mi despacho. Y si no está, no es cosa de Contratación.",
				],
				"effects": {"flags": {"nieves_defensiva": true}},
				"hide_if_flags": ["acta_recuperada"],
			},
			"n_presentar_factura": {
				"intent": "señalar a Nieves la contradicción entre la factura de grava y el acta de la fuente",
				"label": "La factura de grava no describe ninguna fuente.",
				"label_variants": [
					"Aquí dice «grava y adoquines». Eso no es una fuente.",
					"La factura habla de grava, no de una fuente recreativa.",
				],
				"reply": "La factura corresponde al material del contrato. Si hay una discrepancia con el acta, pregunte a Roque: él vio el camión.",
				"reply_variants": [
					"Esa factura describe el material suministrado. Si no coincide con el acta, hable con Roque; él vio lo que descargaron.",
					"No voy a discutir el contenido de una factura que no firmé. Pregunte en la tasca de Roque; allí lo vieron todo.",
				],
				"effects": {"flags": {"declaracion_nieves": true, "pista_roque": true}},
				"hide_if_flags": ["declaracion_nieves"],
			},
			"n_entregar_acta": {
				"intent": "pedir a Nieves que entregue el acta tras el careo",
				"label": "Nieves, entregue el acta y lo arreglamos.",
				"label_variants": [
					"Después de lo del mostrador, entregue el acta.",
					"Devuelva el acta al archivo y dejamos el asunto en una corrección.",
				],
				"reply": "La tengo en el despacho. La llevaré al archivo con el registro de salida.",
				"reply_variants": [
					"De acuerdo. Tengo el acta en el despacho; la devolveré al archivo con el registro correspondiente.",
					"Está bien. La entregaré y firmaré la salida; no quiero más sorpresas.",
				],
				"requires_flags": ["careo_abierto"],
				"effects": {"flags": {"acta_recuperada": true}},
				"hide_if_flags": ["acta_recuperada"],
			},
		},
		"roque": {
			"r_saludo": {
				"intent": "saludar a Roque y preguntar por el barrio",
				"label": "Buenas. ¿Qué se cuenta por aquí?",
				"label_variants": ["Buenos días. ¿Cómo va la tasca?", "Hola. ¿Se entera uno de algo por aquí?"],
				"reply": "Lo de siempre: gente que entra, gente que sale y nadie que pague a tiempo.",
				"reply_variants": ["Aquí se habla de todo y se sabe de poco. ¿Qué le trae?", "Lo normal: clientes con prisa y proveedores con más prisa todavía."],
				"effects": {},
			},
			"r_preguntar_camion": {
				"intent": "preguntar a Roque por el camión que descargó adoquines frente a la casa del concejal",
				"label": "Nieves dice que usted vio el camión. ¿Qué descargaron?",
				"label_variants": [
					"Vengo de parte de Nieves. ¿Qué descargó el camión?",
					"¿Vio descargar adoquines junto a la casa del concejal?",
				],
				"reply": "Adoquines. Los dejaron frente a la casa del concejal, no en la plaza. Ninguna fuente.",
				"reply_variants": [
					"Adoquines, cajas de adoquines. En la casa del concejal. De una fuente, ni rastro.",
					"Sí: adoquines. Y no los descargaron en la plaza, sino enfrente de la casa del concejal.",
				],
				"requires_flags": ["pista_roque"],
				"effects": {"flags": {"testimonio_roque": true}},
				"hide_if_flags": ["testimonio_roque"],
			},
		},
	}

func _option_available(npc_id: String, option_id: String) -> bool:
	var option: Dictionary = options_by_npc[npc_id][option_id]
	var required_location := str(option.get("requires_location", ""))
	if required_location != "" and required_location != current_location:
		return false
	for hidden in option.get("hide_if_flags", []):
		if bool(flags.get(str(hidden), false)):
			return false
	for required in option.get("requires_flags", []):
		if not bool(flags.get(str(required), false)):
			return false
	var any_flags: Array = option.get("requires_any_flags", [])
	if not any_flags.is_empty():
		var any_ok := false
		for required in any_flags:
			if bool(flags.get(str(required), false)):
				any_ok = true
				break
		if not any_ok:
			return false
	return true

func _pick_text(npc_id: String, option_id: String, kind: String, visits: int) -> Dictionary:
	var option: Dictionary = options_by_npc[npc_id][option_id]
	var base := str(option.get(kind, ""))
	if visits <= 1:
		return {"text": base, "used_adc": false}
	var key := "%s:%s" % [npc_id, option_id]
	var adc_list: Array = adc_variants.get(key, {}).get(kind, [])
	var authored: Array = option.get(kind + "_variants", [])
	if not adc_list.is_empty():
		var adc_index := visits - 2
		if adc_index < adc_list.size():
			return {"text": str(adc_list[adc_index]), "used_adc": true}
		if not authored.is_empty():
			return {"text": str(authored[(adc_index - adc_list.size()) % authored.size()]), "used_adc": false}
		return {"text": str(adc_list[adc_index % adc_list.size()]), "used_adc": true}
	if not authored.is_empty():
		return {"text": str(authored[(visits - 2) % authored.size()]), "used_adc": false}
	return {"text": base, "used_adc": false}

func _peek_text(npc_id: String, option_id: String, kind: String) -> String:
	var key := "%s:%s" % [npc_id, option_id]
	return str(_pick_text(npc_id, option_id, kind, int(visit_counts.get(key, 0)) + 1).get("text", ""))

func _refresh_derived_flags() -> void:
	var factura_slot := str(object_locations.get("factura_grava", ""))
	flags["factura_visible"] = factura_slot in ["mostrador_nieves", "mostrador_marcelino", "mostrador_roque"]
	flags["nieves_presente"] = str(npc_locations.get("nieves", "")) == current_location
	flags["marcelino_presente"] = str(npc_locations.get("marcelino", "")) == current_location

func _can_stage() -> bool:
	return not staging_used

func _apply_staging(staging: Dictionary) -> Dictionary:
	var applied := 0
	var rejected: Array[String] = []
	if staging_used:
		return {"applied": 0, "rejected": ["staging_used"]}
	var objects: Array = staging.get("place_objects", []) if staging.get("place_objects", []) is Array else []
	var npcs: Array = staging.get("place_npcs", []) if staging.get("place_npcs", []) is Array else []
	if objects.size() > 1 or npcs.size() > 1 or (objects.is_empty() and npcs.is_empty()):
		return {"applied": 0, "rejected": ["staging_limits"]}
	for raw in objects:
		if not (raw is Dictionary):
			rejected.append("object_no_dict")
			continue
		var item: Dictionary = raw
		var object_id := str(item.get("object_id", ""))
		var location_id := str(item.get("location_id", ""))
		if not OBJECT_NAMES.has(object_id) or not OBJECT_LOCATIONS.has(location_id):
			rejected.append("object:" + object_id + ":" + location_id)
			continue
		object_locations[object_id] = location_id
		applied += 1
	for raw in npcs:
		if not (raw is Dictionary):
			rejected.append("npc_no_dict")
			continue
		var item: Dictionary = raw
		var npc_id := str(item.get("npc_id", ""))
		var location_id := str(item.get("location_id", ""))
		if not NPC_NAMES.has(npc_id) or not LOCATIONS.has(location_id):
			rejected.append("npc:" + npc_id + ":" + location_id)
			continue
		npc_locations[npc_id] = location_id
		applied += 1
	if applied > 0:
		staging_used = true
		flags["staging_origin"] = "adc"
		_refresh_derived_flags()
	return {"applied": applied, "rejected": rejected}

func _apply_dialogue_patch(patch: Dictionary) -> Dictionary:
	var npc_id := str(patch.get("npc_id", "")).strip_edges()
	var option_id := str(patch.get("option_id", "")).strip_edges()
	if not options_by_npc.has(npc_id) or option_id == "" or (options_by_npc[npc_id] as Dictionary).has(option_id):
		return {"applied": 0, "rejected": ["patch_target"]}
	for character in option_id:
		if not (str(character).to_lower() in "abcdefghijklmnopqrstuvwxyz0123456789_"):
			return {"applied": 0, "rejected": ["patch_option_id"]}
	var label := _clean_variant(str(patch.get("label", "")), 180)
	var reply := _clean_variant(str(patch.get("reply", "")), 240)
	if label.length() < 8 or reply.length() < 12 or _contains_banned(label) or _contains_banned(reply):
		return {"applied": 0, "rejected": ["patch_text"]}
	if _near_duplicate(npc_id, "", "label", label) or _near_duplicate(npc_id, "", "reply", reply):
		return {"applied": 0, "rejected": ["patch_duplicate"]}
	var requires_location := str(patch.get("requires_location", ""))
	if requires_location != "" and not LOCATIONS.has(requires_location):
		return {"applied": 0, "rejected": ["patch_location"]}
	var requires_flags: Array = patch.get("requires_flags", []) if patch.get("requires_flags", []) is Array else []
	for required in requires_flags:
		if not (required is String):
			return {"applied": 0, "rejected": ["patch_requires_flags"]}
	var effects: Dictionary = patch.get("effects", {}) if patch.get("effects", {}) is Dictionary else {}
	var effect_flags: Dictionary = effects.get("flags", {}) if effects.get("flags", {}) is Dictionary else {}
	for flag_key in effect_flags:
		if not (effect_flags[flag_key] is bool):
			return {"applied": 0, "rejected": ["patch_effect_value"]}
	var hide_flags: Array = patch.get("hide_if_flags", []) if patch.get("hide_if_flags", []) is Array else []
	for hidden in hide_flags:
		if not (hidden is String):
			return {"applied": 0, "rejected": ["patch_hide_flags"]}
	options_by_npc[npc_id][option_id] = {
		"intent": str(patch.get("intent", "")),
		"label": label,
		"label_variants": [],
		"reply": reply,
		"reply_variants": [],
		"requires_location": requires_location,
		"requires_flags": requires_flags,
		"hide_if_flags": hide_flags,
		"effects": {"flags": effect_flags.duplicate(true)},
		"origin": "adc",
	}
	flags["adc_option_added"] = true
	return {"applied": 1, "rejected": []}

func _near_duplicate(npc_id: String, option_id: String, kind: String, text: String) -> bool:
	if option_id == "":
		for existing_id in options_by_npc.get(npc_id, {}):
			if _near_duplicate(npc_id, str(existing_id), kind, text):
				return true
		return false
	var option: Dictionary = options_by_npc[npc_id][option_id]
	var pool: Array = [str(option.get(kind, ""))]
	for value in option.get(kind + "_variants", []):
		pool.append(str(value))
	var key := "%s:%s" % [npc_id, option_id]
	for value in adc_variants.get(key, {}).get(kind, []):
		pool.append(str(value))
	for value in pool:
		if _similarity(text, str(value)) >= 0.92:
			return true
	return false

func _preserves_content(base_text: String, variant: String, minimum: float) -> bool:
	var base_terms := _content_terms(base_text)
	if base_terms.is_empty():
		return true
	var variant_terms := _content_terms(variant)
	var hits := 0
	for term in base_terms:
		if variant_terms.has(term):
			hits += 1
	return float(hits) / float(base_terms.size()) >= minimum

func _content_terms(text: String) -> Array[String]:
	var stop := ["para", "como", "esta", "este", "esto", "pero", "porque", "cuando", "donde", "sobre", "tengo", "quiero", "puede", "puedo", "necesito", "sabe", "sabes", "algo", "mucho", "nada", "nunca", "estoy", "usted", "ustedes", "aqui", "todo", "todos", "otra", "otro", "hace", "solo", "bien", "mas", "muy", "sin", "hay", "fue", "era", "son", "ser", "ver", "hacer", "dice", "decir", "tiene", "tener", "vamos", "estar", "desde", "entre", "ella", "ellos", "ellas", "nosotros", "contigo", "conmigo", "favor", "gracias"]
	var result: Array[String] = []
	for token in _normalize_for_match(text).split(" ", false):
		var clean := token.strip_edges()
		if clean.length() >= 4 and not stop.has(clean) and not result.has(clean):
			result.append(clean)
	return result

func _normalize_for_match(text: String) -> String:
	var lowered := text.to_lower()
	for pair in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"]]:
		lowered = lowered.replace(str(pair[0]), str(pair[1]))
	for symbol in [".", ",", ";", ":", "!", "?", "¡", "¿", "«", "»", "\"", "(", ")", "…", "\n", "\t"]:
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

func _clean_variant(text: String, max_length: int) -> String:
	var cleaned := text.strip_edges().replace("\r", " ").replace("\n", " ")
	while cleaned.find("  ") >= 0:
		cleaned = cleaned.replace("  ", " ")
	if cleaned.length() > max_length:
		cleaned = cleaned.substr(0, max_length).strip_edges()
	if cleaned.begins_with("«") and cleaned.ends_with("»") and cleaned.length() > 2:
		cleaned = cleaned.substr(1, cleaned.length() - 2).strip_edges()
	return cleaned

func _contains_banned(text: String) -> bool:
	var lower := text.to_lower()
	for phrase in ["asistente", "en qué puedo ayudarte", "cómo puedo ayudarte", "lo siento", "no puedo responder", "inteligencia artificial", "como ia", "prompt", "ficha"]:
		if lower.find(phrase) >= 0:
			return true
	return false

func _trim_ledger() -> void:
	while ledger.size() > 24:
		ledger.remove_at(0)
