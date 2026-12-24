---
id: "dev_godot"
title: "Godot — entorno, CLI y exportación"
status: "reference"
---

# Godot — entorno, CLI y exportación

## Binario y versión

- Editor: `E:\Programa\bin\Godot\Godot_v4.8-stable_win64.exe`
- Consola (usar para CLI y automatización): `E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe`
- Versión verificada: `4.8.stable.official.6b1d9928d`

## Proyecto

- Ruta: `E:\Programa\AI\real-politics-rpg\games\retro_rpg\godot-projects\real-politics`
- `project.godot`: renderer `mobile`, override web `rendering/renderer/rendering_method.web="gl_compatibility"` (en `[rendering]` como `rendering_method.web`), `rendering/textures/vram_compression/import_etc2_astc=true`, escena principal `res://scenes/scn_town_phase2_smoke.tscn` (mini-juego), viewport 1280x720 con stretch `canvas_items`/`expand`. Autoloads de desarrollo `MCPRuntime`, `_mcp_game_helper`, `SessionControl` no se exportan a Web (ver `phase3_web_regenerate.py`).
- Estructura de scripts: `scripts/core/` (recursos de dominio: `CharacterProfile`, `PersonalityProfile`, `CharacterNeeds`, `MemoryItem`, `CharacterRelation`, `PlanBlock`) y `scripts/ai/` (`LLMBackend`, `AgentDecisionCycle`, `DirectorAgent`).
- Escena de humo: `scenes/main.tscn` + `scripts/main.gd`; muestra el estado del MVP y ejecuta un ciclo de decisión y un pulso del director.
- `builds/` contiene las salidas de exportación, está ignorada por Git y lleva `.gdignore` para que Godot no la escanee ni la incluya en exports.

## Plantillas de exportación

Instaladas en `C:\Users\David\AppData\Roaming\Godot\export_templates\4.8.stable\` desde el paquete oficial `Godot_v4.8-stable_export_templates.tpz`. Incluye Android (`android_debug.apk`, `android_release.apk`, `android_source.zip`), web (variantes con y sin hilos), Windows, Linux, macOS, iOS y visionOS.

## SDK de Android y entorno

- SDK: `C:\Users\David\AppData\Local\Android\Sdk`
- Plataformas instaladas: `platforms/android-36`
- Build-tools: `36.0.0` y `36.1.0` (Godot 4.8 exige `36.1.0` para exportar; se instaló con `sdkmanager`)
- Platform-tools y cmdline-tools: presentes en el SDK
- JDK: `C:\Program Files\Java\jdk-21`
- Keystore de depuración: `C:\Users\David\.android\debug.keystore` (credenciales por defecto configuradas en los Editor Settings; no se copian aquí)
- Android Studio `2026.2.3.7` instalado en `C:\Program Files\Android\Android Studio`; NDK `29.0.14206865`; Google USB Driver 13; `platform-tools` en el PATH de usuario y variables `ANDROID_HOME`, `ANDROID_SDK_ROOT` y `ANDROID_NDK_ROOT` configuradas. Conexión de dispositivos reales en `dev/android.md`.
- Núcleo C++ vía GDExtension en `gdextension/` (`godot-cpp` 10 API 4.8); compilación PC y Android preparada en `dev/cpp.md`.
- MCP de Godot, Godot AI y Blender configurados en `opencode.json`; detalle en `dev/mcp.md`.
- Configuración aplicada en `%APPDATA%\Godot\editor_settings-4.8.tres`: `export/android/android_sdk_path`, `export/android/java_sdk_path`, `export/android/debug_keystore`, `export/android/debug_keystore_user` y `export/android/debug_keystore_pass`.

## Presets de exportación

`export_presets.cfg` define dos presets:

- **Web** (`Web`, Fase 3): salida `builds/web/index.html`; `variant/extensions_support=true`, `variant/thread_support=false`, `exclude_filter="addons/*,scripts/dev/*"`, renderer compatibility; requiere COOP/COEP/CORP porque GDExtension dlink las necesita. Exportar con `python scripts/tools/phase3_web_regenerate.py` (Emscripten 6.0.12, plantilla oficial `web_dlink_nothreads_release.zip`); no lanzar `godot --export-release` directamente sin quitar autoloads/plugins de desarrollo (el plugin MCP reinyecta `MCPRuntime` y falla en Web). Detalle en `docs/references/web_wasm_cloudflare.md`.
- **Android** (`Android`): salida `builds/android/real-politics-debug.apk`, paquete `com.realpolitics.rpg`, versión `0.1.0` (código 1), `arm64-v8a` únicamente, sin Gradle (`gradle_build/use_gradle_build=false`), firmado con keystore de depuración. El APK declara `minSdk 24` y `targetSdk 36` según la plantilla.

## Comandos

PowerShell:

```powershell
$godot = "E:\Programa\bin\Godot\Godot_v4.8-stable_win64_console.exe"
$proj = "E:\Programa\AI\real-politics-rpg\games\retro_rpg\godot-projects\real-politics"

& $godot --headless --path $proj --import
& $godot --headless --path $proj --quit-after 3
New-Item -ItemType Directory -Force "$proj\builds\web", "$proj\builds\android" | Out-Null
& $godot --headless --path $proj --export-release "Web" "builds/web/index.html"
& $godot --headless --path $proj --export-debug "Android" "builds/android/real-politics-debug.apk"
```

GNU-BASH / Git Bash:

```bash
godot="/e/Programa/bin/Godot/Godot_v4.8-stable_win64_console.exe"
proj="/e/Programa/AI/real-politics-rpg/games/retro_rpg/godot-projects/real-politics"

"$godot" --headless --path "$proj" --import
"$godot" --headless --path "$proj" --quit-after 3
mkdir -p "$proj/builds/web" "$proj/builds/android"
"$godot" --headless --path "$proj" --export-release "Web" "builds/web/index.html"
"$godot" --headless --path "$proj" --export-debug "Android" "builds/android/real-politics-debug.apk"
```

Para servir la build web en local: `python scripts/tools/serve_web.py --port 8060` (añade COOP/COEP/CORP y MIME wasm) y abrir `http://127.0.0.1:8060/`; desplegada en Cloudflare `/play/` (partes del side wasm <25 MiB).

## Evidencia de la prueba de humo (2026-12-23)

- Import headless: correcto, clases globales registradas.
- Ejecución headless de la escena principal (`--quit-after 3`): `GODOT_SMOKE_OK action=talk backend=rule_based memories=1 prompt_chars=2037 director_acted=true director_actions=0`.
- Export Web release: correcto; genera `index.html`, `index.js`, `index.wasm`, `index.pck`, `index.audio.worklet.js`, `index.audio.position.worklet.js` e iconos en `builds/web/`.
- Export Android debug: correcto; genera `builds/android/real-politics-debug.apk` (~27,6 MB) e `.idsig`. `aapt dump badging` confirma paquete `com.realpolitics.rpg`, versión `0.1.0`, `sdkVersion 24`, `targetSdkVersion 36`; `apksigner verify` confirma firma v2 y v3.
- Limitaciones: no se ha ejecutado la app en un dispositivo Android ni en navegador real; no hay build release firmada de Android; no hay preset de Windows/PC todavía; el backend LLM es un stub sin modelo integrado.

## Próximos pasos

- Añadir preset de PC de escritorio (Windows) y probar Steam Deck/Linux.
- Probar la build web en navegador servida por HTTP y la APK en emulador o dispositivo Snapdragon 8 Gen 2.
- Configurar keystore release para Android.
- Integrar backend LLM y medir RAM/latencia en 8 GB.
