import hashlib
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch


sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))

from chain_workers import ChainWorkerError, run_codex_chain


FAKE_CODEX = r"""
import json
import os
from pathlib import Path
import subprocess
import sys
import time

args = sys.argv[1:]
if args == ["--version"]:
    print("codex-cli fixture")
    raise SystemExit()

assert args[0] == "exec"
assert args[-1] == "-"
assert {"--json", "--ignore-user-config", "--ephemeral"} <= set(args)
assert {"--dangerously-bypass-approvals-and-sandbox", "--add-dir"}.isdisjoint(args)
assert {"multi_agent", "hooks", "apps"} <= {
    args[i+1] for i, arg in enumerate(args) if arg == "--disable"
}
settings = dict(args[i+1].split("=", 1) for i, arg in enumerate(args) if arg == "-c")
assert settings["allow_login_shell"] == "false"
assert settings["approval_policy"] == '"never"'
assert settings["shell_environment_policy.inherit"] == '"none"'
assert settings["sandbox_workspace_write.exclude_slash_tmp"] == "true"
assert settings["sandbox_workspace_write.exclude_tmpdir_env_var"] == "true"
assert settings["sandbox_workspace_write.network_access"] == "false"
instructions = json.loads(settings["developer_instructions"])
role = "ramza" if ".eidolons/ramza/" in instructions else "vivi"
assert f"Load .eidolons/{role}/PERSONA.md and .eidolons/{role}/SPEC.md." in instructions
assert Path(args[args.index("--cd") + 1]) == Path.cwd()
if role == "ramza":
    assert args[args.index("--sandbox") + 1] == "read-only"
    assert args[args.index("--model") + 1] == "gpt-6.2-astra"
    assert settings["model_reasoning_effort"] == '"high"'
else:
    assert args[args.index("--sandbox") + 1] == "workspace-write"
    assert args[args.index("--model") + 1] == "gpt-6.2-sol"
    assert settings["model_reasoning_effort"] == '"medium"'

evidence_file = Path(args[args.index("--output-last-message") + 1])
assert not evidence_file.is_relative_to(Path.cwd())
prompt = sys.stdin.buffer.read()
receipt = next(line for line in prompt.splitlines() if line.startswith(b"Handoff receipt: "))
mode = os.environ.get("FAKE_CODEX_MODE")
if role == "ramza":
    assert b"RAMZA [Astra 6.2 | High]" in prompt
    response = b"# Plan\r\n\nPattern: caf\xc3\xa9\n" + receipt + b"\n\nKeep all trailing bytes.  \n\n"
else:
    assert b"Vivi [Sol 6.2 | Medium]" in prompt
    plan = (evidence_file.parent / "ramza-final.txt").read_bytes()
    assert b")\n" + plan + b"\nEND RAMZA PLAN\n" in prompt
    response = b"Implemented and tested.\n" + receipt + b"\n"
    if mode == "no-ack":
        response = b"Implemented and tested.\n"

probe = next(line for line in instructions.splitlines() if line.startswith("command -v eidolons"))
shell_env = {
    key.removeprefix("shell_environment_policy.set."): json.loads(value)
    for key, value in settings.items()
    if key.startswith("shell_environment_policy.set.")
}
if mode == "wrong-path" or mode == "stale-vivi" and role == "vivi":
    # Reproduce a host shell rebuilding PATH and selecting the old installation.
    shell_env["PATH"] = shell_env["PATH"].split(os.pathsep, 1)[1]
observed = subprocess.run(probe, shell=True, env=shell_env, capture_output=True, text=True)
assert observed.returncode == 0
probe_output = observed.stdout
if mode == "timeout":
    time.sleep(90)

print(json.dumps({"type": "thread.started", "thread_id": "fresh-" + role}))
print(json.dumps({"type": "turn.started"}))
print(json.dumps({"type": "item.completed", "item": {
    "type": "command_execution", "status": "completed", "exit_code": 0,
    "command": probe, "aggregated_output": probe_output,
}}))
print(json.dumps({"type": "item.completed", "item": {
    "type": "agent_message", "text": response.decode("utf-8"),
}}))
if mode != "incomplete":
    print(json.dumps({"type": "turn.completed", "usage": {}}))
if mode == "different-final":
    response += b"\n"
evidence_file.write_bytes(response)
"""


class ChainWorkerTests(unittest.TestCase):
    def setUp(self):
        # The release tests verify full upstream Git bytes. Only substitute this
        # fixture's identity check here, leaving the actual PATH/env wiring intact.
        for target in ("chain_release.assert_verified_release", "chain_workers.assert_verified_release"):
            mock = patch(target)
            mock.start()
            self.addCleanup(mock.stop)
        temp = TemporaryDirectory(prefix="eidolons-worker-tests-")
        self.addCleanup(temp.cleanup)
        root = Path(temp.name).resolve()
        self.project = root / "project"
        self.runtime = root / "install" / "nexus"
        self.evidence = root / "workers"
        adapters = self.project / ".codex" / "agents"
        adapters.mkdir(parents=True)
        for role, model, effort in (
            ("ramza", "gpt-6.2-astra", "high"), ("vivi", "gpt-6.2-sol", "medium")
        ):
            package = self.project / ".eidolons" / role
            package.mkdir(parents=True)
            for name in ("PERSONA.md", "SPEC.md"):
                (package / name).write_text(f"{role} {name}\n")
            instructions = f"Load .eidolons/{role}/PERSONA.md and .eidolons/{role}/SPEC.md."
            (adapters / f"{role}.toml").write_text(
                f'name = "{role}"\nmodel = "{model}"\nmodel_reasoning_effort = "{effort}"\n'
                f'developer_instructions = "{instructions}"\n'
            )
        cli = self.runtime / "cli"
        cli.mkdir(parents=True)
        (cli / "eidolons").write_text(
            "#!/bin/sh\n"
            'test "$1" = --version && test "$2" = --quiet || exit 5\n'
            'test "$EIDOLONS_SKIP_REFRESH" = 1 || exit 5\n'
            'test "$0" = "$EIDOLONS_NEXUS/cli/eidolons" || exit 5\n'
            'test "$EIDOLONS_NEXUS" = "$EIDOLONS_HOME/nexus" || exit 5\n'
            "printf 'eidolons 5.0.0\n'\n"
        )
        (cli / "eidolons").chmod(0o700)
        bin_dir = root / "bin"
        bin_dir.mkdir()
        self.host = bin_dir / "codex"
        self.host.write_text(f"#!{sys.executable}\n{FAKE_CODEX}")
        self.host.chmod(0o700)
        older_cli = bin_dir / "eidolons"
        older_cli.write_text("#!/bin/sh\nprintf 'eidolons 4.8.0\\n'\n")
        older_cli.chmod(0o700)
        path_patch = patch.dict(os.environ, {"PATH": str(bin_dir) + os.pathsep + os.environ["PATH"]})
        path_patch.start()
        self.addCleanup(path_patch.stop)
        self.assertEqual(subprocess.check_output(["eidolons", "--version", "--quiet"], text=True).strip(),
                         "eidolons 4.8.0")

    def qualify(self, timeout=10):
        return run_codex_chain(
            project=self.project,
            evidence=self.evidence,
            runtime=self.runtime,
            planner_prompt="Specify a minimal fixture change.",
            coder_prompt="Implement the exact plan.",
            timeout=timeout,
        )

    def test_completed_chain(self):
        receipt = self.qualify()
        planner, coder = receipt["workers"]
        self.assertEqual(receipt["host_executable"], str(self.host))
        self.assertEqual([planner["role"], coder["role"]], ["ramza", "vivi"])
        self.assertLess(planner["completed_at_ns"], coder["started_at_ns"])
        self.assertNotEqual(planner["thread_id"], coder["thread_id"])
        for worker in planner, coder:
            self.assertEqual(worker["observed_eidolons_executable"], str(self.runtime / "cli" / "eidolons"))
            self.assertEqual(worker["observed_eidolons_version"], "5.0.0")
        plan = (self.evidence / "ramza-final.txt").read_bytes()
        self.assertEqual(receipt["handoff"]["plan_bytes"], len(plan))
        self.assertEqual(receipt["handoff"]["plan_sha256"], hashlib.sha256(plan).hexdigest())
        self.assertTrue(receipt["handoff"]["acknowledged_by_vivi"])
        self.assertEqual(self.evidence.stat().st_mode & 0o777, 0o700)

    def assert_planner_failure(self, mode, reason, timeout=10):
        with patch.dict(os.environ, {"FAKE_CODEX_MODE": mode}):
            with self.assertRaisesRegex(ChainWorkerError, reason):
                self.qualify(timeout)
        self.assertFalse((self.evidence / "vivi.jsonl").exists())

    def test_incomplete_turn_cannot_dispatch_vivi(self):
        self.assert_planner_failure("incomplete", "exactly one fresh Codex turn")

    def test_mismatched_final_cannot_dispatch_vivi(self):
        self.assert_planner_failure("different-final", "differs from its Codex transcript")

    def test_unobserved_pin_cannot_dispatch_vivi(self):
        self.assert_planner_failure("wrong-path", "pinned executable and version")

    def test_vivi_resetting_path_to_older_cli_fails_even_after_a_pinned_plan(self):
        with patch.dict(os.environ, {"FAKE_CODEX_MODE": "stale-vivi"}):
            with self.assertRaisesRegex(ChainWorkerError, "vivi did not observe the pinned executable"):
                self.qualify()
        self.assertTrue((self.evidence / "ramza-final.txt").exists())

    def test_worker_timeout_cannot_dispatch_vivi(self):
        self.assert_planner_failure("timeout", "timed out", timeout=1)

    def test_missing_coder_ack_fails_chain(self):
        with patch.dict(os.environ, {"FAKE_CODEX_MODE": "no-ack"}):
            with self.assertRaisesRegex(ChainWorkerError, "Vivi did not acknowledge"):
                self.qualify()


if __name__ == "__main__":
    unittest.main()
