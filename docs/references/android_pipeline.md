# Pipeline Android (Fase 4) — build Gradle + GDExtension + dispositivo real

Estado 2026-12-24: **APK debug con GDExtension construido y verificado estructuralmente; sin dispositivo ADB conectado**, por lo que la ejecución en Ayn Thor real y la medición de FPS/RAM quedan pendientes de que el usuario conecte/empareje el dispositivo.

## Qué se construyó

- `gdextension/SConstruct` añade prefijo `lib` en Android (`libreal_politics_native.android.template_debug.arm64.so`), requisito de Godot 4.8: `ERROR: Android .so file names must start with "lib"`. `.gdextension` apunta a `libreal_politics_native.android.template_debug.arm64.so` y `...template_release.arm64.so`.
- Extensión Android debug arm64 compilada con NDK r29 (`29.0.14206865`), C++20: `gdextension/bin/android/libreal_politics_native.android.template_debug.arm64.so` (~182 KB; `NativeCore`, `NativeSocialRule`/`SocialRule`, `NativeLogger`; sin llama.cpp Android todavía).
- `export_presets.cfg` preset Android: `gradle_build/use_gradle_build=true`, `arm64-v8a=true`, paquete `com.realpolitics.rpg`, salida `builds/android/real-politics-debug.apk`. El build template de Godot se instala en `android/build/` con `--install-android-build-template` (ignorado por Git; ocupa ~1 GB con Gradle/caches; se regenera/descarga en el primer build).
- APK debug de 78 MB (Gradle + `libgodot_android.so` + `libreal_politics_native...so` + `assets/assets.sparsepck`), firmado debug por Gradle. Verificado con `unzip -l`.
- `scripts/tools/phase4_android_pipeline.py`:
  1. Compila la GDExtension Android debug (salvo `--skip-ext`).
  2. Exporta el APK con Gradle (instala build template si falta; `--skip-build` reutiliza APK) y comprueba que contiene `lib/arm64-v8a/libreal_politics_native...so` y el PCK.
  3. Si no hay dispositivo: imprime `ANDROID_DEVICE_PENDING` y termina 0 (`--build-only` no usa ADB).
  4. Si hay dispositivo (`--device` o primero online): `adb install -r`, lanza con `monkey`, espera `--duration` (12 s), recoge `logcat`, `dumpsys meminfo` (TOTAL PSS) y `run-as com.realpolitics.rpg cat files/logs/phase2_smoke.jsonl` (telemetría JSONL), falla con `FATAL EXCEPTION/SIGSEGV/SCRIPT ERROR` o PSS >6 GB, y escribe log en `builds/phase4_android_device_<timestamp>.log`. Criterio de éxito completo: `ANDROID_PIPELINE_OK` en Ayn Thor real.

## Comandos

```powershell
python scripts/tools/phase4_android_pipeline.py
python scripts/tools/phase4_android_pipeline.py --build-only
python scripts/tools/phase4_android_pipeline.py --skip-build --device <serial> --duration 12
```

Gradle requiere `ANDROID_HOME`/`ANDROID_SDK_ROOT`, `ANDROID_NDK_ROOT` y `JAVA_HOME` (el script los fija por defecto a `C:\Users\David\AppData\Local\Android\Sdk`, NDK 29.0.14206865 y `C:\Program Files\Java\jdk-21`).

## Conectar Ayn Thor y cerrar el criterio

1. Activar Opciones de desarrollador y Depuración inalámbrica (Android 11+) o USB; mismo Wi-Fi.
2. `adb pair <ip>:<puerto>` y `adb connect <ip>:<puerto>`; `adb devices -l` debe mostrarlo como `device`.
3. `python scripts/tools/phase4_android_pipeline.py --skip-build --device <serial>` (o sin `--device` si solo hay uno).
4. Revisar `builds/phase4_android_device_*.log`: lanzamiento, `TOTAL PSS` de `dumpsys meminfo`, `fps_avg` de la telemetría JSONL, ausencia de errores y pico ≤6 GB (objetivo 7 GB útiles del dispositivo).

## Descubrimientos útiles

- `--install-android-build-template --export-debug` creó la plantilla y compiló Gradle en la misma pasada; el error `EditorSettings not instantiated yet when getting setting "export/android/shutdown_adb_on_exit"` al final del export headless es inocuo (el APK se genera correctamente).
- Godot 4.8 rechaza `.so` sin prefijo `lib` en Gradle; no volver a quitar ese prefijo del SConstruct/.gdextension.
- `android/build/` y `builds/` están ignorados; la plantilla de build no se versiona.
- La app main scene es el mini-juego `scn_town_phase2_smoke.tscn`; al lanzarla en dispositivo debe verse la misma escena que en Web/PC y escribir telemetría en `user://logs/phase2_smoke.jsonl`.
- Pendiente también: release firmada, APK/AAB de release y backend llama.cpp Android (Hexagon/OpenCL/CPU) fuera de este spike.
- **Reexport con Marcelino (2026-12-24)**: `python scripts/tools/phase4_android_pipeline.py --build-only` reconstruyó extensión (`ANDROID_EXT_OK ... bytes=186008`) y APK (`ANDROID_BUILD_OK ... bytes=81274858`, `ANDROID_BUILD_ONLY_OK`). Se corrigió el cwd de `run()` para que SCons se ejecute en `gdextension/` (antes el `--build-only` fallaba con `No SConstruct file found`). Sin dispositivo ADB: el despliegue/telemetría en dispositivo sigue pendiente (`ANDROID_DEVICE_PENDING`).
