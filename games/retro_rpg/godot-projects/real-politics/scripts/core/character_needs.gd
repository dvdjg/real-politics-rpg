class_name CharacterNeeds
extends Resource
## Para qué sirve: necesidades de un NPC (0..100, valor bajo = urgente) con decaimiento por hora de simulación.
## Quién la usa: AgentDecisionCycle, simulación de mundo y DirectorAgent.
## Necesita: valores dentro de 0..100; `advance()` recibe minutos de simulación >= 0.
## Límites: no modifica relaciones, memoria ni estado del mundo; no aplica reglas de acción.

const DECAY_PER_HOUR := {
	"hunger": 6.0,
	"rest": 4.0,
	"social": 3.0,
	"achievement": 1.5,
	"control": 1.0,
	"security": 0.5,
}

@export_range(0.0, 100.0, 0.1) var hunger: float = 80.0
@export_range(0.0, 100.0, 0.1) var rest: float = 80.0
@export_range(0.0, 100.0, 0.1) var social: float = 70.0
@export_range(0.0, 100.0, 0.1) var achievement: float = 60.0
@export_range(0.0, 100.0, 0.1) var control: float = 60.0
@export_range(0.0, 100.0, 0.1) var security: float = 60.0

func advance(sim_minutes: float) -> void:
	var hours := maxf(sim_minutes, 0.0) / 60.0
	hunger = clampf(hunger - DECAY_PER_HOUR["hunger"] * hours, 0.0, 100.0)
	rest = clampf(rest - DECAY_PER_HOUR["rest"] * hours, 0.0, 100.0)
	social = clampf(social - DECAY_PER_HOUR["social"] * hours, 0.0, 100.0)
	achievement = clampf(achievement - DECAY_PER_HOUR["achievement"] * hours, 0.0, 100.0)
	control = clampf(control - DECAY_PER_HOUR["control"] * hours, 0.0, 100.0)
	security = clampf(security - DECAY_PER_HOUR["security"] * hours, 0.0, 100.0)

func most_urgent() -> String:
	var values := {
		"hunger": hunger,
		"rest": rest,
		"social": social,
		"achievement": achievement,
		"control": control,
		"security": security,
	}
	var urgent_key := "hunger"
	var urgent_value := hunger
	for key in values:
		if float(values[key]) < urgent_value:
			urgent_key = key
			urgent_value = float(values[key])
	return urgent_key
