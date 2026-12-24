---
id: "dev_android"
title: "Android — entorno de desarrollo, NDK y conexión de dispositivos reales"
status: "reference"
---

# Android — entorno de desarrollo, NDK y conexión de dispositivos reales

## Instalado y configurado (2026-12-23)

- Android Studio `2026.2.3.7` en `C:\Program Files\Android\Android Studio` (instalado con winget; `studio64.exe`).
- SDK de Android: `C:\Users\David\AppData\Local\Android\Sdk`
- NDK side-by-side: `ndk;29.0.14206865` en `C:\Users\David\AppData\Local\Android\Sdk\ndk\29.0.14206865` (coincide con el NDK que usa Godot 4.8 para compilaciones Android).
- Platform-tools: `37.0.3` (ADB 1.0.41 en `C:\Users\David\AppData\Local\Android\Sdk\platform-tools\adb.exe`).
- Build-tools: `35.0.0`, `36.0.0` y `36.1.0`.
- Plataforma instalada: `platforms;android-36`.
- Driver USB de Google: `extras;google;usb_driver` (versión 13).
- Java: `C:\Program Files\Java\jdk-21` (Android Studio incluye además su propio JBR).
- `platform-tools` añadido al `PATH` de usuario; en terminales nuevas `adb` funciona directamente.
- Variables de entorno de usuario añadidas: `ANDROID_HOME` y `ANDROID_SDK_ROOT` a `C:\Users\David\AppData\Local\Android\Sdk`; `ANDROID_NDK_ROOT` a `C:\Users\David\AppData\Local\Android\Sdk\ndk\29.0.14206865`.
- Editor Settings de Godot 4.8 ya apuntan al SDK Android, JDK y keystore de depuración (ver `dev/godot.md`).
- Estado de conexión: `adb devices -l` no muestra dispositivos conectados todavía; no hay dispositivo físico probado aún.

## Conectar un dispositivo Android real por USB

1. En el móvil, activar Opciones de desarrollador (pulsar 7 veces «Número de compilación» en Ajustes > Información del teléfono) y activar **Depuración USB**.
2. Conectar por USB y aceptar el aviso de **Autorizar depuración USB** (marcar «Permitir siempre desde este equipo»).
3. Comprobar desde PowerShell o Bash (terminal nueva, o usando la ruta completa a `adb.exe` si la sesión es antigua):

```powershell
adb devices -l
adb shell getprop ro.product.model
adb shell getprop ro.build.version.release
```

```bash
adb devices -l
adb -s <serial> shell getprop ro.build.version.sdk
```

Estados de `adb devices`:

- `device`: listo.
- `unauthorized`: falta aceptar el diálogo RSA en el móvil; revocar autorizaciones USB en Opciones de desarrollador y reconectar si no aparece.
- `offline`: recargar con `adb kill-server; adb start-server` y reconectar.
- Vacío: probar otro cable/puerto USB 2.0, instalar el driver del fabricante o el driver USB de Google (Administrador de dispositivos > Actualizar controlador > buscar en `C:\Users\David\AppData\Local\Android\Sdk\extras\google\usb_driver`).

## Conexión inalámbrica (Android 11+)

1. Mismo Wi-Fi en PC y dispositivo; Opciones de desarrollador > **Depuración inalámbrica** > Vincular dispositivo con código.
2. En el PC:

```bash
adb pair <ip-del-telefono>:<puerto-de-vinculacion>
adb connect <ip-del-telefono>:<puerto-de-depuracion>
adb devices -l
```

El puerto de depuración inalámbrica cambia si se reinicia el dispositivo; repetir `adb connect` con el nuevo puerto.

## Instalar y ejecutar la APK

```powershell
adb install -r "E:\Programa\AI\real-politics-rpg\games\retro_rpg\godot-projects\real-politics\builds\android\real-politics-debug.apk"
adb shell monkey -p com.realpolitics.rpg -c android.intent.category.LAUNCHER 1
adb logcat -s godot:V GodotEngine:V
```

```bash
adb install -r /e/Programa/AI/real-politics-rpg/games/retro_rpg/godot-projects/real-politics/builds/android/real-politics-debug.apk
adb shell monkey -p com.realpolitics.rpg -c android.intent.category.LAUNCHER 1
adb logcat -s godot:V GodotEngine:V
```

## Android Studio y NDK para código nativo

- Android Studio sirve para abrir proyectos Android/Gradle, gestionar SDK/NDK/AVD y depurar con dispositivo real.
- 2026-12-24: preset Android con `gradle_build/use_gradle_build=true`; plantilla de build instalada localmente con `--install-android-build-template` (vive en `android/build/`, ignorada por Git; ~1 GB con caches Gradle). APK debug de 78 MB en `builds/android/real-politics-debug.apk` con `lib/arm64-v8a/libreal_politics_native.android.template_debug.arm64.so` (182 KB) y `assets/assets.sparsepck`. **Godot 4.8 exige prefijo `lib` en los `.so` Android**; `SConstruct` y `.gdextension` ya lo aplican.
- El NDK r29 (`29.0.14206865`) incluye el compilador Clang 21 para `aarch64-linux-android24` y sirve para compilar llama.cpp para `arm64-v8a`.
- Para compilar el backend Hexagon de llama.cpp con el script oficial `scripts/snapdragon/build.py` hace falta Docker Desktop (imágenes de toolchain de Snapdragon con NDK, OpenCL SDK y Hexagon SDK); no está instalado todavía. Ver `roadmaps/roadmap_motor_ia_local_android_steamdeck.md`.

## Pipeline Fase 4 (2026-12-24)

- `python scripts/tools/phase4_android_pipeline.py` compila la GDExtension Android debug, exporta el APK Gradle (reutiliza la plantilla si existe), comprueba el contenido de la APK y, si hay dispositivo ADB, instala, lanza, espera 12 s, recoge logcat + `dumpsys meminfo` (TOTAL PSS) + `user://logs/phase2_smoke.jsonl` y valida 0 errores y PSS ≤6 GB. Sin dispositivo imprime `ANDROID_DEVICE_PENDING`; `--build-only` construye sin ADB; `--skip-build` reutiliza la APK.
- Evidencia local (sin dispositivo conectado): `ANDROID_EXT_OK`, `ANDROID_BUILD_OK apk=games/retro_rpg/godot-projects/real-politics/builds/android/real-politics-debug.apk bytes=~78MB gdextension=libreal_politics_native...so`, `ANDROID_DEVICE_PENDING`. Detalle en `docs/references/android_pipeline.md`.
- Para cerrar el criterio de Fase 4: conectar/emparejar el Ayn Thor (`adb pair`/`adb connect`, `adb devices -l`) y ejecutar `phase4_android_pipeline.py --skip-build --device <serial>`; revisar `builds/phase4_android_device_*.log`.

## Pendiente

- Conectar un dispositivo Snapdragon 8 Gen 2+ real (Ayn Thor) y validar `adb devices`, instalación de la APK, ejecución y log de FPS/RAM/PSS (criterio de Fase 4).
- Instalar Docker Desktop y las imágenes de toolchain de Snapdragon si se confirma la vía llama.cpp Hexagon.
- Valorar QAIRT/QNN SDK más adelante (requiere cuenta/aceptación en Qualcomm Software Center; no descargado).
