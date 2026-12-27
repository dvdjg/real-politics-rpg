---
id: "dev_cpp"
title: "C++ — toolchain nativo, GDExtension (PC) y preparación Android"
status: "reference"
---

# C++ — toolchain nativo y GDExtension para PC con preparación Android

## Decisión de lenguaje

C++ será el lenguaje principal del núcleo nativo (simulación e inferencia llama.cpp) expuesto a Godot mediante una GDExtension. GDScript se mantiene como pegamento para escenas, UI, recursos actuales y pruebas de humo, y se irá migrando la lógica pesada a C++ de forma incremental. La extensión base y el wrapper de llama.cpp están creados y se compilan con **C++23** contra `godot-cpp` con API de Godot 4.8.

El estándar se fija a C++23 en `SConstruct` y `native_core.cpp` lo verifica con `static_assert` (`_MSVC_LANG`/`__cplusplus >= 202302L`). Con el toolset actual MSVC `14.51` (VS 2026 18.6) `/std:c++23` aún no existe (warning D9002); `SConstruct` detecta la versión de `VCToolsInstallDir` y usa `/std:c++latest` (`_MSVC_LANG=202400`, modo C++23) con toolset <14.52, y `/std:c++23` cuando se instale MSVC `14.52+` (VS 2026 18.11/18.12 o posterior). En GCC/Clang/NDK se usa `-std=c++23`.

## Instalado y configurado (2026-12-23)

- Visual Studio Community 2026 (`18.6.11806.211`) con MSVC `14.51.36231` y Windows SDK.
- CMake `3.31.4`.
- SCons `4.10.1` instalado con pip; directorio `C:\Users\David\AppData\Roaming\Python\Python313\Scripts` añadido al PATH de usuario.
- Ninja `1.13.2` instalado con pip.
- Python `3.13.1`.
- `godot-cpp` 10.0.1-stable como submódulo en `gdextension/deps/godot-cpp` (commit `7d69bf2`), con API de bindings `4.8`.
- `llama.cpp` como submódulo en `gdextension/deps/llama.cpp` (commit `bbc3aab`, clon superficial).
- Android SDK/NDK r29 y JDK 21 ya disponibles según `dev/android.md`.

## Estructura de la extensión

- `gdextension/SConstruct`: compila la librería nativa con `godot-cpp`; acepta `platform`, `arch`, `target` y `api_version=4.8`; elimina el `/std:c++17` heredado y fija C++23 (`/std:c++23` en MSVC 14.52+, `/std:c++latest` con fallback en MSVC 14.51, `-std=c++23` en Clang/GCC). En Windows enlaza las librerías estáticas de llama.cpp (`llama`, `ggml`, `ggml-cpu`, `ggml-base`, `advapi32`) desde `_build/llama-windows`; en otras plataformas excluye temporalmente `native_llama_backend.cpp` hasta compilar llama.cpp para ellas.
- `gdextension/src/register_types.h/.cpp`: inicialización de la extensión y registro de clases (`NativeCore`; `NativeLlamaBackend` cuando `REAL_POLITICS_WITH_LLAMA` está definido).
- `gdextension/src/native_core.h/.cpp`: clase `NativeCore` (`RefCounted`) con `ping()`, `get_platform_name()`, `get_build_info()` y `get_llm_backend_candidates()`; devuelve backends `vulkan,cpu` en PC y `hexagon,opencl,cpu` en Android.
- `gdextension/src/native_llama_backend.h/.cpp`: wrapper `NativeLlamaBackend` sobre llama.cpp (`is_compiled`, `is_model_loaded`, `get_backend_info`, `load_model`, `unload_model`, `generate`, `get_model_path`, `get_context_size`, `get_last_error`). Usa la API extendida de batch (`llama_batch_ext_init`, `llama_process`), sampler greedy o top-k/top-p/temperatura/distribución, y limpieza de memoria por generación; es síncrono en el hilo que lo llama (POC).
- `scripts/ai/native_llm_backend.gd`: adaptador GDScript `NativeLLMBackend` que extiende `LLMBackend`, instancia `NativeLlamaBackend` si está disponible, llama a `generate` para `request_decision`/`request_director_actions` y extrae el objeto JSON de la respuesta; devuelve `ok=false` si no hay modelo.
- `gdextension/real_politics.gdextension`: entrada `real_politics_library_init`, compatibilidad mínima 4.8 y rutas de librerías Windows, Linux y Android.
- `gdextension/scripts/build_llama_windows.ps1`: script reproducible de configuración/compilación de llama.cpp para Windows (CMake + Ninja + MSVC, Release estático con runtime `/MT`).
- `gdextension/deps/.gdignore`: Godot no escanea dependencias ni terceros; `gdextension/_build/.gdignore` y `gdextension/bin/.gdignore` evitan que Godot importe artefactos de compilación.
- Las salidas (`gdextension/bin/`, `gdextension/_build/`, objetos y `.sconsign.dblite`) están ignoradas por Git; no se versionan binarios ni modelos `.gguf`.

## Comandos de compilación

Orden: (1) compilar llama.cpp Windows; (2) compilar la extensión; (3) verificar en Godot.

PowerShell:

```powershell
$gd = "E:\Programa\AI\real-politics-rpg\games\retro_rpg\godot-projects\real-politics\gdextension"
Set-Location $gd
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build_llama_windows.ps1 -Jobs 8
python -m SCons platform=windows target=template_debug arch=x86_64 -j8
python -m SCons platform=windows target=template_release arch=x86_64 -j8
$env:ANDROID_HOME = "C:\Users\David\AppData\Local\Android\Sdk"
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
python -m SCons platform=android arch=arm64 target=template_debug ndk_version=29.0.14206865 -j8
```

GNU-BASH / Git Bash:

```bash
cd /e/Programa/AI/real-politics-rpg/games/retro_rpg/godot-projects/real-politics/gdextension
powershell -NoProfile -ExecutionPolicy Bypass -File ./scripts/build_llama_windows.ps1 -Jobs 8
python -m SCons platform=windows target=template_debug arch=x86_64 -j8
python -m SCons platform=windows target=template_release arch=x86_64 -j8
ANDROID_HOME="/c/Users/David/AppData/Local/Android/Sdk" ANDROID_SDK_ROOT="/c/Users/David/AppData/Local/Android/Sdk" python -m SCons platform=android arch=arm64 target=template_debug ndk_version=29.0.14206865 -j8
```

Notas de build: `build_llama_windows.ps1` configura llama.cpp `Release`, `BUILD_SHARED_LIBS=OFF`, sin tests/ejemplos/tools/server/common/mtmd, `GGML_NATIVE=OFF`, `GGML_BACKEND_DL=OFF`, `GGML_CPU_REPACK=ON` y **`CMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded`** (`/MT`). Esto es obligatorio para que coincida con `godot-cpp` (`use_static_cpp` por defecto) y evite errores LNK2038/LNK4098 al enlazar. En este equipo CMake seleccionó AVX2 automáticamente para `ggml-cpu`; si se necesita CPU sin AVX2, reconfigurar con los flags `GGML_AVX2=OFF`/equivalentes. El build Android no incluye todavía `native_llama_backend.cpp` (se filtra en SConstruct al no ser Windows); `NativeCore` sí.

Verificación de carga nativa:

```powershell
& "E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path "E:\Programa\AI\real-politics-rpg\games\retro_rpg\godot-projects\real-politics" --quit-after 3
```

Resultado esperado: `GODOT_SMOKE_OK ... native=native-cpp-ok · windows · backends=vulkan, cpu llama=enlazado=true · modelo_cargado=false native_adapter=true`.

## Evidencia verificada

- Extensión Windows debug y release compiladas con C++23 y enlazadas con llama.cpp (`bin/windows/real_politics_native.windows.template_debug.x86_64.dll` ~5,9 MB y release ~5,5 MB; artefactos ignorados por Git).
- `NativeCore` carga en Godot 4.8; el smoke test headless muestra `native=native-cpp-ok · windows · backends=vulkan, cpu` y `llama=enlazado=true · modelo_cargado=false` y `native_adapter=true` (el adaptador `NativeLLMBackend` se instancia y no está disponible sin modelo). Aún no se ha descargado ningún GGUF ni ejecutado inferencia real.
- Extensión Android debug compilada para `arm64` con NDK r29 y C++23: `gdextension/bin/android/real_politics_native.android.template_debug.arm64.so` es un ELF aarch64 válido; pendiente empaquetar en APK con Gradle y compilar release Android.
- llama.cpp `1.2.0-dev` (commit `bbc3aab`) compilado en Windows como librerías estáticas `llama.lib`, `ggml.lib`, `ggml-cpu.lib`, `ggml-base.lib` en `gdextension/_build/llama-windows/` (ignoradas por Git).

## llama.cpp

- Librerías compiladas en `_build/llama-windows` con el script anterior y enlazadas al wrapper C++ `NativeLlamaBackend`; el adaptador GDScript es `NativeLLMBackend`.
- API de inferencia: `load_model(path, n_ctx=2048, n_gpu_layers=0, n_threads=0)`, `generate(prompt, max_tokens=128, temperature=0.0, seed=1234, grammar="")` y `get_last_stats()` (tokens, ms, tokens/s). `NativeDecisionContract.validate_decision(raw, allowed_actions)` valida en C++23 el contrato de decisión y acota rangos. Sigue siendo síncrono y de un solo hilo llamante (sin cola async ni cancelación todavía).
- Fase 5 PC verificada: `docs/references/local_llm_phase5.md` y `scripts/tools/phase5_llm_spike.py`; Qwen2.5-0.5B-Instruct Q4_K_M dio 10/10 JSON válidos con GBNF (~21 t/s, pico ~670 MB RSS, modelo liberado) y fallback determinista con 3/10 válidos sin gramática. Próximo paso: compilar llama.cpp para Linux/Steam Deck y Android arm64 (OpenCL/Hexagon/CPU), medir en Ayn Thor y conectar el prompt de chat real del `AgentDecisionCycle`/Amo del Calabozo.

## Trazas JSONL y tests (Fase 0)

- `gdextension/src/jsonl_logger.h/.cpp` (C++23 puro, sin Godot): escribe una línea JSON por evento con `timestamp`, `level`, `subsystem`, `event_id`, `frame_ms`, `ram_mb` y `message`; crea directorios padre y admite append. Thread-safe con mutex. `ram_mb` usa `GetProcessMemoryInfo` en Windows, `/proc/self/statm` en Linux y `getrusage` en macOS.
- `gdextension/src/native_logger.h/.cpp`: `NativeLogger` (`RefCounted`) expone `initialize(path, append)`, `log_event(...)`, `is_open`, `get_path`, `get_last_error`; resuelve rutas `user://` y `res://`.
- Tests C++: `gdextension/tests/test_jsonl_logger.cpp` con doctest 2.4.11 (`tests/third_party/doctest.h`), compilados con `python -m SCons tests` en `gdextension` (objetos en `_build/tests`, ignorados por Godot/Git).
- Probe opcional de Amiga-Cpp: `gdextension/tests/test_amiga_cpp.cpp` comprueba `ByteWriter/ByteReader`, `FactStore` y `astar` si existe `AMIGA_CPP_ROOT` o `gdextension/deps/Amiga-Cpp`; si no, se omite. Con `AMIGA_CPP_ROOT=C:\Users\David\Documents\Programa\Amiga\Amiga-Cpp` y la revisión actual (`0b7c69e3`, ya con `header_only.json`/CMake/CI; remoto `master` en `4da8be5a`, un commit por delante) pasa `python -m SCons tests` con **9 tests / 104 asserts OK** (incluye los 6/65 previos). PowerShell: `$env:AMIGA_CPP_ROOT="C:\Users\David\Documents\Programa\Amiga\Amiga-Cpp"; python -m SCons tests -j4`; bash: `AMIGA_CPP_ROOT=... python -m SCons tests -j4`. El remoto ya está publicado; falta actualizar el clon local (`git pull --ff-only`) y fijar el submódulo/snapshot a `4da8be5a`.
- Smoke Godot/C++: `games/retro_rpg/godot-projects/real-politics/tests/phase0_smoke.gd` ejecutado con `godot --headless --path <proyecto> --script res://tests/phase0_smoke.gd`; exige `NativeCore` y `NativeLogger`, escribe `user://logs/phase0_smoke.jsonl` y verifica campos.
- Script único: `scripts/run_tests.ps1` y `scripts/run_tests.sh` (C++ + import + smoke Godot) → `TESTS_OK`.
- CI: `.github/workflows/phase0.yml` (Ubuntu; tests C++, build Linux GDExtension y smoke Godot 4.8 headless). Verificado en remoto: run `51545837807`, ambos jobs en success.

## Notas de compatibilidad

- El mismo código C++23 se compila para Windows, Linux y Android; solo cambian las rutas de salida y la selección de backend en tiempo de ejecución. Hoy el wrapper de llama.cpp se enlaza solo en Windows; en Android se compila `NativeCore` y queda preparado el mismo código para cuando se añadan las librerías llama.cpp Android.
- Para meter la extensión y sus `.so` en el APK Android hay que usar Gradle Build en el preset Android e instalar la plantilla de build Android de Godot cuando se añada la integración nativa a la exportación.
- El proyecto sigue usando renderer Mobile y mantiene el preset Android debug operativo; el foco actual de gameplay es la versión PC, sin romper la compilación Android.
