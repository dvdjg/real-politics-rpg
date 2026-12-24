class_name PlanBlock
extends Resource
## Para qué sirve: bloque de plan diario de un NPC (franja horaria, actividad, lugar, prioridad y flexibilidad).
## Quién la usa: CharacterProfile.daily_plan y el orquestador de simulación (pendiente de implementar).
## Necesita: minutos de simulación coherentes (start_minute < end_minute) y location_id/activity no vacíos al usarse.
## Límites: no ejecuta la actividad ni conoce affordances; solo describe la intención planificada.

@export var start_minute: int = 0
@export var end_minute: int = 60
@export var activity: String = ""
@export var location_id: String = ""
@export_range(1, 10, 1) var priority: int = 5
@export var flexible: bool = true
