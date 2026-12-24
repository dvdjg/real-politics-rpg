class_name MemoryItem
extends Resource
## Para qué sirve: recuerdo episódico recuperable con importancia, valencia emocional, participantes y embedding opcional.
## Quién la usa: CharacterProfile.memory_stream, AgentDecisionCycle.retrieve_memories y NativeLLMBackend.
## Necesita: content legible; importance 1..10; emotional_valence -1..1; sim_minute de simulación.
## Límites: no interpreta la memoria ni decide acciones; retrieval_score solo puntúa recencia/similitud/importancia.

@export var id: String = ""
@export var sim_minute: int = 0
@export var kind: String = "episodic"
@export_multiline var content: String = ""
@export_range(1, 10, 1) var importance: int = 3
@export_range(-1.0, 1.0, 0.01) var emotional_valence: float = 0.0
@export var participants: PackedStringArray = PackedStringArray()
@export var embedding: PackedFloat32Array = PackedFloat32Array()
@export var last_recalled_minute: int = 0

func retrieval_score(now_minute: int, query_similarity: float, half_life_minutes: float = 1440.0) -> float:
	var age := maxf(0.0, float(now_minute - sim_minute))
	var recency := pow(0.5, age / maxf(half_life_minutes, 1.0))
	var importance_score := float(importance) / 10.0
	return 0.5 * clampf(query_similarity, 0.0, 1.0) + 0.3 * recency + 0.2 * importance_score
