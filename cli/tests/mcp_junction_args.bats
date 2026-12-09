#!/usr/bin/env bats

load helpers

seed_junction_args_fixture() {
  junction_bin="$EIDOLONS_HOME/cache/junction@0.4.0/junction"
  mkdir -p "$(dirname "$junction_bin")"
  export JUNCTION_EXECUTION_MARKER="$BATS_TEST_TMPDIR/junction-executed"
  cat > "$junction_bin" <<'SH'
#!/usr/bin/env bash
touch "$JUNCTION_EXECUTION_MARKER"
exit 1
SH
  chmod +x "$junction_bin"
  cat > eidolons.mcp.lock <<EOF
mcps:
  - name: junction
    kind: binary
    version: "0.4.0"
    source: {repo: "Rynaro/Junction"}
    integrity: {algo: none, value: ""}
    target: "$junction_bin"
    hosts_wired: [".mcp.json"]
EOF
  jq -n --arg bin "$junction_bin" '{
    mcpServers: {
      junction: {
        command: $bin, args: ["mcp", "serve"], env: {USER_SETTING: "keep"}, timeout: 17
      },
      manual: {command: "keep"}
    }
  }' > .mcp.json
}

set_junction_config() {
  jq "$1" .mcp.json > updated.json
  mv updated.json .mcp.json
}

assert_junction_args_repaired() {
  jq -e --arg bin "$junction_bin" '
    .mcpServers |
    .junction.command == $bin and .junction.args == ["mcp", "serve"] and
    .junction.env == {USER_SETTING: "keep"} and .junction.timeout == 17 and
    .manual == {command: "keep"}
  ' .mcp.json
  run eidolons mcp verify junction --strict --json
  [ "$status" -eq 0 ]
  jq -e '.findings == []' <<< "$output"
  [ ! -e "$JUNCTION_EXECUTION_MARKER" ]
}

@test "strict verify detects wrong or missing Junction launch args with a matching command" {
  seed_junction_args_fixture
  local change
  for change in '.mcpServers.junction.args = []' 'del(.mcpServers.junction.args)'; do
    set_junction_config "$change"
    run eidolons mcp verify junction --strict --json
    [ "$status" -eq 1 ]
    jq -e '
      .findings | any(
        .id == "V-HOST-CONFIG-DRIFT" and .severity == "block" and
        .mcp == "junction" and (.message | contains("arguments in .mcp.json"))
      )
    ' <<< "$output"
  done
  [ ! -e "$JUNCTION_EXECUTION_MARKER" ]
}

@test "manifest project previews and repairs missing Junction launch args without changing the lock" {
  seed_junction_args_fixture
  seed_manifest
  set_junction_config 'del(.mcpServers.junction.args)'
  cp .mcp.json before.json
  cp eidolons.mcp.lock before.lock

  run eidolons mcp sync --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *junction*drift* ]]
  cmp .mcp.json before.json
  cmp eidolons.mcp.lock before.lock

  run eidolons mcp sync --repair-wiring
  [ "$status" -eq 0 ]
  cmp eidolons.mcp.lock before.lock
  assert_junction_args_repaired
}

@test "lock-only project repairs wrong Junction launch args when the binary path is current" {
  seed_junction_args_fixture
  set_junction_config '.mcpServers.junction.args = ["--version"]'
  cp eidolons.mcp.lock before.lock

  run eidolons mcp sync --repair-wiring
  [ "$status" -eq 0 ]
  cmp eidolons.mcp.lock before.lock
  assert_junction_args_repaired
}

@test "lock-only relocation repairs Junction launch args along with the binary path" {
  seed_junction_args_fixture
  local old_bin="/old/cache/junction@0.4.0/junction"
  yq -i ".mcps[0].target = \"$old_bin\"" eidolons.mcp.lock
  set_junction_config ".mcpServers.junction |= (.command = \"$old_bin\" | .args = [])"

  run eidolons mcp sync --repair-wiring
  [ "$status" -eq 0 ]
  [ "$(yq -r '.mcps[0].target' eidolons.mcp.lock)" = "$junction_bin" ]
  assert_junction_args_repaired
}

@test "manifest repair preserves a user-owned same-name Junction command" {
  seed_junction_args_fixture
  seed_manifest
  set_junction_config '.mcpServers.junction |= (.command = "manual" | .args = ["keep"])'
  cp .mcp.json before.json

  run eidolons mcp sync --repair-wiring
  [ "$status" -ne 0 ]
  cmp .mcp.json before.json
  [ ! -e "$JUNCTION_EXECUTION_MARKER" ]
}
