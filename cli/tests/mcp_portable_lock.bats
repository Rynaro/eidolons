#!/usr/bin/env bats

load helpers

seed_portable_junction() {
  cat > eidolons.mcp.lock <<'EOF'
generated_at: "2026-01-01T00:00:00Z"
eidolons_cli_version: "4.9.0"
catalogue_version: "1.4"
mcps:
  - name: junction
    kind: binary
    version: "0.4.0"
    source:
      repo: "Rynaro/Junction"
    integrity:
      algo: none
      value: ""
    target: "$EIDOLONS_HOME/cache/junction@0.4.0/junction"
    hosts_wired: [".mcp.json"]
    installed_at: "2026-01-01T00:00:00Z"
EOF
}

lock_shell() {
  bash -c '. "$EIDOLONS_ROOT/cli/src/lib.sh"; . "$EIDOLONS_ROOT/cli/src/lib_mcp.sh"; '"$1"
}

@test "portable Junction target resolves only exact versioned cache paths" {
  seed_portable_junction
  run lock_shell 'mcp_lock_entry junction | jq -r .target'
  [ "$status" -eq 0 ]
  [ "$output" = "$EIDOLONS_HOME/cache/junction@0.4.0/junction" ]
  sed -i.bak 's|0.4.0/junction|0.4.0/bin/junction|' eidolons.mcp.lock
  run lock_shell 'mcp_lock_entry junction | jq -r .target'
  [ "$output" = "$EIDOLONS_HOME/cache/junction@0.4.0/bin/junction" ]
  sed -i.bak 's|0.4.0/bin/junction|0.3.0/junction|' eidolons.mcp.lock
  run lock_shell 'mcp_lock_entry junction | jq -r .target'
  [ "$output" = '$EIDOLONS_HOME/cache/junction@0.3.0/junction' ]
}

@test "portable receipt survives rewrites and unchanged upserts without churn" {
  seed_portable_junction
  cp eidolons.mcp.lock original.lock
  run lock_shell 'entry="$(mcp_lock_entry junction)"; mcp_lock_upsert junction "$entry"'
  [ "$status" -eq 0 ]
  cmp original.lock eidolons.mcp.lock
  run lock_shell 'entries="$(mcp_lock_read | jq ".mcps")"; mcp_lock_write_from_array "$entries"'
  [ "$status" -eq 0 ]
  grep -F 'target: "$EIDOLONS_HOME/cache/junction@0.4.0/junction"' eidolons.mcp.lock
}

@test "custom absolute targets remain unchanged" {
  seed_portable_junction
  sed -i.bak 's|\$EIDOLONS_HOME/cache/junction@0.4.0/junction|/custom/junction|' eidolons.mcp.lock
  run lock_shell 'mcp_lock_entry junction | jq -r .target'
  [ "$output" = '/custom/junction' ]
}

@test "portable lock retains representation across version changes and custom writes" {
  seed_portable_junction
  run lock_shell 'entries="$(mcp_lock_read | jq '\''.mcps | map(if .name == "junction" then .version = "0.5.0" | .target |= sub("0.4.0"; "0.5.0") else . end)'\'')"; mcp_lock_write_from_array "$entries"'
  [ "$status" -eq 0 ]
  grep -F 'target: "$EIDOLONS_HOME/cache/junction@0.5.0/junction"' eidolons.mcp.lock
  run lock_shell 'entries="$(mcp_lock_read | jq '\''.mcps | map(.target = "/custom/junction")'\'')"; mcp_lock_write_from_array "$entries"'
  [ "$status" -eq 0 ]
  grep -F 'target: "/custom/junction"' eidolons.mcp.lock
}
