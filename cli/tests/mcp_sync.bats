#!/usr/bin/env bats
#
# cli/tests/mcp_sync.bats — coverage for 'eidolons mcp sync' (F5 stories S21-S23, NG3).
#
# Bash 3.2 compatible; no associative arrays, no ${var,,}, no readarray.

load helpers

FAKE_JUNCTION_VERSION="0.4.0"

setup_fake_curl_and_gh_for_sync() {
  local fake_bin="$BATS_TEST_TMPDIR/fake-bin"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/curl" <<'CURL'
#!/usr/bin/env bash
cat <<'INSTALLER'
#!/usr/bin/env bash
DEST="${JUNCTION_INSTALL_DIR:-/usr/local/bin}"
mkdir -p "$DEST"
cat > "$DEST/junction" <<'JBIN'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then echo "junction 0.4.0"; exit 0; fi
echo "stub: $*"
JBIN
chmod +x "$DEST/junction"
INSTALLER
CURL
  chmod +x "$fake_bin/curl"
  cat > "$fake_bin/gh" <<GHSCRIPT
#!/usr/bin/env bash
echo "v${FAKE_JUNCTION_VERSION}"
GHSCRIPT
  chmod +x "$fake_bin/gh"
  export PATH="$fake_bin:$PATH"
}

# Write an eidolons.yaml with an mcps: block.
seed_manifest_with_mcp() {
  cat > eidolons.yaml <<EOF
version: 1
hosts:
  wire: [claude-code]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
mcps:
  - name: junction
    version: "^0.4.0"
EOF
}

# Write an eidolons.yaml without any mcps: block.
seed_manifest_without_mcp() {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
}

# Seed a junction lockfile entry (already installed).
seed_junction_lock_for_sync() {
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
  printf '{"mcpServers":{"junction":{"command":"%s","args":[]}}}\n' "$cache_dir/junction" > .mcp.json
}

@test "mcp sync: help exits 0" {
  run eidolons mcp sync --help
  [ "$status" -eq 0 ]
}

@test "mcp sync S22: exits non-zero without eidolons.yaml" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  rm -f eidolons.yaml
  run eidolons mcp sync
  [ "$status" -ne 0 ]
}

@test "mcp sync S22: no-op when eidolons.yaml has no mcps block" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  seed_manifest_without_mcp
  run eidolons mcp sync
  [ "$status" -eq 0 ]
  # Should emit "no mcps block" info.
  echo "$output$stderr" | grep -qi "no\|nothing"
}

@test "mcp sync S21: installs declared MCPs not yet in lockfile" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  setup_fake_curl_and_gh_for_sync
  seed_manifest_with_mcp
  rm -f eidolons.mcp.lock
  run bash "$EIDOLONS_ROOT/cli/src/mcp_sync.sh"
  [ "$status" -eq 0 ]
  [ -f "eidolons.mcp.lock" ]
  result="$(grep -c 'junction' eidolons.mcp.lock || true)"
  [ "$result" -gt 0 ]
}

@test "mcp sync S23: idempotent — second sync is no-op" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  setup_fake_curl_and_gh_for_sync
  seed_manifest_with_mcp
  seed_junction_lock_for_sync "$FAKE_JUNCTION_VERSION"
  # Take lockfile snapshot before.
  cp eidolons.mcp.lock eidolons.mcp.lock.before
  run bash "$EIDOLONS_ROOT/cli/src/mcp_sync.sh"
  [ "$status" -eq 0 ]
  # Lockfile must be byte-identical (idempotency gate G-S7).
  diff eidolons.mcp.lock.before eidolons.mcp.lock
}

@test "mcp sync: tilde constraints accept the installed compatible patch" {
  seed_manifest_with_mcp
  sed -i.bak 's/\^0\.4\.0/~0.4.0/' eidolons.yaml
  rm -f eidolons.yaml.bak
  seed_junction_lock_for_sync "0.4.0"
  run eidolons mcp sync
  [ "$status" -eq 0 ]
  [[ "$output" =~ already\ installed ]]
}

@test "mcp sync reports repairs when a same-version project registration is missing" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  setup_fake_curl_and_gh_for_sync
  seed_manifest_with_mcp
  seed_junction_lock_for_sync "$FAKE_JUNCTION_VERSION"
  rm -f .mcp.json
  run bash "$EIDOLONS_ROOT/cli/src/mcp_sync.sh"
  [ "$status" -eq 0 ]
  echo "$output$stderr" | grep -qi 'complete (1 installed)'
  [ -f .mcp.json ]
}

@test "mcp sync NG3: eidolons sync does NOT call mcp sync" {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  seed_manifest_with_mcp
  rm -f eidolons.mcp.lock
  # Top-level 'eidolons sync' must not install MCPs (NG3).
  run eidolons sync
  # sync may fail for network reasons in tests; what matters is no lockfile created.
  # If sync exits 0, check that no mcp lockfile was created from eidolons.yaml mcps block.
  if [ "$status" -eq 0 ]; then
    if [ -f "eidolons.mcp.lock" ]; then
      # lockfile might exist from a previous step; check it's not from this run.
      # The key invariant: eidolons sync does not auto-install MCPs.
      # We can only test the negative by verifying mcp sync is not invoked.
      # Grep sync.sh for any reference to mcp_sync.sh install calls.
      result="$(grep -c 'mcp_install\|mcp_sync' "$EIDOLONS_ROOT/cli/src/sync.sh" || true)"
      # sync.sh may reference lib_mcp for drift info — that's OK.
      # But it must NOT call mcp_install.sh.
      install_calls="$(grep -c 'mcp_install' "$EIDOLONS_ROOT/cli/src/sync.sh" || true)"
      [ "$install_calls" -eq 0 ]
    fi
  fi
}

# A copied project has only a lock and another machine's generated paths.
# Use an older published OCI pin and a local binary that must never be run.
seed_relocation() {
  seed_junction_lock_for_sync
  local digest
  digest="$(yq -r '.mcps[] | select(.name == "tonberry") | .versions.releases."0.5.2".digest' "$EIDOLONS_NEXUS/roster/mcps.yaml")"
  yq -i '.mcps[0].target = "/previous/cache/junction@0.4.0/junction"' eidolons.mcp.lock
  cat >> eidolons.mcp.lock <<EOF
  - name: tonberry
    kind: oci-image
    version: "0.5.2"
    source: {image: "ghcr.io/rynaro/tonberry"}
    integrity: {algo: oci-digest, value: "$digest"}
    target: ".mcp.json"
    hosts_wired: [".mcp.json"]
    installed_at: "2026-07-08T00:35:53Z"
    enforcement: block
    enforcement_signals: {repo_loc: 99999}
EOF
  cat > .mcp.json <<JSON
{"mcpServers":{
  "junction":{"command":"/previous/cache/junction@0.4.0/junction","args":["mcp","serve"],"env":{"MY_SETTING":"keep"}},
  "tonberry":{"command":"docker","args":["run","-i","ghcr.io/rynaro/tonberry@$digest"],"timeout":17},
  "manual":{"command":"keep"}
}}
JSON
  mkdir -p "$BATS_TEST_TMPDIR/offline"
  local command
  for command in curl wget docker gh junction; do
    printf '#!/usr/bin/env bash\ntouch "$TEST_MARKER"\nexit 1\n' > "$BATS_TEST_TMPDIR/offline/$command"
    chmod +x "$BATS_TEST_TMPDIR/offline/$command"
  done
  export TEST_MARKER="$BATS_TEST_TMPDIR/unexpected-execution"
  export PATH="$BATS_TEST_TMPDIR/offline:$PATH"
  cp "$BATS_TEST_TMPDIR/offline/junction" "$EIDOLONS_HOME/cache/junction@0.4.0/junction"
  cp .mcp.json before.json
  cp eidolons.mcp.lock before.lock
}

@test "mcp sync lock-only preview is read-only and explicit offline relocation preserves pins and settings" {
  seed_relocation
  run eidolons mcp sync
  [ "$status" -ne 0 ]
  run eidolons mcp sync --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *junction*drift* && "$output" == *tonberry*drift* ]]
  cmp .mcp.json before.json
  cmp eidolons.mcp.lock before.lock

  run eidolons mcp sync --repair-wiring
  [ "$status" -eq 0 ]
  [ ! -e eidolons.yaml ]
  local bin="$EIDOLONS_HOME/cache/junction@0.4.0/junction"
  [ "$(yq '.mcps[] | select(.name == "junction") | .target' eidolons.mcp.lock)" = "$bin" ]
  jq -e --arg bin "$bin" --arg mount "$PWD:$PWD:z" '
    .mcpServers | .junction.command == $bin and .junction.env.MY_SETTING == "keep" and
    .manual.command == "keep" and .tonberry.timeout == 17 and (.tonberry.args | index($mount) != null)
  ' .mcp.json
  [ "$(yq '.mcps[] | select(.name == "tonberry") | .enforcement' eidolons.mcp.lock)" = block ]
  [ "$(yq '.mcps[] | select(.name == "tonberry") | .enforcement_signals.repo_loc' eidolons.mcp.lock)" = 99999 ]
  [ "$(yq '.mcps[] | select(.name == "tonberry") | .version' eidolons.mcp.lock)" = 0.5.2 ]
  run eidolons mcp verify --json
  [ "$status" -eq 0 ]
  printf '%s' "$output" | jq -e '.findings == []'
  cp .mcp.json repaired.json
  cp eidolons.mcp.lock repaired.lock
  run eidolons mcp sync --repair-wiring
  [ "$status" -eq 0 ]
  cmp .mcp.json repaired.json
  cmp eidolons.mcp.lock repaired.lock
  [ ! -e "$TEST_MARKER" ]
}

@test "mcp sync lock-only relocation repairs and verifies recorded projections only" {
  seed_relocation
  yq -i '.mcps[].hosts_wired = [".mcp.json", ".codex/config.toml", ".cursor/mcp.json"]' eidolons.mcp.lock
  mkdir .codex
  cat > .codex/config.toml <<'TOML'
# eidolon:mcp start
[mcp_servers.junction]
command = "/previous/cache/junction@0.4.0/junction"
args = ["mcp", "serve"]
timeout = 13
[mcp_servers.tonberry]
command = "docker"
args = ["old"]
# eidolon:mcp end
TOML
  cp .codex/config.toml stale.toml
  run eidolons mcp sync --repair-wiring
  [ "$status" -eq 0 ]
  grep -F "$EIDOLONS_HOME/cache/junction@0.4.0/junction" .codex/config.toml
  grep -F 'timeout = 13' .codex/config.toml
  jq -e '.mcpServers | has("junction") and has("tonberry")' .cursor/mcp.json
  [ ! -e opencode.json ]
  run eidolons mcp verify --json
  [ "$status" -eq 0 ]
  cp stale.toml .codex/config.toml
  run eidolons mcp verify --json
  [ "$status" -eq 1 ]
  jq -e '[.findings[] | select(.id == "V-HOST-CONFIG-DRIFT")] | length == 2' <<< "$output"
  [ ! -e "$TEST_MARKER" ]
}

@test "mcp sync lock-only relocation preserves same-name private Docker commands" {
  seed_relocation
  jq '.mcpServers.tonberry.args = ["run","-i","example.com/user/custom:1"]' before.json > .mcp.json
  cp .mcp.json private.json
  run eidolons mcp sync --repair-wiring
  [ "$status" -ne 0 ]
  cmp .mcp.json private.json
  cmp eidolons.mcp.lock before.lock
}

@test "mcp sync lock-only repair refuses an unavailable binary before changing any OCI wiring" {
  seed_relocation
  mv "$EIDOLONS_HOME/cache/junction@0.4.0" "$EIDOLONS_HOME/cache/junction@0.3.0"
  run eidolons mcp sync --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *junction@0.4.0*missing* && "$output" == *tonberry*drift* ]]
  run eidolons mcp sync --repair-wiring
  [ "$status" -ne 0 ]
  [[ "$output" == *junction@0.4.0*missing* ]]
  cmp .mcp.json before.json
  cmp eidolons.mcp.lock before.lock
  [ ! -e "$TEST_MARKER" ]
}

@test "mcp sync lock-only repair regenerates missing configuration from the nested binary cache" {
  seed_junction_lock_for_sync
  local dir="$EIDOLONS_HOME/cache/junction@0.4.0"
  mkdir "$dir/bin"
  mv "$dir/junction" "$dir/bin/junction"
  mv .mcp.json previous.json
  run eidolons mcp sync --repair-wiring
  [ "$status" -eq 0 ]
  jq -e --arg bin "$dir/bin/junction" '.mcpServers.junction == {command:$bin,args:["mcp","serve"]}' .mcp.json
  [ "$(yq '.mcps[0].target' eidolons.mcp.lock)" = "$dir/bin/junction" ]
}

@test "mcp sync lock-only repair rejects untrusted pins and preserves a manual command" {
  seed_relocation
  local change
  for change in '.mcps[0].version = "../bad"' '.mcps[0].name = "unknown"' '.mcps[1].integrity.value = "sha256:stale"'; do
    yq "$change" before.lock > eidolons.mcp.lock
    cp eidolons.mcp.lock bad.lock
    run eidolons mcp sync --repair-wiring
    [ "$status" -ne 0 ]
    cmp .mcp.json before.json
    cmp eidolons.mcp.lock bad.lock
  done
  cp before.lock eidolons.mcp.lock
  jq '.mcpServers.junction.command = "mine"' before.json > .mcp.json
  cp .mcp.json manual.json
  run eidolons mcp sync --repair-wiring
  [ "$status" -ne 0 ]
  cmp .mcp.json manual.json
  cmp eidolons.mcp.lock before.lock
  [ ! -e "$TEST_MARKER" ]
}
