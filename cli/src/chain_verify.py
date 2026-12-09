"""Independent verifier for the bounded RAMZA → Vivi slug-ID fixture."""

import ast
import hashlib
import json
import os
import re
import secrets
import stat
import subprocess
import tempfile
from pathlib import Path


DEFAULT_IMAGE = (
    "ghcr.io/rynaro/atlas-aci@sha256:"
    "23eb2c4b4d59d409179766f86ed0e814c459711e3565f65ac50e2c8913fb72a8"
)
BASE_FILES = {
    "ids.py": b'''import re


def slugify(label: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", label.lower()).strip("-")
''',
    "test_ids.py": b'''import unittest

from ids import slugify


class SlugTests(unittest.TestCase):
    def test_words_and_punctuation(self):
        self.assertEqual(slugify(" Snap, Crackle & Pop! "), "snap-crackle-pop")

    def test_punctuation_only(self):
        self.assertEqual(slugify("!?"), "")
''',
}
MAX_PATCH_BYTES = 128 * 1024
SUITE_ID = "eidolons-slug-ids-v1"
BASE_INDEX_MODE = b"100644"


class VerificationError(RuntimeError):
    """The candidate could not be frozen or independently verified."""


def _git(project, *args, data=None, index=None, date=False):
    env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
    env.update(GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull, LC_ALL="C")
    if index is not None:
        env["GIT_INDEX_FILE"] = str(index)
    if date:
        env.update(GIT_AUTHOR_DATE="2000-01-01T00:00:00Z", GIT_COMMITTER_DATE="2000-01-01T00:00:00Z")
    command = [
        "git", "-C", str(project), "-c", f"core.hooksPath={os.devnull}",
        "-c", "core.autocrlf=false", "-c", f"core.attributesFile={os.devnull}", *args,
    ]
    try:
        result = subprocess.run(command, input=data, capture_output=True, timeout=30, env=env)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise VerificationError(f"Git {args[0]} could not run") from exc
    if result.returncode:
        raise VerificationError(f"Git {args[0]} failed: {result.stderr.decode(errors='replace').strip()}")
    return result.stdout


def _regular_bytes(path, limit):
    # An altered worker path must never turn a fixture/index read into a symlink or FIFO open.
    try:
        with os.fdopen(os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), "rb") as src:
            mode = os.fstat(src.fileno()).st_mode
            if not stat.S_ISREG(mode):
                raise VerificationError(f"Expected a regular file: {path.name}")
            data = src.read(limit + 1)
    except OSError as exc:
        raise VerificationError(f"Could not read regular file: {path.name}") from exc
    if len(data) > limit:
        raise VerificationError(f"File exceeds fixture size limit: {path.name}")
    return data, mode


def seed_project(project: Path) -> str:
    """Create the two-file fixture and its deterministic initial Git commit."""
    project = Path(project)
    project.mkdir(parents=True, exist_ok=True)
    if any(project.iterdir()):
        raise VerificationError("The fixture directory must be empty before seeding")
    try:
        for name, data in BASE_FILES.items():
            path = project / name
            path.write_bytes(data)
            path.chmod(0o644)
        _git(project, "init", "-q", "--template=", "--object-format=sha1", "-b", "main")
        _git(project, "add", "--", *BASE_FILES)
        _git(
            project, "-c", "user.name=Eidolons Fixture", "-c", "user.email=fixture@eidolons.invalid",
            "-c", "commit.gpgsign=false", "-c", "user.useConfigOnly=true", "commit", "-qm",
            "Seed slug ID qualification fixture", date=True,
        )
        return _git(project, "rev-parse", "HEAD").decode().strip()
    except OSError as exc:
        raise VerificationError("Could not seed the project fixture") from exc


def snapshot_controls(project: Path) -> dict:
    """Record all worker paths except fixture files and Git's refreshable index."""
    project = Path(project)
    controls = {}

    def record(directory):
        for path in directory.iterdir():
            name = path.relative_to(project).as_posix()
            if name in BASE_FILES or name == ".git/index":
                continue
            mode = path.lstat().st_mode
            detail = None
            if stat.S_ISLNK(mode):
                detail = os.readlink(path)
            elif stat.S_ISDIR(mode):
                record(path)
            elif stat.S_ISREG(mode):
                # Installed adapters may be large. Stream each existing file into the digest.
                with os.fdopen(os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), "rb") as src:
                    if not stat.S_ISREG(os.fstat(src.fileno()).st_mode):
                        raise VerificationError(f"Worker control is not a regular file: {name}")
                    digest = hashlib.sha256()
                    for block in iter(lambda: src.read(65536), b""):
                        digest.update(block)
                    detail = digest.hexdigest()
            else:
                raise VerificationError(f"Unexpected special file in worker project: {name}")
            controls[name] = (mode, detail)

    try:
        record(project)
    except OSError as exc:
        raise VerificationError("Could not read worker controls") from exc
    return controls


def _fixture_files(project):
    files = {}
    for name in BASE_FILES:
        data, mode = _regular_bytes(project / name, MAX_PATCH_BYTES)
        if stat.S_IMODE(mode) != 0o644:
            raise VerificationError(f"Unexpected mode for fixture file: {name}")
        files[name] = data
    return files


def freeze_patch(project: Path, baseline: str, path: Path, *, controls: dict) -> str:
    """Freeze only the allowed worktree files after checking worker control drift."""
    project = Path(project)
    path = Path(path)
    if path.resolve().is_relative_to(project.resolve()):
        raise VerificationError("The frozen patch must be outside the worker project")
    current = snapshot_controls(project)
    if current != controls:
        changed = sorted(name for name in current.keys() | controls.keys() if current.get(name) != controls.get(name))
        raise VerificationError(f"Unexpected worker paths changed: {', '.join(changed[:8])}")
    head, _ = _regular_bytes(project / ".git" / "HEAD", 256)
    if head == b"ref: refs/heads/main\n":
        head, _ = _regular_bytes(project / ".git" / "refs" / "heads" / "main", 256)
    if head.strip() != baseline.encode():
        raise VerificationError("Worker HEAD differs from the pristine fixture baseline")
    worktree = _fixture_files(project)
    if any(worktree[name] == data for name, data in BASE_FILES.items()):
        raise VerificationError("The fixture requires changes to ids.py and test_ids.py")

    with tempfile.TemporaryDirectory(prefix="eidolons-chain-freeze-") as tmp:
        snapshot = Path(tmp) / "project"
        if seed_project(snapshot) != baseline:
            raise VerificationError("Worker baseline does not match the pristine fixture")
        # Parse the worker index with trusted Git configuration and a trusted object store.
        worker_index, _ = _regular_bytes(project / ".git" / "index", MAX_PATCH_BYTES)
        index = Path(tmp) / "worker-index"
        index.write_bytes(worker_index)
        stages = ("ls-files", "--stage", "-v", "-z")
        if _git(snapshot, *stages, index=index) != _git(snapshot, *stages):
            raise VerificationError("Worker staging differs from the fixture baseline")
        for name, data in worktree.items():
            (snapshot / name).write_bytes(data)
        patch = _git(snapshot, "diff", "--binary", "--no-ext-diff", "--no-textconv", "HEAD", "--", *BASE_FILES)
        if not patch or len(patch) > MAX_PATCH_BYTES:
            raise VerificationError("Frozen patch is empty or exceeds the fixture size limit")
        try:
            with path.open("xb") as output:
                output.write(patch)
        except OSError as exc:
            raise VerificationError("Could not create a new frozen patch") from exc
    return hashlib.sha256(patch).hexdigest()


def _snapshot_candidate(pristine, baseline, patch, scratch):
    if not re.fullmatch(r"[0-9a-f]{40}", baseline):
        raise VerificationError("Expected a complete SHA-1 fixture baseline commit")
    if _git(pristine, "rev-parse", "--verify", "HEAD^{commit}").decode().strip() != baseline:
        raise VerificationError("Pristine fixture HEAD differs from the supplied baseline")
    if _fixture_files(pristine) != BASE_FILES:
        raise VerificationError("Pristine fixture files differ from the trusted baseline")

    clean = scratch / "clean"
    if seed_project(clean) != baseline:
        raise VerificationError("Baseline commit does not identify the trusted fixture")
    diffstat = _git(clean, "apply", "--numstat", "-z", "-", data=patch)
    expected = set(BASE_FILES)
    changes = set()
    for record in diffstat.split(b"\0")[:-1]:
        parts = record.split(b"\t", maxsplit=2)
        if len(parts) != 3 or not all(part.isdigit() for part in parts[:2]):
            raise VerificationError("Expected a text patch for ids.py and test_ids.py")
        name = parts[2].decode(errors="replace")
        if name not in expected or name in changes:
            raise VerificationError(f"Unexpected path in frozen patch: {name}")
        changes.add(name)
    if changes != expected:
        raise VerificationError("Frozen patch must change ids.py and test_ids.py")

    original = _git(clean, "ls-files", "--stage", "-z")
    _git(clean, "apply", "--check", "--index", "-", data=patch)
    _git(clean, "apply", "--index", "-", data=patch)
    index = _git(clean, "ls-files", "--stage", "-z")
    entries = [entry.split(b"\t", 1) for entry in index.split(b"\0")[:-1]]
    if {name.decode() for _, name in entries} != expected or any(
        metadata.split()[0] != BASE_INDEX_MODE for metadata, _ in entries
    ):
        raise VerificationError("Frozen patch changed the fixture tree or file modes")
    old_entries = dict(entry.split(b"\t", 1)[::-1] for entry in original.split(b"\0")[:-1])
    if any(old_entries[name] == metadata for metadata, name in entries):
        raise VerificationError("Frozen patch did not change both fixture files")
    return _fixture_files(clean)


# The sources need only pure computation and unittest. Keep introspection and
# process/IO capabilities out of the Python process returning behavior observations.
PURE_IMPORTS = {"__future__", "collections", "collections.abc", "itertools", "math", "re", "typing"}
BRIDGE_ACCESS = {
    "ag_frame", "breakpoint", "builtins", "compile", "cr_frame", "ctypes", "delattr", "eval", "exec",
    "exit", "f_back", "f_builtins", "f_globals", "f_locals", "f_trace", "getattr", "gi_frame", "globals",
    "hasattr", "help", "importlib", "input", "inspect", "locals", "mock", "modules", "open", "os", "pdb",
    "print", "quit", "setattr", "stderr", "stdin", "stdout", "subprocess", "sys", "tb_frame", "vars",
}
ORIGINAL_TESTS = ast.parse(BASE_FILES["test_ids.py"]).body[-1].body


def _check_boundary(tree, filename, imports):
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            invalid = any(item.name not in imports for item in node.names)
        elif isinstance(node, ast.ImportFrom):
            invalid = node.level or node.module not in imports or any(
                item.name == "*" or item.name.startswith("_") or item.name in BRIDGE_ACCESS for item in node.names
            )
        elif isinstance(node, ast.Attribute):
            regex_compile = node.attr == "compile" and isinstance(node.value, ast.Name) and node.value.id == "re"
            invalid = node.attr.startswith("_") or node.attr in BRIDGE_ACCESS and not regex_compile
            if not isinstance(node.ctx, ast.Load):
                invalid = invalid or not isinstance(node.value, ast.Name) or node.value.id != "self"
        elif isinstance(node, ast.Name):
            invalid = node.id in BRIDGE_ACCESS or node.id.startswith("__") and node.id != "__name__"
        else:
            continue
        if invalid:
            raise VerificationError(f"Unsupported process, I/O, or introspection access in {filename}")


class _NormalizeSlugImport(ast.NodeTransformer):
    def visit_Attribute(self, node):
        if isinstance(node.value, ast.Name) and node.value.id == "ids" and node.attr == "slugify":
            return ast.Name(id="slugify", ctx=node.ctx)
        return self.generic_visit(node)


def _check_source(files):
    try:
        ids = ast.parse(files["ids.py"])
        tests = ast.parse(files["test_ids.py"])
        _check_boundary(ids, "ids.py", PURE_IMPORTS)
        _check_boundary(tests, "test_ids.py", PURE_IMPORTS | {"ids", "unittest"})
        functions = {node.name for node in ids.body if isinstance(node, ast.FunctionDef)}
        if not {"slugify", "allocate_id"}.issubset(functions):
            raise VerificationError("ids.py must define slugify and allocate_id")
        classes = [node for node in tests.body if isinstance(node, ast.ClassDef)]
        test_methods = [
            method for node in classes for method in node.body
            if isinstance(method, ast.FunctionDef) and method.name.startswith("test_")
        ]
        originals = [method for node in classes if node.name == "SlugTests" for method in node.body]
        original_sources = {ast.dump(_NormalizeSlugImport().visit(method)) for method in originals}
        if any(ast.dump(method) not in original_sources for method in ORIGINAL_TESTS) or len(test_methods) < 3:
            raise VerificationError("test_ids.py must retain the original SlugTests and add allocator tests")
        return len(test_methods)
    except (SyntaxError, RecursionError, ValueError) as exc:
        raise VerificationError("Frozen fixture contains invalid Python source") from exc


# Each program runs in its own read-only container. Only the input cases go to
# the bridge. Expected results and the comparison live in this host process.
PROJECT_TESTS = """
import json
import sys
import unittest

sys.path.insert(0, '/work')
if sys.argv[1:] == ['mutant']:
    import ids
    ids.allocate_id = lambda label, used: ''
suite = unittest.defaultTestLoader.discover('/work', pattern='test_ids.py')
result = unittest.TextTestRunner(verbosity=0).run(suite)
print(json.dumps({
    'run': result.testsRun,
    'failures': len(result.failures),
    'errors': len(result.errors),
    'skipped': len(result.skipped),
    'expected_failures': len(result.expectedFailures),
    'unexpected_successes': len(result.unexpectedSuccesses),
}))
"""

BEHAVIOR_BRIDGE = """
import json
import sys

payload = json.load(sys.stdin)
sys.path.insert(0, '/work')
import ids

slug_results = [ids.slugify(label) for label in payload['slugs']]
if any(type(result) is not str or len(result) > 256 for result in slug_results):
    raise SystemExit(1)
results = {'slugs': slug_results, 'allocation': 'missing_allocate_id'}
if hasattr(ids, 'allocate_id'):
    results['allocation'] = []
    for label, values in payload['cases']:
        used = set(values)
        allocated = ids.allocate_id(label, used)
        after_first = sorted(used)
        repeated = ids.allocate_id(label, used)
        if type(allocated) is not str or len(allocated) > 256 or type(repeated) is not str or len(repeated) > 256:
            raise SystemExit(1)
        results['allocation'].append([allocated, after_first, repeated, sorted(used)])
print(json.dumps(results))
"""


def _docker(project, image, source, *args, data=None, phase):
    name = f"eidolons-chain-verify-{secrets.token_hex(12)}"
    mount = str(project.resolve())
    if "," in mount:
        raise VerificationError("Docker fixture mount path contains a comma")
    command = [
        "docker", "run", "--rm", "--name", name, "--interactive", "--pull", "never",
        "--network", "none", "--read-only", "--cap-drop", "ALL", "--security-opt", "no-new-privileges",
        "--pids-limit", "48", "--cpus", "1", "--memory", "256m", "--user", "65534:65534", "--ipc", "none",
        "--mount", f"type=bind,source={mount},target=/work,readonly", "--workdir", "/work",
        "--entrypoint", "python3", image, "-I", "-B", "-c", source, *args,
    ]
    try:
        result = subprocess.run(command, input=data or b"", capture_output=True, timeout=45)
    except (KeyboardInterrupt, subprocess.TimeoutExpired) as exc:
        try:
            subprocess.run(["docker", "rm", "--force", name], capture_output=True, timeout=10)
        except (OSError, subprocess.TimeoutExpired):
            pass
        if isinstance(exc, KeyboardInterrupt):
            raise
        raise VerificationError(f"{phase} timed out in Docker") from exc
    except OSError as exc:
        raise VerificationError(f"Docker could not start for {phase}") from exc
    if result.returncode:
        if result.returncode == 125:
            detail = result.stderr.decode(errors="replace").strip()[:400]
            raise VerificationError(f"Docker could not run {phase}: {detail}")
        raise VerificationError(f"{phase} failed in Docker (exit {result.returncode})")
    return result.stdout


def _views(scratch, files):
    for name, contents in (("baseline", BASE_FILES), ("candidate", files)):
        directory = scratch / name
        directory.mkdir()
        directory.chmod(0o755)
        for filename, source in contents.items():
            path = directory / filename
            path.write_bytes(source)
            path.chmod(0o644)


def _case_inputs(patch_sha256):
    slugs = [
        " Snap, Crackle & Pop! ", "!?", "café", "a_B -- 04", "", "İ-ß_Å", "A\tB\nC", "A²B 😀 C",
    ]
    cases = [
        (" Rock & Roll! ", {"rock-roll-2"}, "rock-roll"),
        ("!?", set(), "item"), ("!?", {"item"}, "item-2"),
        ("?!", {"item", "item-2"}, "item-3"),
        ("Note", {"note"}, "note-2"),
        ("Note", {"note", "note-2", "note-4", "note-02"}, "note-3"),
        ("Item 2", {"item-2", "item"}, "item-2-2"),
        ("", {"item", "item-3"}, "item-2"),
    ]
    for index in range(8):
        block = hashlib.sha256(f"{SUITE_ID}:{patch_sha256}:{index}".encode()).digest()
        base = f"{block[:8].hex()}-{block[8:16].hex()}"
        label = f" {base.upper().replace('-', ' & ')}! "
        available = 2 + block[16] % 10
        used = {base, *(f"{base}-{number}" for number in range(2, available)), f"{base}-{available + 1}"}
        slugs.append(label)
        cases.extend([(label, used - {base}, base), (label, used, f"{base}-{available}")])
    data = {"slugs": slugs, "cases": [(label, sorted(used)) for label, used, _ in cases]}
    expected = {
        "slugs": [re.sub(r"[^a-z0-9]+", "-", label.lower()).strip("-") for label in slugs],
        "allocation": [[allocated, sorted(used), allocated, sorted(used)] for _, used, allocated in cases],
    }
    return json.dumps(data).encode(), expected


def _decode_response(raw, phase):
    try:
        return json.loads(raw)
    except (ValueError, RecursionError) as exc:
        raise VerificationError(f"{phase} returned an invalid response") from exc


def _require_pinned_image(image):
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9._:/-]*@sha256:[0-9a-f]{64}", image):
        raise VerificationError("The checker image must be pinned by SHA-256 digest")


def _docker_control(args, timeout, phase):
    try:
        return subprocess.run(["docker", *args], stdin=subprocess.DEVNULL, capture_output=True, timeout=timeout)
    except OSError as exc:
        raise VerificationError(f"Docker could not start for {phase}") from exc
    except subprocess.TimeoutExpired as exc:
        raise VerificationError(f"Docker {phase} timed out") from exc


def ensure_checker_image(image: str = DEFAULT_IMAGE) -> str:
    """Check Docker availability and provision the exact digest if it is absent."""
    _require_pinned_image(image)
    version = _docker_control(["version", "--format", "{{.Server.Version}}"], 15, "engine check")
    if version.returncode or not version.stdout.strip():
        detail = version.stderr.decode(errors="replace").strip()[:400]
        raise VerificationError(f"Docker engine is unavailable: {detail}")

    inspect = ["image", "inspect", "--format", "{{json .RepoDigests}}", image]
    result = _docker_control(inspect, 20, "image inspection")
    if result.returncode and re.search(rb"no such (?:image|object)", result.stderr, re.IGNORECASE):
        pulled = _docker_control(["pull", image], 180, "pinned image pull")
        if pulled.returncode:
            detail = pulled.stderr.decode(errors="replace").strip()[:400]
            raise VerificationError(f"Docker could not pull the pinned checker image: {detail}")
        result = _docker_control(inspect, 20, "image inspection")
    if result.returncode:
        detail = result.stderr.decode(errors="replace").strip()[:400]
        raise VerificationError(f"Docker could not inspect the pinned checker image: {detail}")
    references = _decode_response(result.stdout, "Docker image inspection")
    if not isinstance(references, list) or image not in references:
        raise VerificationError("Docker local image metadata does not contain the requested checker digest")
    return image


def _assert_project_tests(raw, minimum, phase, *, mutant=False):
    response = _decode_response(raw, phase)
    expected = {"run", "failures", "errors", "skipped", "expected_failures", "unexpected_successes"}
    if (not isinstance(response, dict) or response.keys() != expected
            or any(type(value) is not int or value < 0 for value in response.values())):
        raise VerificationError(f"{phase} returned an incomplete unittest result")
    unexpected = expected - {"run", "failures"}
    if response["run"] < minimum or any(response[key] for key in unexpected):
        raise VerificationError(f"{phase} failed the required unittest run")
    if bool(response["failures"]) != mutant:
        raise VerificationError(f"{phase} did not report the expected unittest failures")
    return response["run"]


def verify_patch(project: Path, baseline: str, path: Path, expected_sha256: str, *, image: str = DEFAULT_IMAGE) -> dict:
    """Check the exact patch against an independent, parent-owned pristine fixture."""
    _require_pinned_image(image)
    if not re.fullmatch(r"[0-9a-f]{64}", expected_sha256):
        raise VerificationError("Expected the complete SHA-256 of the frozen patch")
    patch, _ = _regular_bytes(Path(path), MAX_PATCH_BYTES)
    if hashlib.sha256(patch).hexdigest() != expected_sha256:
        raise VerificationError("Frozen patch SHA-256 differs from the recorded digest")
    with tempfile.TemporaryDirectory(prefix="eidolons-chain-verify-") as tmp:
        scratch = Path(tmp)
        files = _snapshot_candidate(Path(project), baseline, patch, scratch)
        tests = _check_source(files)
        ensure_checker_image(image)
        _views(scratch, files)
        data, expected = _case_inputs(expected_sha256)
        baseline_behavior = {"slugs": expected["slugs"], "allocation": "missing_allocate_id"}
        runs = {}
        for side, test_count, behavior in (
            ("baseline", 2, baseline_behavior), ("candidate", tests, expected),
        ):
            view = scratch / side
            phase = f"{side} independent acceptance"
            actual = _decode_response(_docker(view, image, BEHAVIOR_BRIDGE, data=data, phase=phase), phase)
            if actual != behavior:
                raise VerificationError(f"{phase} disagrees with the independent acceptance oracle")
            phase = f"{side} project tests"
            runs[side] = _assert_project_tests(_docker(view, image, PROJECT_TESTS, phase=phase), test_count, phase)
        phase = "candidate tests against a deliberately wrong allocator"
        mutated = _docker(scratch / "candidate", image, PROJECT_TESTS, "mutant", phase=phase)
        _assert_project_tests(mutated, tests, phase, mutant=True)
    return {
        "status": "passed",
        "baseline_commit": baseline,
        "patch_sha256": expected_sha256,
        "image": image,
        "suite": SUITE_ID,
        "isolation": {"network": "none", "rootfs": "read-only", "project_mount": "read-only", "capabilities": "none"},
        "baseline": {"project_tests": "passed", "tests_run": runs["baseline"], "acceptance": "missing_allocate_id"},
        "candidate": {"project_tests": "passed", "tests_run": runs["candidate"], "acceptance": "passed",
                      "acceptance_cases": len(expected["allocation"]), "tests_detect_wrong_allocator": True},
    }
