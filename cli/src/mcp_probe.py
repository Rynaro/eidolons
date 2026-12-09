#!/usr/bin/env python3
"""Discover one generated MCP stdio server's live tool names."""

import json
import os
import select
import signal
import subprocess
import sys
import time
from contextlib import suppress


PROTOCOL_VERSION = "2025-06-18"
SUPPORTED_VERSIONS = {"2024-11-05", "2025-03-26", PROTOCOL_VERSION, "2025-11-25"}
TIMEOUT_VARIABLE = "EIDOLONS_MCP_PROBE_TIMEOUT_S"
MAX_MESSAGE_BYTES = 4 * 1024 * 1024
MAX_RESPONSE_BYTES = 16 * 1024 * 1024


class ProbeError(Exception):
    """An error whose message contains only probe-controlled text."""


def reject_constant(value):
    raise ValueError("non-JSON numeric constant")


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate JSON object key")
        result[key] = value
    return result


class StdioClient:
    def __init__(self, process, deadline):
        self.in_fd = process.stdin.fileno()
        self.out_fd = process.stdout.fileno()
        os.set_blocking(self.in_fd, False)
        os.set_blocking(self.out_fd, False)
        self.deadline = deadline
        self.buffer = bytearray()
        self.bytes_read = 0
        self.request_id = 0

    def remaining(self, method):
        remaining = self.deadline - time.monotonic()
        if remaining <= 0:
            raise ProbeError(f"timed out during {method}")
        return remaining

    def send(self, message, method):
        data = memoryview((json.dumps(message, separators=(",", ":")) + "\n").encode("utf-8"))
        while data:
            _, writable, _ = select.select([], [self.in_fd], [], self.remaining(method))
            if not writable:
                raise ProbeError(f"timed out during {method}")
            data = data[os.write(self.in_fd, data):]

    def receive(self, method):
        while True:
            remaining = self.remaining(method)
            newline = self.buffer.find(b"\n")
            if newline > MAX_MESSAGE_BYTES or (newline < 0 and len(self.buffer) > MAX_MESSAGE_BYTES):
                raise ProbeError(f"message too large during {method}")
            if newline >= 0:
                line = self.buffer[:newline]
                del self.buffer[:newline + 1]
                break
            readable, _, _ = select.select([self.out_fd], [], [], remaining)
            if not readable:
                raise ProbeError(f"timed out during {method}")
            data = os.read(self.out_fd, 65536)
            if not data:
                raise ProbeError(f"server closed stdout during {method}")
            self.bytes_read += len(data)
            if self.bytes_read > MAX_RESPONSE_BYTES:
                raise ProbeError(f"server response too large during {method}")
            self.buffer.extend(data)

        try:
            message = json.loads(
                line.decode("utf-8"), parse_constant=reject_constant, object_pairs_hook=unique_object,
            )
        except (ValueError, RecursionError):
            raise ProbeError(f"invalid JSON on server stdout during {method}") from None
        if not isinstance(message, dict) or message.get("jsonrpc") != "2.0":
            raise ProbeError(f"invalid JSON-RPC message during {method}")
        return message

    def notify_initialized(self):
        method = "notifications/initialized"
        self.send({"jsonrpc": "2.0", "method": method}, method)

    def request(self, method, params):
        self.request_id += 1
        self.send({"jsonrpc": "2.0", "id": self.request_id, "method": method, "params": params}, method)
        while True:
            message = self.receive(method)
            if "method" in message:
                self.handle_server_message(message, method)
                continue
            if type(message.get("id")) is not int or message["id"] != self.request_id:
                raise ProbeError(f"unexpected JSON-RPC response ID during {method}")
            if "error" in message:
                raise ProbeError(f"server returned a JSON-RPC error during {method}")
            result = message.get("result")
            if not isinstance(result, dict):
                raise ProbeError(f"invalid JSON-RPC result during {method}")
            return result

    def handle_server_message(self, message, method):
        server_method = message["method"]
        if (
            not isinstance(server_method, str) or not server_method
            or "result" in message or "error" in message
            or not isinstance(message.get("params", {}), dict)
        ):
            raise ProbeError(f"invalid JSON-RPC message during {method}")
        if "id" not in message:
            return  # Notifications, including server logs, stay private.
        if server_method != "ping" or type(message["id"]) not in (int, str):
            raise ProbeError(f"unexpected server request during {method}")
        self.send({"jsonrpc": "2.0", "id": message["id"], "result": {}}, method)


def discover(client):
    initialized = client.request("initialize", {
        "protocolVersion": PROTOCOL_VERSION,
        "capabilities": {},
        "clientInfo": {"name": "eidolons-mcp-verify", "version": "1.0.0"},
    })
    version = initialized.get("protocolVersion")
    if not isinstance(version, str) or version not in SUPPORTED_VERSIONS:
        raise ProbeError("server returned an unsupported MCP protocol version")
    capabilities = initialized.get("capabilities")
    server = initialized.get("serverInfo")
    if (
        not isinstance(capabilities, dict) or not isinstance(capabilities.get("tools"), dict)
        or not isinstance(server, dict)
        or not all(isinstance(server.get(key), str) and server[key] for key in ("name", "version"))
    ):
        raise ProbeError("invalid MCP initialization result")
    client.notify_initialized()

    names = {}
    cursors = set()
    params = {}
    while True:
        page = client.request("tools/list", params)
        tools = page.get("tools")
        if not isinstance(tools, list):
            raise ProbeError("invalid tools/list result")
        for tool in tools:
            name = tool.get("name") if isinstance(tool, dict) else None
            if not isinstance(name, str) or not name:
                raise ProbeError("invalid tool name in tools/list result")
            schema = tool.get("inputSchema")
            if not isinstance(schema, dict) or schema.get("type") != "object":
                raise ProbeError("invalid input schema in tools/list result")
            if name in names:
                raise ProbeError("duplicate tool name in tools/list result")
            names[name] = None
        if "nextCursor" not in page:
            client.remaining("tools/list")
            return list(names)
        cursor = page["nextCursor"]
        if not isinstance(cursor, str):
            raise ProbeError("invalid tools/list cursor")
        if cursor in cursors:
            raise ProbeError("repeated tools/list cursor")
        cursors.add(cursor)
        params = {"cursor": cursor}


def close_process(process):
    # Close stdin to allow an orderly stdio shutdown. Signal the entire group
    # even if its leader has exited because descendants can inherit stdout.
    try:
        with suppress(OSError):
            process.stdin.close()
        with suppress(subprocess.TimeoutExpired):
            process.wait(timeout=0.5)
        with suppress(ProcessLookupError):
            os.killpg(process.pid, signal.SIGTERM)
        with suppress(subprocess.TimeoutExpired):
            process.wait(timeout=0.5)
        with suppress(ProcessLookupError):
            os.killpg(process.pid, signal.SIGKILL)
        with suppress(subprocess.TimeoutExpired):
            process.wait(timeout=0.5)
    finally:
        process.stdout.close()


def server_definition():
    try:
        config = json.load(sys.stdin)
    except (OSError, ValueError, RecursionError):
        raise ProbeError("invalid server definition") from None
    if not isinstance(config, dict):
        raise ProbeError("invalid server definition")
    command = config.get("command")
    args = config.get("args")
    env = config.get("env", {})
    if (
        not isinstance(command, str) or not command
        or not isinstance(args, list) or not all(isinstance(arg, str) for arg in args)
        or not isinstance(env, dict) or not all(isinstance(value, str) for value in env.values())
    ):
        raise ProbeError("invalid server definition")
    return [command, *args], {**os.environ, **env}


def probe():
    try:
        timeout = float(os.environ.get(TIMEOUT_VARIABLE, "45"))
    except ValueError:
        timeout = 0
    if not 0 < timeout <= 300:
        raise ProbeError(f"{TIMEOUT_VARIABLE} must be greater than zero and at most 300 seconds")

    argv, env = server_definition()
    deadline = time.monotonic() + timeout
    try:
        process = subprocess.Popen(
            argv, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL, start_new_session=True, bufsize=0,
        )
    except (OSError, ValueError):
        raise ProbeError("could not start generated server command") from None
    try:
        try:
            names = discover(StdioClient(process, deadline))
        except BaseException:
            # Keep the protocol failure or interruption if cleanup also fails.
            with suppress(OSError, ValueError):
                close_process(process)
            raise
        close_process(process)
        return names
    except (OSError, ValueError):
        raise ProbeError("server stdio transport failed") from None


def interrupted(signum, frame):
    raise ProbeError("interrupted")


def main():
    if len(sys.argv) != 2:
        print("Usage: mcp_probe.py NAME", file=sys.stderr)
        return 2
    signal.signal(signal.SIGTERM, interrupted)
    try:
        names = probe()
    except (ProbeError, KeyboardInterrupt) as error:
        reason = str(error) or "interrupted"
        print(f"MCP probe failed: {reason}", file=sys.stderr)
        return 1
    print(json.dumps(names, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
