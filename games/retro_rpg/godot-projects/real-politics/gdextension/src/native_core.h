#ifndef REAL_POLITICS_NATIVE_CORE_H
#define REAL_POLITICS_NATIVE_CORE_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/string.hpp>

using namespace godot;

class NativeCore : public RefCounted {
	GDCLASS(NativeCore, RefCounted)

protected:
	static void _bind_methods();

public:
	NativeCore();
	~NativeCore();

	String ping() const;
	String get_platform_name() const;
	Dictionary get_build_info() const;
	PackedStringArray get_llm_backend_candidates() const;
};

#endif
