#!/usr/bin/env bats
#
# cli/tests/mcp_uninstall.bats — coverage for 'eidolons mcp uninstall' (F2.4 stories S12-S14).
#
# Bash 3.2 compatible; no associative arrays, no ${var,,}, no readarray.

load helpers

FAKE_JUNCTION_VERSION="0.2.0"

# Seed a minimal junction lockfile entry.
seed_junction_lock_for_uninstall() {
  local ver="${1:-$FAKE_JUNCTION_VERSION}"
  local cache_dir="$EIDOLONS_HOME/cache/junction@${ver}"
  mkdir -p "$cache_dir"
  cat > "$cache_dir/junction" <<'JSTUB'
#!/usr/bin/env bash
echo "stub"
JSTUB
  chmod +x "$cache_dir/junction"

  cat > eidolons.mcp.lock <<EOF
# eidolons.mcp.lock
generated_at: "2026-05-19T00:00:00Z"
eidolons_cli_version: "1.3.0"
catalogue_version: "1.0"
mcps:
  - name: junction
    kind: binary
    version: "${ver}"
    source:
      repo: "Rynaro/Junction"
    integrity:
      algo: none
      value: ""
    target: "${cache_dir}/junction"
    hosts_wired: []
    installed_at: "2026-05-19T00:00:00Z"
EOF
}

@test "mcp uninstall: help exits 0" {
  run eidolons mcp uninstall --help
  [ "$status" -eq 0 ]
}

@test "mcp uninstall: no args exits 2" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  run eidolons mcp uninstall
  [ "$status" -eq 2 ]
}

@test "mcp uninstall: unknown MCP exits 1" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  run eidolons mcp uninstall no-such-mcp
  [ "$status" -eq 1 ]
}

@test "mcp uninstall S12: removes lockfile entry after uninstall" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  seed_junction_lock_for_uninstall
  run bash "$EIDOLONS_ROOT/cli/src/mcp_uninstall.sh" "junction"
  [ "$status" -eq 0 ]
  # Entry should be gone from lockfile (or lockfile removed if empty).
  if [ -f "eidolons.mcp.lock" ]; then
    result="$(grep -c 'junction' eidolons.mcp.lock || true)"
    [ "$result" -eq 0 ]
  fi
}

@test "mcp uninstall S14: idempotent — second uninstall is no-op" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  seed_junction_lock_for_uninstall
  run bash "$EIDOLONS_ROOT/cli/src/mcp_uninstall.sh" "junction"
  [ "$status" -eq 0 ]
  # Second uninstall — should not error even when entry is already gone.
  run bash "$EIDOLONS_ROOT/cli/src/mcp_uninstall.sh" "junction"
  [ "$status" -eq 0 ]
}

@test "mcp uninstall --project-root leaves other projects' shared binaries usable" {
  seed_junction_lock_for_uninstall 0.4.0
  local bin="$EIDOLONS_HOME/cache/junction@0.4.0/junction"
  jq -n --arg c "$bin" '{mcpServers:{junction:{command:$c,args:["mcp","serve"]}}}' > .mcp.json
  mkdir target
  cp .mcp.json eidolons.mcp.lock target/
  cp eidolons.mcp.lock before.lock
  run eidolons mcp uninstall junction --project-root target
  [ "$status" -eq 0 ]
  [ ! -f target/eidolons.mcp.lock ]
  jq -e '.mcpServers | has("junction") | not' target/.mcp.json
  cmp before.lock eidolons.mcp.lock
  [ -x "$bin" ]
  run eidolons mcp verify junction --json
  [ "$status" -eq 0 ]
}

@test "mcp uninstall: lockfile stays valid YAML after uninstall" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  seed_junction_lock_for_uninstall
  run bash "$EIDOLONS_ROOT/cli/src/mcp_uninstall.sh" "junction"
  [ "$status" -eq 0 ]
  if [ -f "eidolons.mcp.lock" ]; then
    run bash -c ". '$EIDOLONS_ROOT/cli/src/lib.sh' && yaml_to_json eidolons.mcp.lock | jq empty"
    [ "$status" -eq 0 ]
  fi
}

# Regression: 'mcp uninstall junction' must NOT delete harness hook shims that
# share the .eidolons/harness/ parent dir. Previously it did `rm -rf
# .eidolons/harness`, orphaning the .claude/settings.json hook entries and firing
# "/bin/sh: .../claude-code-UserPromptSubmit.sh: not found" on every prompt.
@test "mcp uninstall: preserves harness hook shims; removes only the Junction marker" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  seed_junction_lock_for_uninstall

  # Simulate the post-'eidolons harness install' layout: hook shims + memory
  # cache live alongside the Junction marker under .eidolons/harness/.
  mkdir -p .eidolons/harness/hooks .eidolons/harness/cache
  printf '#!/usr/bin/env bash\nexit 0\n' > .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
  printf '#!/usr/bin/env bash\nexit 0\n' > .eidolons/harness/hooks/claude-code-SessionStart.sh
  chmod +x .eidolons/harness/hooks/*.sh
  echo '{"preflight":true}' > .eidolons/harness/cache/preflight.json
  echo '{"name":"junction","version":"'"$FAKE_JUNCTION_VERSION"'"}' > .eidolons/harness/manifest.json

  run bash "$EIDOLONS_ROOT/cli/src/mcp_uninstall.sh" "junction"
  [ "$status" -eq 0 ]

  # Hook shims and memory cache survive.
  [ -x ".eidolons/harness/hooks/claude-code-UserPromptSubmit.sh" ]
  [ -x ".eidolons/harness/hooks/claude-code-SessionStart.sh" ]
  [ -f ".eidolons/harness/cache/preflight.json" ]
  # Only the Junction marker is removed.
  [ ! -f ".eidolons/harness/manifest.json" ]
}

# Symmetric case: with NO harness shims present, the marker dir is fully reclaimed.
@test "mcp uninstall: reclaims an otherwise-empty .eidolons/harness dir" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  seed_junction_lock_for_uninstall

  mkdir -p .eidolons/harness
  echo '{"name":"junction"}' > .eidolons/harness/manifest.json

  run bash "$EIDOLONS_ROOT/cli/src/mcp_uninstall.sh" "junction"
  [ "$status" -eq 0 ]
  [ ! -d ".eidolons/harness" ]
}

@test "mcp uninstall preserves other Codex tables, including custom env and comments" {
  seed_junction_lock_for_uninstall
  mkdir -p .codex
  cat > .codex/config.toml <<'TOML'
model = "mine"
# eidolon:mcp start
[mcp_servers."junction"]
command = "junction"
[mcp_servers.junction.env]
TOKEN = "removed-value"
# Other server
[mcp_servers.crystalium]
command = "my-custom-agent"
env = { KEY = "preserved-value" }
startup_timeout_sec = 77
# eidolon:mcp end
[mcp_servers.personal]
command = "mine"
TOML
  sed '/^\[mcp_servers\."junction"\]/,/^TOKEN = /d' .codex/config.toml > expected.toml
  run eidolons mcp uninstall junction
  [ "$status" -eq 0 ]
  [[ "$output" != *removed-value* && "$output" != *preserved-value* ]]
  cmp expected.toml .codex/config.toml
}

@test "mcp uninstall leaves a same-name user-owned Codex server untouched" {
  seed_junction_lock_for_uninstall
  mkdir -p .codex
  cat > .codex/config.toml <<'TOML'
[mcp_servers.junction]
command = "my-own-command"
# eidolon:mcp start
[mcp_servers.other]
command = "mine"
# eidolon:mcp end
TOML
  cp .codex/config.toml before.toml
  run eidolons mcp uninstall junction
  [ "$status" -eq 0 ]
  cmp before.toml .codex/config.toml
}

@test "mcp uninstall refuses ambiguous Codex markers before removing lock or cache" {
  seed_junction_lock_for_uninstall
  mkdir -p .codex
  printf '# eidolon:mcp start\n[mcp_servers.junction]\ncommand = "sensitive"\n' > .codex/config.toml
  cp .codex/config.toml before.toml
  cp eidolons.mcp.lock before.lock
  run eidolons mcp uninstall junction
  [ "$status" -ne 0 ]
  [[ "$output" != *sensitive* ]]
  cmp before.toml .codex/config.toml
  cmp before.lock eidolons.mcp.lock
  [ -x "$EIDOLONS_HOME/cache/junction@$FAKE_JUNCTION_VERSION/junction" ]
}

@test "mcp uninstall removes the locked Junction projection and preserves manual same-name projections" {
  seed_junction_lock_for_uninstall
  yq -i '.mcps[0].hosts_wired = [".cursor/mcp.json"]' eidolons.mcp.lock
  local command="$EIDOLONS_HOME/cache/junction@$FAKE_JUNCTION_VERSION/junction"
  mkdir -p .cursor
  jq -n --arg c "$command" '{mcpServers:{junction:{command:$c,args:["mcp","serve"]},personal:{command:"keep"}}}' > .mcp.json
  jq -n --arg c "$command" '{mcpServers:{junction:{command:$c,args:["other","operation"]}}}' > .cursor/mcp.json
  jq -n --arg c "$command" '{mcp:{junction:{type:"local",command:[$c,"mcp","serve"]}}}' > opencode.json
  cp .cursor/mcp.json cursor.before.json
  cp opencode.json opencode.before.json

  run eidolons mcp uninstall junction
  [ "$status" -eq 0 ]
  jq -e '.mcpServers == {personal:{command:"keep"}}' .mcp.json
  cmp cursor.before.json .cursor/mcp.json
  cmp opencode.before.json opencode.json
  [ ! -e eidolons.mcp.lock ]
}

@test "mcp uninstall removes the receipted OCI image and preserves an unrelated image and unreceipted entry" {
  local image="ghcr.io/rynaro/tonberry" digest
  digest="$(yq -r '.mcps[] | select(.name == "tonberry") | .versions.releases."0.5.2".digest' "$EIDOLONS_NEXUS/roster/mcps.yaml")"
  cat > eidolons.mcp.lock <<EOF
mcps:
  - name: tonberry
    kind: oci-image
    version: "0.5.2"
    source: {image: "$image"}
    integrity: {algo: oci-digest, value: "$digest"}
    target: ".mcp.json"
    hosts_wired: [".mcp.json", "opencode.json"]
    installed_at: "2026-07-08T00:35:53Z"
EOF
  mkdir -p .cursor
  printf '%s\n' '{"mcpServers":{"tonberry":{"command":"docker","args":["run","example.com/manual/image:1"]}}}' > .mcp.json
  jq -n --arg ref "$image@$digest" '{mcpServers:{tonberry:{command:"docker",args:["run",$ref,"serve"]}}}' > .cursor/mcp.json
  jq -n --arg ref "$image@$digest" '{mcp:{tonberry:{type:"local",command:["/previous/cli/src/mcp_launch.sh","tonberry","--keepalive","server","--","run",$ref,"serve"]},personal:{type:"local",command:["keep"]}}}' > opencode.json
  cp .mcp.json primary.before.json
  cp .cursor/mcp.json cursor.before.json

  run eidolons mcp uninstall tonberry
  [ "$status" -eq 0 ]
  cmp primary.before.json .mcp.json
  cmp cursor.before.json .cursor/mcp.json
  jq -e '.mcp == {personal:{type:"local",command:["keep"]}}' opencode.json
  [ ! -e eidolons.mcp.lock ]
}
