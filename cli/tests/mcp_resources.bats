#!/usr/bin/env bats
# mcp_resources.bats — OCI MCP per-container resource profile contract.

load helpers

setup() {
  export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
  export EIDOLONS_HOME="$BATS_TEST_TMPDIR/eidolons-home"
  mkdir -p "$EIDOLONS_HOME"
  TEST_PROJECT="$BATS_TEST_TMPDIR/project"
  mkdir -p "$TEST_PROJECT"
  cd "$TEST_PROJECT"
  # shellcheck disable=SC1090
  . "$EIDOLONS_ROOT/cli/src/lib.sh"
  # shellcheck disable=SC1090
  . "$EIDOLONS_ROOT/cli/src/lib_mcp.sh"
}

write_manifest() {
  local project_profile="${1:-}"
  local entry_profile="${2:-}"
  local container_scope="${3:-}"
  {
    echo 'version: 1'
    echo 'hosts:'
    echo '  wire: [codex]'
    echo 'members:'
    echo '  - name: atlas'
    echo '    version: "^1.0.0"'
    if [ -n "$project_profile" ] || [ -n "$container_scope" ]; then
      echo 'mcp_runtime:'
      [ -n "$project_profile" ] && echo "  resource_profile: ${project_profile}"
      [ -n "$container_scope" ] && echo "  container_scope: ${container_scope}"
    fi
    echo 'mcps:'
    echo '  - name: crystalium'
    echo '    version: "^2.2.0"'
    if [ -n "$entry_profile" ]; then
      echo "    resource_profile: ${entry_profile}"
    fi
  } > eidolons.yaml
}

@test "absent profile defaults to the bounded standard profile with session scope" {
  write_manifest
  run _mcp_runtime_resolve crystalium "$TEST_PROJECT"
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | jq -r '.resource_profile')" = "standard" ]
  [ "$(printf '%s' "$output" | jq -r '.limits.memory')" = "2g" ]
  [ "$(printf '%s' "$output" | jq -r '.container_scope')" = "session" ]
}

@test "explicit unlimited profile opts out of resource limits" {
  write_manifest unlimited
  run _mcp_runtime_resolve crystalium "$TEST_PROJECT"
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | jq -r '.resource_profile')" = "unlimited" ]
  [ "$(printf '%s' "$output" | jq -r 'has("limits")')" = "false" ]
}

@test "per-entry profile overrides project default" {
  write_manifest minimal full
  run _mcp_runtime_resolve crystalium "$TEST_PROJECT"
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | jq -r '.resource_profile')" = "full" ]
  [ "$(printf '%s' "$output" | jq -r '.limits.cpus')" = "2.00" ]
  [ "$(printf '%s' "$output" | jq -r '.limits.memory')" = "4g" ]
  [ "$(printf '%s' "$output" | jq -r '.limits.pids')" = "512" ]
}

@test "standard profiles resolve catalogue ceilings for every OCI MCP" {
  write_manifest standard
  local expected
  expected='atlas-aci=1.00,1g,256 crystalium=1.00,2g,256 tonberry=0.50,256m,96 atomos=0.50,256m,96'
  local pair name values actual
  for pair in $expected; do
    name="${pair%%=*}"
    values="${pair#*=}"
    actual="$(_mcp_runtime_resolve "$name" "$TEST_PROJECT" \
      | jq -r '[.limits.cpus,.limits.memory,(.limits.pids|tostring)] | join(",")')"
    [ "$actual" = "$values" ]
  done
}

@test "bounded profile inserts one complete limit set after docker run (client scope)" {
  write_manifest standard "" client
  local rendered applied args
  rendered='{"mcpServers":{"crystalium":{"command":"docker","args":["run","--rm","-i","example@sha256:abc","serve"]}}}'
  applied="$(_mcp_runtime_apply crystalium "$TEST_PROJECT" "$rendered")"
  [ "$(printf '%s' "$applied" | jq -r '.mcpServers.crystalium.command')" = "docker" ]
  args="$(printf '%s' "$applied" | jq -c '.mcpServers.crystalium.args')"
  [ "$args" = '["run","--cpus","1.00","--memory","2g","--memory-swap","2g","--pids-limit","256","-e","HF_HUB_OFFLINE=1","--rm","-i","example@sha256:abc","serve"]' ]
  [ "$(printf '%s' "$args" | jq '[.[] | select(. == "--memory")] | length')" -eq 1 ]
}

@test "session scope routes the bounded docker argv through the session launcher" {
  write_manifest standard
  local rendered applied
  rendered='{"mcpServers":{"crystalium":{"command":"docker","args":["run","--rm","-i","example@sha256:abc","serve"]}}}'
  applied="$(_mcp_runtime_apply crystalium "$TEST_PROJECT" "$rendered")"
  [ "$(printf '%s' "$applied" | jq -r '.mcpServers.crystalium.command')" = "$EIDOLONS_ROOT/cli/src/mcp_launch.sh" ]
  [ -x "$(printf '%s' "$applied" | jq -r '.mcpServers.crystalium.command')" ]
  # crystalium ships a shell -> keepalive shell; the docker argv follows "--" verbatim.
  [ "$(printf '%s' "$applied" | jq -c '.mcpServers.crystalium.args')" = '["crystalium","--keepalive","shell","--","run","--cpus","1.00","--memory","2g","--memory-swap","2g","--pids-limit","256","-e","HF_HUB_OFFLINE=1","--rm","-i","example@sha256:abc","serve"]' ]
}

@test "distroless OCI MCPs use the server keepalive" {
  write_manifest
  local rendered applied
  rendered='{"mcpServers":{"tonberry":{"command":"docker","args":["run","--rm","-i","example@sha256:abc","serve"]}}}'
  applied="$(_mcp_runtime_apply tonberry "$TEST_PROJECT" "$rendered")"
  [ "$(printf '%s' "$applied" | jq -c '.mcpServers.tonberry.args[0:4]')" = '["tonberry","--keepalive","server","--"]' ]
}

@test "unknown container scope fails before rendering" {
  write_manifest "" "" shared
  run _mcp_runtime_resolve crystalium "$TEST_PROJECT"
  [ "$status" -ne 0 ]
  [[ "$output" == *"unknown MCP container scope 'shared'"* ]]
}

@test "rendered Codex TOML carries the same launcher-wrapped bounded Docker argv" {
  write_manifest standard
  _mcp_oci_render_and_merge \
    crystalium "$TEST_PROJECT" sha256:test \
    cli/templates/mcp/crystalium.mcp.json.tmpl true

  run grep -F -- 'args = ["crystalium","--keepalive","shell","--","run","--cpus","1.00","--memory","2g","--memory-swap","2g","--pids-limit","256"' \
    "$TEST_PROJECT/.codex/config.toml"
  [ "$status" -eq 0 ]
  run grep -F -- "command = \"$EIDOLONS_ROOT/cli/src/mcp_launch.sh\"" "$TEST_PROJECT/.codex/config.toml"
  [ "$status" -eq 0 ]
  run jq -e '.mcpServers.crystalium.args[4:13] == ["run","--cpus","1.00","--memory","2g","--memory-swap","2g","--pids-limit","256"]' \
    "$TEST_PROJECT/.mcp.json"
  [ "$status" -eq 0 ]
}

@test "unlimited client scope leaves rendered Docker args unchanged" {
  write_manifest unlimited "" client
  local rendered applied
  rendered='{"mcpServers":{"crystalium":{"command":"docker","args":["run","--rm","-i","example@sha256:abc","serve"]}}}'
  applied="$(_mcp_runtime_apply crystalium "$TEST_PROJECT" "$rendered")"
  [ "$(printf '%s' "$applied" | jq -c '.mcpServers.crystalium')" = '{"command":"docker","args":["run","--rm","-i","example@sha256:abc","serve"]}' ]
}

@test "invalid profile fails before rendering" {
  write_manifest tiny
  run _mcp_runtime_resolve crystalium "$TEST_PROJECT"
  [ "$status" -ne 0 ]
  [[ "$output" == *"unknown MCP resource profile 'tiny'"* ]]
}

@test "lock receipt tracks bounded drift without churning legacy unlimited" {
  local base before after bounded
  base='{"name":"crystalium","kind":"oci-image","version":"2.2.0","source":{"image":"ghcr.io/rynaro/crystalium"},"integrity":{"algo":"oci-digest","value":"sha256:test"},"target":".mcp.json","hosts_wired":[".mcp.json"],"installed_at":"2026-08-19T00:00:00Z"}'
  mcp_lock_write_from_array "[$base]"
  before="$(cksum eidolons.mcp.lock)"

  mcp_lock_upsert crystalium \
    "$(printf '%s' "$base" | jq '.runtime={resource_profile:"unlimited"}')"
  after="$(cksum eidolons.mcp.lock)"
  [ "$before" = "$after" ]

  bounded="$(printf '%s' "$base" | jq \
    '.runtime={resource_profile:"standard",limits:{cpus:"1.00",memory:"2g",pids:256},container_scope:"session"}')"
  mcp_lock_upsert crystalium "$bounded"
  run bash -c ". '$EIDOLONS_ROOT/cli/src/lib.sh'; yaml_to_json eidolons.mcp.lock | jq -e '.mcps[0].runtime == {resource_profile:\"standard\",limits:{cpus:\"1.00\",memory:\"2g\",pids:256},container_scope:\"session\"}'"
  [ "$status" -eq 0 ]
}

@test "legacy receipts without container_scope read as client scope (drift until re-rendered)" {
  write_manifest
  local base
  base='{"name":"crystalium","kind":"oci-image","version":"2.2.0","source":{"image":"ghcr.io/rynaro/crystalium"},"integrity":{"algo":"oci-digest","value":"sha256:test"},"target":".mcp.json","hosts_wired":[".mcp.json"],"installed_at":"2026-08-19T00:00:00Z","runtime":{"resource_profile":"standard","limits":{"cpus":"1.00","memory":"2g","pids":256}}}'
  mcp_lock_write_from_array "[$base]"
  run _mcp_runtime_is_current crystalium "$TEST_PROJECT"
  [ "$status" -ne 0 ]
  mcp_lock_upsert crystalium "$(_mcp_runtime_resolve crystalium "$TEST_PROJECT" | jq --argjson b "$base" '. as $r | $b | .runtime = $r')"
  run _mcp_runtime_is_current crystalium "$TEST_PROJECT"
  [ "$status" -eq 0 ]
}

@test "Crystalium small profiles avoid cold downloads and larger profiles retain online model loading" {
  local profile config
  for profile in minimal standard full unlimited; do
    write_manifest "$profile"
    config="$(_mcp_oci_expected_config crystalium 2.5.0 "$PWD")"
    jq -e '.args[-2:] == ["/opt/eidolons/serve.py","serve"] and
           any(.args[]; endswith("/crystalium-2.5.0:/opt/eidolons:ro"))' <<< "$config"
    case "$profile" in
      minimal|standard) jq -e '.args | index("HF_HUB_OFFLINE=1") != null' <<< "$config" ;;
      *) jq -e '.args | index("HF_HUB_OFFLINE=1") == null' <<< "$config" ;;
    esac
  done
  config="$(_mcp_oci_expected_config crystalium 2.1.0 "$PWD")"
  jq -e '.args[-1] == "serve" and (.args[-2] | contains("file=sys.stderr")) and
         all(.args[]; contains("/opt/eidolons") | not)' <<< "$config"
}

crystalium_live_roundtrip() {
  [ "${EIDOLONS_TEST_LIVE_MCP:-}" = 1 ] || skip "opt in with EIDOLONS_TEST_LIVE_MCP=1 and a cached image"
  write_manifest standard "" client
  local config
  config="$(HOME="$TEST_PROJECT" _mcp_oci_expected_config crystalium "$1" "$TEST_PROJECT")"
  mkdir -p "$TEST_PROJECT/.crystalium/project"
  # Use the generated client transport with a disposable HOME. No network,
  # image acquisition, real memory, session sharing or project-supplied argv.
  printf '%s' "$config" | jq -ce --arg data "$TEST_PROJECT/.crystalium/project:/root/.crystalium/project" '
    select(.command=="docker" and (.args | index($data) != null)) |
    .args |= (.[0:1] + ["--network","none","--pull","never"] + .[1:])
  ' | python3 "$EIDOLONS_ROOT/cli/tests/crystalium_roundtrip.py"
}

@test "Crystalium 2.5.0 adapter keeps only the unexpired execution revision" {
  crystalium_live_roundtrip 2.5.0
}

@test "Crystalium 2.5.1 keeps only the unexpired execution revision" {
  crystalium_live_roundtrip 2.5.1
}
