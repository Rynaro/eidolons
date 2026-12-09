"""Acquire and verify the public runtime used by RAMZA–Vivi qualification."""

import hashlib
import io
import json
import os
import re
import stat
import subprocess
import tarfile
from pathlib import Path


# Published on main in roster/index.yaml after the v5.0.0 tag was cut. The
# candidate cannot supply its own expected identity, even during offline replay.
RELEASE = {
    "repo": "Rynaro/eidolons",
    "version": "5.0.0",
    "tag": "v5.0.0",
    "commit": "c3219d5ad042a4f1f6a59a67d7bf58361506f8a1",
    "tree": "d82a81347f494bfe6ef99227bad1e219d96d2e0d",
    "archive_sha256": "bc0d3248bddb343575516cbb9aee8e98b6938c145635551a866cb71178610d49",
}
MEMBERS = ("ramza", "vivi")
ROUTE_PROMPT = "Plan then implement the fix"


class ReleaseError(RuntimeError):
    """The runtime or its pristine installation could not be qualified."""


def _clean_env(base_env=None):
    env = {
        key: value
        for key, value in (os.environ if base_env is None else base_env).items()
        if not key.startswith(("EIDOLONS_", "GIT_", "BASH_FUNC_"))
        and key not in {"BASH_ENV", "ENV", "NEXUS", "VERBOSITY", "_YAML_TO_JSON_BACKEND"}
    }
    env.update(
        GIT_CONFIG_NOSYSTEM="1",
        GIT_CONFIG_GLOBAL=os.devnull,
        GIT_ATTR_NOSYSTEM="1",
        GIT_NO_REPLACE_OBJECTS="1",
        GIT_OPTIONAL_LOCKS="0",
        GIT_TERMINAL_PROMPT="0",
    )
    return env


def _run(args, cwd, env):
    try:
        return subprocess.run(args, cwd=cwd, env=env, check=True, capture_output=True, timeout=180).stdout
    except subprocess.CalledProcessError as exc:
        detail = (exc.stderr or exc.stdout).decode(errors="replace").strip()
        raise ReleaseError(f"{Path(args[0]).name} {args[1]} failed: {detail}") from exc
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise ReleaseError(f"{Path(args[0]).name} {args[1]} failed: {exc}") from exc


def _git(directory, *args):
    return _run(["git", "-c", f"core.hooksPath={os.devnull}", *args], directory, _clean_env())


def _digest(data):
    return hashlib.sha256(data).hexdigest()


def _entries(directory, *, skip_git=False):
    """Walk actual entries, including ignored files, without following links."""
    for path in sorted(directory.iterdir()):
        if skip_git and path.name == ".git" and not path.is_symlink() and path.is_dir():
            continue
        yield path
        if not path.is_symlink() and path.is_dir():
            yield from _entries(path)


def _verify_checkout(directory, pin):
    label = f"{pin['repo']}@{pin['tag']}"
    git_dir = directory / ".git"
    if not directory.is_dir() or directory.is_symlink() or not git_dir.is_dir() or git_dir.is_symlink():
        raise ReleaseError(f"Missing isolated Git checkout for {label}")
    tag = f"refs/tags/{pin['tag']}"
    expected = [pin["commit"], pin["commit"], pin["tree"]]
    try:
        actual = _git(directory, "rev-parse", f"{tag}^{{commit}}", "HEAD", "HEAD^{tree}").decode().splitlines()
    except ReleaseError as exc:
        raise ReleaseError(f"Could not resolve the exact Git tag and checkout for {label}") from exc
    if actual != expected:
        raise ReleaseError(f"Git tag, commit or tree mismatch for {label}")
    prefix = f"{pin['repo'].split('/')[-1]}-{pin['version']}/"
    archive = _git(directory, "-c", "tar.umask=0002", "archive", "--format=tar", f"--prefix={prefix}", "HEAD")
    if _digest(archive) != pin["archive_sha256"]:
        raise ReleaseError(f"Git archive digest mismatch for {label}")

    # Git status alone can miss an ignored file, a skip-worktree entry or a
    # working-tree filter. Compare the executable checkout to the pinned bytes.
    entries = {path.relative_to(directory).as_posix(): path for path in _entries(directory, skip_git=True)}
    with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
        for member in tar:
            name = member.name[len(prefix):] if member.name.startswith(prefix) else ""
            if member.name == prefix.rstrip("/"):
                continue
            path = entries.pop(name, None)
            mode = path.lstat().st_mode if path is not None else 0
            if member.isdir() and stat.S_ISDIR(mode):
                continue
            if member.issym() and stat.S_ISLNK(mode) and os.readlink(path) == member.linkname:
                continue
            if member.isfile() and stat.S_ISREG(mode) and (mode & stat.S_IXUSR) == (member.mode & stat.S_IXUSR):
                if path.read_bytes() == tar.extractfile(member).read():
                    continue
            raise ReleaseError(f"Checked-out files disagree with {label}: {name or member.name}")
    if entries:
        raise ReleaseError(f"Unexpected files in {label}: {', '.join(sorted(entries)[:3])}")


def _clone(directory, pin, local_source):
    if local_source is not None:
        if not local_source.is_dir():
            raise ReleaseError(f"Local release source is not a Git repository: {local_source}")
        source = local_source.resolve().as_uri()
    else:
        source = f"https://github.com/{pin['repo']}.git"
    # A fresh clone uses the explicit tag only and brings no checkout files,
    # hooks, Git configuration, or writable hardlinks from a local cache.
    _git(directory.parent, "clone", "--depth=1", "--single-branch", "--template=",
         "--branch", pin["tag"], source, str(directory))
    _verify_checkout(directory, pin)


def assert_verified_release(nexus):
    _verify_checkout(nexus, RELEASE)


def pinned_worker_env(nexus, base_env=None):
    """Resolve bare `eidolons` and the CLI's dispatch source to the same pin."""
    nexus = Path(nexus).absolute()
    assert_verified_release(nexus)
    env = _clean_env(base_env)
    env.update(
        EIDOLONS_HOME=str(nexus.parent),
        EIDOLONS_NEXUS=str(nexus),
        EIDOLONS_SKIP_REFRESH="1",
        EIDOLONS_INTEGRITY_ENFORCEMENT="strict",
        PYTHONDONTWRITEBYTECODE="1",
        PATH=os.pathsep.join((str(nexus / "cli"), env.get("PATH", os.defpath))),
    )
    return env


def _read_yaml(nexus, path, env):
    # Use the same supported YAML backend as the pinned CLI.
    source = nexus / "cli" / "src" / "lib.sh"
    return json.loads(_run(["bash", "-c", '. "$1"; yaml_to_json "$2"', "_", str(source), str(path)], nexus, env))


def _member_pins(roster):
    members = {entry["name"]: entry for entry in roster["eidolons"]}
    for name in MEMBERS:
        member = members[name]
        version = member["versions"]["pins"]["stable"]
        pin = member["versions"]["releases"][version]
        if pin["tag"] != f"v{version}" or not all(
            re.fullmatch(rf"[0-9a-f]{{{length}}}", pin.get(key, ""))
            for key, length in (("commit", 40), ("tree", 40), ("archive_sha256", 64))
        ):
            raise ReleaseError(f"Missing stable release integrity metadata for {name}@{version}")
        yield {
            "name": name,
            "version": version,
            "repo": member["source"]["repo"],
            **{key: pin[key] for key in ("tag", "commit", "tree", "archive_sha256")},
        }


def _verify_install(project, cache, lock, pins, host):
    if (lock.get("eidolons_cli_version") != RELEASE["version"] or lock.get("nexus_commit") != RELEASE["commit"]
            or [row.get("name") for row in lock.get("members", [])] != list(MEMBERS)):
        raise ReleaseError("Installed lock does not identify the pinned runtime and ordered members")
    for pin, row in zip(pins, lock["members"]):
        name = pin["name"]
        target = project / ".eidolons" / name
        manifest = (target / "manifest.json").read_bytes()
        upstream_manifest = cache / f"{name}@{pin['version']}" / "manifest.json"
        receipt_path = target / "install.receipt.json"
        package = {"name": name, "version": pin["version"], "manifest_sha256": _digest(manifest)}
        receipt = json.loads(receipt_path.read_bytes())
        tree_listing = "".join(
            f"{_digest(path.read_bytes())}  {path.relative_to(target).as_posix()}\n"
            for path in sorted(_entries(target), key=lambda path: os.fsencode(path))
            if path.is_file() and not path.is_symlink() and path.name != receipt_path.name
        )
        if (
            any(row.get(key) != pin[key] for key in ("version", "commit", "tree", "archive_sha256"))
            or row.get("verification") != "verified"
            or row.get("hosts_wired") != [host]
            or manifest != upstream_manifest.read_bytes()
            or row.get("package_manifest_sha256") != package["manifest_sha256"]
            or row.get("install_receipt_sha256") != _digest(receipt_path.read_bytes())
            or receipt.get("package") != package
            or receipt.get("tree_sha256") != _digest(tree_listing.encode())
        ):
            raise ReleaseError(f"Installed package or receipt disagrees with the verified {name} release")
        pin.update(package_manifest_sha256=package["manifest_sha256"], model=row["model"]["hosts"][host])


def _install_digest(project):
    inventory = []
    roots = (".codex", ".agents", "AGENTS.md", "EIDOLONS.md", "eidolons.yaml", "eidolons.lock",
             *(f".eidolons/{name}" for name in MEMBERS))
    for root in roots:
        path = project / root
        entries = [path, *_entries(path)] if path.is_dir() and not path.is_symlink() else [path]
        for entry in entries:
            name = entry.relative_to(project).as_posix()
            if entry.is_symlink():
                inventory.append((name, "symlink", os.readlink(entry)))
            elif entry.is_dir():
                inventory.append((name, "directory"))
            elif entry.is_file():
                inventory.append((name, entry.stat().st_mode & 0o111, _digest(entry.read_bytes())))
            elif entry.exists():
                raise ReleaseError(f"Unexpected installation entry type: {name}")
    return _digest(json.dumps(inventory, separators=(",", ":")).encode())


def assert_verified_install(project, metadata):
    """Reject changes to the installer output between qualification stages."""
    if _install_digest(project) != metadata["installation_sha256"]:
        raise ReleaseError("Installed packages, host discovery files or release lock changed during qualification")


def prepare_release(*, run_dir, project, release_source=None, member_cache=None,
                    host="codex", prompt=ROUTE_PROMPT):
    """Install and route the exact release inside a single qualification run."""
    run_dir = Path(run_dir).resolve()
    project = Path(project).resolve()
    if not project.is_relative_to(run_dir) or project == run_dir:
        raise ReleaseError("Qualification project must be inside its run directory")
    if host != "codex":
        raise ReleaseError(f"Unsupported qualification host: {host}")
    for name in (".eidolons", ".codex", ".agents", "eidolons.yaml", "eidolons.lock"):
        if (project / name).exists() or (project / name).is_symlink():
            raise ReleaseError(f"Qualification requires a fresh project without {name}")

    home = run_dir / "release"
    home.mkdir()
    nexus = home / "nexus"
    _clone(nexus, RELEASE, Path(release_source) if release_source is not None else None)
    env = pinned_worker_env(nexus)
    cache = home / "cache"
    cache.mkdir()
    temp = home / "tmp"
    temp.mkdir()
    # All Git fetches happen before sync. The stock EIIS inline check handles
    # offline installs without downloading and executing an unpinned checker.
    env.update(TMPDIR=str(temp), GIT_ALLOW_PROTOCOL="file")

    pins = list(_member_pins(_read_yaml(nexus, nexus / "roster" / "index.yaml", env)))
    cache_source = Path(member_cache).resolve() if member_cache is not None else None
    if cache_source is not None and (cache_source / "cache").is_dir():
        cache_source /= "cache"
    for pin in pins:
        entry = f"{pin['name']}@{pin['version']}"
        _clone(cache / entry, pin, cache_source / entry if cache_source is not None else None)

    # JSON is valid YAML and expresses exact constraints recognized by sync.
    manifest = {"version": 1, "hosts": {"wire": [host]}, "models": {"profile": "openai"}, "members": [
        {"name": pin["name"], "version": "=" + pin["version"], "source": f"github:{pin['repo']}"}
        for pin in pins
    ]}
    with (project / "eidolons.yaml").open("x") as file:
        json.dump(manifest, file, indent=2)
        file.write("\n")
    cli = str(nexus / "cli" / "eidolons")
    _run([cli, "sync", "--non-interactive"], project, env)
    _run([cli, "verify", *MEMBERS], project, env)
    lock = _read_yaml(nexus, project / "eidolons.lock", env)
    _verify_install(project, cache, lock, pins, host)
    route = json.loads(_run([cli, "run", "--json", "--host", host, prompt], project, env))
    if (route.get("decision") != "chain" or route.get("selected") != list(MEMBERS)
            or [step.get("eidolon") for step in route.get("chain", [])] != list(MEMBERS)
            or route.get("routing_hosts") != [host]):
        raise ReleaseError("Pinned release did not route the request to RAMZA → Vivi on Codex")
    assert_verified_release(nexus)
    return nexus, {"release": dict(RELEASE), "members": pins, "route": route,
                   "installation_sha256": _install_digest(project)}
