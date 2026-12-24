#include "native_decision_contract.h"

#include <godot_cpp/classes/json.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/variant.hpp>

#include <algorithm>
#include <cmath>
#include <iterator>
#include <string>

using namespace godot;

namespace {

constexpr int32_t MAX_DIALOGUE_LENGTH = 500;
constexpr int32_t MAX_RELATION_DELTAS = 8;

Dictionary failure(const String &error) {
	Dictionary result;
	result["ok"] = false;
	result["error"] = error;
	return result;
}

bool as_number(const Variant &value, double &number) {
	if (value.get_type() == Variant::INT) {
		number = static_cast<double>(static_cast<int64_t>(value));
		return true;
	}
	if (value.get_type() == Variant::FLOAT) {
		number = static_cast<double>(value);
		return std::isfinite(number);
	}
	return false;
}

bool contains_key(const char *const *keys, size_t count, const String &key) {
	for (size_t index = 0; index < count; ++index) {
		if (key == keys[index]) {
			return true;
		}
	}
	return false;
}

} // namespace

void NativeDecisionContract::_bind_methods() {
	ClassDB::bind_method(D_METHOD("validate_decision", "raw", "allowed_actions"), &NativeDecisionContract::validate_decision);
}

Dictionary NativeDecisionContract::validate_decision(const String &p_raw, const PackedStringArray &p_allowed_actions) const {
	String text = p_raw.strip_edges();
	if (text.begins_with("```")) {
		const int32_t first_newline = text.find("\n");
		const int32_t closing_fence = text.rfind("```");
		if (first_newline >= 0 && closing_fence > first_newline) {
			text = text.substr(first_newline + 1, closing_fence - first_newline - 1).strip_edges();
		}
	}
	if (!text.begins_with("{")) {
		return failure("missing_json_object");
	}
	const int32_t last_brace = text.rfind("}");
	if (last_brace <= 0) {
		return failure("missing_json_object");
	}
	text = text.substr(0, last_brace + 1);

	const Variant parsed = JSON::parse_string(text);
	if (parsed.get_type() != Variant::DICTIONARY) {
		return failure("invalid_json");
	}
	const Dictionary raw = parsed;

	if (!raw.has("action") || raw["action"].get_type() != Variant::STRING) {
		return failure("missing_action");
	}
	const String action = raw["action"];
	const int32_t allowed_index = p_allowed_actions.find(action);
	if (allowed_index < 0) {
		return failure("action_not_allowed");
	}

	Dictionary decision;
	decision["action"] = action;

	for (const char *field_name : { "target_id", "dialogue", "memory_summary" }) {
		const String field = field_name;
		if (!raw.has(field)) {
			continue;
		}
		if (raw[field].get_type() != Variant::STRING) {
			return failure("invalid_" + field);
		}
		String value = raw[field];
		if (field == "dialogue" && value.length() > MAX_DIALOGUE_LENGTH) {
			value = value.substr(0, MAX_DIALOGUE_LENGTH);
		}
		decision[field] = value;
	}

	if (raw.has("emotion_delta")) {
		if (raw["emotion_delta"].get_type() != Variant::DICTIONARY) {
			return failure("invalid_emotion_delta");
		}
		static const char *const EMOTION_KEYS[] = { "joy", "fear", "anger", "sadness", "trust" };
		const Dictionary raw_delta = raw["emotion_delta"];
		Dictionary sanitized;
		const Array keys = raw_delta.keys();
		for (int32_t index = 0; index < keys.size(); ++index) {
			const String key = keys[index];
			if (!contains_key(EMOTION_KEYS, std::size(EMOTION_KEYS), key)) {
				return failure("unknown_emotion_key");
			}
			double number = 0.0;
			if (!as_number(raw_delta[key], number)) {
				return failure("invalid_emotion_delta");
			}
			sanitized[key] = std::clamp(number, -1.0, 1.0);
		}
		decision["emotion_delta"] = sanitized;
	}

	if (raw.has("need_delta")) {
		if (raw["need_delta"].get_type() != Variant::DICTIONARY) {
			return failure("invalid_need_delta");
		}
		static const char *const NEED_KEYS[] = { "hunger", "rest", "social", "achievement", "control", "security" };
		const Dictionary raw_delta = raw["need_delta"];
		Dictionary sanitized;
		const Array keys = raw_delta.keys();
		for (int32_t index = 0; index < keys.size(); ++index) {
			const String key = keys[index];
			if (!contains_key(NEED_KEYS, std::size(NEED_KEYS), key)) {
				return failure("unknown_need_key");
			}
			double number = 0.0;
			if (!as_number(raw_delta[key], number)) {
				return failure("invalid_need_delta");
			}
			sanitized[key] = std::clamp(number, -25.0, 25.0);
		}
		decision["need_delta"] = sanitized;
	}

	if (raw.has("relation_deltas")) {
		if (raw["relation_deltas"].get_type() != Variant::ARRAY) {
			return failure("invalid_relation_deltas");
		}
		static const char *const RELATION_NUMERIC_KEYS[] = { "trust", "affection", "familiarity", "debt", "rivalry" };
		const Array raw_deltas = raw["relation_deltas"];
		if (raw_deltas.size() > MAX_RELATION_DELTAS) {
			return failure("too_many_relation_deltas");
		}
		Array sanitized_deltas;
		for (int32_t index = 0; index < raw_deltas.size(); ++index) {
			if (raw_deltas[index].get_type() != Variant::DICTIONARY) {
				return failure("invalid_relation_delta");
			}
			const Dictionary raw_delta = raw_deltas[index];
			if (!raw_delta.has("target_id") || raw_delta["target_id"].get_type() != Variant::STRING || String(raw_delta["target_id"]).is_empty()) {
				return failure("invalid_relation_target");
			}
			Dictionary sanitized;
			sanitized["target_id"] = raw_delta["target_id"];
			const Array keys = raw_delta.keys();
			for (int32_t key_index = 0; key_index < keys.size(); ++key_index) {
				const String key = keys[key_index];
				if (key == "target_id") {
					continue;
				}
				if (!contains_key(RELATION_NUMERIC_KEYS, std::size(RELATION_NUMERIC_KEYS), key)) {
					return failure("unknown_relation_key");
				}
				double number = 0.0;
				if (!as_number(raw_delta[key], number)) {
					return failure("invalid_relation_delta");
				}
				const double limit = (key == "familiarity" || key == "rivalry") ? 100.0 : 100.0;
				sanitized[key] = std::clamp(number, -limit, limit);
			}
			sanitized_deltas.append(sanitized);
		}
		decision["relation_deltas"] = sanitized_deltas;
	}

	Dictionary result;
	result["ok"] = true;
	result["decision"] = decision;
	return result;
}
