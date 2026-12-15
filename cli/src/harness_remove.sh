#!/usr/bin/env bash
# cli/src/harness_remove.sh — eidolons harness remove
# ═══════════════════════════════════════════════════════════════════════════
#
# Reverses `eidolons harness install`:
#   - Removes .eidolons/harness/hooks/ shim files
#   - Removes only our hook entries from .claude/settings.json (jq-filter)
#   - Removes only our hook handlers from .codex/hooks.json
#   - Removes the harness: key from eidolons.lock
#
# ECM P2 Track E (removal parity, AC-RM-1..6) additionally reverses ECM's own
# writes, fixing two P1 gaps plus the new P2 per-host surfaces:
#   - Strips 'compactThreshold' from .claude/settings.json (P1 gap, AC-RM-1)
#   - Strips 'context:' from eidolons.lock entirely (P1 gap, AC-RM-2)
#   - Strips the managed 'model_auto_compact_token_limit' line from
#     .codex/config.toml, when lock-recorded as managed=true (AC-RM-3)
#   - Strips the copilot ecm-context marker block from
#     .github/copilot-instructions.md, siblings preserved (AC-RM-4)
#   - Removes the cursor ECM static floor .cursor/rules/eidolons-context.mdc
#     (AC-RM-5)
#
# ecm-statusline-rollout additionally strips the 'statusLine' key from
# .claude/settings.json — ONLY when lock-recorded as
# context.statusline_managed=true (AC-SL-4); a foreign statusLine
# (statusline_managed=false) is left byte-unchanged (AC-SL-5), same
# don't-clobber-aware discipline as compactThreshold above.
# All ECM removal is managed-flag-aware (don't-clobber-aware): a foreign
# pre-existing value we never wrote is left untouched, mirroring install's
# own don't-clobber semantics.
#
# Spec R2 (FINDING-1): only eidolons-written entries are removed from hooks
# arrays; entries added by other tools are preserved byte-identically.
# Event keys are deleted only when their array becomes empty.
# The hooks key is deleted only when it becomes an empty object.
#
# Bash 3.2 safe: no declare -A, no ${var,,}, no readarray, no &>>.

set -euo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$SELF_DIR/lib.sh"
. "$SELF_DIR/lib_context.sh"
. "$SELF_DIR/lib_harness_ecm.sh"

HARNESS_SHIM_DIR=".eidolons/harness/hooks"
# The CLAUDE_PROJECT_DIR-anchored command form written by harness_install.sh
# (claude-code only) — a literal, single-quoted string (mirrors
# harness_install.sh's HARNESS_SHIM_CMD_DIR). Removal must recognise BOTH
# this prefix AND the pre-anchor relative prefix below, across every event,
# or an anchored install is silently orphaned by 'harness remove'.
HARNESS_SHIM_CMD_DIR='"$CLAUDE_PROJECT_DIR"/.eidolons/harness/hooks'

usage() {
  cat <<EOF
eidolons harness remove — remove hook shims and settings wiring

Usage: eidolons harness remove [OPTIONS]

Options:
  -h, --help    Show this help

Removes:
  - .eidolons/harness/hooks/*.sh  (shim scripts)
  - Our hook entries from .claude/settings.json (other entries preserved)
  - Our hook handlers from .codex/hooks.json (other entries preserved)
  - harness: key from eidolons.lock
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    *)         die "Unknown option: $1 (see 'eidolons harness remove --help')" ;;
  esac
done

manifest_exists || die "No eidolons.yaml found. Run 'eidolons init' first."

# ── Check harness is installed ─────────────────────────────────────────────
_lock_schema="absent"
if [[ -f "$PROJECT_LOCK" ]]; then
  _lock_schema="$(yaml_to_json "$PROJECT_LOCK" 2>/dev/null \
    | jq -r '.harness.schema_version // "absent"' 2>/dev/null || echo "absent")"
fi

if [[ "$_lock_schema" == "absent" ]]; then
  info "Harness is not installed (no harness: key in eidolons.lock). Nothing to remove."
  exit 0
fi

ecm_read_install
ecm_remove_managed

# ── Remove shim files ──────────────────────────────────────────────────────
if [[ -d "$HARNESS_SHIM_DIR" ]]; then
  # Remove only the shim scripts we manage (matching naming pattern).
  _removed_shims=false
  for _shim in "$HARNESS_SHIM_DIR"/*.sh; do
    [[ -f "$_shim" ]] || continue
    rm -f "$_shim"
    info "  removed shim: $_shim"
    _removed_shims=true
  done
  # Remove directory if now empty.
  rmdir "$HARNESS_SHIM_DIR" 2>/dev/null || true
  if [[ "$_removed_shims" == "true" ]]; then
    ok "Removed harness shim scripts"
  fi
fi

# ── Remove our hook entries from .claude/settings.json ────────────────────
# Spec R2 (FINDING-1): filter each event array to drop only entries whose
# hooks[].command matches our shim paths. Delete an event key only when its
# array becomes empty. Delete the hooks key only when it becomes {}.
# All other keys and entries are preserved byte-identically.
SETTINGS_JSON=".claude/settings.json"
if [[ -f "$SETTINGS_JSON" ]]; then
  if jq empty "$SETTINGS_JSON" 2>/dev/null; then
    _has_hooks="$(jq -r 'if has("hooks") then "yes" else "no" end' "$SETTINGS_JSON" 2>/dev/null || echo "no")"
    if [[ "$_has_hooks" == "yes" ]]; then
      _existing_canonical="$(jq -cS . "$SETTINGS_JSON" 2>/dev/null || echo "")"
      # Our shim commands match either the pre-anchor relative prefix
      # ".eidolons/harness/hooks/claude-code-*.sh" or the CLAUDE_PROJECT_DIR-
      # anchored prefix '"$CLAUDE_PROJECT_DIR"/.eidolons/harness/hooks/claude-code-*.sh'
      # written by harness_install.sh. An entry written under EITHER form must
      # be removed, across every event (UserPromptSubmit, SessionStart,
      # PreToolUse, PostToolUse, Stop) — matching only the old prefix would
      # silently orphan every anchored entry.
      # A matcher group can also contain other tools' handlers.
      _shim_prefix="$HARNESS_SHIM_DIR/"
      _shim_prefix_anchored="$HARNESS_SHIM_CMD_DIR/"
      _tmp="$(mktemp)"
      jq \
        --arg prefix "$_shim_prefix" \
        --arg prefix2 "$_shim_prefix_anchored" \
        '
        def is_ours:
          (.command? // "") | startswith($prefix) or startswith($prefix2);

        # Filter each event array; delete event key if array becomes empty.
        if has("hooks") then
          .hooks = (
            .hooks | to_entries | map(
              .value |= map(
                if (.hooks? | type) == "array" and any(.hooks[]; is_ours) then
                  .hooks |= map(select(is_ours | not)) | select(.hooks | length > 0)
                else . end
              ) |
              select(.value | length > 0)
            ) | from_entries
          ) |
          # Delete hooks key entirely if it becomes an empty object.
          if (.hooks | length) == 0 then del(.hooks) else . end
        else .
        end
        ' "$SETTINGS_JSON" > "$_tmp" 2>/dev/null && mv "$_tmp" "$SETTINGS_JSON" || rm -f "$_tmp"
      _after_canonical="$(jq -cS . "$SETTINGS_JSON" 2>/dev/null || echo "")"
      if [[ "$_existing_canonical" != "$_after_canonical" ]]; then
        ok "Removed eidolons hook entries from .claude/settings.json (other keys preserved)"
      else
        info ".claude/settings.json had no eidolons hook entries to remove"
      fi
    else
      info ".claude/settings.json has no hooks key (already removed or never wired)"
    fi
  else
    warn ".claude/settings.json is not valid JSON — skipping hooks removal"
  fi
fi

# ── Remove our Codex handlers, preserving Esuna and other project hooks ──
CODEX_HOOKS=".codex/hooks.json"
if [[ -f "$CODEX_HOOKS" && ! -L "$CODEX_HOOKS" ]]; then
  # The installer can also create empty PreToolUse and PostToolUse arrays.
  # Clean those up only when this file actually contained one of our shims.
  if ! _codex_json="$(jq -s -L "$SELF_DIR" --arg dir "$HARNESS_SHIM_DIR" '
    include "codex_hooks";
    if length != 1 or (.[0] | type) != "object" then error("invalid hooks file") else .[0] end |
    select((.hooks | type) == "object") |
    . as $before |
    ["UserPromptSubmit", "SessionStart", "PreToolUse", "PostToolUse"] as $events |
    reduce $events[] as $event (.;
      if (.hooks[$event] | type) == "array" then
        .hooks[$event] |= remove_owned("\($dir)/codex-\($event).sh")
      else . end) |
    select(. != $before) |
    del(.hooks[$events[]] | select(. == [])) |
    if .hooks == {} then del(.hooks) else . end
  ' "$CODEX_HOOKS" 2>/dev/null)"; then
    warn "Could not read .codex/hooks.json — leaving unchanged"
  elif [[ "$_codex_json" == '{}' ]]; then
    rm -f "$CODEX_HOOKS"
    ok "Removed .codex/hooks.json (no remaining hooks)"
  elif [[ -n "$_codex_json" ]]; then
    _tmp="$(mktemp "$CODEX_HOOKS.XXXXXX")"
    printf '%s\n' "$_codex_json" > "$_tmp"
    mv "$_tmp" "$CODEX_HOOKS"
    ok "Removed Eidolons handlers from .codex/hooks.json"
  fi
fi

# ── Remove eidolons sessionStart from .cursor/hooks.json ──────────────────
# Preserve foreign hooks/events. Delete sessionStart when empty; delete hooks
# when empty; remove the file only when it becomes an empty {version} object
# with no other keys of substance (or empty hooks + only version).
CURSOR_HOOKS=".cursor/hooks.json"
_cursor_ss="$HARNESS_SHIM_DIR/cursor-SessionStart.sh"
if [[ -f "$CURSOR_HOOKS" ]]; then
  if jq empty "$CURSOR_HOOKS" 2>/dev/null; then
    _cursor_before="$(jq -cS . "$CURSOR_HOOKS" 2>/dev/null || echo "")"
    _cursor_tmp="$(mktemp)"
    if jq --arg ss "$_cursor_ss" '
        .hooks = (.hooks // {}) |
        .hooks.sessionStart = ((.hooks.sessionStart // []) | map(select(.command != $ss))) |
        if ((.hooks.sessionStart // []) | length) == 0 then .hooks |= del(.sessionStart) else . end |
        if (.hooks | length) == 0 then del(.hooks) else . end
      ' "$CURSOR_HOOKS" > "$_cursor_tmp" 2>/dev/null; then
      _cursor_after="$(jq -cS . "$_cursor_tmp" 2>/dev/null || echo "")"
      # Drop file if only version remains (or empty object).
      _cursor_only_version="$(jq -e 'keys == ["version"] or keys == []' "$_cursor_tmp" >/dev/null 2>&1 && echo yes || echo no)"
      if [[ "$_cursor_only_version" == "yes" ]]; then
        rm -f "$CURSOR_HOOKS" "$_cursor_tmp"
        ok "Removed .cursor/hooks.json (no remaining hooks)"
      elif [[ "$_cursor_before" != "$_cursor_after" ]]; then
        mv "$_cursor_tmp" "$CURSOR_HOOKS"
        ok "Removed eidolons sessionStart from .cursor/hooks.json (foreign hooks preserved)"
      else
        rm -f "$_cursor_tmp"
        info ".cursor/hooks.json had no eidolons sessionStart entry to remove"
      fi
    else
      rm -f "$_cursor_tmp"
      warn ".cursor/hooks.json merge-remove failed — leaving unchanged (fail-open)"
    fi
  else
    warn ".cursor/hooks.json is not valid JSON — skipping hooks removal"
  fi
fi

# ── Remove .github/hooks/eidolons.json (copilot sessionStart adapter) ────
COPILOT_HOOKS_FILE=".github/hooks/eidolons.json"
if [[ -f "$COPILOT_HOOKS_FILE" ]]; then
  rm -f "$COPILOT_HOOKS_FILE"
  rmdir ".github/hooks" 2>/dev/null || true
  ok "Removed .github/hooks/eidolons.json"
fi

# ── Remove opencode advisory plugin (strict R18/R-plugin) ────────────────
OPENCODE_PLUGIN=".opencode/plugins/eidolons.js"
if [[ -f "$OPENCODE_PLUGIN" ]]; then
  rm -f "$OPENCODE_PLUGIN"
  rmdir ".opencode/plugins" 2>/dev/null || true
  ok "Removed .opencode/plugins/eidolons.js"
fi

# ── Remove harness: key from eidolons.lock (awk — FINDING-3 fix) ─────────
if [[ -f "$PROJECT_LOCK" ]]; then
  # awk: suppress lines from /^harness:/ until next top-level key or EOF.
  _lock_no_harness="$(awk '
    /^harness:/ { skip=1; next }
    skip && /^[^[:space:]]/ { skip=0 }
    !skip { print }
  ' "$PROJECT_LOCK")"
  printf '%s\n' "$_lock_no_harness" > "$PROJECT_LOCK"
  ok "Removed harness: key from eidolons.lock"
fi

# ── ECM P2 Track E: remove context: key from eidolons.lock (P1 gap, AC-RM-2) ──
# Same awk skip-block idiom as harness: above. Unconditional (unlike the
# managed-flag-aware removals above): the context: key itself is fully
# eidolons-owned the moment it exists (ECM's opt-in gate controls whether it
# gets WRITTEN, not whether removal is allowed to clean it up).
if [[ -f "$PROJECT_LOCK" ]] && grep -q '^context:' "$PROJECT_LOCK" 2>/dev/null; then
  _lock_no_context="$(awk '
    /^context:/ { skip=1; next }
    skip && /^[^[:space:]]/ { skip=0 }
    !skip { print }
  ' "$PROJECT_LOCK")"
  printf '%s\n' "$_lock_no_context" > "$PROJECT_LOCK"
  ok "Removed context: key from eidolons.lock (ECM, AC-RM-2)"
fi

ok "Harness removed."
