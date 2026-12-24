#ifndef REAL_POLITICS_NATIVE_SOCIAL_RULE_H
#define REAL_POLITICS_NATIVE_SOCIAL_RULE_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

#include "social_rule.h"

#include <string>

/**
 * Para qué sirve: wrapper Godot de SocialRule; expone en GDScript pedir_favor, reset/restore y consultas de favor, interacciones y desbloqueos.
 * Quién la usa: escena de humo de Fase 2 (menú de interacción con NPC) y smoke automatizado.
 * Necesita: instancia creada desde ClassDB; estado solo en memoria (el guardado JSON lo orquesta GDScript).
 * No hace: no abre archivos, no registra telemetría JSONL (eso lo hace NativeLogger) y no conoce nodos de escena.
 */
class NativeSocialRule : public godot::RefCounted {
	GDCLASS(NativeSocialRule, RefCounted)

	SocialRule rule_;
	std::string last_error_;

protected:
	static void _bind_methods();

public:
	NativeSocialRule();
	~NativeSocialRule() override;

	void reset();
	godot::Dictionary apply_action(const godot::String &p_action);
	void restore_state(int32_t p_favor, int32_t p_interactions, bool p_data_unlocked);
	int32_t get_favor() const;
	int32_t get_interactions() const;
	bool is_data_unlocked() const;
	bool is_door_unlocked() const;
	godot::Dictionary get_state() const;
	godot::String get_last_error() const;
};

#endif
