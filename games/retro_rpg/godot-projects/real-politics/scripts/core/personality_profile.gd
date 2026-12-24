class_name PersonalityProfile
extends Resource
## Para qué sirve: ejes de personalidad graduados (Big Five, ambición, lealtad, clientelismo, impulsividad y eje estatismo).
## Quién la usa: CharacterProfile, AgentDecisionCycle.build_prompt y simulación social.
## Necesita: valores 0..1 salvo statism_axis, que va de -1 (mercado libre) a 1 (estatismo).
## Límites: no define comportamiento por sí solo ni contiene memoria o relaciones.

@export_range(0.0, 1.0, 0.01) var openness: float = 0.5
@export_range(0.0, 1.0, 0.01) var conscientiousness: float = 0.5
@export_range(0.0, 1.0, 0.01) var extraversion: float = 0.5
@export_range(0.0, 1.0, 0.01) var agreeableness: float = 0.5
@export_range(0.0, 1.0, 0.01) var neuroticism: float = 0.5
@export_range(0.0, 1.0, 0.01) var ambition: float = 0.5
@export_range(0.0, 1.0, 0.01) var loyalty: float = 0.5
@export_range(0.0, 1.0, 0.01) var clientelism_tendency: float = 0.5
@export_range(0.0, 1.0, 0.01) var impulsivity: float = 0.5
@export_range(-1.0, 1.0, 0.01) var statism_axis: float = 0.0
