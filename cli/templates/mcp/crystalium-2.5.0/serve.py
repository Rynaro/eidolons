"""Run the pinned 2.5.0 CLI with the execution TTL fix until its next release.

The slim image has no patch utility. Apply only the zero-context hunks of
the bundled git diff to a private package copy. Check both exact Git blobs
so an unexpected source version, incomplete patch or skew fails closed.
"""

import hashlib
import re
import shutil
import sys
import tempfile
from pathlib import Path


def blob_id(data):
    return hashlib.sha1(b"blob %d\0" % len(data) + data, usedforsecurity=False).hexdigest()


def apply_backport(package, patch):
    sections = patch.split(b"diff --git ")[1:]
    modules = ("aetheryte/retrieve.py", "storage/relational.py")
    for module, section in zip(modules, sections, strict=True):
        path = package / module
        source = path.read_bytes()
        header, *hunks = re.split(rb"(?m)^@@ -", section)
        index = re.search(rb"(?m)^index ([0-9a-f]{40})\.\.([0-9a-f]{40}) ", header)
        if not index or blob_id(source) != index[1].decode():
            raise ValueError(f"unexpected Crystalium 2.5.0 source for {module}")
        lines = source.splitlines(keepends=True)
        for hunk in reversed(hunks):
            heading, changes = hunk.split(b"\n", 1)
            start, _, count = heading.split(b" ", 1)[0].partition(b",")
            length = int(count or b"1")
            offset = int(start) - int(length > 0)
            lines[offset:offset + length] = [
                line[1:] for line in changes.splitlines(keepends=True) if line.startswith(b"+")
            ]
        result = b"".join(lines)
        if blob_id(result) != index[2].decode():
            raise ValueError(f"incomplete Crystalium TTL fix for {module}")
        path.write_bytes(result)


def main():
    import structlog

    structlog.configure(logger_factory=structlog.PrintLoggerFactory(file=sys.stderr))
    with tempfile.TemporaryDirectory(prefix="eidolons-crystalium-") as root:
        package = Path(root) / "crystalium"
        shutil.copytree("/app/src/crystalium", package, ignore=shutil.ignore_patterns("__pycache__"))
        apply_backport(package, Path(__file__).with_name("execution-ttl.diff").read_bytes())
        sys.path.insert(0, root)
        from crystalium.__main__ import cli

        cli()


if __name__ == "__main__":
    main()
