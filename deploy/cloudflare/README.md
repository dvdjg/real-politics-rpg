# Real Politics online — Cloudflare Worker

Worker de Cloudflare para el servidor online inicial de `real-politics-rpg`:

- Sirve la landing/estáticos de `public/` con Workers Assets; la build web Godot se publica en `/play/` (con cabeceras COOP/COEP para GDExtension dlink).
- `build.mjs` exige el export en `games/retro_rpg/godot-projects/real-politics/builds/web` (o `RP_WEB_EXPORT`) y lo copia a `public/play/`; la landing estática de `static/index.html` enlaza la demo.
- `/api/health` y `/api/server-info` informan del estado.
- `/ws` enruta a un Durable Object mínimo (`OnlineHubDurableObject`) con ping/pong/echo; base para el hub autoritativo futuro.
- `/downloads/<archivo>` redirige a GitHub Releases (`DOWNLOADS_BASE`), donde vivirán APK, builds y assets grandes; el repositorio GitHub guarda fuentes y assets.

## Uso

```powershell
python ../../scripts/tools/phase3_web_regenerate.py
cd deploy/cloudflare
npm run build
npm run dev      # http://localhost:8788/ (y /play/)
npm run deploy   # publica landing + /play/ en real-politics-online
```

Requiere Node 18+ y Wrangler autenticado (`npx wrangler whoami`). La guía operativa y decisiones están en `dev/cloudflare.md`. La cuenta, subdominio y URL concretos no se versionan: usar variables de entorno/secretos de CI o un archivo local ignorado (`DEPLOY_PRIVADO.local.md`).

## Despliegue verificado (2026-12-24)

- `real-politics-online` desplegado con Wrangler 4.172.1.
- `/api/health` → `{"ok":true,"online":true,"service":"real-politics-online"}`.
- `/api/server-info` responde con `downloadsBase` y `githubRepo`.
- `/downloads/real-politics-debug.apk` → 302 a GitHub Releases.
- La primera respuesta tras el despliegue puede tardar hasta ~2 min en propagar (error 1042 transitorio).
