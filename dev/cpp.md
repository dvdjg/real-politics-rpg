---
id: "dev_cpp"
title: "C++ — toolchain nativo, GDExtension (PC) y preparación Android"
status: "reference"
---

# C++ — toolchain nativo y GDExtension para PC con preparación Android

## Decisión de lenguaje

C++ será el lenguaje principal del núcleo nativo (simulación y, más adelante, inferencia llama.cpp) expuesto a Godot mediante una GDExtension. GDScript se mantiene como pegamento para escenas, UI, recursos actuales y pruebas de humo, y se irá migrando la lógica pesada a C++ de forma incremental. La extensión base ya está creada y se compila con C++17 contra `godot-cpp` con API de Godot 4.8.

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

- `gdextension/SConstruct`: compila la librería nativa con `godot-cpp`; acepta `platform`, `arch`, `target` y `api_version=4.8`.
- `gdextension/src/register_types.h/.cpp`: inicialización de la extensión y registro de clases.
- `gdextension/src/native_core.h/.cpp`: clase `NativeCore` (`RefCounted`) con `ping()`, `get_platform_name()`, `get_build_info()` y `get_llm_backend_candidates()`; devuelve backends `vulkan,cpu` en PC y `hexagon,opencl,cpu` en Android.
- `gdextension/real_politics.gdextension`: entrada `real_politics_library_init`, compatibilidad mínima 4.8 y rutas de librerías Windows, Linux y Android.
- `gdextension/deps/.gdignore`: Godot no escanea dependencias ni terceros; `gdextension/_build/.gdignore` y `gdextension/bin/.gdignore` evitan que Godot importe artefactos de compilación.
- Las salidas (`gdextension/bin/`, objetos y `.sconsign.dblite`) están ignoradas por Git; no se versionan binarios.

## Comandos de compilación

PowerShell:

```powershell
$gd = "E:\Programa\AI\real-politics-rpg\games\retro_rpg\godot-projects\real-politics\gdextension"
Set-Location $gd
python -m SCons platform=windows target=template_debug arch=x86_64 -j8
python -m SCons platform=windows target=template_release arch=x86_64 -j8
$env:ANDROID_HOME = "C:\Users\David\AppData\Local\Android\Sdk"
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
python -m SCons platform=android arch=arm64 target=template_debug ndk_version=29.0.14206865 -j8
```

GNU-BASH / Git Bash:

```bash
cd /e/Programa/AI/real-politics-rpg/games/retro_rpg/godot-projects/real-politics/gdextension
python -m SCons platform=windows target=template_debug arch=x86_64 -j8
python -m SCons platform=windows target=template_release arch=x86_64 -j8
ANDROID_HOME="/c/Users/David/AppData/Local/Android/Sdk" ANDROID_SDK_ROOT="/c/Users/David/AppData/Local/Android/Sdk" python -m SCons platform=android arch=arm64 target=template_debug ndk_version=29.0.14206865 -j8
```

Verificación de carga nativa:

```powershell
& "E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path "E:\Programa\AI\real-politics-rpg\games\retro_rpg\godot-projects\real-politics" --quit-after 3
```

Resultado esperado: `GODOT_SMOKE_OK ... native=native-cpp-ok · windows · backends=vulkan, cpu`.

## Evidencia verificada

- Extensión Windows debug compilada y cargada por Godot 4.8 (`NativeCore` disponible; el smoke test headless muestra `native=native-cpp-ok · windows · backends=vulkan, cpu`).
- Extensión Windows release generada (`real_politics_native.windows.template_release.x86_64.dll`) en la primera compilación; pendiente de recompilar/verificar release tras mover las dependencias.
- Extensión Android debug compilada para `arm64` con NDK r29: `gdextension/bin/android/real_politics_native.android.template_debug.arm64.so` es un ELF aarch64 válido; pendiente de empaquetar en APK con Gradle y de compilar release Android.

## llama.cpp

El código fuente está en `gdextension/deps/llama.cpp`; queda pendiente compilarlo y enlazarlo al wrapper C++. La ruta prevista es CMake + Ninja + MSVC en Windows para PC y CPU, y reutilizar el mismo código en Steam Deck (Linux/Vulkan) y Android (OpenCL/Hexagon). Ver `roadmaps/roadmap_motor_ia_local_android_steamdeck.md`.

## Notas de compatibilidad

- El mismo código C++ se compila para Windows, Linux y Android; solo cambian las rutas de salida y la selección de backend en tiempo de ejecución.
- Para meter la extensión y sus `.so` en el APK Android hay que usar Gradle Build en el preset Android e instalar la plantilla de build Android de Godot cuando se añada la integración nativa a la exportación.
- El proyecto sigue usando renderer Mobile y mantiene el preset Android debug operativo; el foco actual de gameplay es la versión PC, sin romper la compilación Android.
