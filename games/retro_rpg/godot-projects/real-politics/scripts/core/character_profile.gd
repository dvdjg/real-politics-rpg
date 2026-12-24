class_name CharacterProfile
extends Resource
## Para qué sirve: perfil estructurado de un NPC (identidad, narrativa base, memoria, relaciones y estado de ejecución).
## Quién la usa: AgentDecisionCycle, DirectorAgent, simulación de mundo y UI de depuración.
## Necesita: recursos PersonalityProfile, CharacterNeeds, CharacterRelation, MemoryItem y PlanBlock; id único y estable.
## Límites: no ejecuta LLM ni escribe la verdad objetiva (timeline); solo almacena datos y expone helpers de acceso.

@export var id: String = ""
@export var display_name: String = ""
@export var faction: String = ""
@export var social_class: String = ""
@export var ideology: String = ""
@export var public_role: String = ""
@export var hidden_agenda: String = ""
@export_multiline var seed_narrative: String = ""
@export var seed_version: int = 1
@export_multiline var trauma_foundational: String = ""
@export_multiline var self_deception: String = ""
@export_multiline var crossed_family_relations: String = ""
@export_multiline var future_desire: String = ""
@export var evolution_arc: String = ""
@export var work_activities: PackedStringArray = PackedStringArray()
@export var ideas: PackedStringArray = PackedStringArray()
@export var objective_history: Array[Dictionary] = []
@export var subjective_memory: Array[Dictionary] = []
@export var city_builder_impact: Dictionary = {}

@export var personality: PersonalityProfile = PersonalityProfile.new()
@export var needs: CharacterNeeds = CharacterNeeds.new()
@export var emotions: Dictionary = {
	"joy": 0.0,
	"fear": 0.0,
	"anger": 0.0,
	"sadness": 0.0,
	"trust": 0.0,
}
@export var goals_short_term: PackedStringArray = PackedStringArray()
@export var goals_medium_term: PackedStringArray = PackedStringArray()
@export var frustrations: PackedStringArray = PackedStringArray()

@export var memory_stream: Array[MemoryItem] = []
@export var relationships: Dictionary = {}
@export var daily_plan: Array[PlanBlock] = []

@export var current_location_id: String = ""
@export var current_activity: String = ""
@export var is_active: bool = false
@export var director_overrides: Array[Dictionary] = []

func add_memory(item: MemoryItem) -> void:
	if item != null:
		memory_stream.append(item)

func get_relation(target_id: String) -> CharacterRelation:
	var raw_relation: Variant = relationships.get(target_id)
	if raw_relation is CharacterRelation:
		return raw_relation
	return null

func get_or_create_relation(target_id: String) -> CharacterRelation:
	var relation := get_relation(target_id)
	if relation == null:
		relation = CharacterRelation.new()
		relation.target_id = target_id
		relationships[target_id] = relation
	return relation

func get_context_summary() -> Dictionary:
	return {
		"id": id,
		"name": display_name,
		"faction": faction,
		"social_class": social_class,
		"ideology": ideology,
		"public_role": public_role,
		"hidden_agenda": hidden_agenda,
		"current_location_id": current_location_id,
		"current_activity": current_activity,
		"emotions": emotions.duplicate(true),
		"most_urgent_need": needs.most_urgent(),
	}
