---
id: "dev_cloudflare"
title: "Cloudflare — servidor online y descargas de Real Politics"
status: "reference"
---

# Cloudflare — servidor online y descargas

## Qué hay desplegado

- Worker: `real-politics-online` (cuenta Cloudflare del usuario; subdominio `workers.dev` propio).
- Código en `deploy/cloudflare/`: `wrangler.toml`, `src/index.js`, `build.mjs`, `static/index.html`, `package.json` y `README.md`.
- Bindings: `ASSETS` (Workers Assets desde `public/`), `ONLINE_HUB` (Durable Object `OnlineHubDurableObject`), variables `DOWNLOADS_BASE` y `GITHUB_REPO`.
- Rutas: `/` (landing estática con enlace a `/play/`), `/play/` (build Web de Fase 3, Godot + GDExtension WASM), `/api/health`, `/api/server-info`, `/ws` (WebSocket mínimo ping/pong/echo), `/downloads/<archivo>` (302 a GitHub Releases).
- Verificado el 2026-12-24: `/api/health` HTTP 200, `/api/server-info` correcto, redirección 302 de descargas, y `/play/` cargando el mini-juego Web con GDExtension WASM en Chrome visible (0 errores de consola; interacción Pedir favor → Favor 1, puerta abierta, dato revelado). Logs/capturas en `builds/` (ignorados); detalle en `docs/references/web_wasm_cloudflare.md`. Tras el primer deploy puede aparecer un 404/error 1042 transitorio hasta ~2 minutos mientras propaga el worker.

## Autenticación y datos privados

- La autenticación es OAuth de Wrangler ya presente en el equipo (misma cuenta Cloudflare usada por Ajedrez). No hay tokens en el repositorio.
- Cuenta, subdominio y URL concretos no se versionan: el despliegue local los guarda en `deploy/cloudflare/DEPLOY_PRIVADO.local.md` (ignorado por Git).
- Para CI/automatización crear un API token y usar `CLOUDFLARE_API_TOKEN` y `CLOUDFLARE_ACCOUNT_ID` como secretos, nunca en Git.

## Operación

```powershell
python scripts/tools/phase3_web_regenerate.py   # exporta builds/web
cd deploy/cloudflare
npm run build   # copia landing + builds/web a public/; parte index.side.wasm si >25 MiB
npm run dev     # local http://localhost:8788/ y /play/
npm run deploy  # publica el Worker
```

Comprobación:

```powershell
Invoke-RestMethod https://real-politics-online.<TU_SUBDOMINIO>.workers.dev/api/health
Invoke-RestMethod https://real-politics-online.<TU_SUBDOMINIO>.workers.dev/api/server-info
```

## Estrategia de assets y descargas

- **GitHub es la fuente de verdad de código y assets** (repo `dvdjg/real-politics-rpg`): arte, modelos GGUF/voces, builds y assets pesados irán en GitHub Releases/Pages o en el repo según tamaño.
- **Cloudflare** sirve el Worker/online, la landing y `/play/`; `/downloads/<archivo>` redirige a la última release de GitHub. `build.mjs` copia `builds/web` a `public/play/`; como `index.side.wasm` (~36 MB) supera el límite de 25 MiB de Workers Assets, lo divide en partes de 12 MiB (`side-wasm-parts.json`) y `src/index.js` las concatena en streaming en `/play/index.side.wasm` con COOP/COEP/CORP. No usar compresión manual Brotli en el Worker (el fetch wasm no se descomprimía en la prueba).
- El Durable Object actual es un esqueleto; el hub multijugador autoritativo, salas y WebSocket reales se ampliarán en la fase online (ver `roadmaps/roadmap_online_minijuegos_editor.md`).
