#include "native_core.h"

#include <godot_cpp/core/class_db.hpp>

#if defined(_MSVC_LANG)
static_assert(_MSVC_LANG >= 202002L, "Real Politics native code requires C++20 or newer");
#else
static_assert(__cplusplus >= 202002L, "Real Politics native code requires C++20 or newer");
#endif

void NativeCore::_bind_methods() {
	ClassDB::bind_method(D_METHOD("ping"), &NativeCore::ping);
	ClassDB::bind_method(D_METHOD("get_platform_name"), &NativeCore::get_platform_name);
	ClassDB::bind_method(D_METHOD("get_build_info"), &NativeCore::get_build_info);
	ClassDB::bind_method(D_METHOD("get_llm_backend_candidates"), &NativeCore::get_llm_backend_candidates);
}

NativeCore::NativeCore() {
}

NativeCore::~NativeCore() {
}

String NativeCore::ping() const {
	return "native-cpp-ok";
}

String NativeCore::get_platform_name() const {
#if defined(__ANDROID__)
	return "android";
#elif defined(_WIN32)
	return "windows";
#elif defined(__linux__)
	return "linux";
#elif defined(__APPLE__)
	return "macos";
#else
	return "unknown";
#endif
}

Dictionary NativeCore::get_build_info() const {
	Dictionary info;
	info["platform"] = get_platform_name();
#if defined(_MSC_VER)
	info["compiler"] = "msvc";
#elif defined(__clang__)
	info["compiler"] = "clang";
#elif defined(__GNUC__)
	info["compiler"] = "gcc";
#else
	info["compiler"] = "unknown";
#endif
	info["api_version"] = "4.8";
	info["language"] = "C++";
	return info;
}

PackedStringArray NativeCore::get_llm_backend_candidates() const {
	PackedStringArray candidates;
	if (get_platform_name() == "android") {
		candidates.push_back("hexagon");
		candidates.push_back("opencl");
		candidates.push_back("cpu");
	} else {
		candidates.push_back("vulkan");
		candidates.push_back("cpu");
	}
	return candidates;
}
