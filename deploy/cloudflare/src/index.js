const HUB_NAME = "global";

export class OnlineHubDurableObject {
  constructor(state, env) {
    this.state = state;
    this.env = env;
  }

  async fetch(request) {
    const upgrade = request.headers.get("Upgrade");
    if (!upgrade || upgrade.toLowerCase() !== "websocket") {
      return new Response("Expected WebSocket", { status: 426 });
    }
    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    server.accept();
    server.addEventListener("message", (event) => {
      try {
        const message = JSON.parse(String(event.data));
        if (message && message.type === "ping") {
          server.send(JSON.stringify({ type: "pong", t: message.t ?? null }));
          return;
        }
        server.send(JSON.stringify({ type: "echo", payload: message }));
      } catch {
        server.send(JSON.stringify({ type: "error", error: "invalid-json" }));
      }
    });
    return new Response(null, { status: 101, webSocket: client });
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/ws") {
      const id = env.ONLINE_HUB.idFromName(HUB_NAME);
      return env.ONLINE_HUB.get(id).fetch(request);
    }
    if (url.pathname === "/api/health") {
      return json({ ok: true, online: true, service: "real-politics-online" });
    }
    if (url.pathname === "/api/server-info") {
      return json({
        online: true,
        protocol: url.protocol.replace(":", ""),
        port: url.port ? Number(url.port) : null,
        secure: url.protocol === "https:",
        origin: url.origin,
        downloadsBase: env.DOWNLOADS_BASE || null,
        githubRepo: env.GITHUB_REPO || null,
        features: { auth: false, voice: false, webBuild: false },
      });
    }
    if (url.pathname.startsWith("/downloads/")) {
      const filename = url.pathname.slice("/downloads/".length);
      if (!/^[A-Za-z0-9._-]+$/.test(filename)) {
        return json({ error: "invalid-download-name" }, 400);
      }
      const base = (env.DOWNLOADS_BASE || "https://github.com/dvdjg/real-politics-rpg/releases/latest/download").replace(/\/+$/, "");
      return Response.redirect(`${base}/${filename}`, 302);
    }
    if (url.pathname === "/play") {
      return Response.redirect(new URL("/play/", url).toString(), 308);
    }
    if (url.pathname === "/play/index.side.wasm") {
      const manifestUrl = new URL("/play/side-wasm-parts.json", url);
      const manifestResponse = await env.ASSETS.fetch(
        new Request(manifestUrl.toString(), { method: "GET", headers: { "Accept-Encoding": "identity" } })
      );
      if (!manifestResponse.ok) {
        return manifestResponse;
      }
      const manifest = await manifestResponse.json();
      const parts = [];
      for (const partName of manifest.parts || []) {
        const partUrl = new URL(`/play/${partName}`, url);
        const partResponse = await env.ASSETS.fetch(
          new Request(partUrl.toString(), { method: "GET", headers: { "Accept-Encoding": "identity" } })
        );
        if (!partResponse.ok) {
          return partResponse;
        }
        parts.push(partResponse);
      }
      const stream = new ReadableStream({
        async start(controller) {
          for (const part of parts) {
            const reader = part.body.getReader();
            while (true) {
              const { done, value } = await reader.read();
              if (done) {
                break;
              }
              controller.enqueue(value);
            }
          }
          controller.close();
        },
      });
      return new Response(stream, {
        status: 200,
        headers: {
          "Content-Type": "application/wasm",
          "Content-Length": String(manifest.size),
          "Content-Encoding": "identity",
          "Cross-Origin-Opener-Policy": "same-origin",
          "Cross-Origin-Embedder-Policy": "require-corp",
          "Cross-Origin-Resource-Policy": "same-origin",
          "Cache-Control": "public, max-age=300",
        },
      });
    }
    const response = await env.ASSETS.fetch(request);
    if (url.pathname.startsWith("/play/")) {
      const headers = new Headers(response.headers);
      headers.set("Cross-Origin-Opener-Policy", "same-origin");
      headers.set("Cross-Origin-Embedder-Policy", "require-corp");
      headers.set("Cross-Origin-Resource-Policy", "same-origin");
      headers.set("Cache-Control", "no-cache");
      return new Response(response.body, {
        status: response.status,
        statusText: response.statusText,
        headers,
      });
    }
    return response;
  },
};

function json(value, status = 200) {
  return new Response(JSON.stringify(value), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store",
    },
  });
}
