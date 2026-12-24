#include "social_rule.h"

#include <algorithm>

void SocialRule::reset() {
	favor_ = 0;
	interactions_ = 0;
	data_unlocked_ = false;
}

SocialRuleOutcome SocialRule::apply_action(const std::string& action) {
	SocialRuleOutcome outcome;
	outcome.action = action;
	if (action != "pedir_favor") {
		outcome.accepted = false;
		outcome.message = "accion_desconocida";
	} else {
		favor_ = std::min(favor_ + kFavorPerAsk, kMaxFavor);
		interactions_ += 1;
		if (favor_ >= kDoorUnlockFavor) {
			data_unlocked_ = true;
		}
		outcome.accepted = true;
		outcome.message = data_unlocked_ ? "dato_y_puerta_desbloqueados" : "favor_registrado";
	}
	outcome.favor = favor_;
	outcome.interactions = interactions_;
	outcome.data_unlocked = data_unlocked_;
	outcome.door_unlocked = door_unlocked();
	return outcome;
}

void SocialRule::restore(int favor, int interactions, bool data_unlocked) {
	favor_ = std::clamp(favor, 0, kMaxFavor);
	interactions_ = std::max(0, interactions);
	data_unlocked_ = data_unlocked;
}

int SocialRule::favor() const {
	return favor_;
}

int SocialRule::interactions() const {
	return interactions_;
}

bool SocialRule::data_unlocked() const {
	return data_unlocked_;
}

bool SocialRule::door_unlocked() const {
	return data_unlocked_ && favor_ >= kDoorUnlockFavor;
}
