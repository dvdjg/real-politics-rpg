#ifndef REAL_POLITICS_NATIVE_LOGGER_H
#define REAL_POLITICS_NATIVE_LOGGER_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/string.hpp>

#include <memory>
#include <string>

class JsonlLogger;

class NativeLogger : public godot::RefCounted {
	GDCLASS(NativeLogger, RefCounted)

	std::unique_ptr<JsonlLogger> logger_;
	std::string resolved_path_;
	std::string last_error_;

protected:
	static void _bind_methods();

public:
	NativeLogger();
	~NativeLogger() override;

	bool initialize(const godot::String &p_path, bool p_append = true);
	void shutdown();
	bool is_open() const;
	bool log_event(const godot::String &p_level, const godot::String &p_subsystem, const godot::String &p_event_id, const godot::String &p_message = "", int32_t p_frame_ms = 0);
	godot::String get_path() const;
	godot::String get_last_error() const;
};

#endif
