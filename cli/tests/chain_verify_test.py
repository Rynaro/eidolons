"""Offline regressions for frozen-patch replay and its independent acceptance oracle."""

import hashlib
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
import chain_verify as verifier


GOOD_ALLOCATOR = b'''


def allocate_id(label: str, used: set[str]) -> str:
    base = slugify(label) or "item"
    candidate = base
    suffix = 2
    while candidate in used:
        candidate = f"{base}-{suffix}"
        suffix += 1
    return candidate
'''
ADDED_TEST = b'''


class AllocatorTests(unittest.TestCase):
    def test_prefers_base(self):
        self.assertEqual(allocate_id("Hello World", {"hello-world-2"}), "hello-world")
'''


def local_fixture(project, unused_image, source, *args, data=None, phase):
    """Execute the trusted drivers locally against sources defined in this test only."""
    command = [sys.executable, "-I", "-B", "-c", source.replace("'/work'", repr(str(project))), *args]
    result = subprocess.run(command, input=data, capture_output=True, timeout=15)
    if result.returncode:
        raise verifier.VerificationError(f"{phase} failed: {result.stderr.decode()}")
    return result.stdout


class FrozenVerifierTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.scratch = Path(temporary.name)
        self.pristine = self.scratch / "pristine"
        self.worker = self.scratch / "worker"
        self.patch_path = self.scratch / "candidate.patch"
        self.baseline = verifier.seed_project(self.pristine)
        self.assertEqual(verifier.seed_project(self.worker), self.baseline)
        (self.worker / ".gitignore").write_text(".adapter/\n")
        (self.worker / ".adapter").mkdir()
        (self.worker / ".adapter" / "installed").write_text("trusted install\n")
        self.controls = verifier.snapshot_controls(self.worker)
        self.edit()

    def edit(self, implementation=GOOD_ALLOCATOR, added_tests=ADDED_TEST):
        ids = verifier.BASE_FILES["ids.py"] + implementation
        tests = verifier.BASE_FILES["test_ids.py"].replace(b"import slugify", b"import allocate_id, slugify") + added_tests
        (self.worker / "ids.py").write_bytes(ids)
        (self.worker / "test_ids.py").write_bytes(tests)

    def freeze(self):
        return verifier.freeze_patch(self.worker, self.baseline, self.patch_path, controls=self.controls)

    def check(self, digest, *, live=False):
        if live:
            return verifier.verify_patch(self.pristine, self.baseline, self.patch_path, digest)
        with patch.object(verifier, "ensure_checker_image"):
            return verifier.verify_patch(self.pristine, self.baseline, self.patch_path, digest)

    def test_exact_frozen_patch_remains_replayable_without_worker(self):
        digest = self.freeze()
        (self.worker / "ids.py").unlink()
        with patch.object(verifier, "_docker", side_effect=local_fixture) as runner:
            result = self.check(digest)
        self.assertEqual(result["status"], "passed")
        self.assertEqual(result["baseline"]["acceptance"], "missing_allocate_id")
        self.assertEqual(result["candidate"]["acceptance"], "passed")
        self.assertEqual(result["patch_sha256"], digest)
        self.assertEqual(result["suite"], verifier.SUITE_ID)
        self.assertEqual(runner.call_count, 5)
        for call in runner.call_args_list:
            self.assertEqual(call.args[1], verifier.DEFAULT_IMAGE)

    def test_conventional_helpers_and_module_imports(self):
        implementation = b'''

from itertools import count


def usable(candidate: str, used: set[str]) -> bool:
    return candidate not in used


def allocate_id(label: str, used: set[str]) -> str:
    base = slugify(label) or "item"
    if usable(base, used):
        return base
    return next(candidate for suffix in count(2) if usable(candidate := f"{base}-{suffix}", used))
'''
        optimized = b'''
import re

NON_SLUG_CHARS = re.compile(r"[^a-z0-9]+")


def slugify(label: str) -> str:
    return NON_SLUG_CHARS.sub("-", label.lower()).strip("-")
'''.lstrip()
        (self.worker / "ids.py").write_bytes(optimized + implementation)
        tests = verifier.BASE_FILES["test_ids.py"].replace(b"from ids import slugify", b"import ids")
        tests = tests.replace(b"slugify(", b"ids.slugify(") + b'''


class AllocationTests(unittest.TestCase):
    def test_used(self):
        occupied = {"hello", "hello-2", "hello-4"}
        self.assertEqual(ids.allocate_id("Hello", occupied), "hello-3")
        self.assertSetEqual(occupied, {"hello", "hello-2", "hello-4"})
'''
        (self.worker / "test_ids.py").write_bytes(tests)
        digest = self.freeze()
        with patch.object(verifier, "_docker", side_effect=local_fixture):
            first = self.check(digest)
            self.assertEqual(first, self.check(digest))
        self.assertEqual(first["candidate"]["tests_run"], 3)
        self.assertEqual(verifier._case_inputs(digest), verifier._case_inputs(digest))

    def test_patch_and_trusted_baseline_drift_are_rejected_before_execution(self):
        digest = self.freeze()
        original = self.patch_path.read_bytes()
        self.patch_path.write_bytes(original + b"changed\n")
        with patch.object(verifier, "_docker") as runner:
            with self.assertRaisesRegex(verifier.VerificationError, "SHA-256 differs"):
                self.check(digest)
            self.patch_path.write_bytes(original)
            with self.assertRaisesRegex(verifier.VerificationError, "HEAD differs"):
                verifier.verify_patch(self.pristine, "0" * 40, self.patch_path, digest)
            (self.pristine / "ids.py").write_text("changed\n")
            with self.assertRaisesRegex(verifier.VerificationError, "files differ"):
                self.check(digest)
            runner.assert_not_called()

    def test_unexpected_patch_path_and_controls_drift(self):
        self.freeze()
        added_path = self.patch_path.read_bytes() + (
            b"diff --git a/extra.py b/extra.py\nnew file mode 100644\n"
            b"--- /dev/null\n+++ b/extra.py\n@@ -0,0 +1 @@\n+unexpected\n"
        )
        self.patch_path.write_bytes(added_path)
        with self.assertRaisesRegex(verifier.VerificationError, "Unexpected path.*extra.py"):
            self.check(hashlib.sha256(added_path).hexdigest())
        (self.worker / ".adapter" / "installed").write_text("tampered\n")
        with self.assertRaisesRegex(verifier.VerificationError, "Unexpected worker paths.*installed"):
            self.freeze()

    def test_worker_staging_is_rejected(self):
        # A staged file can also create an object, but even an index-only change fails.
        subprocess.run(["git", "-C", str(self.worker), "update-index", "--force-remove", "ids.py"], check=True)
        with self.assertRaisesRegex(verifier.VerificationError, "Worker staging differs"):
            self.freeze()

    def test_project_tests_cannot_overrule_protected_acceptance(self):
        self.edit(b'\n\ndef allocate_id(label, used):\n    return slugify(label)\n')
        received = local_fixture(self.worker, None, verifier.PROJECT_TESTS, phase="project tests")
        self.assertEqual(verifier._assert_project_tests(received, 3, "project tests"), 3)
        digest = self.freeze()
        with patch.object(verifier, "_docker", side_effect=local_fixture):
            with self.assertRaisesRegex(verifier.VerificationError, "candidate independent acceptance disagrees"):
                self.check(digest)

    def test_project_exit_override_and_source_writes_are_rejected(self):
        self.edit(added_tests=ADDED_TEST + b'\nimport sys\nsys.exit(0)\n')
        with patch.object(verifier, "_docker") as runner:
            with self.assertRaisesRegex(verifier.VerificationError, "introspection access in test_ids.py"):
                self.check(self.freeze())
            self.patch_path.unlink()
            self.edit(GOOD_ALLOCATOR.replace(b"    base =", b'    open("fake", "w")\n    base ='))
            with self.assertRaisesRegex(verifier.VerificationError, "introspection access in ids.py"):
                self.check(self.freeze())
            runner.assert_not_called()
        self.assertFalse((self.worker / "fake").exists())

    def test_noop_project_test_cannot_qualify(self):
        self.edit(added_tests=ADDED_TEST.replace(
            b'self.assertEqual(allocate_id("Hello World", {"hello-world-2"}), "hello-world")', b"self.assertTrue(True)"
        ))
        with patch.object(verifier, "_docker", side_effect=local_fixture):
            with self.assertRaisesRegex(verifier.VerificationError, "deliberately wrong allocator.*expected unittest failures"):
                self.check(self.freeze())

    def test_project_result_requires_complete_actual_test_run(self):
        for result in (b"", b'{"run":3}', b'{"run":3,"failures":0,"errors":0,"skipped":1,"expected_failures":0,"unexpected_successes":0}'):
            with self.subTest(result=result):
                with self.assertRaises(verifier.VerificationError):
                    verifier._assert_project_tests(result, 3, "project tests")

    def test_docker_uses_only_readonly_project_mount_and_required_isolation(self):
        with patch.object(verifier.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, b"", b"")) as run:
            verifier._docker(self.pristine, verifier.DEFAULT_IMAGE, "pass", phase="test")
        command = run.call_args.args[0]
        for option in ("--read-only", "--rm", "--interactive"):
            self.assertIn(option, command)
        for option, value in {
            "--network": "none", "--pull": "never", "--cap-drop": "ALL", "--user": "65534:65534",
            "--security-opt": "no-new-privileges", "--mount": f"type=bind,source={self.pristine.resolve()},target=/work,readonly",
        }.items():
            self.assertEqual(command[command.index(option) + 1], value)
        self.assertEqual(command.count("--mount"), 1)
        self.assertIn(verifier.DEFAULT_IMAGE, command)

    def test_docker_interruption_cleans_up_named_container(self):
        with patch.object(verifier.subprocess, "run", side_effect=[KeyboardInterrupt, None]) as run:
            with self.assertRaises(KeyboardInterrupt):
                verifier._docker(self.pristine, verifier.DEFAULT_IMAGE, "pass", phase="test")
        command = run.call_args_list[0].args[0]
        self.assertEqual(run.call_args_list[1].args[0], ["docker", "rm", "--force", command[command.index("--name") + 1]])

    def test_image_preflight_pulls_only_missing_exact_pin(self):
        version = subprocess.CompletedProcess([], 0, b"29.1\n", b"")
        missing = subprocess.CompletedProcess([], 1, b"", b"Error response from daemon: No such image")
        present = subprocess.CompletedProcess([], 0, json.dumps([verifier.DEFAULT_IMAGE]).encode(), b"")
        with patch.object(verifier, "_docker_control", side_effect=[version, missing, present, present]) as docker:
            self.assertEqual(verifier.ensure_checker_image(), verifier.DEFAULT_IMAGE)
        self.assertEqual(docker.call_args_list[2].args[0], ["pull", verifier.DEFAULT_IMAGE])
        with patch.object(verifier, "_docker_control", side_effect=[version, present]) as docker:
            self.assertEqual(verifier.ensure_checker_image(), verifier.DEFAULT_IMAGE)
        self.assertEqual(docker.call_count, 2)

    @unittest.skipUnless(os.environ.get("EIDOLONS_CHAIN_TEST_DOCKER") == "1", "requires the locally pinned Docker image")
    def test_live_pinned_container_replay(self):
        self.assertEqual(self.check(self.freeze(), live=True)["candidate"]["acceptance"], "passed")


if __name__ == "__main__":
    unittest.main()
