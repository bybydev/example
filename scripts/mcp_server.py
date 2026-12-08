#!/usr/bin/env python3
"""A tiny, dependency-free MCP server using the Streamable HTTP transport.

Run:
    python3 mcp_server.py                       # http://127.0.0.1:8000/mcp
    python3 mcp_server.py --port 9000           # custom port
    python3 mcp_server.py --host 0.0.0.0        # reachable from other devices

Requires only Python 3.9+ (standard library, no pip installs).
"""

from __future__ import annotations

import argparse
import json
import platform
import socket
import sys
import time
import uuid
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

SERVER_NAME = "tiny-mcp-server"
SERVER_VERSION = "1.0.0"
DEFAULT_PROTOCOL_VERSION = "2025-06-18"
ENDPOINT_PATH = "/mcp"

TOOLS = [
    {
        "name": "echo",
        "description": "Echo back the text you provide. Optionally uppercase it.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "text": {"type": "string", "description": "Text to echo back."},
                "upper": {
                    "type": "boolean",
                    "description": "Uppercase the text (default false).",
                },
            },
            "required": ["text"],
        },
    },
    {
        "name": "add",
        "description": "Add two numbers and return the sum.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "a": {"type": "number", "description": "First number."},
                "b": {"type": "number", "description": "Second number."},
            },
            "required": ["a", "b"],
        },
    },
    {
        "name": "get_time",
        "description": "Get the current date/time in a given IANA timezone (default UTC).",
        "inputSchema": {
            "type": "object",
            "properties": {
                "timezone": {
                    "type": "string",
                    "description": 'IANA timezone, e.g. "UTC" or "Asia/Ho_Chi_Minh".',
                    "default": "UTC",
                }
            },
            "required": [],
        },
    },
    {
        "name": "get_server_info",
        "description": "Return basic info about this MCP server and the machine it runs on.",
        "inputSchema": {"type": "object", "properties": {}, "required": []},
    },
]


def _text_result(text: str, is_error: bool = False) -> dict:
    return {"content": [{"type": "text", "text": str(text)}], "isError": is_error}


def call_tool(name: str, arguments: dict | None) -> dict:
    args = arguments or {}
    try:
        if name == "echo":
            text = args.get("text", "")
            if not isinstance(text, str):
                raise ValueError("text must be a string")
            if args.get("upper"):
                text = text.upper()
            return _text_result(text)

        if name == "add":
            a, b = args.get("a"), args.get("b")
            if not isinstance(a, (int, float)) or not isinstance(b, (int, float)):
                raise ValueError("a and b must be numbers")
            return _text_result(str(a + b))

        if name == "get_time":
            tz_name = args.get("timezone", "UTC")
            try:
                tz = ZoneInfo(tz_name)
            except (ZoneInfoNotFoundError, ValueError) as exc:
                raise ValueError(f"unknown timezone {tz_name!r}") from exc
            return _text_result(datetime.now(tz).isoformat())

        if name == "get_server_info":
            info = {
                "server": SERVER_NAME,
                "version": SERVER_VERSION,
                "python": sys.version.split()[0],
                "platform": platform.platform(),
                "machine": platform.machine(),
                "hostname": socket.gethostname(),
                "endpoint": ENDPOINT_PATH,
            }
            return _text_result(json.dumps(info, indent=2))

        return _text_result(f"Unknown tool: {name}", is_error=True)
    except Exception as exc:  # return tool errors in-band, per MCP spec
        return _text_result(f"Tool error: {exc}", is_error=True)


class MCPHandler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = f"{SERVER_NAME}/{SERVER_VERSION}"

    def log_message(self, fmt, *args):
        pass  # replaced by the compact logging in do_POST / do_GET

    # ---------- HTTP helpers ----------

    def _send_json(self, payload, status: int = 200, session_id: str | None = None):
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        if session_id:
            self.send_header("Mcp-Session-Id", session_id)
        self.end_headers()
        self.wfile.write(body)

    def _send_empty(self, status: int = 204, session_id: str | None = None):
        self.send_response(status)
        self.send_header("Content-Length", "0")
        if session_id:
            self.send_header("Mcp-Session-Id", session_id)
        self.end_headers()

    @staticmethod
    def _error(id_, code: int, message: str) -> dict:
        return {"jsonrpc": "2.0", "id": id_, "error": {"code": code, "message": message}}

    # ---------- JSON-RPC dispatch ----------

    def _process(self, msg) -> tuple[dict | None, str | None]:
        if not isinstance(msg, dict):
            return self._error(None, -32600, "Invalid Request"), None

        method = msg.get("method")
        mid = msg.get("id")
        is_notification = "id" not in msg
        session_id = None

        if method == "initialize":
            params = msg.get("params") or {}
            version = params.get("protocolVersion") or DEFAULT_PROTOCOL_VERSION
            session_id = uuid.uuid4().hex
            result = {
                "protocolVersion": version,
                "capabilities": {"tools": {"listChanged": False}},
                "serverInfo": {"name": SERVER_NAME, "version": SERVER_VERSION},
                "instructions": (
                    "Tiny demo MCP server. Available tools: echo, add, get_time, "
                    "get_server_info."
                ),
            }
        elif method in (
            "notifications/initialized",
            "notifications/cancelled",
            "notifications/progress",
        ):
            return None, None
        elif method == "ping":
            result = {}
        elif method == "tools/list":
            result = {"tools": TOOLS}
        elif method == "tools/call":
            params = msg.get("params") or {}
            result = call_tool(params.get("name"), params.get("arguments"))
        elif method == "resources/list":
            result = {"resources": []}
        elif method == "prompts/list":
            result = {"prompts": []}
        elif method == "logging/setLevel":
            result = {}
        else:
            if is_notification:
                return None, None
            return self._error(mid, -32601, f"Method not found: {method}"), None

        if is_notification:
            return None, session_id
        return {"jsonrpc": "2.0", "id": mid, "result": result}, session_id

    # ---------- HTTP verbs ----------

    def do_POST(self):
        try:
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length) if length else b""
            data = json.loads(raw.decode("utf-8")) if raw else None
        except Exception as exc:
            self._send_json(self._error(None, -32700, f"Parse error: {exc}"), status=400)
            return

        if data is None:
            self._send_json(self._error(None, -32600, "Invalid Request"), status=400)
            return

        is_batch = isinstance(data, list)
        messages = data if is_batch else [data]
        responses, session_id = [], None
        for msg in messages:
            response, sid = self._process(msg)
            if sid:
                session_id = sid
            if response is not None:
                responses.append(response)

        names = [m.get("method") for m in messages if isinstance(m, dict)]
        print(f"[mcp] POST {self.path} -> {names}", file=sys.stderr, flush=True)

        if not responses:  # notifications only
            self._send_empty(202, session_id)
            return
        self._send_json(responses if is_batch else responses[0], session_id=session_id)

    def do_GET(self):
        # Streamable HTTP uses GET for a server-initiated event stream. We keep
        # it open with harmless comments so clients that probe it stay happy.
        print(f"[mcp] GET {self.path} (event stream opened)", file=sys.stderr, flush=True)
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream")
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Connection", "keep-alive")
        self.end_headers()
        try:
            while True:
                self.wfile.write(b": keep-alive\n\n")
                self.wfile.flush()
                time.sleep(15)
        except (BrokenPipeError, ConnectionResetError, OSError):
            pass

    def do_DELETE(self):
        self._send_empty(204)


class MCPServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def main():
    parser = argparse.ArgumentParser(description="Tiny Streamable-HTTP MCP server")
    parser.add_argument("--host", default="127.0.0.1", help="bind address (default: 127.0.0.1)")
    parser.add_argument("--port", type=int, default=8000, help="port (default: 8000)")
    args = parser.parse_args()

    server = MCPServer((args.host, args.port), MCPHandler)
    print(f"MCP server ready at http://{args.host}:{args.port}{ENDPOINT_PATH}", flush=True)
    print("Tools: " + ", ".join(t["name"] for t in TOOLS), flush=True)
    print("Press Ctrl+C to stop.", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopping.", flush=True)
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
