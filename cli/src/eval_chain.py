"""Public entry point for the RAMZA → Vivi release qualification and patch replay."""

import argparse
import json
from pathlib import Path
import re
import signal
import sys
import tempfile

if sys.version_info < (3, 11):
    sys.exit("eidolons eval chain requires Python 3.11 or newer")

from chain_release import RELEASE, assert_verified_install, prepare_release
from chain_verify import (
    DEFAULT_IMAGE, SUITE_ID, ensure_checker_image, freeze_patch, seed_project,
    snapshot_controls, verify_patch,
)
from chain_workers import run_codex_chain


FIXTURE = "slug-id-allocation-v1"
TASK = (
    "Plan then implement the fix. Add allocate_id(label, used) to ids.py. Reuse slugify, "
    "use item for an empty slug, and return the base when free. On collision, return "
    "the first free suffix starting at -2. Preserve slugify behavior and leave used unchanged. "
    "Keep the existing SlugTests and add focused unittest cases to test_ids.py. "
    "Only edit ids.py and test_ids.py. Leave Git history and staging unchanged."
)


def write_receipt(directory, receipt):
    # Publish success only after the checker has returned. An interrupted run keeps
    # its latest incomplete phase and cannot be mistaken for passing evidence.
    temporary = directory / ".receipt.tmp"
    temporary.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    temporary.replace(directory / "receipt.json")


def qualify(args):
    if args.out is None:
        directory = Path(tempfile.mkdtemp(prefix="eidolons-chain-")).resolve()
    else:
        directory = args.out.absolute()
        directory.mkdir(mode=0o700)
        directory = directory.resolve()
    print(f"Run directory: {directory}", file=sys.stderr, flush=True)
    project = directory / "project"
    pristine = directory / "pristine"
    receipt = {"schema_version": 1, "fixture": FIXTURE, "status": "incomplete"}

    def phase(name):
        receipt["phase"] = name
        write_receipt(directory, receipt)
        print(name, file=sys.stderr, flush=True)

    try:
        phase("prepare_checker")
        ensure_checker_image()
        phase("prepare_release")
        baseline = seed_project(pristine)
        if seed_project(project) != baseline:
            raise ValueError("Fixture checkouts have different baseline commits")
        receipt["baseline_commit"] = baseline
        runtime, installation = prepare_release(
            run_dir=directory, project=project, release_source=args.release_source,
            member_cache=args.member_cache, prompt=TASK,
        )
        receipt["installation"] = installation
        assert_verified_install(project, installation)
        controls = snapshot_controls(project)
        phase("run_workers")
        receipt["chain"] = run_codex_chain(
            project=project, evidence=directory / "workers", runtime=runtime,
            planner_prompt="Prepare an implementation and test plan for this task.\n" + TASK,
            coder_prompt="Implement the task using RAMZA's plan and run its tests. "
                         "Use python3 -B for local test runs.\n" + TASK,
            timeout=args.timeout,
        )
        phase("freeze_patch")
        assert_verified_install(project, installation)
        patch = directory / "candidate.patch"
        receipt["patch_sha256"] = freeze_patch(project, baseline, patch, controls=controls)
        phase("verify_patch")
        receipt["verification"] = verify_patch(pristine, baseline, patch, receipt["patch_sha256"])
        if receipt["verification"]["status"] != "passed":
            raise ValueError("Independent checker did not pass")
        receipt.update(status="passed", phase="complete")
        write_receipt(directory, receipt)
        return {"status": "passed", "receipt": str(directory / "receipt.json"),
                "patch_sha256": receipt["patch_sha256"]}
    except (Exception, KeyboardInterrupt) as exc:
        receipt.update(status="failed", error=str(exc) or type(exc).__name__)
        write_receipt(directory, receipt)
        raise


def replay(directory, digest):
    path = directory / "receipt.json"
    if path.is_symlink() or not path.is_file() or path.stat().st_size > 512 * 1024:
        raise ValueError("Expected a regular receipt.json in the run directory")
    receipt = json.loads(path.read_bytes())
    if not isinstance(receipt, dict) or (
        receipt.get("schema_version"), receipt.get("fixture"), receipt.get("status"),
        receipt.get("phase"),
    ) != (1, FIXTURE, "passed", "complete"):
        raise ValueError("Expected a completed qualification receipt for this fixture")
    recorded = receipt.get("patch_sha256")
    if not isinstance(recorded, str) or not re.fullmatch(r"[0-9a-f]{64}", recorded):
        raise ValueError("Receipt has no valid patch SHA-256")
    if digest is not None and digest != recorded:
        raise ValueError("Supplied SHA-256 differs from the run receipt")
    installation = receipt.get("installation")
    verification = receipt.get("verification")
    if not isinstance(installation, dict) or installation.get("release") != RELEASE:
        raise ValueError("Receipt identifies a different Eidolons release")
    if not isinstance(verification, dict) or (
        verification.get("status"), verification.get("patch_sha256"), verification.get("image"),
        verification.get("suite"),
    ) != ("passed", recorded, DEFAULT_IMAGE, SUITE_ID):
        raise ValueError("Receipt disagrees with its original checker result")
    with tempfile.TemporaryDirectory(prefix="eidolons-replay-") as scratch:
        pristine = Path(scratch) / "pristine"
        baseline = seed_project(pristine)
        if receipt.get("baseline_commit") != baseline or verification.get("baseline_commit") != baseline:
            raise ValueError("Receipt identifies a different baseline")
        result = verify_patch(pristine, baseline, directory / "candidate.patch", recorded)
        if result["status"] != "passed":
            raise ValueError("Independent checker did not pass")
        return result


def interrupt_run(signum, frame):
    raise KeyboardInterrupt(signal.Signals(signum).name)


def main():
    parser = argparse.ArgumentParser(
        prog="eidolons eval chain",
        description="Qualify the released RAMZA → Vivi chain on a Python fixture using two live "
                    "Codex sessions and an independent Docker checker. Model usage is billed by your provider.",
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--out", type=Path, metavar="NEW_DIR", help="create a private run directory (default: temporary directory)")
    mode.add_argument("--verify", type=Path, metavar="RUN_DIR", help="verify a saved patch using Docker, without calling either model")
    parser.add_argument("--expect-sha256", metavar="DIGEST", help="require an independently retained patch digest during replay")
    parser.add_argument("--release-source", type=Path, help="local Git source containing the pinned release tag")
    parser.add_argument("--member-cache", type=Path, help="local Git member cache for the pinned RAMZA and Vivi packages")
    parser.add_argument("--timeout", type=int, metavar="SECONDS", help="time limit per live worker (default: 600)")
    args = parser.parse_args()
    if args.verify is not None and any(value is not None for value in (args.release_source, args.member_cache, args.timeout)):
        parser.error("release, cache and timeout options apply only to live qualification")
    if args.expect_sha256 is not None and (args.verify is None or not re.fullmatch(r"[0-9a-f]{64}", args.expect_sha256)):
        parser.error("--expect-sha256 requires --verify and a lowercase SHA-256 digest")
    if args.timeout is not None and args.timeout <= 0:
        parser.error("--timeout must be positive")
    args.timeout = args.timeout or 600
    for signum in (signal.SIGTERM, signal.SIGHUP):
        signal.signal(signum, interrupt_run)
    try:
        result = replay(args.verify, args.expect_sha256) if args.verify is not None else qualify(args)
    except (OSError, ValueError, RuntimeError, KeyboardInterrupt) as exc:
        print(f"eidolons eval chain: {str(exc) or 'interrupted'}", file=sys.stderr)
        return 1
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
