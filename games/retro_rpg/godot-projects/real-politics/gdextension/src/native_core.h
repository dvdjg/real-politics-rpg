#ifndef REAL_POLITICS_NATIVE_CORE_H
#define REAL_POLITICS_NATIVE_CORE_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/string.hpp>

using namespace godot;

/**
 * Para qué sirve: expone información de compilación/plataforma y backends LLM candidatos desde C++20 a Godot.
 * Quién la usa: smoke tests, UI de diagnóstico y futuros selectores de backend.
 * Necesita: GDExtension cargada con API 4.8; no requiere modelo cargado.
 * No hace: no carga modelos, no genera texto y no modifica estado de simulación.
 */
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
