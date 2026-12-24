#ifndef REAL_POLITICS_SOCIAL_RULE_H
#define REAL_POLITICS_SOCIAL_RULE_H

#include <string>

struct SocialRuleOutcome {
	bool accepted = false;
	std::string action;
	int favor = 0;
	int interactions = 0;
	bool data_unlocked = false;
	bool door_unlocked = false;
	std::string message;
};

/**
 * Para qué sirve: regla determinista del mini-juego de humo «un NPC, una puerta, un dato»: pedir_favor sube el contador de favores (máx. 10) y desbloquea dato/puerta al alcanzar el umbral.
 * Quién la usa: NativeSocialRule (frontera Godot), la escena de Fase 2 y los tests C++ de doctest.
 * Necesita: acción canónica "pedir_favor"; estado en memoria sin persistencia ni dependencias de Godot.
 * No hace: no lee/escribe JSON, no muestra UI, no genera texto ni muta el mundo fuera de su contador de favores.
 */
class SocialRule {
public:
	static constexpr int kMaxFavor = 10;
	static constexpr int kDoorUnlockFavor = 1;
	static constexpr int kFavorPerAsk = 1;

	void reset();
	SocialRuleOutcome apply_action(const std::string& action);
	void restore(int favor, int interactions, bool data_unlocked);

	int favor() const;
	int interactions() const;
	bool data_unlocked() const;
	bool door_unlocked() const;

private:
	int favor_ = 0;
	int interactions_ = 0;
	bool data_unlocked_ = false;
};

#endif
