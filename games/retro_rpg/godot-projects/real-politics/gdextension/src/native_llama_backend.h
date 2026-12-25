#ifndef REAL_POLITICS_NATIVE_LLAMA_BACKEND_H
#define REAL_POLITICS_NATIVE_LLAMA_BACKEND_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>

#include <atomic>
#include <string>
#include <vector>

struct llama_model;
struct llama_context;
struct llama_vocab;

/**
 * Para qué sirve: wrapper C++ de llama.cpp para cargar un GGUF y generar texto/JSON localmente.
 * Quién la usa: NativeLLMBackend (GDScript) y pruebas de la Fase 5; no está enlazado todavía en Android.
 * Necesita: librerías estáticas de llama.cpp y un archivo GGUF válido; la instancia es dueña del modelo/contexto.
 * No hace: no valida el contrato de memoria/relaciones, no aplica reglas de juego y no es asíncrono ni thread-safe.
 */
class NativeLlamaBackend : public godot::RefCounted {
	GDCLASS(NativeLlamaBackend, RefCounted)

	llama_model *model_ = nullptr;
	llama_context *context_ = nullptr;
	const llama_vocab *vocab_ = nullptr;
	std::string model_path_;
	std::string last_error_;
	std::vector<int32_t> cached_prompt_tokens_;
	int32_t last_reused_tokens_ = 0;
	int32_t context_size_ = 0;
	bool backend_initialized_ = false;
	bool cancelled_ = false;
	std::atomic<bool> cancel_requested_{ false };
	int32_t last_prompt_tokens_ = 0;
	int32_t last_generated_tokens_ = 0;
	double last_prompt_ms_ = 0.0;
	double last_decode_ms_ = 0.0;
	double last_total_ms_ = 0.0;

protected:
	static void _bind_methods();

public:
	NativeLlamaBackend();
	~NativeLlamaBackend() override;

	bool is_compiled() const;
	bool is_model_loaded() const;
	godot::Dictionary get_backend_info() const;
	bool load_model(const godot::String &p_path, int32_t p_n_ctx = 2048, int32_t p_n_gpu_layers = 0, int32_t p_n_threads = 0);
	void unload_model();
	void request_cancel();
	godot::String generate(const godot::String &p_prompt, int32_t p_max_tokens = 128, double p_temperature = 0.0, int32_t p_seed = 1234, const godot::String &p_grammar = godot::String());
	godot::String get_model_path() const;
	int32_t get_context_size() const;
	godot::String get_last_error() const;
	godot::Dictionary get_last_stats() const;
};

#endif
