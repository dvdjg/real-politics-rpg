class_name PlanBlock
extends Resource

@export var start_minute: int = 0
@export var end_minute: int = 60
@export var activity: String = ""
@export var location_id: String = ""
@export_range(1, 10, 1) var priority: int = 5
@export var flexible: bool = true
