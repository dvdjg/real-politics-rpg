#!/usr/bin/env python3
"""Sirve un export Web de Godot con cabeceras COOP/COEP para desarrollo local.

Uso:
  python scripts/tools/serve_web.py --directory games/retro_rpg/godot-projects/real-politics/builds/web --port 8060
"""
from __future__ import annotations

import argparse
import http.server
import os
from functools import partial
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_DIR = ROOT / "games" / "retro_rpg" / "godot-projects" / "real-politics" / "builds" / "web"


class WasmHandler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".wasm": "application/wasm",
        ".pck": "application/octet-stream",
    }

    def end_headers(self) -> None:
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def log_message(self, format: str, *args) -> None:  # noqa: A002
        print("%s - %s" % (self.address_string(), format % args), flush=True)


def main() -> int:
    for stream in (__import__("sys").stdout, __import__("sys").stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, default=DEFAULT_DIR)
    parser.add_argument("--port", type=int, default=8060)
    parser.add_argument("--bind", default="127.0.0.1")
    args = parser.parse_args()
    directory = args.directory if args.directory.is_absolute() else ROOT / args.directory
    if not (directory / "index.html").is_file():
        raise SystemExit(f"No existe {directory / 'index.html'}; exporta el preset Web primero")
    handler = partial(WasmHandler, directory=str(directory))
    server = http.server.ThreadingHTTPServer((args.bind, args.port), handler)
    print(f"WEB_SERVER http://{args.bind}:{args.port}/ directory={directory}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
