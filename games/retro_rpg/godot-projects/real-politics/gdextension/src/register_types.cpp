#include "register_types.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

#include "native_core.h"
#include "native_decision_contract.h"
#include "native_logger.h"
#include "native_social_rule.h"
#ifdef REAL_POLITICS_WITH_LLAMA
#include "native_llama_backend.h"
#endif

void initialize_real_politics_module(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
	GDREGISTER_CLASS(NativeCore);
	GDREGISTER_CLASS(NativeDecisionContract);
	GDREGISTER_CLASS(NativeLogger);
	GDREGISTER_CLASS(NativeSocialRule);
#ifdef REAL_POLITICS_WITH_LLAMA
	GDREGISTER_CLASS(NativeLlamaBackend);
#endif
}

void uninitialize_real_politics_module(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
}

extern "C" {
GDExtensionBool GDE_EXPORT real_politics_library_init(
		GDExtensionInterfaceGetProcAddress p_get_proc_address,
		GDExtensionClassLibraryPtr p_library,
		GDExtensionInitialization *r_initialization) {
	GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(initialize_real_politics_module);
	init_obj.register_terminator(uninitialize_real_politics_module);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
}
