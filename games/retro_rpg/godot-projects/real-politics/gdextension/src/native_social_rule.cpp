#include "native_social_rule.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace {

std::string to_utf8(const String &value) {
	const CharString utf8 = value.utf8();
	return std::string(utf8.get_data());
}

Dictionary outcome_to_dictionary(const SocialRuleOutcome &outcome) {
	Dictionary dictionary;
	dictionary["accepted"] = outcome.accepted;
	dictionary["action"] = String::utf8(outcome.action.c_str());
	dictionary["favor"] = outcome.favor;
	dictionary["interactions"] = outcome.interactions;
	dictionary["data_unlocked"] = outcome.data_unlocked;
	dictionary["door_unlocked"] = outcome.door_unlocked;
	dictionary["message"] = String::utf8(outcome.message.c_str());
	return dictionary;
}

} // namespace

void NativeSocialRule::_bind_methods() {
	ClassDB::bind_method(D_METHOD("reset"), &NativeSocialRule::reset);
	ClassDB::bind_method(D_METHOD("apply_action", "action"), &NativeSocialRule::apply_action);
	ClassDB::bind_method(D_METHOD("restore_state", "favor", "interactions", "data_unlocked"), &NativeSocialRule::restore_state);
	ClassDB::bind_method(D_METHOD("get_favor"), &NativeSocialRule::get_favor);
	ClassDB::bind_method(D_METHOD("get_interactions"), &NativeSocialRule::get_interactions);
	ClassDB::bind_method(D_METHOD("is_data_unlocked"), &NativeSocialRule::is_data_unlocked);
	ClassDB::bind_method(D_METHOD("is_door_unlocked"), &NativeSocialRule::is_door_unlocked);
	ClassDB::bind_method(D_METHOD("get_state"), &NativeSocialRule::get_state);
	ClassDB::bind_method(D_METHOD("get_last_error"), &NativeSocialRule::get_last_error);
}

NativeSocialRule::NativeSocialRule() = default;

NativeSocialRule::~NativeSocialRule() = default;

void NativeSocialRule::reset() {
	rule_.reset();
	last_error_.clear();
}

Dictionary NativeSocialRule::apply_action(const String &p_action) {
	const std::string action = to_utf8(p_action);
	const SocialRuleOutcome outcome = rule_.apply_action(action);
	if (outcome.accepted) {
		last_error_.clear();
	} else {
		last_error_ = "acción no reconocida: " + action;
	}
	return outcome_to_dictionary(outcome);
}

void NativeSocialRule::restore_state(int32_t p_favor, int32_t p_interactions, bool p_data_unlocked) {
	rule_.restore(p_favor, p_interactions, p_data_unlocked);
	last_error_.clear();
}

int32_t NativeSocialRule::get_favor() const {
	return rule_.favor();
}

int32_t NativeSocialRule::get_interactions() const {
	return rule_.interactions();
}

bool NativeSocialRule::is_data_unlocked() const {
	return rule_.data_unlocked();
}

bool NativeSocialRule::is_door_unlocked() const {
	return rule_.door_unlocked();
}

Dictionary NativeSocialRule::get_state() const {
	Dictionary dictionary;
	dictionary["favor"] = rule_.favor();
	dictionary["interactions"] = rule_.interactions();
	dictionary["data_unlocked"] = rule_.data_unlocked();
	dictionary["door_unlocked"] = rule_.door_unlocked();
	return dictionary;
}

String NativeSocialRule::get_last_error() const {
	return String::utf8(last_error_.c_str());
}
