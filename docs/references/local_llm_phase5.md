# LLM local — spike aislado de Fase 5 (2026-12-24)

Referencia local del spike de inferencia con `llama.cpp`/GGUF detrás de `NativeLlamaBackend` y validación del contrato JSON en C++20. El objetivo es medir una base reproducible sin conectar todavía la simulación ni tocar el mundo.

## Modelo y licencia

- Modelo: **Qwen2.5-0.5B-Instruct Q4_K_M** (`qwen2.5-0.5b-instruct-q4_k_m.gguf`, 491.400.032 bytes, SHA-256 `74a4da8c9fdbcd15bd1f6d01d621410d31c6fc00986f5eb687824e7b93d7a9db`), licencia **Apache-2.0**.
- Fuente fijada al commit `9217f5db79a29953eb74d5343926648285ec7e67` de `Qwen/Qwen2.5-0.5B-Instruct-GGUF`; manifiesto en `games/retro_rpg/assets_src/models/phase5_llm_manifest.json` y licencia en `games/retro_rpg/assets_src/models/Qwen2.5-0.5B-Instruct-GGUF.LICENSE`.
- El GGUF no se versiona: se descarga a `builds/models/qwen2.5-0.5b-instruct-q4_k_m.gguf` (ignorado por Git) y la tool verifica tamaño/SHA-256 antes de ejecutar.
- `scripts/tools/phase5_llm_spike.py --download-only` descarga y verifica el modelo; sin `--download-only` exige que ya exista (o `--allow-download`).

## Inferencia y contrato C++20

- `NativeLlamaBackend` (C++20/GDExtension, solo enlace Windows con `llama.cpp` estático) carga el GGUF, genera con ChatML de Qwen2.5, limpia la memoria KV en cada petición y libera el modelo con `unload_model`.
- Métricas nuevas en `get_last_stats()`: `prompt_tokens`, `generated_tokens`, `prompt_ms`, `decode_ms`, `total_ms`, `tokens_per_s`, `last_error`.
- `generate(prompt, max_tokens, temperature, seed, grammar)` admite una gramática GBNF opcional; si la gramática es inválida devuelve error en `get_last_error` sin generar.
- `NativeDecisionContract::validate_decision(raw, allowed_actions)` valida y sanea en C++20: exige un objeto JSON que empiece por `{` (admite bloque ```` ``` ````), `action` incluido en la lista blanca, campos opcionales tipados (`dialogue`, `target_id`, `memory_summary`), `emotion_delta` acotado a [-1,1], `need_delta` a [-25,25], `relation_deltas` (máx. 8) y truncado de diálogo a 500 caracteres. Rechaza claves desconocidas y tipos incorrectos.
- `NativeLLMBackend.request_decision` usa `NativeDecisionContract` cuando el prompt trae `allowed_actions`; si el contrato falla devuelve `ok=false` y `AgentDecisionCycle` cae a su fallback determinista. `NativeLLMBackend.configure` acepta `p_threads` opcional.
- La gramática usada por el spike fuerza exactamente `{"action":"talk|wait|observe","dialogue":"...","emotion_delta":{"trust":0|1|-1}}`; el prompt del test es ChatML específico de Qwen2.5 y `tests/phase5_llm_spike.gd` hace 10 llamadas seguidas con contextos distintos y luego libera el modelo. La integración de plantillas de chat genéricas y del contrato del Amo del Calabozo queda fuera de este spike.

## Amo del Calabozo en PC (2026-12-24)

- `NativeLLMBackend.request_director_actions` ya no manda el prompt como JSON crudo: construye ChatML compacto con resumen de personajes, hilos estancados, eventos y motivo, y una gramática GBNF para `{"actions":[action]}` con `nudge_goal`/`no_op` ligados a ids conocidos (o `inject_event` si no hay personajes). `DirectorAgent.validate_actions` mantiene la lista blanca y el máximo de 2 acciones/tick; si no hay acción válida con hilo estancado se usa el fallback determinista `rule_based_fallback`.
- Evidencia en el `.exe` exportado de PC: `PC_APP_SMOKE_OK ... director_actions=1 director_backend=llm` (mismo modelo Qwen2.5-0.5B Q4). El contrato específico del Amo sigue validándose en `DirectorAgent`/GDScript; llevarlo a `NativeDecisionContract` C++20 y hacerlo asíncrono/cancelable queda pendiente.

## Evidencia medida (PC Windows, CPU 4 hilos, AVX2)

- `python scripts/tools/phase5_llm_spike.py` → `PHASE5_SPIKE_OK model=qwen2.5-0.5b-instruct-q4_k_m calls=10 valid=10 fallbacks=0 tokens_per_s=21.13 peak_rss_mb=670.0 unloaded=true`. Carga del modelo ~0,3 s; ~20,6 s totales para las 10 llamadas; informe en `builds/reviews/phase5_llm_spike.json` (ignorado).
- Prueba sin gramática (`--no-grammar`) → `valid=3 fallbacks=7 tokens_per_s=69.43 peak_rss_mb=643.1 unloaded=true`; demuestra el camino de fallback determinista cuando el modelo devuelve texto no válido. Informe en `builds/reviews/phase5_llm_spike_nogrammar.json`.
- `tests/phase5_contract_smoke.gd` → `PHASE5_CONTRACT_SMOKE_OK valid=true invalid_rejected=true clamped=true`; añadido a `scripts/run_tests.ps1`, `scripts/run_tests.sh` y CI.
- El pico de RSS incluye el árbol de procesos de la consola de Godot; es una medición de PC y **no** sustituye la medición en Ayn Thor. **Fase 5 en Android sigue pendiente**: `SConstruct` excluye `native_llama_backend.cpp` fuera de Windows, falta compilar/enlazar llama.cpp Android (CPU/OpenCL/Hexagon) y no hay dispositivo ADB conectado.

## Comandos

```powershell
python scripts/tools/phase5_llm_spike.py --download-only
python scripts/tools/phase5_llm_spike.py
python scripts/tools/phase5_llm_spike.py --no-grammar --json-out builds/reviews/phase5_llm_spike_nogrammar.json
python scripts/run_tests.ps1
```

```bash
python scripts/tools/phase5_llm_spike.py --download-only
python scripts/tools/phase5_llm_spike.py
python scripts/tools/phase5_llm_spike.py --no-grammar --json-out builds/reviews/phase5_llm_spike_nogrammar.json
bash scripts/run_tests.sh
```

## Steam Deck (decisión 2026-12-24)

- Steam Deck se valida con la **versión Windows x86_64 ejecutada mediante Proton**, no con un build Linux nativo obligatorio. El binario Windows ya enlaza llama.cpp estático CPU/AVX2 y se ejecuta desde Steam como juego no-Steam. La compilación Linux nativa de llama.cpp/GDExtension queda opcional y sin iniciar; sigue pendiente medir tokens/s, RAM y latencia en la Steam Deck real.

## Límites y siguientes pasos

- Respuestas del modelo de 0,5B: el JSON es válido con gramática, pero el diálogo y la elección de acción son pobres/repetitivos (mayoría `wait`); es un banco de pruebas de contrato, no calidad narrativa.
- Inferencia síncrona en el hilo llamante; para gameplay hará falta hilo/worker, cancelación y carga/descarga bajo demanda.
- Windows es la única plataforma con `llama.cpp` enlazado; Linux/Steam Deck y Android requieren su build y entrar en el presupuesto de RAM del dispositivo.
- Siguiente paso PC: conectar `NativeLLMBackend` con un prompt de chat real y validar el contrato de acciones del Amo del Calabozo; siguiente paso Android: compilar llama.cpp para arm64 y repetir las 10 llamadas en Ayn Thor con pico PSS ≤6 GB.
