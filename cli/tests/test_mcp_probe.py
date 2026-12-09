"""Run with python3 -m unittest -v test_mcp_probe."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest


SECRET = "fixture-confidential-value"
HERE = Path(__file__).resolve().parent


def send(message):
    print(json.dumps({"jsonrpc": "2.0", **message}), flush=True)


def read(method):
    message = json.loads(sys.stdin.readline())
    assert message["jsonrpc"] == "2.0" and message["method"] == method
    return message


def result(request, value):
    send({"id": request["id"], "result": value})


def tool(name):
    return {"name": name, "inputSchema": {"type": "object"}}


def serve(mode):
    print(SECRET, file=sys.stderr, flush=True)
    init = read("initialize")
    assert init["params"]["protocolVersion"] == "2025-06-18"
    assert init["params"]["capabilities"] == {}
    if mode == "raw":
        print(SECRET, flush=True)
        return
    if mode == "wrong-id":
        send({"id": True, "result": {}})
        return
    if mode == "duplicate-key":
        print('{"jsonrpc":"2.0","id":1,"id":1,"result":{}}', flush=True)
        return
    if mode == "ping":
        send({"method": "ping", "id": "server-ping"})
        assert json.loads(sys.stdin.readline()) == {
            "jsonrpc": "2.0", "id": "server-ping", "result": {},
        }
    if mode == "incomplete-init":
        result(init, {"protocolVersion": "2025-06-18"})
        return
    result(init, {
        "protocolVersion": "2025-03-26",
        "serverInfo": {"name": "fixture", "version": "1"},
        "capabilities": {"tools": {}},
    })
    assert "id" not in read("notifications/initialized")
    listing = read("tools/list")
    assert listing["params"] == {}
    if mode == "descendant":
        # Exit the leader with an inherited, idle stdout pipe still open.
        child = os.fork()
        if child == 0:
            time.sleep(5)
            os._exit(0)
        os._exit(0)
    if mode == "stall":
        time.sleep(5)
        return
    if mode == "empty":
        result(listing, {"tools": []})
        return
    if mode == "malformed-list":
        result(listing, {"tools": [{"name": 42}]})
        return
    if mode == "bad-cursor":
        result(listing, {"tools": [tool("first")], "nextCursor": 42})
        return
    if mode == "blocked-write":
        result(listing, {"tools": [], "nextCursor": "x" * 1048576})
        time.sleep(5)
        return
    send({"method": "notifications/message", "params": {"level": "info", "data": SECRET}})
    first_name = os.environ.get("MCP_PROBE_FIXTURE", "missing-environment")
    assert Path("project-root-marker").is_file()
    assert sys.argv[3] == "literal; invalid_shell_command"
    result(listing, {"tools": [tool(first_name)], "nextCursor": ""})
    next_page = read("tools/list")
    assert next_page["id"] != listing["id"] and next_page["params"] == {"cursor": ""}
    if mode == "rpc-error":
        send({"id": next_page["id"], "error": {"code": -32603, "message": SECRET}})
    elif mode == "repeated-cursor":
        result(next_page, {"tools": [tool("Second.2")], "nextCursor": ""})
    else:
        result(next_page, {"tools": [tool("Second.2")]})
        assert sys.stdin.read() == ""


class ProbeTests(unittest.TestCase):
    def run_probe(self, mode, timeout="1", fail_cleanup=False):
        config = {
            "command": sys.executable,
            "args": [__file__, "serve", mode, "literal; invalid_shell_command"],
            "env": {"MCP_PROBE_FIXTURE": "First-one"},
        }
        probe = [sys.executable, HERE.parent / "src" / "mcp_probe.py", "fixture"]
        if fail_cleanup:
            probe[1:1] = ["-c", """
import errno
import os
import runpy
import sys

killpg = os.killpg
def fail_after_signal(group, sig):
    try:
        killpg(group, sig)
    finally:
        raise PermissionError(errno.EPERM, "fixture cleanup failure")

os.killpg = fail_after_signal
sys.argv = sys.argv[1:]
runpy.run_path(sys.argv[0], run_name="__main__")
"""]
        with tempfile.TemporaryDirectory() as directory:
            Path(directory, "project-root-marker").touch()
            return subprocess.run(
                probe,
                input=json.dumps(config), capture_output=True, text=True, timeout=3, cwd=directory,
                env={**os.environ, "EIDOLONS_MCP_PROBE_TIMEOUT_S": timeout},
            )

    def assert_success(self, mode, stdout):
        process = self.run_probe(mode)
        self.assertEqual(process.returncode, 0, process.stderr)
        self.assertEqual(process.stdout, stdout)
        self.assertEqual(process.stderr, "")

    def assert_failure(self, mode, reason, timeout="1", fail_cleanup=False):
        process = self.run_probe(mode, timeout, fail_cleanup)
        self.assertNotEqual(process.returncode, 0)
        self.assertEqual(process.stdout, "")
        self.assertIn(reason, process.stderr)
        self.assertNotIn(SECRET, process.stderr)
        self.assertNotIn("Traceback", process.stderr)

    def test_discovers_all_names(self):
        self.assert_success("ok", '["First-one","Second.2"]\n')

    def test_allows_empty_list(self):
        self.assert_success("empty", "[]\n")

    def test_responds_to_ping(self):
        self.assert_success("ping", '["First-one","Second.2"]\n')

    def test_rejects_invalid_messages(self):
        cases = (
            ("raw", "invalid JSON"),
            ("duplicate-key", "invalid JSON"),
            ("wrong-id", "unexpected JSON-RPC response ID"),
            ("incomplete-init", "invalid MCP initialization result"),
            ("malformed-list", "invalid tool name"),
            ("bad-cursor", "invalid tools/list cursor"),
            ("repeated-cursor", "repeated tools/list cursor"),
            ("rpc-error", "JSON-RPC error during tools/list"),
        )
        for mode, reason in cases:
            with self.subTest(mode=mode):
                self.assert_failure(mode, reason)

    def test_times_out_with_inherited_stdout(self):
        self.assert_failure("descendant", "timed out during tools/list", timeout="0.3")

    def test_preserves_inherited_stdout_timeout_when_cleanup_fails(self):
        self.assert_failure("descendant", "timed out during tools/list", timeout="0.3", fail_cleanup=True)

    def test_reports_transport_failure_when_only_cleanup_fails(self):
        self.assert_failure("ok", "server stdio transport failed", fail_cleanup=True)

    def test_times_out_with_unresponsive_server(self):
        self.assert_failure("stall", "timed out during tools/list", timeout="0.3")

    def test_times_out_when_server_stops_reading(self):
        self.assert_failure("blocked-write", "timed out during tools/list", timeout="0.3")


if __name__ == "__main__":
    if sys.argv[1:2] == ["serve"]:
        serve(sys.argv[2])
    else:
        unittest.main()
