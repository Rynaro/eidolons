#!/usr/bin/env bats
load helpers

# Synthetic cutover. The checked-in catalogue can still have the old
# production names; no release tag or checksum needs to be moved for tests.
cutover() {
  setup_fake_git_for_upgrade
  local roster="$EIDOLONS_NEXUS/roster"
  cp "$EIDOLONS_ROOT/roster/"{host-capabilities.json,routing.yaml,model-profiles.yaml} "$roster/"
  yq -i '(.eidolons[] | select(.name == "atlas" or .name == "locke")) |=
    (.name = "locke" | .display_name = "Locke" | .aliases = ["atlas"] |
     .source.repo = "Rynaro/Locke" | .versions.latest = "1.1.0" |
     .versions.pins.stable = "1.1.0")' "$roster/index.yaml"
  yq -e '.eidolons.locke.suggested_tier == "standard"' "$roster/routing.yaml" >/dev/null
  seed_manifest
  seed_lock
  seed_agent_install_manifest atlas
  yq -i '.members[0].target="./.eidolons/atlas" |
    .models.members.atlas.model="project-model" |
    .models.hosts.claude-code.members.atlas.model="host-model" |
    .mcp_wiring.exclude.atlas-aci=["atlas"] |
    .composition.pipeline=["atlas", "ramza"]' eidolons.yaml
  yq -i '.harness.version="1.2.0" | .context.version="2.0.0"' eidolons.lock
  printf 'personal note\n' > CLAUDE.md
}

@test "rename: dry run and failed fetch leave both inputs and package intact" {
  cutover
  cp eidolons.yaml before.yaml
  cp eidolons.lock before.lock
  run eidolons sync --dry-run
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [[ "$output" == *"atlas → locke"* ]]
  [ ! -e "$FAKE_CLONE_LOG" ]
  cmp before.yaml eidolons.yaml
  cmp before.lock eidolons.lock
  export FAKE_CLONE_RESULT=fail
  run eidolons sync --non-interactive
  [ "$status" -ne 0 ]
  cmp before.yaml eidolons.yaml
  cmp before.lock eidolons.lock
  [ -f .eidolons/atlas/install.manifest.json ]
  [ ! -d .eidolons/locke ]
}

seed_legacy_tables() {
  cp "$EIDOLONS_ROOT/EIDOLONS.md" "$EIDOLONS_NEXUS/"
  mkdir -p "$EIDOLONS_NEXUS/methodology"
  cp -R "$EIDOLONS_ROOT/methodology/cortex" "$EIDOLONS_NEXUS/methodology/"
  cp -R "$EIDOLONS_NEXUS/methodology" methodology
  cp -R methodology/cortex .eidolons/cortex
}

@test "rename: sync keeps model policy, wiring exclusions, context and recoverable originals" {
  cutover
  seed_legacy_tables
  cp eidolons.yaml before.yaml
  cp eidolons.lock before.lock
  run eidolons sync --non-interactive
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(yq '.members[0].name' eidolons.yaml)" = locke ]
  [ "$(yq '.members[0].source' eidolons.yaml)" = github:Rynaro/Locke ]
  [ "$(yq '.members[0].target' eidolons.yaml)" = ./.eidolons/locke ]
  [ "$(yq '.composition.pipeline[0]' eidolons.yaml)" = locke ]
  [ "$(yq '.mcp_wiring.exclude.atlas-aci[0]' eidolons.yaml)" = locke ]
  [ "$(yq '.models.members.locke.model' eidolons.yaml)" = project-model ]
  [ "$(yq '.models.hosts.claude-code.members.locke.model' eidolons.yaml)" = host-model ]
  [ "$(yq '.members[0].name' eidolons.lock)" = locke ]
  [ "$(yq '.harness.version' eidolons.lock)" = 1.2.0 ]
  [ "$(yq '.context.version' eidolons.lock)" = 2.0.0 ]
  grep -q 'personal note' CLAUDE.md
  grep -q 'host-model' .claude/agents/locke.md
  cmp before.yaml .eidolons/rename-*/eidolons.yaml
  cmp before.lock .eidolons/rename-*/eidolons.lock
  [ ! -e .eidolons/atlas ]
  [ -f .eidolons/locke/install.manifest.json ]
  [ -f .eidolons/methodologies/cortex/agent-naming.md ]
  [ ! -e methodology ]
  [ ! -e .eidolons/cortex/agent-naming.md ]
  run eidolons sync --non-interactive
  [ "$status" -eq 0 ]
  [[ "$output" != *"Member rename"* ]]
}

@test "rename: selected upgrade by new slug preserves unselected member" {
  cutover
  seed_legacy_tables
  yq -i '.members += [{"name":"vivi","version":"^1.0.0"}]' eidolons.yaml
  yq -i '.members += [{"name":"vivi","version":"1.0.0","commit":"pinned"}]' eidolons.lock
  mkdir -p .eidolons/vivi .claude/agents
  echo 'Load .eidolons/cortex/agent-naming.md' > .claude/agents/vivi.md
  echo personal > .eidolons/vivi/data
  run eidolons upgrade locke --project --yes --non-interactive
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(yq '.members[0].name' eidolons.lock)" = locke ]
  [ "$(yq '.members[1].commit' eidolons.lock)" = pinned ]
  [ "$(cat .eidolons/vivi/data)" = personal ]
  [ ! -e methodology ]
  [ ! -e .eidolons/cortex/trance-matrix.md ]
  [ -L .eidolons/cortex/agent-naming.md ]
  [ .eidolons/cortex/agent-naming.md -ef .eidolons/methodologies/cortex/agent-naming.md ]
  ! grep -q vivi "$FAKE_INSTALL_LOG"
}

@test "rename: refuse conflicting policies, occupied destinations and custom targets before install" {
  cutover
  yq -i '.models.members.locke.model="conflict"' eidolons.yaml
  run eidolons sync --non-interactive
  [ "$status" -ne 0 ]
  yq -i 'del(.models.members.locke)' eidolons.yaml
  mkdir -p .claude/agents
  echo private > .claude/agents/locke.md
  run eidolons sync --non-interactive
  [ "$status" -ne 0 ]
  [ "$(cat .claude/agents/locke.md)" = private ]
  mv .claude/agents/locke.md saved
  yq -i '.members[0].target="custom"' eidolons.yaml
  run eidolons sync --non-interactive
  [ "$status" -ne 0 ]
  [ ! -e "$FAKE_INSTALL_LOG" ]
  [ -f .eidolons/atlas/install.manifest.json ]
}

seed_v3() {
  local name="$1" version="$2" cache="$EIDOLONS_HOME/cache/$1@$2"
  mkdir -p "$cache/.git"
  echo "v$version" > "$cache/.git/_fake_tag"
  cat > "$cache/install.sh" <<'STUB'
#!/usr/bin/env bash
# --no-shared-dispatch
set -eu
python3 - "$2" "$(basename "$(dirname "$0")")" <<'PY'
import hashlib, json, sys
from pathlib import Path
root = Path(sys.argv[1])
name, version = sys.argv[2].split("@")
(root / "skills/map").mkdir(parents=True, exist_ok=True)
(root / "PERSONA.md").write_text("persona\n")
(root / "SPEC.md").write_text("methodology\n")
(root / "skills/map/SKILL.md").write_text(f"---\nname: {name}-map\ndescription: map\n---\n")
(root / "manifest.json").write_text(json.dumps({
    "name":name, "version":version, "eiis_version":"3.0.0", "methodology":"ATLAS",
    "skills":{"map":{"entrypoint":"skills/map/SKILL.md"}}
}))
sha = lambda f: hashlib.sha256(f.read_bytes()).hexdigest()
listing = "".join(f"{sha(f)}  {f.relative_to(root)}\n" for f in sorted(root.rglob("*"), key=str)
                  if f.is_file() and f.name != "install.receipt.json")
(root / "install.receipt.json").write_text(json.dumps({
    "package":{"name":name,"version":version,"manifest_sha256":sha(root / "manifest.json")},
    "tree_sha256":hashlib.sha256(listing.encode()).hexdigest(), "target":str(root), "adapters":[]
}))
PY
STUB
  chmod +x "$cache/install.sh"
}

@test "rename: a pinned v3 release retains its own package and tools across all five hosts, then upgrades once" {
  cutover
  mv .eidolons/atlas before-v3
  seed_v3 atlas 1.0.0
  seed_v3 locke 1.1.0
  yq -i '(.eidolons[] | select(.name == "locke")).versions.releases =
    {"1.0.0":{"provenance":{"source_repo":"Rynaro/ATLAS"}},
     "1.1.0":{"provenance":{"source_repo":"Rynaro/Locke"}}}' "$EIDOLONS_NEXUS/roster/index.yaml"
  yq -i '.hosts.wire=["claude-code","cursor","codex","copilot","opencode"] |
    .hosts.shared_dispatch=true | .members[0].version="=1.0.0"' eidolons.yaml
  run eidolons sync --non-interactive
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(jq -r .package.name .eidolons/atlas/install.receipt.json)" = atlas ]
  [[ "$(yq '.members[0].resolved' eidolons.lock)" == github:Rynaro/ATLAS@* ]]
  grep -q '^readonly: true' .cursor/agents/atlas.md
  grep -q '^tools: \[Read, Glob, Grep\]' .claude/agents/atlas.md
  jq -e '.agent.atlas.permission.task.ramza == "allow"' opencode.json
  run eidolons model use locke@legacy-pin --host claude-code
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(yq '.models.hosts.claude-code.members.atlas.model' eidolons.yaml)" = legacy-pin ]
  yq -i '.members[0].version="^1.0.0"' eidolons.yaml
  export EIDOLONS_NO_SYMLINKS=1
  run eidolons upgrade atlas --project --yes --non-interactive
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ ! -e .eidolons/atlas ]
  [ ! -e .claude/agents/atlas.md ]
  [ "$(jq -r .package.name .eidolons/locke/install.receipt.json)" = locke ]
  grep -q '^readonly: true' .cursor/agents/locke.md
  grep -q '^tools: \[Read, Glob, Grep\]' .claude/agents/locke.md
  grep -q 'legacy-pin' .claude/agents/locke.md
  jq -e '.agent.locke.permission.task.ramza == "allow" and .agent.atlas == null' opencode.json
  for path in .codex/agents/locke.toml .github/agents/locke.agent.md .opencode/agents/locke.md \
              .claude/skills/locke-map/SKILL.md .cursor/skills/locke-map/SKILL.md; do
    grep -q '.eidolons/locke/' "$path"
  done
  grep -q '.eidolons/locke/' .claude/skills/atlas-map/SKILL.md
  grep -q '.eidolons/locke/' .cursor/skills/atlas-map/SKILL.md
  run eidolons remove atlas --non-interactive
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ ! -d .eidolons/locke ]
  [ ! -e .claude/skills/atlas-map/SKILL.md ]
  [ ! -e .cursor/skills/atlas-map/SKILL.md ]
  [ ! -e .claude/agents/locke.md ]
}

@test "rename: a historical and current grant resolve to one pinned adapter and either exclusion wins" {
  cutover
  . "$EIDOLONS_ROOT/cli/src/lib.sh"
  . "$EIDOLONS_ROOT/cli/src/lib_mcp_wiring.sh"
  mcp_catalogue_get() {
    echo '{"grants_to_eidolons":["atlas","locke"],"exposes_tools":{"glob":"mcp__atlas_aci__*"}}'
  }
  mkdir -p .claude/agents
  touch .claude/agents/atlas.md .claude/agents/locke.md
  [ -z "$(mcp_wiring_grant_targets atlas-aci)" ]
  yq -i '.mcp_wiring.exclude.atlas-aci=["locke"]' eidolons.yaml
  [ -z "$(mcp_wiring_grant_targets atlas-aci)" ]
  yq -i 'del(.mcp_wiring.exclude)' eidolons.yaml
  [ "$(mcp_wiring_grant_targets atlas-aci)" = $'claude-code\t.claude/agents/atlas.md' ]
}

@test "rename: conflicting mixed declarations abort before a fetch" {
  cutover
  yq -i '.members += [{"name":"locke","version":"=1.1.0"}]' eidolons.yaml
  cp eidolons.yaml before.yaml
  run eidolons sync --non-interactive
  [ "$status" -ne 0 ]
  [[ "$output" == *"Conflicting version constraints"* ]]
  cmp before.yaml eidolons.yaml
  [ ! -f "$FAKE_CLONE_LOG" ]
}

@test "rename: a Codex model or effort change aborts before replacing a pinned package" {
  cutover
  mv .eidolons/atlas before-v3
  seed_v3 atlas 1.0.0
  seed_v3 locke 1.1.0
  yq -i '(.eidolons[] | select(.name == "locke")).versions.releases =
    {"1.0.0":{"provenance":{"source_repo":"Rynaro/ATLAS"}},
     "1.1.0":{"provenance":{"source_repo":"Rynaro/Locke"}}}' "$EIDOLONS_NEXUS/roster/index.yaml"
  yq -i '.hosts.wire=["codex"] | .members[0].version="=1.0.0" |
    .models.hosts.codex.members.atlas.reasoning_effort="high"' eidolons.yaml
  run eidolons sync --non-interactive
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  yq -i '.members[0].version="^1.0.0"' eidolons.yaml
  cp eidolons.lock before.lock
  cp .codex/agents/atlas.toml original.toml
  local key
  for key in model model_reasoning_effort; do
    sed "s/^${key} = .*/${key} = \"local-override\"/" original.toml > .codex/agents/atlas.toml
    run eidolons upgrade locke --project --non-interactive --yes
    [ "$status" -ne 0 ]
    [[ "$output" == *"changed Codex $key for locke"* ]] || { echo "$output"; false; }
    grep -q local-override .codex/agents/atlas.toml
    cmp before.lock eidolons.lock
    [ ! -e .eidolons/locke ]
  done
  cp original.toml .codex/agents/atlas.toml
  run eidolons upgrade locke --project --non-interactive --yes
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  grep -Fxq 'model = "project-model"' .codex/agents/locke.toml
  grep -Fxq 'model_reasoning_effort = "high"' .codex/agents/locke.toml
}

@test "rename: upgrading a v3 peer keeps every field of the untouched historical pin" {
  cutover
  mv .eidolons/atlas before-v3
  seed_v3 atlas 1.0.0
  seed_v3 vivi 1.0.0
  seed_v3 vivi 1.1.0
  yq -i '(.eidolons[] | select(.name == "locke")).versions.releases =
    {"1.0.0":{"provenance":{"source_repo":"Rynaro/ATLAS"}}} |
    (.eidolons[] | select(.name == "vivi")).versions.latest="1.1.0"' "$EIDOLONS_NEXUS/roster/index.yaml"
  seed_manifest_with atlas==1.0.0 vivi==1.0.0
  run eidolons sync --non-interactive
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  old="$(yq -o=json '.members[0]' eidolons.lock | jq -Sc .)"
  yq -i '.members[1].version="^1.0.0"' eidolons.yaml
  run eidolons upgrade vivi --project --non-interactive --yes
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ "$(yq -o=json '.members[0]' eidolons.lock | jq -Sc .)" = "$old" ]
  [ "$(yq '.members[1].version' eidolons.lock)" = 1.1.0 ]
  [ "$(yq '.members[1].install_receipt_sha256' eidolons.lock)" = "$(shasum -a 256 .eidolons/vivi/install.receipt.json | awk '{print $1}')" ]
  [ -f .eidolons/atlas/install.receipt.json ]
  [ ! -e .eidolons/locke ]
}
