"""Docker integration fixture for mcp_resources.bats. No model calls."""

import json
from pathlib import Path
import subprocess
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from mcp_probe import StdioClient, close_process, discover, server_definition


def check(client):
    tools = discover(client)
    scope = {"project": "project"}

    def call(name, **arguments):
        assert name in tools
        result = client.request("tools/call", {"name": name, "arguments": arguments})
        assert not result.get("isError"), name
        return json.loads(result["content"][0]["text"])

    first = call("plan_checkpoint", state={"scope": scope, "summary": "quartztree first plan"})
    revised = call("plan_replan", diff={
        "scope": scope, "summary": "quartztree second plan", "supersedes_id": first["id"],
    })
    assert first["id"] != revised["id"]
    query = dict(scope=scope, query="quartztree", layers=["execution"], k=3)
    assert [row["id"] for row in call("recall", **query)["records"]] == [revised["id"]]
    assert call("assemble_context", **query, needs_memory=False)["injected_token_count"] == 0
    graph = call("graph_export", scope=scope, format="json")
    assert [node["id"] for node in graph["nodes"]] == [revised["id"]]
    assert graph["counts"]["nodes_total_estimate"] == 1


if __name__ == "__main__":
    argv, env = server_definition()
    process = subprocess.Popen(
        argv, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        start_new_session=True, bufsize=0,
    )
    try:
        check(StdioClient(process, time.monotonic() + 60))
    finally:
        close_process(process)
