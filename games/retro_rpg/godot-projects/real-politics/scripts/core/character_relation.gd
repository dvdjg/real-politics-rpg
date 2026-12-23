class_name CharacterRelation
extends Resource

@export var target_id: String = ""
@export_range(-100.0, 100.0, 0.1) var trust: float = 0.0
@export_range(-100.0, 100.0, 0.1) var affection: float = 0.0
@export_range(0.0, 100.0, 0.1) var familiarity: float = 0.0
@export_range(-100.0, 100.0, 0.1) var debt: float = 0.0
@export_range(0.0, 100.0, 0.1) var rivalry: float = 0.0
@export var public_perception: String = ""
@export var private_perception: String = ""
@export var last_updated_minute: int = 0
