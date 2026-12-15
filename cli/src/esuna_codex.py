"""Manage the two optional Codex shell settings alongside Esuna's own installer."""
import copy
import difflib
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

try:
    import tomllib
except ImportError:
    sys.exit("Esuna workspace storage requires Python 3.11+ (tomllib)")

CONFIG = Path(".codex/config.toml")
DATA = Path.cwd() / ".eidolons" / ".esuna"
PATHS = {"ESUNA_DATA_DIR": str(DATA), "ESUNA_RECALL_DIR": str(DATA / "recall")}
MARKER = "# eidolons:esuna workspace "


def with_paths(document, paths):
    expected = copy.deepcopy(document)
    policy = expected.setdefault("shell_environment_policy", {})
    if not isinstance(policy, dict):
        raise ValueError("expected a Codex shell_environment_policy table")
    values = policy.setdefault("set", {})
    if not isinstance(values, dict) or PATHS.keys() & values.keys():
        raise ValueError("preserving existing Codex shell settings for Esuna")
    values.update(paths)
    return expected


def signature(lines):
    content = "\n".join(row.rstrip("\r\n") for row in lines)
    return hashlib.sha256(content.encode()).hexdigest()


def render(original, remove):
    # Verify ownership even after a project move. A marker in a TOML string
    # or user edits to the generated lines must never authorize deletion.
    created = original is None
    lines = (original or "").splitlines(keepends=True)
    markers = [i for i, line in enumerate(lines) if line.startswith(MARKER)]
    if markers:
        i = markers[0]
        rows = lines[i + 1:i + 3]
        mode = lines[i][len(MARKER):].split(" ", 1)[0]
        if (len(markers) != 1 or mode not in ("new", "existing", "eof")
                or lines[i].strip() != f"{MARKER}{mode} {signature(rows)}"):
            raise ValueError("preserving edited Esuna workspace settings")
        current = tomllib.loads(original)
        del lines[i:i + 3]
        created = mode == "new" and not lines
        if mode == "eof" and i and i == len(lines):
            lines[-1] = lines[-1].rstrip("\r\n")
        base = tomllib.loads("".join(lines))
        settings = current["shell_environment_policy"]["set"]
        if with_paths(base, {k: settings[k] for k in PATHS}) != current:
            raise ValueError("ambiguous Esuna workspace settings")
    if remove:
        return None if created else "".join(lines)

    # Try a dotted key at the root or insert under an existing table.
    # Only accept an edit whose parsed effect is exactly the requested keys.
    expected = with_paths(tomllib.loads("".join(lines)), PATHS)
    placements = [(0, "shell_environment_policy.set.")]
    for i, line in enumerate(lines):
        header = line.split("#", 1)[0].strip()
        if header in ("[shell_environment_policy]", "[shell_environment_policy.set]"):
            placements.append((i + 1, "set." if header == "[shell_environment_policy]" else ""))
    newline = "\r\n" if "\r\n" in (original or "") else "\n"
    for i, prefix in placements:
        rows = [f"{prefix}{key} = {json.dumps(path, ensure_ascii=False)}{newline}"
                for key, path in PATHS.items()]
        before = "".join(lines[:i])
        mode = "new" if created else "existing"
        if before and not before.endswith("\n"):
            before += newline
            mode = "eof"
        marker = f"{MARKER}{mode} {signature(rows)}{newline}"
        candidate = before + marker + "".join(rows + lines[i:])
        try:
            if tomllib.loads(candidate) == expected:
                return candidate
        except tomllib.TOMLDecodeError:
            continue
    raise ValueError("cannot safely extend Codex shell_environment_policy.set, preserving config")


def prepare_storage(preview):
    ignore = DATA / ".gitignore"
    directories = (DATA.parent, DATA, DATA / "recall")
    for path in (*directories, DATA / "esuna.db", ignore):
        if path.is_symlink():
            raise ValueError(f"refusing symlinked Esuna storage path {path}")
        if not path.exists():
            continue
        if path in directories:
            if not path.is_dir() or not os.access(path, os.W_OK | os.X_OK):
                raise ValueError(f"expected a writable directory at {path}")
        elif not path.is_file() or not os.access(path, os.R_OK | os.W_OK):
            raise ValueError(f"expected a writable file at {path}")
    if DATA.exists() and DATA.stat().st_mode & 0o777 != 0o700:
        raise ValueError(f"expected a private directory at {DATA} (mode 0700)")
    if ignore.exists() and ignore.read_bytes() != b"*\n":
        raise ValueError(f"preserving existing {ignore}")
    if not preview:
        DATA.mkdir(mode=0o700, parents=True, exist_ok=True)
        if not ignore.exists():
            with ignore.open("x") as out:
                out.write("*\n")


def read_config():
    if CONFIG.is_symlink() or (CONFIG.exists() and not CONFIG.is_file()):
        raise ValueError(f"expected a regular file at {CONFIG}")
    return CONFIG.read_bytes().decode() if CONFIG.exists() else None


def main(args):
    preview = "--dry-run" in args
    remove = "--uninstall" in args
    original = read_config()
    try:
        updated = render(original, remove)
    except (ValueError, KeyError, TypeError) as exc:
        if not remove:
            raise
        print(f"Leaving {CONFIG} unchanged: {exc}", file=sys.stderr)
        updated = original
    if not remove:
        prepare_storage(preview=True)
    result = subprocess.run(["esuna", *args])
    if result.returncode:
        sys.exit(result.returncode)
    if preview:
        sys.stdout.writelines(difflib.unified_diff(
            (original or "").splitlines(True), (updated or "").splitlines(True),
            f"a/{CONFIG}", f"b/{CONFIG}", n=0))
        return
    if not remove:
        prepare_storage(preview=False)
    if original != updated:
        if read_config() != original:
            raise ValueError(f"{CONFIG} changed during hook setup")
        if updated is None:
            CONFIG.unlink()
            return
        with tempfile.NamedTemporaryFile(dir=CONFIG.parent, delete=False) as out:
            out.write(updated.encode())
        try:
            if CONFIG.exists():
                os.chmod(out.name, CONFIG.stat().st_mode & 0o777)
            os.replace(out.name, CONFIG)
        finally:
            Path(out.name).unlink(missing_ok=True)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, KeyError, TypeError) as error:
        sys.exit(f"eidolons esuna: {error}")
