#!/usr/bin/env bats
load helpers

ecm_install() {
  seed_manifest
  printf 'context: %s\n' "$1" >> eidolons.yaml
  run eidolons harness install --hosts claude-code,codex,cursor,copilot --non-interactive
  [ "$status" -eq 0 ]
}

ecm_lock() {
  yq -o=json eval '.' eidolons.lock 2>/dev/null || yq . eidolons.lock
}

@test "ECM reinstall updates managed thresholds at the TOML root then removes only owned settings" {
  seed_lock
  mkdir -p .codex .github
  printf '[mcp_servers.demo]\ncommand = "demo"\nmodel_auto_compact_token_limit = 42\n' > original.toml
  cp original.toml .codex/config.toml
  printf 'User instructions\n' > .github/copilot-instructions.md
  ecm_install '{enabled: true}'
  [ "$(head -1 .codex/config.toml)" = "model_auto_compact_token_limit = 150000" ]
  ecm_install '{thresholds: {red: 0.65}}'
  [ "$(head -1 .codex/config.toml)" = "model_auto_compact_token_limit = 130000" ]
  tail -n +2 .codex/config.toml | cmp - original.toml
  jq -e '.compactThreshold == 65 and .statusLine.command == "eidolons statusline render"' .claude/settings.json
  ecm_lock | jq -e '.context | .thresholds.red == 0.65 and .compactthreshold_managed and .codex_autocompact_managed and .statusline_managed'
  printf '\nUser rule\n' >> .cursor/rules/eidolons-context.mdc
  ecm_install '{enabled: false}'
  cmp original.toml .codex/config.toml
  jq -e '(has("compactThreshold") or has("statusLine") | not) and (.hooks.PostToolUse == null) and (.hooks.SessionStart | length > 0)' .claude/settings.json
  jq -e '(.hooks.PostToolUse | length == 0) and (.hooks.SessionStart | length > 0)' .codex/hooks.json
  [ ! -e .eidolons/harness/hooks/claude-code-PostToolUse.sh ]
  [ ! -e .eidolons/harness/hooks/codex-PostToolUse.sh ]
  ! grep -q 'Context policy' .github/copilot-instructions.md
  ! grep -q 'Context policy' .cursor/rules/eidolons-context.mdc
  grep -q 'User instructions' .github/copilot-instructions.md
  grep -q 'User rule' .cursor/rules/eidolons-context.mdc
  ecm_lock | jq -e '(has("context") | not) and has("harness")'
}

@test "ECM refresh and disable respect user edits and equal pre-existing settings" {
  seed_lock
  mkdir -p .claude .codex
  printf '{"compactThreshold":75}\n' > .claude/settings.json
  printf 'model_auto_compact_token_limit = 150000\n[mcp_servers.demo]\ncommand = "demo"\n' > .codex/config.toml
  ecm_install '{enabled: true}'
  ecm_lock | jq -e '.context | (.compactthreshold_managed or .codex_autocompact_managed) | not'
  jq '.statusLine.padding = 15' .claude/settings.json > edited
  mv edited .claude/settings.json
  sed 's/This project runs/Edited by user/' .cursor/rules/eidolons-context.mdc > edited
  mv edited .cursor/rules/eidolons-context.mdc
  ecm_install '{thresholds: {red: 0.65}}'
  ecm_install '{enabled: false}'
  jq -e '.compactThreshold == 75 and .statusLine.padding == 15' .claude/settings.json
  grep -q '^model_auto_compact_token_limit = 150000$' .codex/config.toml
  grep -q 'Edited by user' .cursor/rules/eidolons-context.mdc
}

@test "ECM remove checks current values before deleting a previously managed setting" {
  seed_lock
  ecm_install '{enabled: true}'
  jq '.compactThreshold = 34 | .statusLine.command = "my hud"' .claude/settings.json > edited
  mv edited .claude/settings.json
  printf 'model_auto_compact_token_limit = 32100\n' > .codex/config.toml
  run eidolons harness remove
  [ "$status" -eq 0 ]
  jq -e '.compactThreshold == 34 and .statusLine.command == "my hud"' .claude/settings.json
  grep -q '^model_auto_compact_token_limit = 32100$' .codex/config.toml
}

@test "ECM host narrowing cleans omitted hosts and opt-out removes their hook registrations" {
  seed_lock
  ecm_install '{enabled: true}'
  run eidolons harness install --hosts codex --non-interactive
  [ "$status" -eq 0 ]
  jq -e '(has("compactThreshold") or has("statusLine") | not) and (.hooks.PostToolUse == null)' .claude/settings.json
  [ ! -e .cursor/rules/eidolons-context.mdc ]
  ! grep -q 'Context policy' .github/copilot-instructions.md
  sed 's/context: {enabled: true}/context: {enabled: false}/' eidolons.yaml > edited
  mv edited eidolons.yaml
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  jq -e '(.hooks.PostToolUse | length == 0)' .codex/hooks.json
  [ ! -e .eidolons/harness/hooks/codex-PostToolUse.sh ]
}

@test "ECM narrowing preserves edits in omitted host settings and static blocks" {
  seed_lock
  ecm_install '{enabled: true}'
  jq '.compactThreshold = 34 | .statusLine.command = "my hud"' .claude/settings.json > edited
  mv edited .claude/settings.json
  sed 's/This project runs/Edited by user/' .cursor/rules/eidolons-context.mdc > edited
  mv edited .cursor/rules/eidolons-context.mdc
  run eidolons harness install --hosts codex --non-interactive
  [ "$status" -eq 0 ]
  jq -e '.compactThreshold == 34 and .statusLine.command == "my hud"' .claude/settings.json
  grep -q 'Edited by user' .cursor/rules/eidolons-context.mdc
}
