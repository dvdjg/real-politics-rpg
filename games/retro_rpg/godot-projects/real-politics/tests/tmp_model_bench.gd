extends SceneTree
func _fresh_core(model_path: String, stage: int, llm: NativeLLMBackend) -> VoiceSpikeCore:
	var core := VoiceSpikeCore.new(llm)
	core.set_llm_enabled(false)
	if stage >= 1:
		core.process_input("Por favor, vengo a auditar el expediente de la fuente.")
	if stage >= 2:
		core.process_input("La factura habla de grava y el acta de una fuente; hay una contradicción.")
	if stage >= 3:
		core.process_input("¿Viste el camión de adoquines del concejal?")
	core.set_llm_enabled(true)
	return core

func _initialize() -> void:
	var model := OS.get_environment("BENCH_MODEL")
	var ctx := int(OS.get_environment("BENCH_CTX")) if OS.get_environment("BENCH_CTX") != "" else 1024
	var llm := NativeLLMBackend.new()
	var load_start := Time.get_ticks_msec()
	var loaded := llm.configure(model, ctx, 64, 0.0, 8)
	print("BENCH_MODEL file=%s loaded=%s load_ms=%d ctx=%d" % [model.get_file(), str(loaded), Time.get_ticks_msec() - load_start, ctx])
	var cases := [
		[0, "Hola, ¿qué tal?"],
		[0, "¿Me deja pasar?"],
		[1, "La factura habla de grava y el acta de una fuente desmontable."],
		[2, "¿Viste el camión de adoquines del concejal?"],
		[3, "Vamos a denunciar en el registro."],
	]
	var total := 0
	for case_index in range(cases.size()):
		if OS.get_environment("BENCH_ONLY") != "" and not OS.get_environment("BENCH_ONLY").split(",").has(str(case_index)):
			continue
		var entry: Array = cases[case_index]
		var stage := int(entry[0])
		var text := str(entry[1])
		var core := _fresh_core(model, stage, llm)
		var start := Time.get_ticks_msec()
		var t := core.process_input(text)
		var elapsed := Time.get_ticks_msec() - start
		total += elapsed
		print("BENCH_CASE stage=%d ms=%d used=%s ok=%s action=%s stage_after=%s ending=%s skip=%s prompt=%s reused=%s tps=%.1f dialogue=%s" % [
			stage, elapsed, str(t.get("llm_used", false)), str(t.get("llm_ok", false)), str(t.get("llm_action", "")),
			str(t.get("stage_after", -1)), str(t.get("ending", "")), str(t.get("llm_skip_reason", "")),
			str(t.get("llm_prompt_tokens", -1)), str(t.get("llm_reused_tokens", -1)), float(t.get("llm_tokens_per_s", 0.0)),
			str(t.get("dialogue", "")).substr(0, 180).replace("\n", " "),
		])
	llm.unload_model()
	print("BENCH_DONE total_ms=%d" % total)
	quit(0)
