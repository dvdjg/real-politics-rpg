# Web/WASM + Cloudflare — Fase 3 (2026-12-24)

Referencia local del pipeline que lleva el mini-juego C++20/GDExtension a Cloudflare Workers sin errores de consola.

## Toolchain Emscripten (comparado antes de instalar)

- **Elegido**: Emscripten SDK oficial **6.0.12** en `E:\Programa\tools\emsdk` (repo `emscripten-core/emsdk`, commit `8a318c8`), instalado con `python emsdk.py install 6.0.12` + `activate 6.0.12 --permanent`.
- Motivo: las plantillas web oficiales de Godot 4.8 instaladas en `%APPDATA%\Godot\export_templates\4.8.stable\` (`web_dlink_nothreads_release.zip`, `web_dlink_nothreads_debug.zip`, etc.) están construidas con **Emscripten 6.0.12** (comprobado en `godot.js`). Godot 4.8 exige ≥6.0.1; con dlink+threads ≥6.0.12.
- Alternativas descartadas: compilar plantillas Godot propias con `dlink_enabled=yes` (innecesario: ya están `web_dlink_*`); usar un clang/LLVM genérico `wasm32` sin sysroot Emscripten (ABI/linker incompatible); asumir `emcc` del sistema (no estaba). No mezclar versiones de Emscripten con una plantilla dlink.
- Ruta no persistida en este repo (herramienta externa): `EMSDK=E:\Programa\tools\emsdk`, `PATH` con `emsdk` y `upstream/emscripten`; el tool lo configura por subproceso.

## Compilar la GDExtension para Web

```powershell
$env:EMSDK = "E:\Programa\tools\emsdk"
$env:PATH = "$env:EMSDK;$env:EMSDK\upstream\emscripten;$env:PATH"
cd games/retro_rpg/godot-projects/real-politics/gdextension
python -m SCons platform=web target=template_release arch=wasm32 threads=no -j8
```

- Salida: `gdextension/bin/web/real_politics_native.web.template_release.wasm32.nothreads.wasm` (~164 KB). `threads=no` empareja con `web_dlink_nothreads_release.zip`; el warning `WASM_BIGINT deprecated` de Emscripten 6 es inocuo.
- `.gdextension` registra `web.release.wasm32 = "res://gdextension/bin/web/real_politics_native.web.template_release.wasm32.nothreads.wasm"`. No se necesita variante debug para exportar release.
- `SConstruct` ya excluye `native_llama_backend.cpp` fuera de Windows; el side module web incluye `NativeCore`, `NativeSocialRule`/`SocialRule` y `NativeLogger`.

## Export Godot Web

- `project.godot`: `run/main_scene="res://scenes/scn_town_phase2_smoke.tscn"` (el mini-juego), `rendering/renderer/rendering_method.web="gl_compatibility"` (override dentro de `[rendering]` como `rendering_method.web`).
- `export_presets.cfg` preset **Web**: `variant/extensions_support=true`, `variant/thread_support=false`, `exclude_filter="addons/*,scripts/dev/*"`.
- **Pitfall crítico (autoloads de desarrollo)**: el plugin de editor `godot_mcp` inyecta `MCPRuntime` con `add_autoload_singleton` al cargar el proyecto; aunque se quite la línea de `project.godot`, el editor la vuelve a añadir durante el export. Además `MCPRuntime` falla en web con `Could not find type "EditorPlugin"`. Los overrides `.web` de autoload no funcionan (un valor vacío apunta a `res://` y rompe el arranque).
  - Solución en `scripts/tools/phase3_web_regenerate.py`: durante el export se parchea **temporalmente** `project.godot` para retirar `MCPRuntime`, `_mcp_game_helper` y `SessionControl`, y se vacía `enabled=PackedStringArray()` de `[editor_plugins]`; se excluyen `addons/*` y `scripts/dev/*` del PCK; se restaura `project.godot` en `finally`. No requiere editar los addons.
- Import + export: `python scripts/tools/phase3_web_regenerate.py` (reutiliza extensión si se pasa `--skip-ext`; `--verify-only` solo importa/valida). Resultado en `builds/web/` (~39 MB): `index.html`, `index.js`, `index.wasm`, `index.side.wasm` (~35 MB), `index.pck` (~0.8 MB), `real_politics_native...nothreads.wasm` (~164 KB).
- Cabeceras COOP/COEP (necesarias para GDExtension dlink): `Cross-Origin-Opener-Policy: same-origin`, `Cross-Origin-Embedder-Policy: require-corp`; añadir `Cross-Origin-Resource-Policy: same-origin`. `scripts/tools/serve_web.py` las envía en local (`--port 8060`).

## Cloudflare Workers: límite de 25 MiB y chunks

- `wrangler deploy` con Workers Assets rechaza `index.side.wasm` (34,4 MiB > **25 MiB** por archivo).
- Se probó compresión Brotli manual con `Content-Encoding: br` desde el Worker: el navegador/Chrome de pruebas no descomprimía el fetch del `.wasm` y el arranque quedaba en splash; descartado.
- **Solución adoptada**: `deploy/cloudflare/build.mjs` copia `builds/web` a `public/play/` y, si `index.side.wasm` ≥25 MiB, lo divide en `index.side.wasm.part00..NN` de 12 MiB + `side-wasm-parts.json` con tamaño total; **omite** el raw (no se pueden subir dos ficheros >25 MiB).
- El Worker (`src/index.js`) intercepta `GET /play/index.side.wasm`, lee el manifiesto y concatena las partes en streaming (`ReadableStream`), devolviendo `Content-Type: application/wasm`, `Content-Length` total, `Content-Encoding: identity` y cabeceras COOP/COEP/CORP. El resto de `/play/*` añade también COOP/COEP/CORP; `/play` redirige 308 a `/play/`.
- `npm run deploy` en `deploy/cloudflare` ejecuta `build.mjs` (exige export web; si falta: `python scripts/tools/phase3_web_regenerate.py`) y publica landing + `/play/`. La URL/subdominio privados siguen solo en `DEPLOY_PRIVADO.local.md` (ignorado).

## Verificación (2026-12-24)

- Local `http://127.0.0.1:8060/` y remoto `https://<worker-privado>/play/` con Chrome visible (`agent-browser`, sesión `phase3remote`).
- Remoto: 0 errores de consola; peticiones 200: `index.js` (303 kB transfer, 2,1 MB decoded), `index.wasm` (569 kB→1,35 MB), `index.pck` (817 kB), `index.side.wasm` (36.021.148 bytes, magia `00 61 73 6d`), `real_politics_native.web.template_release.wasm32.nothreads.wasm` (167.234 bytes). Canvas Godot visible con Fase 2 a ~74 FPS.
- Interacción real en remoto: clic en suelo → jugador se acerca; clic en «Hablar con Marcelino» → menú; clic en «Pedir un favor (regla C++)» → `Favor: 1 · Interacciones: 1 · Dato: revelado · Puerta: abierta`, puerta verde, objeto `Dato` visible; **0 errores de consola**.
- Capturas/informes (ignorados): `builds/reviews/web_remote_final_loaded.png`, `web_remote_after_favor.png`, `web_local_after_favor.png`; logs en `builds/phase3_web_*.log`, `builds/web_server.log`.
- Tras cambiar el `.wasm` servido, el navegador puede conservar caché (`max-age=300`): hacer hard reload o reabrir la sesión para verificar el binario nuevo.
- **Reexport con Marcelino (2026-12-24)**: `python scripts/tools/phase3_web_regenerate.py --skip-ext` reconstruyó el PCK (1.053.792 bytes) reutilizando el WASM nativo; `npm run deploy` subió el PCK nuevo al Worker. Verificado contra la URL privada: `/play/index.pck` remoto con el mismo SHA-256 que el local, `/play/index.side.wasm` sirviendo 36.021.148 bytes y recarga visible en `phase3remote` sin errores de consola, con Marcelino y su animación compartida en `/play/`.

## Límites

- Web sigue pospuesta como producto; es un spike validado. Sin hilos (`nothreads`), side module de 36 MB; no se midió rendimiento móvil ni tamaño de descarga real en red lenta.
- La rama web no ejecuta MCPRuntime/GodotAI/SessionControl (excluidos del PCK); la automatización de pruebas de navegador es local/visible con agent-browser, no en CI.
