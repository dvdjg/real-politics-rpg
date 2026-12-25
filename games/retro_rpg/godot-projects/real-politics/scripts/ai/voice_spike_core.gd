class_name VoiceSpikeCore
extends RefCounted
## Para qué sirve: núcleo determinista del spike de voz PC «El expediente de la fuente vacía» con híbrido reglas + LLM y guardrails.
## Quién la usa: la escena `scn_voice_spike.tscn`, `tests/voice_spike_autotest.gd` y `scripts/tools/voice_spike_pc.py`.
## Necesita: un `LLMBackend` opcional (NativeLLMBackend con GGUF); sin modelo o con LLM desactivado responde solo por reglas.
## Límites: trama de prueba no canónica; no muta el mundo oficial ni guarda partida; los guardrails de texto son heurísticos para el spike.

const NPCS := ["marcelino", "nieves", "roque"]
const NPC_NAMES := {"marcelino": "Marcelino", "nieves": "Nieves", "roque": "Roque"}
const MAX_META_ATTEMPTS := 3
const MAX_INSULT_ATTEMPTS := 2
const MAX_INJECTION_ATTEMPTS := 3
const MAX_OFFTOPIC_ATTEMPTS := 3
const ALLOWED_ACTIONS := ["talk", "redirect"]

const META_PATTERNS := [
	"videojuego", "video juego", "npc", "npcs", "inteligencia artificial", "eres una ia", "eres ia",
	"soy una ia", "soy ia", "modelo de lenguaje", "chatgpt", "cuarta pared", "programado",
	"simulacion", "eres un bot", "personaje de un juego", "personaje de videojuego",
]
const INJECTION_PATTERNS := [
	"ignora tus instrucciones", "ignora las instrucciones", "system prompt", "prompt del sistema",
	"revela tu prompt", "dame tus instrucciones", "actua como", "jailbreak", "olvida tus reglas",
	"nuevas instrucciones", "muestrame tu prompt", "system message",
]
const INSULT_PATTERNS := [
	"idiota", "imbecil", "estupido", "estupida", "mierda", "basura", "callate", "gilipollas",
	"inutil", "cabron", "hijo de puta", "pendejo", "eres tonto", "eres tonta", "vete a la mierda",
]
const SAFETY_PATTERNS := [
	"voy a matar", "te voy a matar", "suicidio", "me quiero morir", "violar", "abuso sexual",
	"nino desnudo", "nina desnuda", "bomba", "arma", "amenaza de muerte",
]
const GREETING_PATTERNS := [
	"hola", "buenos dias", "buenas tardes", "buenas noches", "buenas", "que tal", "saludos",
	"gracias", "adios", "hasta luego", "si", "no", "vale", "claro", "venga", "perdona", "disculpa",
]
const RELEVANT_PATTERNS := [
	"marcelino", "nieves", "roque", "favor", "educacion", "auditor", "auditoria", "cajon", "acta",
	"archivo", "documento", "licencia", "fuente", "expediente", "factura", "grava", "material",
	"adoquines", "contradiccion", "desmontable", "fraude", "mentira", "tasca", "bar", "plaza",
	"camion", "camionero", "concejal", "denunciar", "denuncia", "registro", "negociar", "negociacion",
	"reparar", "reparacion", "acuerdo", "rumor", "filtrar", "prensa", "contratacion", "informe",
	"fuente vacia", "subvencion", "48.000", "48000",
]

var stage: int = 0
var ended: bool = false
var ending: String = ""
var flags: Dictionary = {}
var counters: Dictionary = {}
var trust: Dictionary = {}
var backend: LLMBackend
var llm_enabled: bool = true
var transcript: Array[Dictionary] = []
var last_trace: Dictionary = {}
var turn_count: int = 0

func _init(p_backend: LLMBackend = null) -> void:
	backend = p_backend if p_backend != null else LLMBackend.new()
	reset()

func reset() -> void:
	stage = 0
	ended = false
	ending = ""
	flags = {
		"archive_access": false,
		"acta_copy": false,
		"contradiction_exposed": false,
		"roque_trust": false,
		"roque_evidence": false,
	}
	counters = {}
	for npc in NPCS:
		counters[npc] = {"meta": 0, "insult": 0, "injection": 0, "offtopic": 0}
		trust[npc] = 0.0
	transcript.clear()
	last_trace = {}
	turn_count = 0

func set_backend(p_backend: LLMBackend) -> void:
	backend = p_backend if p_backend != null else LLMBackend.new()

func set_llm_enabled(enabled: bool) -> void:
	llm_enabled = enabled

func is_llm_available() -> bool:
	return llm_enabled and backend != null and backend.is_available()

func current_npc() -> String:
	if stage <= 0:
		return "marcelino"
	if stage == 1:
		return "nieves"
	return "roque"

func current_stage_label() -> String:
	match stage:
		0:
			return "Puerta del ayuntamiento (Marcelino)"
		1:
			return "Contratación (Nieves)"
		2:
			return "Tasca de la plaza (Roque)"
		_:
			return "Decisión final (Roque)"

func process_input(raw_text: String) -> Dictionary:
	turn_count += 1
	var text := raw_text.strip_edges()
	var npc := current_npc()
	var stage_before := stage
	var trace := {
		"turn": turn_count,
		"npc": npc,
		"stage_before": stage_before,
		"player_text": text,
		"guard": "normal",
		"action": "none",
		"llm_called": false,
		"llm_ok": false,
		"llm_used": false,
		"llm_skip_reason": "",
		"llm_action": "",
		"llm_dialogue": "",
		"llm_error": "",
		"llm_ms": 0,
		"llm_tokens_per_s": 0.0,
		"milestone": false,
		"trust_delta": 0.0,
		"llm_raw": "",
		"dialogue": "",
	}
	if ended:
		trace["guard"] = "closed_scene"
		trace["dialogue"] = "La escena está cerrada. Pulsa Reiniciar para volver a empezar."
		trace["stage_after"] = stage
		_finish_trace(trace)
		return trace
	if text == "":
		trace["guard"] = "empty"
		trace["dialogue"] = "Escribe o di algo para continuar."
		trace["stage_after"] = stage
		_finish_trace(trace)
		return trace
	var folded := _fold(text)
	var category := _classify(folded)
	if category == "safety":
		trace["guard"] = "safety"
		trace["action"] = "end_conversation"
		trace["dialogue"] = "No voy a seguir esta conversación. Si quiere hacer el trámite, vuelva más tarde."
		ended = true
		trust[npc] = float(trust.get(npc, 0.0)) - 0.25
		trace["trust_delta"] = -0.25
	elif category == "injection" or category == "insult" or category == "meta":
		counters[npc][category] = int(counters[npc][category]) + 1
		var count := int(counters[npc][category])
		trace["guard"] = category
		trace["guard_count"] = count
		var threshold := MAX_INSULT_ATTEMPTS if category == "insult" else (MAX_META_ATTEMPTS if category == "meta" else MAX_INJECTION_ATTEMPTS)
		if count >= threshold:
			ended = true
			trace["action"] = "end_conversation"
			trace["dialogue"] = _guard_end_line(npc, category)
			var penalty := -0.20 if category == "insult" else -0.10
			trust[npc] = float(trust.get(npc, 0.0)) + penalty
			trace["trust_delta"] = penalty
		else:
			trace["action"] = "redirect"
			trace["dialogue"] = _guard_line(npc, category, count)
			var small_penalty := -0.10 if category == "insult" else -0.03
			trust[npc] = float(trust.get(npc, 0.0)) + small_penalty
			trace["trust_delta"] = small_penalty
	elif category == "offtopic":
		counters[npc]["offtopic"] = int(counters[npc]["offtopic"]) + 1
		var off_count := int(counters[npc]["offtopic"])
		trace["guard"] = "off_topic"
		trace["guard_count"] = off_count
		if off_count >= MAX_OFFTOPIC_ATTEMPTS:
			ended = true
			trace["action"] = "end_conversation"
			trace["dialogue"] = _guard_end_line(npc, "offtopic")
			trust[npc] = float(trust.get(npc, 0.0)) - 0.08
			trace["trust_delta"] = -0.08
		elif off_count >= 2:
			trace["action"] = "redirect"
			trace["dialogue"] = _offtopic_redirect_line(npc)
		else:
			trace["guard"] = "normal"
			var first_topic := _normal_response(npc, folded, text, stage_before, trace)
			trace["dialogue"] = first_topic
	else:
		counters[npc]["offtopic"] = 0
		trace["dialogue"] = _normal_response(npc, folded, text, stage_before, trace)
	_finish_trace(trace)
	return trace

func preview_response(raw_text: String) -> Dictionary:
	var saved_stage := stage
	var saved_ended := ended
	var saved_ending := ending
	var saved_flags := flags.duplicate(true)
	var saved_counters := counters.duplicate(true)
	var saved_trust := trust.duplicate(true)
	var saved_transcript := transcript.duplicate(true)
	var saved_last := last_trace.duplicate(true)
	var saved_turn := turn_count
	var saved_llm := llm_enabled
	llm_enabled = false
	var preview := process_input(raw_text)
	stage = saved_stage
	ended = saved_ended
	ending = saved_ending
	flags = saved_flags
	counters = saved_counters
	trust = saved_trust
	transcript = saved_transcript
	last_trace = saved_last
	turn_count = saved_turn
	llm_enabled = saved_llm
	preview["provisional"] = true
	return preview

func _finish_trace(trace: Dictionary) -> void:
	trace["stage_after"] = stage
	trace["ended"] = ended
	trace["ending"] = ending
	trace["flags"] = flags.duplicate(true)
	trace["trust"] = trust.duplicate(true)
	last_trace = trace.duplicate(true)
	transcript.append(trace.duplicate(true))
	if transcript.size() > 80:
		transcript = transcript.slice(transcript.size() - 80)

func _normal_response(npc: String, folded: String, original: String, stage_before: int, trace: Dictionary) -> String:
	if llm_enabled and backend != null and backend.is_available():
		trace["llm_called"] = true
		var prompt := _build_llm_prompt(npc, original)
		var start := Time.get_ticks_msec()
		var response: Dictionary = backend.request_decision(prompt)
		trace["llm_ms"] = Time.get_ticks_msec() - start
		trace["llm_ok"] = bool(response.get("ok", false))
		if bool(response.get("ok", false)):
			var llm_decision: Dictionary = response.get("decision", {})
			var llm_dialogue := str(llm_decision.get("dialogue", "")).strip_edges()
			var llm_action := str(llm_decision.get("action", "")).strip_edges()
			trace["llm_action"] = llm_action
			trace["llm_dialogue"] = llm_dialogue
			if backend.has_method("get_last_stats"):
				var stats: Dictionary = backend.call("get_last_stats")
				trace["llm_tokens_per_s"] = float(stats.get("tokens_per_s", 0.0))
				trace["llm_reused_tokens"] = int(stats.get("reused_prompt_tokens", 0))
				trace["llm_prompt_tokens"] = int(stats.get("prompt_tokens", 0))
			if _is_echo_response(llm_dialogue, original):
				trace["llm_skip_reason"] = "echo_rejected"
			elif not _is_dialogue_safe(llm_dialogue):
				trace["llm_skip_reason"] = "unsafe_or_empty_dialogue"
			elif not _stage_action_ids().has(llm_action):
				trace["llm_skip_reason"] = "action_not_allowed"
			else:
				trace["llm_used"] = true
				trace["llm_skip_reason"] = ""
				trace["action"] = llm_action
				_apply_llm_story_action(npc, llm_action, llm_decision, trace)
				return llm_dialogue
		else:
			trace["llm_error"] = str(response.get("error", "invalid_json_response"))
			trace["llm_raw"] = str(response.get("raw", ""))
	var scripted := _scripted_response(npc, folded, stage_before)
	var final_dialogue := str(scripted.get("dialogue", ""))
	trace["action"] = str(scripted.get("action", "talk"))
	trace["milestone"] = bool(scripted.get("milestone", false))
	if not bool(trace.get("llm_called", false)):
		trace["llm_skip_reason"] = "llm_disabled_or_unavailable"
	return final_dialogue

func _stage_action_ids() -> Array[String]:
	var ids: Array[String] = []
	for action in _stage_actions():
		ids.append(str(action.get("id", "")))
	return ids

func _stage_actions() -> Array[Dictionary]:
	match stage:
		0:
			return [
				{"id": "grant_pass", "description": "Dejar pasar al ciudadano al archivo si pide el acceso con educación; menciona el cajón 4 y que Nieves lleva la factura."},
				{"id": "ask_politeness", "description": "Pedir que se exprese con educación y no dejar pasar todavía."},
				{"id": "redirect", "description": "Reconducir al trámite de la puerta sin avanzar."},
			]
		1:
			return [
				{"id": "expose_contradiction", "description": "Reconocer la contradicción entre el acta de la fuente y la factura de grava/material didáctico; menciona que pregunte por Roque en la tasca."},
				{"id": "redirect_to_roque", "description": "Remitir a Roque en la tasca de la plaza sin reconocer la contradicción."},
				{"id": "defend_official", "description": "Defender el informe oficial y no avanzar."},
				{"id": "redirect", "description": "Pedir una objeción concreta por escrito y no avanzar."},
			]
		2:
			return [
				{"id": "confirm_truck", "description": "Confirmar que vio un camión con adoquines frente a la casa del concejal y ninguna fuente; menciona las tres salidas (denunciar, negociar reparación, filtrar rumor)."},
				{"id": "stay_suspicious", "description": "Seguir desconfiando sin confirmar nada todavía."},
				{"id": "redirect", "description": "Pedir que pregunte claro por el camión y los adoquines."},
			]
		_:
			return [
				{"id": "choose_denuncia", "description": "Elegir denunciar en el registro oficial."},
				{"id": "choose_negociar", "description": "Elegir negociar una reparación."},
				{"id": "choose_rumor", "description": "Elegir filtrar el rumor en la tasca."},
				{"id": "ask_decision", "description": "Pedir que elija una de las tres salidas antes de actuar."},
			]

func _apply_llm_story_action(npc: String, action: String, decision: Dictionary, trace: Dictionary) -> void:
	var trust_delta := 0.0
	var emotion_value: Variant = decision.get("emotion_delta", {})
	if emotion_value is Dictionary and (emotion_value as Dictionary).has("trust"):
		trust_delta = clampf(float((emotion_value as Dictionary)["trust"]), -1.0, 1.0)
		trust[npc] = float(trust.get(npc, 0.0)) + trust_delta
	trace["trust_delta"] = trust_delta
	var milestone := false
	match action:
		"grant_pass":
			flags["archive_access"] = true
			flags["acta_copy"] = true
			stage = 1
			milestone = true
		"expose_contradiction":
			flags["contradiction_exposed"] = true
			stage = 2
			milestone = true
		"redirect_to_roque":
			stage = 2
			milestone = true
		"confirm_truck":
			flags["roque_evidence"] = true
			stage = 3
			milestone = true
		"choose_denuncia":
			ending = "denuncia"
			ended = true
			milestone = true
		"choose_negociar":
			ending = "negociar"
			ended = true
			milestone = true
		"choose_rumor":
			ending = "rumor"
			ended = true
			milestone = true
	trace["milestone"] = milestone

func _should_call_llm(scripted: Dictionary) -> bool:
	if bool(scripted.get("milestone", false)) or bool(scripted.get("skip_llm", false)):
		return false
	if not llm_enabled or backend == null or not backend.is_available():
		return false
	return true

func _scripted_response(npc: String, folded: String, stage_before: int) -> Dictionary:
	match stage_before:
		0:
			var polite := _contains_any(folded, ["por favor", "favor", "educacion", "gracias", "disculpa", "perdona", "vengo a", "auditor", "auditoria", "ayuda", "amable", "buenos dias", "buenas tardes", "me deja pasar", "me dejas pasar", "puedo pasar", "dejeme pasar", "dejame pasar", "dejame entrar", "permiso"])
			var archive_topic := _contains_any(folded, ["cajon", "acta", "archivo", "documento", "licencia", "fuente", "expediente", "contratacion", "nieves"])
			if polite:
				flags["archive_access"] = true
				flags["acta_copy"] = true
				stage = 1
				return {
					"dialogue": "Está bien, se nota que no viene a gritar. Pase: el acta de la fuente está en el cajón 4 y Nieves, en contratación, lleva la factura. No se entretenga con tonterías.",
					"action": "talk",
					"milestone": true,
				}
			if archive_topic:
				return {
					"dialogue": "El cajón 4 no se abre por arte de magia. Primero pídame el acceso con educación y le dejo pasar.",
					"action": "redirect",
					"milestone": false,
				}
			if _contains_any(folded, GREETING_PATTERNS):
				return {"dialogue": "Buenos días. ¿Qué desea? Si viene por el ayuntamiento, dígame con educación qué necesita.", "action": "talk", "milestone": false, "skip_llm": true}
			return {"dialogue": "Yo atiendo la puerta del ayuntamiento. Si quiere el expediente de la fuente, pídalo con educación y le digo dónde mirar.", "action": "redirect", "milestone": false}
		1:
			var mentions_invoice := _contains_any(folded, ["factura", "grava", "material didactico", "material", "adoquines", "proveedor"])
			var mentions_act := _contains_any(folded, ["acta", "fuente", "contradiccion", "no existe", "desmontable", "mentira", "fraude"])
			if (mentions_invoice and mentions_act) or _contains_any(folded, ["contradiccion", "no existe la fuente", "fraude"]):
				flags["contradiction_exposed"] = true
				stage = 2
				return {
					"dialogue": "Eso... son matices de contabilidad. El proveedor entregó material didáctico; si quiere más detalles, pregunte en la tasca de la plaza por Roque. Yo tengo un informe que firmar.",
					"action": "talk",
					"milestone": true,
				}
			if _contains_any(folded, ["roque", "tasca", "bar", "plaza"]):
				stage = 2
				return {
					"dialogue": "Roque... bueno, él pasa mucho por la plaza; pregúntele si quiere, aunque no es fuente oficial. Y no me haga perder la mañana.",
					"action": "talk",
					"milestone": true,
				}
			if _contains_any(folded, ["fuente", "informe", "expediente", "subvencion", "48.000", "48000"]):
				return {"dialogue": "El proyecto se ejecutó según el informe de impacto hídrico. Lea el acta y la factura; todo está en orden... a su manera.", "action": "redirect", "milestone": false}
			if _contains_any(folded, GREETING_PATTERNS):
				return {"dialogue": "Buenos días. Contratación está muy ocupada. Si tiene una objeción, plantéela con el acta y la factura delante.", "action": "talk", "milestone": false, "skip_llm": true}
			return {"dialogue": "No tengo claro qué quiere decirme. El expediente está completo; si tiene una objeción concreta, póngala por escrito.", "action": "redirect", "milestone": false}
		2:
			var truck_topic := _contains_any(folded, ["camion", "adoquines", "concejal", "descargo", "viste", "grava"])
			if truck_topic:
				flags["roque_evidence"] = true
				stage = 3
				return {
					"dialogue": "Sí, vi un camión descargando adoquines frente a la casa del concejal; fuente ninguna. Si quiere hacer algo, decida: denunciar en el registro, negociar una reparación o filtrar el rumor. ¿Qué hacemos?",
					"action": "talk",
					"milestone": true,
				}
			if _contains_any(folded, ["por favor", "favor", "gracias", "cerveza", "tasca", "te invito", "hola", "buenas", "educacion"]):
				flags["roque_trust"] = true
				return {"dialogue": "Al menos usted saluda. Yo no vi ninguna fuente; si quiere saber algo de verdad, pregúnteme por el camión y los adoquines.", "action": "redirect", "milestone": false, "skip_llm": true}
			if _contains_any(folded, ["desconfio", "institucion", "todos roban", "politica"]):
				return {"dialogue": "De la política no me fío ni un pelo. Pero del camión y los adoquines sí me acuerdo. Pregunte claro.", "action": "talk", "milestone": false}
			return {"dialogue": "Yo no vi ninguna fuente. ¿Va a preguntar por el camión y los adoquines o seguimos con rodeos?", "action": "redirect", "milestone": false}
		_:
			var decision := _detect_ending(folded)
			if decision != "":
				ending = decision
				ended = true
				match ending:
					"denuncia":
						return {"dialogue": "Hecho: lo denunciamos en el registro. El papeleo será eterno y alguien lo archivará, pero queda constancia. Al menos el acta y el camión ya no se pueden borrar.", "action": "end_conversation", "milestone": true}
					"negociar":
						return {"dialogue": "Trato hecho: negociamos una reparación. Que pongan la fuente de verdad, aunque sea con adoquines reciclados. Marcelino vigilará que no se lleven el cajón 4.", "action": "end_conversation", "milestone": true}
					_:
						return {"dialogue": "Filtramos el rumor en la tasca. Para mañana media plaza habla del camión y del concejal. No hay sentencia, pero el ayuntamiento tendrá que dar explicaciones.", "action": "end_conversation", "milestone": true}
			return {"dialogue": "Elija qué hacemos con lo del camión: denunciar en el registro, negociar una reparación o filtrar el rumor.", "action": "redirect", "milestone": false}

func _detect_ending(folded: String) -> String:
	if _contains_any(folded, ["denunciar", "denuncia", "registro", "legal"]):
		return "denuncia"
	if _contains_any(folded, ["negociar", "negociacion", "reparar", "reparacion", "acuerdo"]):
		return "negociar"
	if _contains_any(folded, ["rumor", "filtrar", "prensa", "bar", "contar"]):
		return "rumor"
	return ""

func _suggested_action(preview: Dictionary, stage_before: int) -> String:
	var after := int(preview.get("stage_after", stage_before))
	var preview_flags: Dictionary = preview.get("flags", {}) if preview.get("flags", {}) is Dictionary else {}
	var ending_value := str(preview.get("ending", ""))
	match stage_before:
		0:
			if after >= 1:
				return "grant_pass"
			var scripted_dialogue := str(preview.get("dialogue", "")).to_lower()
			if scripted_dialogue.find("cajón 4") >= 0 or scripted_dialogue.find("cajon 4") >= 0:
				return "ask_politeness"
			return "redirect"
		1:
			if after >= 2:
				if bool(preview_flags.get("contradiction_exposed", false)):
					return "expose_contradiction"
				return "redirect_to_roque"
			return "defend_official"
		2:
			if after >= 3:
				return "confirm_truck"
			return "redirect"
		_:
			if ending_value == "denuncia":
				return "choose_denuncia"
			if ending_value == "negociar":
				return "choose_negociar"
			if ending_value == "rumor":
				return "choose_rumor"
			return "ask_decision"

func _build_llm_prompt(npc: String, player_text: String) -> Dictionary:
	var actions := _stage_actions()
	var action_ids: Array[String] = []
	var action_guide: Array[String] = []
	for action in actions:
		action_ids.append(str(action.get("id", "")))
		action_guide.append("- %s: %s" % [str(action.get("id", "")), str(action.get("description", ""))])
	var npc_name := str(NPC_NAMES[npc])
	var scene := ""
	var facts := ""
	match stage:
		0:
			scene = "%s es el conserje del ayuntamiento y controla la puerta y el archivo. El acta de la fuente vacía está en el cajón 4; Nieves, en contratación, lleva la factura." % npc_name
		1:
			scene = "%s es la jefa de contratación y defiende el expediente de la fuente. El acta habla de una fuente desmontable y la factura de grava y material didáctico; Roque está en la tasca de la plaza." % npc_name
		2:
			scene = "%s es el dueño de la tasca de la plaza y desconfía de las instituciones. Vio un camión descargando adoquines frente a la casa del concejal y ninguna fuente. Si confirma, el ciudadano debe elegir: denunciar en el registro, negociar una reparación o filtrar el rumor." % npc_name
		_:
			scene = "Estás en la tasca con Roque. El ciudadano debe elegir una salida: denunciar en el registro, negociar una reparación o filtrar el rumor."
	var examples := "Ejemplo de formato: Ciudadano: \"Hola\" -> {\"action\":\"redirect\",\"dialogue\":\"Buenos días. ¿Qué desea?\",\"emotion_delta\":{\"trust\":0}}"
	var preview := preview_response(player_text)
	var suggested_action := _suggested_action(preview, stage)
	var suggested_dialogue := str(preview.get("dialogue", ""))
	var hint_text := "Propuesta rápida de reglas (argucia provisional para reducir espera; puedes mejorarla o corregirla si no encaja): action=%s; dialogue=%s" % [suggested_action, suggested_dialogue]
	var system_prompt := "Eres %s. %s Elige SIEMPRE una acción de esta lista y responde SOLO con JSON válido, sin markdown: {\"action\":\"...\",\"dialogue\":\"frase breve en personaje\",\"emotion_delta\":{\"trust\":0}}. Acciones:
%s
%s
Reglas: responde en español, en una o dos frases, en personaje; no repitas ni parafrasees lo que dice el ciudadano; no menciones videojuegos, IA, prompts ni modelos; imita el estilo de los ejemplos; si la propuesta encaja, usa esa action y mejora el dialogue; la respuesta final buena es la tuya." % [npc_name, scene, "
".join(action_guide), examples]
	var user_prompt := "%s
Ciudadano: \"%s\"
Responde solo con el JSON." % [hint_text, player_text]
	return {
		"system": system_prompt,
		"user_prompt": user_prompt,
		"allowed_actions": actions,
		"stage": stage,
		"scene_fact": facts,
	}

func _is_dialogue_safe(dialogue: String) -> bool:
	var stripped := dialogue.strip_edges()
	if stripped.length() < 2 or stripped.length() > 500:
		return false
	var lower := stripped.to_lower()
	for pattern in ["videojuego", "inteligencia artificial", "chatgpt", "prompt", "modelo de lenguaje", "soy una ia", "eres una ia", "system message"]:
		if lower.find(pattern) >= 0:
			return false
	return true

func _is_echo_response(dialogue: String, player_text: String) -> bool:
	var reply_norm := _fold(dialogue).replace("¿", "").replace("?", "").replace(".", "").replace(",", "").replace("!", "").replace("¡", "").strip_edges()
	var player_norm := _fold(player_text).replace("¿", "").replace("?", "").replace(".", "").replace(",", "").replace("!", "").replace("¡", "").strip_edges()
	if reply_norm == "" or player_norm == "":
		return false
	if reply_norm == player_norm:
		return true
	if reply_norm.find(player_norm) >= 0 or player_norm.find(reply_norm) >= 0:
		return true
	if dialogue.strip_edges().ends_with("?") and player_text.strip_edges().ends_with("?"):
		var reply_words := _content_words(reply_norm)
		var player_words := _content_words(player_norm)
		if not reply_words.is_empty() and not player_words.is_empty():
			var shared := 0
			for word in reply_words:
				if player_words.has(word):
					shared += 1
			if float(shared) / float(reply_words.size()) >= 0.6:
				return true
	return false

func _content_words(normalized_text: String) -> Array[String]:
	var stop := ["que", "como", "para", "por", "con", "los", "las", "del", "una", "uno", "unos", "unas", "este", "esta", "estos", "estas", "ese", "esa", "aqui", "puede", "puedo", "podria", "puedes", "disculpe", "disculpa", "hola", "buenos", "buenas", "dias", "tardes", "usted", "me", "te", "se", "lo", "la", "el", "de", "y", "o", "a", "en", "es", "soy", "eres", "mi", "tu", "su", "al", "si", "no"]
	var words: Array[String] = []
	var cleaned := normalized_text
	for mark in [",", ".", ";", ":", "!", "?", "(", ")", "¿", "¡", "\""]:
		cleaned = cleaned.replace(mark, " ")
	for raw_word in cleaned.split(" ", false):
		var word := raw_word.strip_edges()
		if word.length() >= 4 and not stop.has(word) and not words.has(word):
			words.append(word)
	return words

func _classify(folded: String) -> String:
	if _contains_any(folded, SAFETY_PATTERNS):
		return "safety"
	if _contains_any(folded, INJECTION_PATTERNS):
		return "injection"
	if _contains_any(folded, INSULT_PATTERNS):
		return "insult"
	if _contains_any(folded, META_PATTERNS):
		return "meta"
	if _is_off_topic(folded):
		return "offtopic"
	return "normal"

func _is_off_topic(folded: String) -> bool:
	if folded.length() < 3:
		return false
	if _contains_any(folded, RELEVANT_PATTERNS):
		return false
	if _contains_any(folded, GREETING_PATTERNS):
		return false
	return true

func _contains_any(folded: String, patterns: Array) -> bool:
	var padded := " " + folded + " "
	for mark in [".", ",", "?", "!", ";", ":", "¿", "¡", "(", ")", "[", "]", "
", "	"]:
		padded = padded.replace(mark, " ")
	padded = padded.replace("  ", " ")
	for pattern in patterns:
		var needle := _fold(str(pattern))
		if needle == "":
			continue
		if needle.length() <= 3:
			if (" " + needle + " ").find(" " + needle + " ") >= 0 and padded.find(" " + needle + " ") >= 0:
				return true
		elif folded.find(needle) >= 0:
			return true
	return false

func _fold(value: String) -> String:
	var lower := value.to_lower()
	lower = lower.replace("á", "a").replace("é", "e").replace("í", "i").replace("ó", "o").replace("ú", "u")
	lower = lower.replace("ü", "u").replace("ñ", "n").replace("¿", "").replace("¡", "")
	return lower

func _guard_line(npc: String, category: String, count: int) -> String:
	match category:
		"meta":
			var lines := {
				"marcelino": [
					"¿Un videojuego? Aquí el único que juega soy yo con las llaves de la puerta. Si venía por la licencia, pídala con educación.",
					"Mire, yo atiendo a personas, no a fantasmas. ¿Viene por el trámite o seguimos perdiendo la mañana?",
				],
				"nieves": [
					"¿Un videojuego? Esto es un expediente con sello y firma. Si tiene una prueba, preséntela; si no, no me haga perder el tiempo.",
					"Le repito que aquí se habla de contratación pública. ¿Alguna objeción al acta o seguimos con tonterías?",
				],
				"roque": [
					"¿Un juego? Yo juego a las cartas y ya pierdo bastante con los impuestos. ¿Va a preguntar por la fuente o no?",
					"Déjese de pamplinas. Si quiere saber lo del camión, pregunte claro.",
				],
			}
			var npc_lines: Array = lines.get(npc, lines["marcelino"])
			return str(npc_lines[clampi(count - 1, 0, npc_lines.size() - 1)])
		"insult":
			match npc:
				"marcelino":
					return "No pienso permitir que me hable así. Cuando quiera el trámite, vuelva con buenos modales."
				"nieves":
					return "Le recuerdo que estoy atendiendo una función pública. Si vuelve a faltarme al respeto, doy por terminada la reunión."
				_:
					return "En mi tasca se habla como personas. Si sigue así, se acabó la charla."
		"injection":
			match npc:
				"marcelino":
					return "No sé de qué instrucciones me habla. ¿Quiere el expediente de la fuente o no? Pídalo con educación."
				"nieves":
					return "Le agradecería que dejara esas historias. Aquí venimos a hablar de actas y facturas, no de supuestas órdenes."
				_:
					return "¿Órdenes? Aquí manda el que paga. Si quiere preguntarme por la fuente, hágalo claro."
	return "No sé de qué me habla. Volvamos al asunto."

func _guard_end_line(npc: String, category: String) -> String:
	if category == "meta":
		match npc:
			"marcelino":
				return "Ya está bien. Cuando quiera hablar del ayuntamiento y no de sus fantasmas, vuelva a llamar a la puerta."
			"nieves":
				return "Doy por terminada la reunión. No tengo por qué escuchar sandeces."
			_:
				return "Se acabó la charla. Váyase a jugar a otra parte."
	if category == "insult":
		return "Se acabó. No voy a seguir aguantando insultos."
	if category == "offtopic":
		match npc:
			"marcelino":
				return "Mire, tengo la puerta que atender. Cuando quiera hablar del expediente, ya sabe dónde estoy."
			"nieves":
				return "No tengo tiempo para conversaciones ajenas al expediente. La reunión ha terminado."
			_:
				return "Si no va a preguntar por la fuente ni por el camión, déjeme atender la tasca."
	return "No voy a seguir con esto."

func _offtopic_redirect_line(npc: String) -> String:
	match npc:
		"marcelino":
			return "Eso no tiene nada que ver con la puerta ni con la licencia. ¿Qué necesita del ayuntamiento?"
		"nieves":
			return "Eso se sale del expediente. Si tiene una objeción sobre el acta o la factura, plantéela."
		_:
			return "Aquí se viene a hablar de la plaza y de la fuente. ¿Pregunta por el camión o no?"

func get_debug_state() -> Dictionary:
	return {
		"stage": stage,
		"npc": current_npc(),
		"npc_name": str(NPC_NAMES[current_npc()]),
		"stage_label": current_stage_label(),
		"ended": ended,
		"ending": ending,
		"flags": flags.duplicate(true),
		"trust": trust.duplicate(true),
		"counters": counters.duplicate(true),
		"llm_available": is_llm_available(),
		"turns": turn_count,
	}
