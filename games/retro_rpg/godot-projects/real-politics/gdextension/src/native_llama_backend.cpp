#include "native_llama_backend.h"

#include <ggml-backend.h>
#include <godot_cpp/core/class_db.hpp>
#include <llama.h>

#include <algorithm>
#include <chrono>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

using namespace godot;

namespace {

void free_sampler(llama_sampler *sampler) {
	if (sampler != nullptr) {
		llama_sampler_free(sampler);
	}
}

void free_batch(llama_batch_ext *batch) {
	if (batch != nullptr) {
		llama_batch_ext_free(batch);
	}
}

std::string to_utf8(const String &value) {
	const CharString utf8 = value.utf8();
	return std::string(utf8.get_data());
}

} // namespace

void NativeLlamaBackend::_bind_methods() {
	ClassDB::bind_method(D_METHOD("is_compiled"), &NativeLlamaBackend::is_compiled);
	ClassDB::bind_method(D_METHOD("is_model_loaded"), &NativeLlamaBackend::is_model_loaded);
	ClassDB::bind_method(D_METHOD("get_backend_info"), &NativeLlamaBackend::get_backend_info);
	ClassDB::bind_method(D_METHOD("load_model", "path", "n_ctx", "n_gpu_layers", "n_threads"), &NativeLlamaBackend::load_model, DEFVAL(2048), DEFVAL(0), DEFVAL(0));
	ClassDB::bind_method(D_METHOD("unload_model"), &NativeLlamaBackend::unload_model);
	ClassDB::bind_method(D_METHOD("request_cancel"), &NativeLlamaBackend::request_cancel);
	ClassDB::bind_method(D_METHOD("generate", "prompt", "max_tokens", "temperature", "seed", "grammar"), &NativeLlamaBackend::generate, DEFVAL(128), DEFVAL(0.0), DEFVAL(1234), DEFVAL(String()));
	ClassDB::bind_method(D_METHOD("get_model_path"), &NativeLlamaBackend::get_model_path);
	ClassDB::bind_method(D_METHOD("get_context_size"), &NativeLlamaBackend::get_context_size);
	ClassDB::bind_method(D_METHOD("get_last_error"), &NativeLlamaBackend::get_last_error);
	ClassDB::bind_method(D_METHOD("get_last_stats"), &NativeLlamaBackend::get_last_stats);
}

NativeLlamaBackend::NativeLlamaBackend() {
}

NativeLlamaBackend::~NativeLlamaBackend() {
	unload_model();
}

bool NativeLlamaBackend::is_compiled() const {
	return true;
}

bool NativeLlamaBackend::is_model_loaded() const {
	return model_ != nullptr && context_ != nullptr && vocab_ != nullptr;
}

Dictionary NativeLlamaBackend::get_backend_info() const {
	Dictionary info;
	info["compiled"] = true;
	info["model_loaded"] = is_model_loaded();
	info["model_path"] = String::utf8(model_path_.c_str());
	info["context_size"] = context_size_;
	info["gpu_offload_supported"] = llama_supports_gpu_offload();
	const char *system_info = llama_print_system_info();
	info["system_info"] = String::utf8(system_info != nullptr ? system_info : "");
	info["last_error"] = String::utf8(last_error_.c_str());
	return info;
}

bool NativeLlamaBackend::load_model(const String &p_path, int32_t p_n_ctx, int32_t p_n_gpu_layers, int32_t p_n_threads) {
	unload_model();
	last_error_.clear();

	if (p_n_ctx <= 0) {
		p_n_ctx = 2048;
	}

	if (!backend_initialized_) {
		ggml_backend_load_all();
		llama_backend_init();
		backend_initialized_ = true;
	}

	const std::string path = to_utf8(p_path);
	if (path.empty()) {
		last_error_ = "empty model path";
		return false;
	}

	llama_model_params model_params = llama_model_default_params();
	model_params.n_gpu_layers = p_n_gpu_layers;
	llama_model *model = llama_model_load_from_file(path.c_str(), model_params);
	if (model == nullptr) {
		last_error_ = "failed to load model: " + path;
		return false;
	}

	llama_context_params context_params = llama_context_default_params();
	context_params.n_ctx = static_cast<uint32_t>(p_n_ctx);
	context_params.n_batch = std::min<uint32_t>(2048u, context_params.n_ctx);
	context_params.n_ubatch = std::min<uint32_t>(512u, context_params.n_batch);
	if (p_n_threads > 0) {
		context_params.n_threads = p_n_threads;
		context_params.n_threads_batch = p_n_threads;
	}

	llama_context *context = llama_init_from_model(model, context_params);
	if (context == nullptr) {
		llama_model_free(model);
		last_error_ = "failed to create llama context";
		return false;
	}

	const llama_vocab *vocab = llama_model_get_vocab(model);
	if (vocab == nullptr) {
		llama_free(context);
		llama_model_free(model);
		last_error_ = "model has no vocabulary";
		return false;
	}

	model_ = model;
	context_ = context;
	vocab_ = vocab;
	model_path_ = path;
	context_size_ = static_cast<int32_t>(llama_n_ctx(context_));
	return true;
}

void NativeLlamaBackend::unload_model() {
	if (context_ != nullptr) {
		llama_free(context_);
		context_ = nullptr;
	}
	if (model_ != nullptr) {
		llama_model_free(model_);
		model_ = nullptr;
	}
	vocab_ = nullptr;
	model_path_.clear();
	context_size_ = 0;
	last_prompt_tokens_ = 0;
	last_generated_tokens_ = 0;
	last_prompt_ms_ = 0.0;
	last_decode_ms_ = 0.0;
	last_total_ms_ = 0.0;
	last_reused_tokens_ = 0;
	cancelled_ = false;
	cancel_requested_.store(false);
}

void NativeLlamaBackend::request_cancel() {
	cancel_requested_.store(true);
}

String NativeLlamaBackend::generate(const String &p_prompt, int32_t p_max_tokens, double p_temperature, int32_t p_seed, const String &p_grammar) {
	last_error_.clear();
	last_prompt_tokens_ = 0;
	last_generated_tokens_ = 0;
	last_prompt_ms_ = 0.0;
	last_decode_ms_ = 0.0;
	last_total_ms_ = 0.0;
	cancelled_ = false;
	const auto start_time = std::chrono::steady_clock::now();
	if (cancel_requested_.load()) {
		cancelled_ = true;
		last_error_ = "cancelled";
		cancel_requested_.store(false);
		return String();
	}
	if (!is_model_loaded()) {
		last_error_ = "model not loaded";
		return String();
	}

	const std::string prompt = to_utf8(p_prompt);
	if (prompt.empty()) {
		last_error_ = "empty prompt";
		return String();
	}

	const int32_t n_ctx = static_cast<int32_t>(llama_n_ctx(context_));
	if (n_ctx <= 1) {
		last_error_ = "invalid context size";
		return String();
	}

	int32_t max_tokens = std::max<int32_t>(1, p_max_tokens);
	max_tokens = std::min<int32_t>(max_tokens, n_ctx - 1);

	const int32_t prompt_len = static_cast<int32_t>(prompt.size());
	int32_t n_prompt = llama_tokenize(vocab_, prompt.c_str(), prompt_len, nullptr, 0, true, true);
	if (n_prompt < 0) {
		n_prompt = -n_prompt;
	}
	if (n_prompt <= 0) {
		last_error_ = "failed to tokenize prompt";
		return String();
	}

	std::vector<llama_token> tokens(static_cast<size_t>(n_prompt));
	const int32_t n_tokens = llama_tokenize(vocab_, prompt.c_str(), prompt_len, tokens.data(), n_prompt, true, true);
	if (n_tokens <= 0) {
		last_error_ = "prompt exceeds context size";
		return String();
	}
	tokens.resize(static_cast<size_t>(n_tokens));
	last_prompt_tokens_ = n_tokens;

	const int32_t max_prompt_tokens = std::max<int32_t>(1, n_ctx - max_tokens);
	if (static_cast<int32_t>(tokens.size()) > max_prompt_tokens) {
		tokens.erase(tokens.begin(), tokens.end() - max_prompt_tokens);
	}

	int32_t common_prefix = 0;
	const int32_t shared_limit = static_cast<int32_t>(std::min(tokens.size(), cached_prompt_tokens_.size()));
	while (common_prefix < shared_limit && tokens[static_cast<size_t>(common_prefix)] == cached_prompt_tokens_[static_cast<size_t>(common_prefix)]) {
		++common_prefix;
	}
	const int32_t n_prompt_tokens = static_cast<int32_t>(tokens.size());
	if (common_prefix >= n_prompt_tokens) {
		common_prefix = std::max<int32_t>(0, n_prompt_tokens - 1);
	}
	llama_memory_t memory = llama_get_memory(context_);
	if (common_prefix <= 0) {
		llama_memory_clear(memory, true);
		common_prefix = 0;
	} else if (!llama_memory_seq_rm(memory, 0, common_prefix, -1)) {
		llama_memory_clear(memory, true);
		common_prefix = 0;
	}
	last_reused_tokens_ = common_prefix;

	llama_sampler_chain_params sampler_params = llama_sampler_chain_default_params();
	std::unique_ptr<llama_sampler, decltype(&free_sampler)> sampler(llama_sampler_chain_init(sampler_params), &free_sampler);
	if (!sampler) {
		last_error_ = "failed to create sampler";
		return String();
	}
	const std::string grammar_text = to_utf8(p_grammar);
	if (!grammar_text.empty()) {
		llama_sampler *grammar_sampler = llama_sampler_init_grammar(vocab_, grammar_text.c_str(), "root");
		if (grammar_sampler == nullptr) {
			last_error_ = "failed to create grammar sampler";
			return String();
		}
		llama_sampler_chain_add(sampler.get(), grammar_sampler);
	}
	if (p_temperature <= 0.0) {
		llama_sampler_chain_add(sampler.get(), llama_sampler_init_greedy());
	} else {
		llama_sampler_chain_add(sampler.get(), llama_sampler_init_penalties(llama_vocab_n_tokens(vocab_), 64, 1.12f, 0.0f, 0.0f));
		llama_sampler_chain_add(sampler.get(), llama_sampler_init_top_k(20));
		llama_sampler_chain_add(sampler.get(), llama_sampler_init_top_p(0.80f, 1));
		llama_sampler_chain_add(sampler.get(), llama_sampler_init_temp(static_cast<float>(p_temperature)));
		llama_sampler_chain_add(sampler.get(), llama_sampler_init_dist(static_cast<uint32_t>(p_seed)));
	}

	std::unique_ptr<llama_batch_ext, decltype(&free_batch)> batch(llama_batch_ext_init(context_), &free_batch);
	if (!batch) {
		last_error_ = "failed to create batch";
		return String();
	}

	for (int32_t i = common_prefix; i < n_prompt_tokens; ++i) {
		const int32_t index = llama_batch_ext_add_token(batch.get(), 0, tokens[static_cast<size_t>(i)]);
		if (index < 0) {
			last_error_ = "failed to add prompt token to batch";
			return String();
		}
		llama_pos position = i;
		llama_batch_ext_set_pos(batch.get(), index, &position);
		llama_batch_ext_set_output_logits(batch.get(), index, i == n_prompt_tokens - 1);
	}

	int32_t status = llama_process(context_, LLAMA_PROCESS_TYPE_DECODE, batch.get());
	const auto prompt_done = std::chrono::steady_clock::now();
	last_prompt_ms_ = std::chrono::duration<double, std::milli>(prompt_done - start_time).count();
	cached_prompt_tokens_ = tokens;
	if (status != 0) {
		last_error_ = "prompt decode failed with code " + std::to_string(status);
		last_total_ms_ = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start_time).count();
		return String();
	}
	llama_pos next_position = n_prompt_tokens;
	int32_t generated_tokens = 0;
	std::string output;
	std::vector<char> piece(64);

	for (int32_t generated = 0; generated < max_tokens; ++generated) {
		if (cancel_requested_.load()) {
			cancelled_ = true;
			last_error_ = "cancelled";
			break;
		}
		const llama_token token = llama_sampler_sample(sampler.get(), context_, -1);
		if (llama_vocab_is_eog(vocab_, token) || token == llama_vocab_eot(vocab_) || token == llama_vocab_eos(vocab_)) {
			break;
		}
		++generated_tokens;

		int32_t piece_length = llama_token_to_piece(vocab_, token, piece.data(), static_cast<int32_t>(piece.size()), 0, false);
		if (piece_length < 0) {
			piece.resize(static_cast<size_t>(-piece_length));
			piece_length = llama_token_to_piece(vocab_, token, piece.data(), static_cast<int32_t>(piece.size()), 0, false);
		}
		if (piece_length > 0) {
			output.append(piece.data(), static_cast<size_t>(piece_length));
		}

		if (generated + 1 >= max_tokens) {
			break;
		}

		llama_batch_ext_clear(batch.get());
		const int32_t index = llama_batch_ext_add_token(batch.get(), 0, token);
		if (index < 0) {
			last_error_ = "failed to add generated token to batch";
			break;
		}
		llama_pos position = next_position++;
		llama_batch_ext_set_pos(batch.get(), index, &position);
		llama_batch_ext_set_output_logits(batch.get(), index, true);

		status = llama_process(context_, LLAMA_PROCESS_TYPE_DECODE, batch.get());
		if (status != 0) {
			last_error_ = "decode failed with code " + std::to_string(status);
			break;
		}
	}

	const auto end_time = std::chrono::steady_clock::now();
	cancel_requested_.store(false);
	last_generated_tokens_ = generated_tokens;
	last_decode_ms_ = std::chrono::duration<double, std::milli>(end_time - prompt_done).count();
	last_total_ms_ = std::chrono::duration<double, std::milli>(end_time - start_time).count();
	return String::utf8(output.c_str());
}

String NativeLlamaBackend::get_model_path() const {
	return String::utf8(model_path_.c_str());
}

int32_t NativeLlamaBackend::get_context_size() const {
	return context_size_;
}

String NativeLlamaBackend::get_last_error() const {
	return String::utf8(last_error_.c_str());
}

Dictionary NativeLlamaBackend::get_last_stats() const {
	Dictionary stats;
	stats["prompt_tokens"] = last_prompt_tokens_;
	stats["reused_prompt_tokens"] = last_reused_tokens_;
	stats["generated_tokens"] = last_generated_tokens_;
	stats["prompt_ms"] = last_prompt_ms_;
	stats["decode_ms"] = last_decode_ms_;
	stats["total_ms"] = last_total_ms_;
	stats["tokens_per_s"] = last_decode_ms_ > 0.0 ? static_cast<double>(last_generated_tokens_) * 1000.0 / last_decode_ms_ : 0.0;
	stats["cancelled"] = cancelled_;
	stats["last_error"] = String::utf8(last_error_.c_str());
	return stats;
}
