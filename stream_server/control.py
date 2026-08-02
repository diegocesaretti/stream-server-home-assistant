#!/usr/bin/env python3
"""Small local control API for clearing the ephemeral stream cache."""

from __future__ import annotations

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path

HOST = "0.0.0.0"
PORT = 11471
CLEANUP_FLAG = Path(os.environ.get("CLEANUP_FLAG", "/tmp/stream-server-cleanup.request"))


class ControlHandler(BaseHTTPRequestHandler):
    """Accept health checks and cache cleanup requests."""

    server_version = "StreamServerControl/1.0"

    def do_GET(self) -> None:  # noqa: N802 - required by BaseHTTPRequestHandler.
        if self.path != "/health":
            self._json_response(404, {"ok": False, "error": "not_found"})
            return
        self._json_response(200, {"ok": True})

    def do_POST(self) -> None:  # noqa: N802 - required by BaseHTTPRequestHandler.
        if self.path != "/cleanup":
            self._json_response(404, {"ok": False, "error": "not_found"})
            return
        length = int(self.headers.get("Content-Length", "0") or 0)
        if length > 0:
            self.rfile.read(min(length, 4096))
        CLEANUP_FLAG.parent.mkdir(parents=True, exist_ok=True)
        CLEANUP_FLAG.touch()
        self._json_response(202, {"ok": True, "status": "cleanup_scheduled"})

    def log_message(self, _format: str, *_args: object) -> None:
        return

    def _json_response(self, status: int, payload: dict[str, object]) -> None:
        body = json.dumps(payload, separators=(",", ":")).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer((HOST, PORT), ControlHandler).serve_forever()
