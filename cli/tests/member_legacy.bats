#!/usr/bin/env bats
load helpers

# EIIS 1.x releases used eidolon, files_written and per-file SHA-256.
# ATLAS, FORGE and VIGIL recorded paths from the project root. IDG
# recorded package files relative to its (absolute) install target.
seed_legacy_scout() {
  setup_fake_git_for_upgrade
  local roster="$EIDOLONS_NEXUS/roster"
  cp "$EIDOLONS_ROOT/roster/"{host-capabilities.json,routing.yaml,model-profiles.yaml} "$roster/"
  yq -i '(.eidolons[] | select(.name == "atlas" or .name == "locke")) |=
    (.name = "locke" | .display_name = "Locke" | .aliases = ["atlas"] |
     .source.repo = "Rynaro/Locke" | .versions.latest = "1.15.0" |
     .versions.pins.stable = "1.15.0")' "$roster/index.yaml"
  seed_manifest
  seed_lock_with_versions atlas=1.13.0
  mkdir -p .eidolons/atlas .claude/agents .cursor/rules .github/instructions
  printf 'Scout\n' > .eidolons/atlas/agent.md
  printf '%s\n' '---' 'name: atlas' '---' > .claude/agents/atlas.md
  printf 'Locate evidence\n' > .cursor/rules/atlas-locate.mdc
  printf 'Locate evidence\n' > .github/instructions/atlas-locate.instructions.md
  printf '%s\n' 'User instructions' '<!-- eidolon:atlas start -->' 'Scout' '<!-- eidolon:atlas end -->' > AGENTS.md
  python3 -B - <<'PY'
import hashlib, json
from pathlib import Path
paths = [".eidolons/atlas/agent.md", ".claude/agents/atlas.md", ".cursor/rules/atlas-locate.mdc",
         ".github/instructions/atlas-locate.instructions.md", "AGENTS.md"]
files = [{"path": "./" + path, "sha256": hashlib.sha256(Path(path).read_bytes()).hexdigest()}
         for path in paths]
Path(".eidolons/atlas/install.manifest.json").write_text(json.dumps({
    "eidolon": "atlas", "target": "./.eidolons/atlas", "version": "1.13.0", "files_written": files
}))
PY
  local sha
  sha="$(shasum -a 256 .eidolons/atlas/install.manifest.json | awk '{print $1}')"
  SHA="$sha" yq -i '.members[0].manifest_sha256=strenv(SHA)' eidolons.lock
}

@test "rename: migrate a recorded EIIS 1.x package and preserve nearby user instructions" {
  seed_legacy_scout
  printf 'Personal note\n' >> AGENTS.md
  printf 'Private\n' > .cursor/rules/atlas-personal.mdc
  run eidolons sync --non-interactive
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(yq '.members[0].name' eidolons.lock)" = locke ]
  [ ! -e .eidolons/atlas ]
  [ ! -e .claude/agents/atlas.md ]
  [ ! -e .cursor/rules/atlas-locate.mdc ]
  [ ! -e .github/instructions/atlas-locate.instructions.md ]
  [ -f .claude/agents/locke.md ]
  [ "$(cat .cursor/rules/atlas-personal.mdc)" = Private ]
  grep -Fxq 'User instructions' AGENTS.md
  grep -Fxq 'Personal note' AGENTS.md
  ! grep -Fq '<!-- eidolon:atlas start -->' AGENTS.md
}

@test "rename: reject edited legacy content, conflicting identities and receipt drift before fetching" {
  seed_legacy_scout
  local path
  for path in .eidolons/atlas/agent.md .claude/agents/atlas.md .cursor/rules/atlas-locate.mdc .eidolons/atlas/install.manifest.json; do
    cp "$path" original
    printf ' \n' >> "$path"
    run eidolons sync --non-interactive
    [ "$status" -ne 0 ]
    [[ "$output" == *"Member rename aborted"* ]]
    mv original "$path"
  done
  yq -i 'del(.members[0].manifest_sha256)' eidolons.lock
  jq '.name="locke"' .eidolons/atlas/install.manifest.json > edited
  mv edited .eidolons/atlas/install.manifest.json
  run eidolons sync --non-interactive
  [ "$status" -ne 0 ]
  [[ "$output" == *"legacy manifest mismatch"* ]]
  [ ! -e "$FAKE_CLONE_LOG" ]
  [ ! -e .eidolons/locke ]
}

@test "rename: IDG 1.10 accepts package-relative files and only byte-exact unlisted host copies" {
  PYTHONPATH="$EIDOLONS_ROOT/cli/src" python3 -B - <<'PY'
import hashlib, json
from pathlib import Path
from member_migration import owned_adapters, verify_package
root = Path(".eidolons/idg")
source = root / "skills/composition.md"
source.parent.mkdir(parents=True)
source.write_text("---\nname: idg-composition\ndescription: Draft\n---\nEvidence\n")
adapter = Path(".cursor/rules/idg-composition.mdc")
adapter.parent.mkdir(parents=True)
adapter.write_text('---\ndescription: "Draft"\nalwaysApply: false\n---\nEvidence\n')
manifest = root / "install.manifest.json"
manifest.write_text(json.dumps({
    "eidolon": "idg", "version": "1.10.0", "target": str(root.resolve()), "hosts_wired": ["cursor"],
    "files_written": [{"path": "skills/composition.md",
                       "sha256": hashlib.sha256(source.read_bytes()).hexdigest()}]
}))
data = verify_package(Path("."), "idg", {"version": "1.10.0"})
assert owned_adapters("idg", data, {}) == {adapter}
adapter.write_text("Personal instructions\n")
try:
    owned_adapters("idg", data, {})
except ValueError as error:
    assert "local edits" in str(error)
else:
    raise AssertionError("modified host copy would be discarded")
PY
}

@test "rename: a frozen catalogue resolves the new spelling through the same aliases as sync" {
  setup_fake_git_for_upgrade
  local roster="$EIDOLONS_NEXUS/roster"
  cp "$EIDOLONS_ROOT/roster/"{host-capabilities.json,routing.yaml,model-profiles.yaml} "$roster/"
  yq -i '(.eidolons[] | select(.name == "atlas" or .name == "locke")) |=
    (del(.aliases) | .name = "atlas" | .source.repo = "Rynaro/ATLAS" |
     .versions.latest = "1.1.0" | .versions.pins.stable = "1.1.0")' "$roster/index.yaml"
  cp "$roster/index.yaml" frozen.yaml
  seed_manifest_with locke=^1.0.0
  run eidolons sync --non-interactive
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(yq '.members[0].name' eidolons.lock)" = atlas ]
  [ "$(yq '.members[0].version' eidolons.lock)" = 1.1.0 ]
  [ "$(yq '.members[0].source' eidolons.yaml)" = github:Rynaro/ATLAS ]
  [ -f .eidolons/atlas/install.manifest.json ]
  [ ! -e .eidolons/locke ]
  cmp frozen.yaml "$roster/index.yaml"
}

@test "rename: a legacy tool or model difference leaves the project intact" {
  seed_legacy_scout
  local rule
  for rule in 'tools: [Read, Glob]' 'model: legacy-user-model'; do
    RULE="$rule" python3 - <<'PY'
from pathlib import Path
import hashlib, json, os
file = Path(".claude/agents/atlas.md")
file.write_text("---\nname: atlas\n" + os.environ["RULE"] + "\n---\n")
manifest = Path(".eidolons/atlas/install.manifest.json")
data = json.loads(manifest.read_text())
for row in data["files_written"]:
    if Path(row["path"]) == file:
        row["sha256"] = hashlib.sha256(file.read_bytes()).hexdigest()
manifest.write_text(json.dumps(data))
PY
    SHA="$(shasum -a 256 .eidolons/atlas/install.manifest.json | awk '{print $1}')" \
      yq -i '.members[0].manifest_sha256=strenv(SHA)' eidolons.lock
    cp eidolons.lock original.lock
    run eidolons upgrade --project --yes
    [ "$status" -ne 0 ]
    [[ "$output" == *"changed ${rule%%:*} for locke"* ]] || { echo "$output"; false; }
    cmp eidolons.lock original.lock
    grep -Fxq "$rule" .claude/agents/atlas.md
    [ ! -e .eidolons/locke ]
  done
}
