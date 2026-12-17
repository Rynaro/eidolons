#!/usr/bin/env bats
# Integration checks use the real kernel and installed hooks in a clean consumer.
load helpers

@test "dispatch: read-only intent wins over named coders, localized edits and fallthrough" {
  local p
  for p in "audit the loader and do not implement any changes" \
           "Vivi, audit the loader and don’t implement anything" \
           "read-only: audit the code and fix the typo" \
           "No code changes. Audit the code and suggest a fix" \
           "Do not make any changes. Audit, then explain how to fix it" \
           "inspect the module without editing files"; do
    run eidolons run --preview "$p" --json
    [ "$status" -eq 0 ]
    jq -e '.selected == ["locke"] and .confidence >= 0.6 and
      .route_contract.forbidden_operations == ["write"] and
      .route_contract.authorized_operations == ["read"]' <<< "$output"
  done
  for p in "do not fix the typo" "never remove src/index.js" "do not create a file in src/app.js so the tests pass"; do
    run eidolons run --preview "$p" --json
    jq -e '.selected == [] and .route_contract.authorized_operations == ["read"]' <<< "$output"
  done
}

@test "dispatch: questions and objects of inspection do not authorize a writer" {
  local p
  for p in "How does the build work?" "Explain how to fix the bug" "inspect the code" \
           "diagnose the build failure" "plan the fix" "Show me how to fix the bug" \
           "Walk me through how to fix this issue" "Audit auth and suggest how to fix it" \
           "Analyze code and report findings" "Review the current code and suggest a fix" \
           "Tell me how to fix this bug" "How do I build and patch this?" \
           "I am wondering whether to refactor and implement a cache"; do
    run eidolons run --preview "$p" --json
    jq -e '.route_contract.authorized_operations == ["read"] and
      all(.chain[]; .role != "coder" and .role != "executor")' <<< "$output"
  done
}

@test "dispatch: ordinary edits retain authority with narrower restrictions" {
  local p
  for p in "update the README and do not commit" "implement the patch but do not deploy" \
           "What broke? Diagnose and fix the bug." \
           "pin dependency in package.json" "autofix lint in app.ts" "code a parser in foo.py"; do
    run eidolons run --preview "$p" --json
    jq -e '.route_contract.authorized_operations == ["read","write"] and
      any(.chain[]; .role == "coder" or .role == "executor")' <<< "$output"
  done
}

@test "dispatch: explicit missing phases retain named peers and aligned tiers" {
  run eidolons run --preview "scan, reason, plan and implement" --json
  jq -e '.selected == ["locke","ignis","ramza","vivi","orran"] and
    [.chain[].eidolon] == .selected and
    .model_tier_per_step == ["standard","deep","deep","standard","light"] and
    (.degraded_mode_per_step | length) == 5' <<< "$output"
  run eidolons run --preview "map auth, then have Vivi implement a patch" --json
  jq -e '.selected == ["locke","vivi"]' <<< "$output"
  run eidolons run --preview "ATLAS map auth and Vivi implement a patch" --json
  jq -e '.selected == ["locke","vivi"]' <<< "$output"
  run eidolons run --preview "explain the reason for a stack trace" --json
  jq -e '(.selected | index("ignis")) == null and (.selected | index("forge")) == null' <<< "$output"
}

@test "dispatch: a passive build report permits a proposed fix only, explicit audits exclude coders" {
  local p="the build broke after the last merge"
  seed_routing_members codex vigil vivi
  run eidolons run --hook codex "$p"
  jq -e '.hookSpecificOutput.additionalContext | contains("nashu → vivi") and
    contains("Read-only. No edits or mutating tools.")' <<< "$output"
  for p in "$p, investigate it" "$p. Explain the cause" "$p. No changes"; do
    run eidolons run --preview "$p" --json
    jq -e '.route_contract.authorized_operations == ["read"] and
      all(.chain[]; .role != "coder" and .role != "executor")' <<< "$output"
  done
}

@test "dispatch: explicit TRANCE supplies stakes only and requires independent complexity" {
  run eidolons run --preview "map the auth flow" --trance --json
  jq -e '.tier == "standard" and (has("model_tier_lead") | not)' <<< "$output"
  run eidolons run --preview "map the auth flow" --trance --surface-files 25 --surface-modules 5 --json
  jq -e '.tier == "standard"' <<< "$output"
  run eidolons run --preview "map the auth flow" --trance --surface-files 26 --json
  jq -e '.tier == "trance"' <<< "$output"
  run eidolons run --preview "map the auth flow" --trance --surface-modules 9 --json
  jq -e '.tier == "trance" and .model_tier_lead == "deep"' <<< "$output"
}

@test "hooks: host-specific compact instructions carry authority without an ESL write on audits" {
  seed_routing_members claude-code,codex atlas ramza vivi idg
  printf '%s\n' '{"mcpServers":{"tonberry":{"command":"docker"}}}' > .mcp.json
  printf 'mcps:\n  - name: tonberry\n    enforcement: "block"\n' > eidolons.mcp.lock
  for host in claude-code codex; do
    run eidolons run --hook "$host" "do not fix the typo"
    jq -e '.hookSpecificOutput.additionalContext | contains("Read-only") and
      (contains("read-only or write?") | not) and (contains("propose") | not)' <<< "$output"
    run eidolons run --hook "$host" "audit the loader and do not implement any changes"
    jq -e '.hookSpecificOutput.additionalContext | contains("Route: locke") and
      contains("Read-only") and (contains("propose") | not) and length < 500' <<< "$output"
    if [ "$host" = codex ]; then [[ "$output" != *"Task tool"* ]]; fi
    run eidolons run --hook "$host" "map the codebase, spec the change, then implement it"
    jq -e '.hookSpecificOutput.additionalContext | contains("MUST open a change") and
      contains("locke → ramza → vivi → orran") and length < 600' <<< "$output"
  done
}

@test "hooks: a generated Codex hook exposes the missing step without delegating a partial chain" {
  seed_routing_members codex ramza vivi
  export PATH="$EIDOLONS_ROOT/cli:$PATH"
  eidolons harness install --hosts codex --non-interactive
  local event='{"prompt":"plan the patch and implement it"}'
  local hook=.eidolons/harness/hooks/codex-UserPromptSubmit.sh
  run bash "$hook" <<< "$event"
  jq -e '.hookSpecificOutput.additionalContext | contains("Chain: ramza → vivi")' <<< "$output"

  rm .codex/agents/vivi.toml
  run bash "$hook" <<< "$event"
  jq -e '.hookSpecificOutput.additionalContext | contains("No dispatch") and
    contains("unavailable on codex: vivi") and (contains("Delegate in order") | not)' <<< "$output"
}

@test "hooks: a 5 MiB MCP response reaches the generated Codex shim without leaking into the meter" {
  seed_manifest
  seed_lock
  printf 'context: {enabled: true}\n' >> eidolons.yaml
  export PATH="$EIDOLONS_ROOT/cli:$PATH"
  eidolons harness install --hosts codex --non-interactive
  jq -cn '{session_id:"large",context_window:{used_percentage:81},
    tool_response:("private" + ("x" * 5242880))}' > event.json
  run bash .eidolons/harness/hooks/codex-PostToolUse.sh < event.json
  [ "$status" -eq 0 ]
  jq -e '.hookSpecificOutput.additionalContext | contains("red")' <<< "$output"
  jq -e '.zone == "red" and .session_id == "large"' .eidolons/.context/meter.json
  ! grep -q private .eidolons/.context/meter.json
  run bash .eidolons/harness/hooks/codex-PostToolUse.sh < event.json
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "hooks: composed SessionStart reserves room for routing, pins and ESL before recall" {
  seed_manifest
  mkdir -p .eidolons/cortex "$BATS_TEST_TMPDIR/bin"
  cp "$EIDOLONS_ROOT/EIDOLONS.md" .eidolons/cortex/
  printf 'context: {enabled: true}\n' >> eidolons.yaml
  printf '%s\n' '{"mcpServers":{"tonberry":{}}}' > .mcp.json
  printf 'mcps:\n  - name: tonberry\n    enforcement: "block"\n' > eidolons.mcp.lock
  cat > "$BATS_TEST_TMPDIR/bin/eidolons" <<'STUB'
#!/bin/bash
jq -nr '"[semantic/T1] " + ("á\n" * 1000)'
STUB
  chmod +x "$BATS_TEST_TMPDIR/bin/eidolons"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  for host in claude-code cursor codex; do
    run eidolons run --hook "$host" --session-start
    jq -e '(.additional_context // .hookSpecificOutput.additionalContext) |
      length <= 4000 and contains("## Dispatch") and contains("MUST open a change") and
      contains("session_budget_and_compaction_count") and contains("[semantic/T1]")' <<< "$output"
  done
}
