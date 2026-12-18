"""Stage a change of EIIS package identity using the normal sync generators."""
import fcntl
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

MANIFEST = Path("eidolons.yaml")
LOCK = Path("eidolons.lock")
MCP = Path("eidolons.mcp.lock")
OPEN = Path("opencode.json")
BASE = Path(".eidolons")
FILES = [MANIFEST, LOCK, MCP, OPEN, Path(".codex/config.toml"), Path(".gitignore"),
         Path("AGENTS.md"), Path("CLAUDE.md"), Path("GEMINI.md"), Path("EIDOLONS.md"),
         Path(".github/copilot-instructions.md"), Path(".cursor/rules/eidolons-cortex.mdc")]


def check(ok, message):
    if not ok:
        raise ValueError(message)


def yaml(path):
    if not path.exists():
        return {}
    return json.loads(subprocess.check_output(["yq", "-o=json", ".", path])) or {}


def modify(path, edits):
    if edits:
        subprocess.run(["yq", "eval", "-i", " | ".join(edits), path], check=True)


def safe(path, allow_link=False):
    check(not path.is_absolute() and ".." not in path.parts and
          not any(p.is_symlink() for p in path.parents) and
          (allow_link or not path.is_symlink()), f"unsafe path {path}")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def adapter_paths(name, root=Path(".")):
    for pattern in [".claude/agents/{}.md", ".codex/agents/{}.toml", ".codex/agents/{}.md",
                    ".cursor/agents/{}.md", ".cursor/rules/{}.mdc", ".github/agents/{}.agent.md",
                    ".github/instructions/{}.instructions.md", ".opencode/agents/{}.md",
                    ".opencode/agent/{}.md", ".claude/skills/{}-*/SKILL.md", ".cursor/skills/{}-*/SKILL.md"]:
        for path in root.glob(pattern.format(name)):
            yield path.relative_to(root)


def legacy_inventory(metadata):
    # Historical installers used both project-relative and package-relative
    # paths. These are lookup keys only. Never walk paths supplied by a receipt.
    hashes = {}
    for key, path_field, sha_field in [("files_written", "path", "sha256"),
                                       ("files", "path", "sha256"),
                                       ("skills", "vendor_path", "vendor_sha256")]:
        for item in metadata.get(key, []):
            if isinstance(item, dict) and item.get(path_field):
                path = Path(item[path_field])
                sha = item.get(sha_field)
                check(hashes.setdefault(path, sha) == sha, f"conflicting hashes for {path}")
    return hashes


def idg_adapter_hashes(metadata, hashes):
    # IDG 1.10 omitted two fixed agents and its Cursor/Copilot skill copies
    # from files_written. Accept only the byte-exact outputs of that installer.
    if metadata.get("eidolon") != "idg" or metadata["version"] != "1.10.0":
        return
    hosts = metadata.get("hosts_wired", [])
    if "claude-code" in hosts:
        hashes.setdefault(Path(".claude/agents/idg.md"),
                          "802a8ce12b4eaca9d90734af70099f3ce38ca4b430c5db8ad3d16e189f8cf2af")
    if "opencode" in hosts:
        hashes.setdefault(Path(".opencode/agents/idg.md"),
                          "1a42ff3edddf5f19643e5fc50e29adcada0d920b67b09eb233cad0287864793e")
    for file in (BASE / "idg/skills").glob("*.md"):
        if hashes.get(Path("skills") / file.name) != digest(file):
            continue
        header, _, body = file.read_text().partition("\n---\n")
        desc = re.search(r"^description: (.+)$", header, re.MULTILINE)
        if not desc or not body:
            continue
        description = f'description: "{desc.group(1)}"'
        for host, path, fields in [
            ("cursor", f".cursor/rules/idg-{file.stem}.mdc", f"{description}\nalwaysApply: false"),
            ("copilot", f".github/instructions/idg-{file.stem}.instructions.md",
             f'applyTo: "**"\n{description}'),
        ]:
            if host in hosts:
                content = f"---\n{fields}\n---\n{body}"
                hashes.setdefault(Path(path), hashlib.sha256(content.encode()).hexdigest())


def verify_package(root, name, row):
    package = BASE / name
    directory = root / package
    receipt = directory / "install.receipt.json"
    safe(directory)
    safe(receipt)
    if not receipt.is_file():
        # A pre-v3 member may only have an installer manifest.
        legacy = directory / "install.manifest.json"
        safe(legacy)
        check(legacy.is_file(), f"unrecognized package at {directory}")
        if row.get("manifest_sha256"):
            check(digest(legacy) == row["manifest_sha256"], f"modified manifest for {name}")
        metadata = json.loads(legacy.read_text())
        ids = [metadata[key] for key in ("eidolon", "name") if key in metadata]
        check(ids and all(value == name for value in ids) and
              metadata.get("version") == row.get("version") and "package" not in metadata,
              f"legacy manifest mismatch for {name}")
        target = Path(metadata.get("target", package))
        check(target == package or (target.is_absolute() and target.resolve() == directory.resolve()),
              f"legacy target mismatch for {name}")
        hashes = legacy_inventory(metadata)
        for file in directory.rglob("*"):
            safe(file)
            if file.is_file() and file != legacy:
                relative = file.relative_to(directory)
                expected = hashes.get(package / relative, hashes.get(relative))
                check(expected == digest(file), f"unmanaged file or local edits in {file}")
        return metadata

    data = json.loads(receipt.read_text())
    identity = data["package"]
    check(identity["name"] == name and identity["version"] == row.get("version") and
          Path(data["target"]) == package, f"receipt mismatch for {name}")
    if row.get("install_receipt_sha256"):
        check(digest(receipt) == row["install_receipt_sha256"], f"modified receipt for {name}")
    tree = hashlib.sha256()
    for file in sorted(directory.rglob("*"), key=str):
        safe(file)
        if file.is_file() and file != receipt:
            tree.update(f"{digest(file)}  {file.relative_to(directory)}\n".encode())
    check(tree.hexdigest() == data["tree_sha256"] and
          digest(directory / "manifest.json") == identity["manifest_sha256"],
          f"local edits in {package}")
    return data


def owned_adapters(name, metadata, rename):
    # A receipt is evidence of ownership, never a source of paths to move.
    recorded = {Path(row["path"]) for key in ("adapters", "files")
                for row in metadata.get(key, []) if isinstance(row, dict) and "path" in row}
    recorded.update(Path(row["vendor_path"]) for row in metadata.get("skills", [])
                    if isinstance(row, dict) and "vendor_path" in row)
    paths = set(adapter_paths(name))
    if "package" not in metadata:
        hashes = legacy_inventory(metadata)
        if name == "idg":
            idg_adapter_hashes(metadata, hashes)
        # EIIS 1.x also distributed skill copies under these host names.
        for pattern in (f".cursor/rules/{name}-*.mdc",
                        f".github/instructions/{name}-*.instructions.md"):
            paths.update(p for p in Path(".").glob(pattern) if p in hashes)
        for path in paths:
            safe(path)
            check(path.is_file() and hashes.get(path) == digest(path),
                  f"unmanaged adapter or local edits in {path}")
        return paths
    for old, new in rename.items():
        if new == name:
            paths.update(p for p in adapter_paths(old) if p.name == "SKILL.md" and p in recorded)
    for path in paths:
        safe(path, allow_link=True)
        check(path in recorded, f"unmanaged adapter {path}")
        if path.is_symlink():
            check(path.name == "SKILL.md" and path.is_file() and
                  (BASE / name).resolve() in path.resolve().parents, f"unsafe link {path}")
        elif "package" in metadata:
            body = path.read_text()
            check("generated_by: eidolons" in body and f".eidolons/{name}/" in body,
                  f"unmanaged adapter {path}")
            # Never silently discard free-form instructions in a generated file.
            for line in body.splitlines():
                check(line.startswith(("---", "name:", "description:", "tools:", "readonly:",
                                       "generated_by:", "x-eidolons-mcp-wired:", "# generated_by:", "name =", "description =",
                                       "developer_instructions =", "Load ", "Eidolon display identity:",
                                       "You are the ", "This file is a disposable", "# eidolons:managed",
                                       "model:", "model =", "model_reasoning_effort =")) or not line,
                      f"local edits in {path}")
    return paths


def retire_legacy_sections(stage, manifests):
    # Historical installers also embedded dispatch instructions in shared
    # documents. Remove only a recorded, unchanged block from the staged copy.
    for name, metadata in manifests.items():
        hashes = legacy_inventory(metadata)
        block = re.compile(rb"^<!-- eidolon:" + name.encode() + rb" start -->\n.*?"
                           rb"^<!-- eidolon:" + name.encode() + rb" end -->(?:\n|$)", re.M | re.S)
        for path in (Path("AGENTS.md"), Path("CLAUDE.md"), Path(".github/copilot-instructions.md")):
            target = stage / path
            if path not in hashes or not target.is_file():
                continue
            original = path.read_bytes()
            matches = list(block.finditer(original))
            if not matches:
                continue
            match = matches[0]
            check(len(matches) == 1 and hashes[path] in
                  {hashlib.sha256(content).hexdigest() for content in
                   (original, original[:match.end()], match.group())},
                  f"local edits in {path} section for {name}")
            target.write_bytes(target.read_bytes().replace(match.group(), b"", 1))


def migrate_manifest(manifest, rename, repos):
    edits, duplicates, seen = [], [], {}
    for i, member in enumerate(manifest["members"]):
        old = member["name"]
        new = rename.get(old, old)
        if new not in repos:
            continue
        fields = {"name": new}
        if "target" in member:
            check(Path(member["target"]) in (BASE / old, BASE / new),
                  f"custom target for {old} requires review")
            fields["target"] = f"./.eidolons/{new}"
        if "source" in member:
            upstream = repos[new]
            prefix = "github:" + upstream.split("/")[0] + "/"
            valid = [prefix + n for n in (old, new)]
            check(member["source"].lower() in [s.lower() for s in valid],
                  f"custom source for {old} requires review")
            fields["source"] = "github:" + upstream
        normalized = {"target": f"./.eidolons/{new}", "source": "github:" + repos[new], **member, **fields}
        if new in seen:
            check(seen[new] == normalized, f"conflicting declarations for {new}")
            duplicates.append(f"del(.members[{i}])")
            continue
        seen[new] = normalized
        for key, value in fields.items():
            if member[key] != value:
                edits.append(f".members[{i}].{key} = {json.dumps(value)}")

    def edit_names(path, values):
        for i, old in enumerate(values):
            if old in rename:
                edits.append(f'{path}[{i}] = "{rename[old]}"')

    edit_names(".composition.pipeline", (manifest.get("composition") or {}).get("pipeline") or [])
    for server, excluded in ((manifest.get("mcp_wiring") or {}).get("exclude") or {}).items():
        edit_names(f".mcp_wiring.exclude[{json.dumps(server)}]", excluded or [])
    models = manifest.get("models") or {}
    configs = [(".models", models)] + [(f".models.hosts[{json.dumps(h)}]", v)
                                      for h, v in (models.get("hosts") or {}).items()]
    for path, config in configs:
        overrides = (config or {}).get("members") or {}
        for old, new in rename.items():
            if old not in overrides:
                continue
            key = f'{path}.members["{old}"]'
            if new in overrides:
                check(overrides[old] == overrides[new], f"conflicting model overrides for {new}")
                edits.append(f"del({key})")
            else:
                edits.append(f'({key} | key) = "{new}"')
    return edits + duplicates[::-1]


def update_wiring(stage, rename, retired):
    # Remove superseded adapter paths. Normal MCP reconciliation below
    # re-adds only those grants still applicable after exclusions.
    if (stage / MCP).exists():
        edits = []
        for i, mcp in enumerate(yaml(stage / MCP).get("mcps") or []):
            for j, path in reversed(list(enumerate(mcp.get("hosts_wired") or []))):
                if Path(path) in retired:
                    edits.append(f"del(.mcps[{i}].hosts_wired[{j}])")
        modify(stage / MCP, edits)
    if (stage / OPEN).exists():
        data = json.loads((stage / OPEN).read_text())
        agents = data.get("agent", {})
        for old, new in rename.items():
            if old in agents:
                check(new not in agents or agents[old] == agents[new], f"conflicting OpenCode agent {new}")
                agents[new] = agents.pop(old)
            for agent in agents.values():
                task = agent.get("permission", {}).get("task", {})
                if isinstance(task, dict) and old in task:
                    check(new not in task or task[old] == task[new], f"conflicting OpenCode permission {new}")
                    task[new] = task.pop(old)
        (stage / OPEN).write_text(json.dumps(data, indent=2) + "\n")


def frontmatter(path):
    return json.loads(subprocess.check_output(
        ["yq", "--front-matter=extract", "-o=json", ".", path]))


def check_codex_pins(stage, old, name):
    original = Path(".codex/agents") / f"{old}.toml"
    if not original.is_file():
        return
    candidate = stage / ".codex/agents" / f"{name}.toml"
    try:
        import tomllib
    except ImportError:
        raise ValueError("Codex model comparison requires Python 3.11+ (tomllib)") from None
    content = original.read_text()
    previous = tomllib.loads(content)
    updated = tomllib.loads(candidate.read_text())
    for key in ("model", "model_reasoning_effort"):
        if key in previous:
            check(previous[key] == updated.get(key) and
                  re.search(rf"^# eidolons:managed {key}\n{key}\s*=", content, re.M),
                  f"changed Codex {key} for {name}")


def check_permissions(stage, locked, names, before):
    # In particular never let an old custom deny become a new allow
    # through the default OpenCode task merge.
    if before:
        after = json.loads((stage / OPEN).read_text()).get("agent", {})
        for name, agent in before.items():
            tasks = agent.get("permission", {}).get("task")
            if tasks is not None:
                check(after.get(name, {}).get("permission", {}).get("task") == tasks,
                      f"changed OpenCode permissions for {name}")
    for name in names:
        old = locked.get(name, {}).get("name", name)
        check_codex_pins(stage, old, name)
        for host, field in [(".claude", "tools"), (".cursor", "readonly")]:
            original = Path(host) / "agents" / f"{old}.md"
            candidate = stage / host / "agents" / f"{name}.md"
            if original.exists() and candidate.exists():
                previous, updated = frontmatter(original), frontmatter(candidate)
                check(previous.get(field) == updated.get(field), f"changed {field} for {name}")
                # Older installers may hard-code a model without a management
                # marker. A rename must not change that selection on upgrade.
                if previous.get("model") and old != name:
                    check(previous["model"] == updated.get("model"), f"changed model for {name}")


def commit(stage, paths):
    # Same filesystem for every rename. Preserve the originals in a private
    # directory, including the old manifest and receipt, for manual rollback.
    BASE.mkdir(exist_ok=True)
    backup = Path(tempfile.mkdtemp(prefix="rename-", dir=BASE))
    done = []
    try:
        for path in sorted(paths, key=lambda p: (p in (LOCK, MANIFEST), str(p))):
            source = stage / path
            if path.is_file() and source.is_file() and not (path.is_symlink() or source.is_symlink()):
                if digest(path) == digest(source):
                    continue
            if path.exists() or path.is_symlink():
                (backup / path).parent.mkdir(parents=True, exist_ok=True)
                os.replace(path, backup / path)
            done.append(path)
            if source.exists() or source.is_symlink():
                path.parent.mkdir(parents=True, exist_ok=True)
                os.replace(source, path)
    except BaseException:
        for path in reversed(done):
            if path.exists() or path.is_symlink():
                os.replace(path, stage / path)
            if (backup / path).exists() or (backup / path).is_symlink():
                os.replace(backup / path, path)
        raise
    print(f"Member update complete. Originals saved in {backup}/", file=sys.stderr)


def migrate(rows, work, dry, strict):
    for path in [BASE, *FILES]:
        safe(path)
    manifest, lock = yaml(MANIFEST), yaml(LOCK)
    roster = json.load(sys.stdin)
    entries = {n: row for row in roster["eidolons"] for n in [row["name"], *row.get("aliases", [])]}
    rename, repos, versions, logical = {}, {}, {}, {}
    for line in rows.splitlines():
        old, new, version = line.split("\t")
        entry = entries[old]
        check(entries[new] == entry, "inconsistent member alias")
        check(logical.setdefault(entry["name"], (new, version)) == (new, version),
              f"conflicting releases for {new}")
        versions[new] = version
        release = entry["versions"].get("releases", {}).get(version, {})
        repos[new] = release.get("provenance", {}).get("source_repo", entry["source"]["repo"])
        for name in [entry["name"], *entry.get("aliases", [])]:
            if name != new and name != "scribe":
                rename[name] = new
    edits = migrate_manifest(manifest, rename, repos)
    selected = {rename.get(n, n): v for n, v in (line.split("\t") for line in work.splitlines())}
    names = set(selected) or {rename.get(m["name"], m["name"]) for m in manifest["members"]}
    locked = {}
    for row in lock.get("members") or []:
        new = rename.get(row["name"], row["name"])
        check(new not in locked or row == locked[new], f"conflicting lock rows for {new}")
        locked[new] = row
    retired, paths, legacy = set(), set(), {}
    for name in names:
        check(re.fullmatch("[a-z][a-z0-9-]*", name), f"invalid member name {name}")
        row = locked.get(name, {})
        old = row.get("name", name)
        package = BASE / old
        check(Path(row.get("target", package)) == package, f"custom target for {old} requires review")
        safe(package)
        safe(BASE / name)
        if old != name:
            check(not (BASE / name).exists() and not list(adapter_paths(name)),
                  f"destination for {name} is already occupied")
        for alias, member in rename.items():
            if name == member and old != alias:
                safe(BASE / alias)
                check(not (BASE / alias).exists(), f"duplicate installation for {name}")
        if package.exists():
            meta = verify_package(Path("."), old, row)
            owned = owned_adapters(old, meta, rename)
            paths.update(owned | {package})
            if old != name:
                retired.update(owned)
                if "files_written" in meta:
                    legacy[old] = meta
        else:
            check(not list(adapter_paths(old)), f"unmanaged adapters for {old}")
    if dry == "true":
        print("[dry-run] Would stage and verify renamed packages. Project unchanged.", file=sys.stderr)
        return

    with tempfile.TemporaryDirectory(prefix=".eidolons-stage-", dir=".") as tmp:
        stage = Path(os.path.relpath(tmp))
        for path in FILES:
            if path.exists():
                (stage / path).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(path, stage / path)
        modify(stage / MANIFEST, edits)
        retire_legacy_sections(stage, legacy)
        update_wiring(stage, rename, retired)
        gates = json.loads((stage / OPEN).read_text()).get("agent", {}) if OPEN.exists() else {}
        for name in names:
            # Preserve an unchanged peer's original installed_at when sync
            # regenerates that receipt alongside a renamed member.
            receipt = BASE / name / "install.receipt.json"
            if receipt.is_file():
                (stage / receipt).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(receipt, stage / receipt)
        env = dict(os.environ, EIDOLONS_SKIP_REFRESH="1",
                   _EIDOLONS_STAGED_MEMBERS=json.dumps(selected) if selected else "all")
        env.pop("CONSUMER_JSON", None)
        cmd = ["bash", Path(__file__).resolve().with_name("sync.sh"), "--non-interactive", "--no-heal"]
        if strict:
            cmd.append("--strict-hosts" if strict == "true" else "--no-strict-hosts")
        subprocess.run(cmd, env=env, cwd=stage, check=True)

        staged = {row["name"]: row for row in yaml(stage / LOCK)["members"]}
        check(staged.keys() == names, "staged lock does not match selected members")
        for name, row in staged.items():
            check(row["version"] == versions.get(name, row["version"]), f"unexpected release for {name}")
            meta = verify_package(stage, name, row)
            paths.add(BASE / name)
            for path in adapter_paths(name, stage):
                safe(path, allow_link=path in paths)
                check(path in paths or not path.exists(), f"unmanaged adapter {path}")
                paths.add(path)
            for adapter in meta.get("adapters", []):
                path = Path(adapter["path"])
                if path not in paths and any(
                        path in set(adapter_paths(old, stage)) for old, new in rename.items() if name == new):
                    safe(path)
                    check(not path.exists() and path.name == "SKILL.md", f"occupied alias path {path}")
                    paths.add(path)
                check(path in paths and (stage / path).is_file(), f"missing staged adapter {path}")
        check_permissions(stage, locked, names, gates)
        if selected:
            # Preserve unselected rows and project-specific lock metadata.
            locked.update(staged)
            merged = json.dumps(list(locked.values()))
            subprocess.run(["yq", "eval", "-i", ".members = (strenv(ROWS) | from_json)", stage / LOCK],
                           env=dict(os.environ, ROWS=merged), check=True)
        cortex = Path("EIDOLONS.md")
        if cortex.exists() and digest(cortex) != digest(stage / cortex):
            check(cortex.read_text().startswith("<!-- eidolon:cortex start -->"),
                  "unmanaged EIDOLONS.md")
        paths.update(p for p in FILES if (stage / p).exists())
        for directory in (BASE / "cortex", BASE / "methodologies/cortex"):
            for item in (stage / directory).glob("*"):
                relative = item.relative_to(stage)
                safe(relative, allow_link=relative == BASE / "cortex/EIDOLONS.md" and
                     relative.is_symlink() and os.readlink(relative) == "../../EIDOLONS.md")
                paths.add(relative)
        commit(stage, paths)


if __name__ == "__main__":
    try:
        project = os.open(".", os.O_RDONLY)
        fcntl.flock(project, fcntl.LOCK_EX | fcntl.LOCK_NB)
        migrate(*sys.argv[1:])
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError) as error:
        sys.exit(f"Member rename aborted: {error}")
