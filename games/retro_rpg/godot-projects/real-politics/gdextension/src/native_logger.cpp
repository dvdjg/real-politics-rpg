#include "native_logger.h"

#include "jsonl_logger.h"

#include <godot_cpp/classes/project_settings.hpp>
#include <godot_cpp/core/class_db.hpp>

#include <string>

using namespace godot;

namespace {

std::string to_utf8(const String &value) {
	const CharString utf8 = value.utf8();
	return std::string(utf8.get_data());
}

} // namespace

void NativeLogger::_bind_methods() {
	ClassDB::bind_method(D_METHOD("initialize", "path", "append"), &NativeLogger::initialize, DEFVAL(true));
	ClassDB::bind_method(D_METHOD("shutdown"), &NativeLogger::shutdown);
	ClassDB::bind_method(D_METHOD("is_open"), &NativeLogger::is_open);
	ClassDB::bind_method(D_METHOD("log_event", "level", "subsystem", "event_id", "message", "frame_ms"), &NativeLogger::log_event, DEFVAL(""), DEFVAL(0));
	ClassDB::bind_method(D_METHOD("get_path"), &NativeLogger::get_path);
	ClassDB::bind_method(D_METHOD("get_last_error"), &NativeLogger::get_last_error);
}

NativeLogger::NativeLogger() : logger_(std::make_unique<JsonlLogger>()) {
}

NativeLogger::~NativeLogger() {
	if (logger_) {
		logger_->close();
	}
}

bool NativeLogger::initialize(const String &p_path, bool p_append) {
	last_error_.clear();
	String resolved = p_path;
	if (resolved.begins_with("user://") || resolved.begins_with("res://")) {
		resolved = ProjectSettings::get_singleton()->globalize_path(resolved);
	}
	resolved_path_ = to_utf8(resolved);
	const bool opened = logger_->open(resolved_path_, p_append);
	if (!opened) {
		last_error_ = logger_->last_error();
	}
	return opened;
}

void NativeLogger::shutdown() {
	logger_->close();
}

bool NativeLogger::is_open() const {
	return logger_ != nullptr && logger_->is_open();
}

bool NativeLogger::log_event(const String &p_level, const String &p_subsystem, const String &p_event_id, const String &p_message, int32_t p_frame_ms) {
	const std::string level = to_utf8(p_level);
	const std::string subsystem = to_utf8(p_subsystem);
	const std::string event_id = to_utf8(p_event_id);
	const std::string message = to_utf8(p_message);
	const bool written = logger_->log(level, subsystem, event_id, message, p_frame_ms);
	if (!written) {
		last_error_ = logger_->last_error();
	}
	return written;
}

String NativeLogger::get_path() const {
	return String::utf8(resolved_path_.c_str());
}

String NativeLogger::get_last_error() const {
	return String::utf8(last_error_.c_str());
}
