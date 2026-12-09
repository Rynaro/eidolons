#!/usr/bin/env bash
# ECM values are owned only while they still match the last installation.
# Both harness install (including opt-out) and remove use the same checks.
ECM_STATUSLINE='{"type":"command","command":"eidolons statusline render","padding":0,"refreshInterval":2}'

ecm_read_install() {
  ECM_PREVIOUS='{}'
  if [[ -f "$PROJECT_LOCK" ]]; then
    ECM_PREVIOUS="$(yaml_to_json "$PROJECT_LOCK" 2>/dev/null | jq -ce '.context | objects' 2>/dev/null)" || ECM_PREVIOUS='{}'
  fi
  # Older locks only stored the red fraction. Their default window was 200k.
  local values
  values="$(jq -r '
    (.thresholds.red // 0.75) as $red |
    [(if .compactthreshold_managed == true then ($red*100+0.000001 | floor) else "none" end),
     (if .codex_autocompact_managed == true then
        (.per_host.codex.auto_compact_tokens // ($red*200000+0.000001 | floor))
      else "none" end),
     (.statusline_managed == true)] | @tsv' <<< "$ECM_PREVIOUS")"
  IFS=$'\t' read -r ECM_PREV_CLAUDE ECM_PREV_CODEX ECM_PREV_HUD <<< "$values"
}

# Only the canonical, root-level line is ours. Keep all table-scoped settings,
# comments, and similarly named keys intact. An empty replacement removes it.
ecm_rewrite_codex_limit() {
  local file="$1" replacement="$2" tmp line
  [[ -w "$file" && "$ECM_PREV_CODEX" =~ ^[0-9]+$ ]] || return 1
  line="$(awk '/^[[:space:]]*\[/ {exit}
    /^model_auto_compact_token_limit = [0-9]+$/ {print $3; exit}' "$file")"
  [[ "$line" == "$ECM_PREV_CODEX" ]] || return 1
  tmp="$(mktemp "$file.XXXXXX")" || return 1
  if awk -v old="$line" -v new="$replacement" '
    !done && $0 == "model_auto_compact_token_limit = " old {
      if (new != "") print "model_auto_compact_token_limit = " new
      done=1; next
    } {print}' "$file" > "$tmp" && mv "$tmp" "$file"; then
    return 0
  fi
  rm -f "$tmp"
  return 1
}

ecm_cursor_header() {
  printf '%s\n' '---' 'description: Eidolons context policy — static floor, refreshed at install time only.' 'alwaysApply: true' '---' ''
}

# Check only the generated block, so edits to surrounding user prose survive.
# Legacy installations lack a digest and are identified by their host and heading.
ecm_block_unchanged() {
  local host="$1" file="$2" body expected
  [[ -f "$file" ]] || return 1
  expected="$(jq -er --arg h "$host" '.per_host[$h] | objects | .context_block_sha256 // "legacy"' <<< "$ECM_PREVIOUS")" || return 1
  body="$(awk '
    $0=="<!-- eidolon:ecm-context start -->" {if (started++) exit 1; active=1; next}
    $0=="<!-- eidolon:ecm-context end -->" {if (!active) exit 1; active=0; next}
    active {print}
    END {if (!started || active) exit 1}' "$file")" || return 1
  if [[ "$expected" == legacy ]]; then
    [[ "$body" == '## Context policy (ECM — static '* ]]
  else
    [[ "$expected" == "$(context_sha256_string "$body")" ]]
  fi
}

ecm_write_block() {
  local host="$1" file="$2" body="$3"
  if [[ -f "$file" ]] && grep -qF '<!-- eidolon:ecm-context start -->' "$file" && ! ecm_block_unchanged "$host" "$file"; then
    warn "Preserving edited or unowned ECM block in $file"
    return 0
  fi
  upsert_marker_block "$file" ecm-context "$body"
  context_sha256_string "$body"
}

ecm_remove_managed() {
  [[ "$ECM_PREVIOUS" != '{}' ]] || return 0
  local only="${1:-all}" file=.claude/settings.json tmp host shim
  if [[ "$only" == all || "$only" == claude-code ]] && [[ -f "$file" ]]; then
    tmp="$(mktemp "$file.XXXXXX")" || return 1
    if jq --arg old "$ECM_PREV_CLAUDE" --argjson hud "$ECM_STATUSLINE" --argjson managed "$ECM_PREV_HUD" \
      --arg cmd "$HARNESS_SHIM_CMD_DIR/claude-code-PostToolUse.sh" \
      --arg rel "$HARNESS_SHIM_DIR/claude-code-PostToolUse.sh" '
        if (.compactThreshold | type) == "number" and (.compactThreshold | tostring) == $old then del(.compactThreshold) else . end |
        if $managed and .statusLine == $hud then del(.statusLine) else . end |
        if (.hooks.PostToolUse | type) == "array" then
          .hooks.PostToolUse |= map(
            if (.hooks? | type) == "array" then
              .hooks |= map(select(.command != $cmd and .command != $rel)) | select(.hooks | length > 0)
            else . end) |
          if .hooks.PostToolUse == [] then del(.hooks.PostToolUse) else . end
        else . end' "$file" > "$tmp" && [[ -s "$tmp" ]] && ! cmp -s "$file" "$tmp"; then
      mv "$tmp" "$file"
    else
      rm -f "$tmp"
    fi
  fi
  if [[ "$only" == all || "$only" == codex ]]; then
    ecm_rewrite_codex_limit .codex/config.toml "" || true
    file=.codex/hooks.json
    if [[ -f "$file" ]]; then
      tmp="$(mktemp "$file.XXXXXX")" || return 1
      if jq --arg cmd "$HARNESS_SHIM_DIR/codex-PostToolUse.sh" '
        if (.hooks.PostToolUse | type) == "array" then
          .hooks.PostToolUse |= map(
            if .command? == $cmd then empty
            elif (.hooks? | type) == "array" then
              .hooks |= map(select(.command? != $cmd)) | select(.hooks | length > 0)
            else . end)
        else . end' "$file" > "$tmp" && [[ -s "$tmp" ]] && ! cmp -s "$file" "$tmp"; then
        mv "$tmp" "$file"
      else
        rm -f "$tmp"
      fi
    fi
  fi
  for host in claude-code codex; do
    [[ "$only" == all || "$only" == "$host" ]] || continue
    shim="$HARNESS_SHIM_DIR/$host-PostToolUse.sh"
    if [[ -f "$shim" ]] && grep -qF "# Eidolons ECM shim — $host PostToolUse" "$shim"; then
      rm -f "$shim"
    fi
  done
  file=.github/copilot-instructions.md
  if [[ "$only" == all || "$only" == copilot ]] && ecm_block_unchanged copilot "$file"; then remove_marker_block "$file" ecm-context; fi
  file=.cursor/rules/eidolons-context.mdc
  if [[ "$only" == all || "$only" == cursor ]] && ecm_block_unchanged cursor "$file"; then
    remove_marker_block "$file" ecm-context
    if cmp -s "$file" <(ecm_cursor_header); then rm -f "$file"; fi
  fi
}
