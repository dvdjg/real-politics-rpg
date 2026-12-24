# Real Politics online — Cloudflare Worker

Worker de Cloudflare para el servidor online inicial de `real-politics-rpg`:

- Sirve la landing/estáticos de `public/` con Workers Assets.
- `/api/health` y `/api/server-info` informan del estado.
- `/ws` enruta a un Durable Object mínimo (`OnlineHubDurableObject`) con ping/pong/echo; base para el hub autoritativo futuro.
- `/downloads/<archivo>` redirige a GitHub Releases (`DOWNLOADS_BASE`), donde vivirán APK, builds y assets grandes; el repositorio GitHub guarda fuentes y assets.

## Uso

```powershell
cd deploy/cloudflare
npm run build
npm run dev      # http://localhost:8788/
npm run deploy   # publica real-politics-online en la cuenta autenticada
```

Requiere Node 18+ y Wrangler autenticado (`npx wrangler whoami`). La guía operativa y decisiones están en `dev/cloudflare.md`. La cuenta, subdominio y URL concretos no se versionan: usar variables de entorno/secretos de CI o un archivo local ignorado (`DEPLOY_PRIVADO.local.md`).

## Despliegue verificado (2026-12-24)

- `real-politics-online` desplegado con Wrangler 4.172.1.
- `/api/health` → `{"ok":true,"online":true,"service":"real-politics-online"}`.
- `/api/server-info` responde con `downloadsBase` y `githubRepo`.
- `/downloads/real-politics-debug.apk` → 302 a GitHub Releases.
- La primera respuesta tras el despliegue puede tardar hasta ~2 min en propagar (error 1042 transitorio).
