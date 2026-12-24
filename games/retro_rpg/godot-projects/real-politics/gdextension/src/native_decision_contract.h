#ifndef REAL_POLITICS_NATIVE_DECISION_CONTRACT_H
#define REAL_POLITICS_NATIVE_DECISION_CONTRACT_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/string.hpp>

/**
 * Para qué sirve: valida en C++20 la respuesta JSON de decisión de un NPC contra el contrato de acciones permitidas.
 * Quién la usa: NativeLLMBackend y la prueba aislada de Fase 5; evita aceptar acciones fuera de la lista blanca o tipos inválidos.
 * Necesita: texto JSON y la lista de ids de acciones disponibles; no llama al modelo ni aplica cambios al mundo.
 * No hace: no valida las acciones del Amo del Calabozo ni sustituye el fallback determinista del ciclo de decisión.
 */
class NativeDecisionContract : public godot::RefCounted {
	GDCLASS(NativeDecisionContract, RefCounted)

protected:
	static void _bind_methods();

public:
	godot::Dictionary validate_decision(const godot::String &p_raw, const godot::PackedStringArray &p_allowed_actions) const;
};

#endif
