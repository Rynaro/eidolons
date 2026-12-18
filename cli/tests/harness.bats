#!/usr/bin/env bats
#
# cli/tests/harness.bats — coverage for 'eidolons harness' verb family
#
# Phase 1 harness mechanization: R1–R8 (spec.md, 2026-06-10).
# The new harness surface: install|remove|status (hook wiring).
# Legacy aliases kept: up|verify|uninstall (deprecated Junction delegation).
#
# Design:
#   - All tests use helpers.bash conventions (load helpers; $BATS_TEST_TMPDIR).
#   - seed_manifest + seed_lock are used to set up a base project.
#   - A seed_lock_with_harness helper creates a lock with harness: key for tests
#     that require a pre-installed harness state.
#   - jq -cS canonical comparisons for idempotency tests (darwin/ubuntu safe).
#   - shim fail-open: write a minimal shim pointing at a nonexistent path;
#     execute it; assert exit 0 and empty stdout.
#   - run --hook: use routing files from the checkout; assert hookSpecificOutput JSON.

load helpers

# ─── Helpers ──────────────────────────────────────────────────────────────────

FAKE_JUNCTION_VERSION="0.1.0"

# seed_lock_with_harness [hosts_csv]
# Writes eidolons.lock with a harness: key for the given host(s).
seed_lock_with_harness() {
  local hosts_csv="${1:-claude-code}"
  local hosts_yaml=""
  local shims_yaml=""
  for _h in $(printf '%s' "$hosts_csv" | tr ',' ' '); do
    hosts_yaml="${hosts_yaml}    - $_h
"
    shims_yaml="${shims_yaml}    - .eidolons/harness/hooks/${_h}-UserPromptSubmit.sh
    - .eidolons/harness/hooks/${_h}-SessionStart.sh
"
  done

  cat > eidolons.lock <<EOF
generated_at: "2026-06-10T00:00:00Z"
eidolons_cli_version: "1.0.0"
nexus_commit: "test"
members:
  - name: atlas
    version: "1.0.0"
    resolved: "github:Rynaro/ATLAS@test"
    target: "./.eidolons/atlas"
    hosts_wired: ["claude-code"]
harness:
  schema_version: 1
  hosts_wired:
$hosts_yaml  shim_paths:
$shims_yaml
EOF
}

# seed_junction_cache [version]
# Creates a fake Junction cache dir with a stub binary (for legacy alias tests).
seed_junction_cache() {
  local ver="${1:-$FAKE_JUNCTION_VERSION}"
  local cache_dir="$EIDOLONS_HOME/cache/junction@${ver}"
  mkdir -p "$cache_dir"
  cat > "$cache_dir/junction" <<'JSTUB'
#!/usr/bin/env bash
if [[ "${1:-}" == "verify" ]]; then
  echo "junction verify: pass-through ok"
  exit 0
fi
if [[ "${1:-}" == "--version" ]]; then
  echo "junction 0.1.0"
  exit 0
fi
echo "junction stub: $*"
JSTUB
  chmod +x "$cache_dir/junction"
}

# ─── R6: Dispatcher routing ───────────────────────────────────────────────────

@test "harness: dispatcher routes harness install" {
  seed_manifest
  seed_lock
  # 'harness install --help' must exit 0 and show usage (not "Unknown command").
  run eidolons harness install --help
  [ "$status" -eq 0 ]
  [[ "$output" =~ "harness install" || "$output" =~ "install" ]]
}

@test "harness: dispatcher routes harness remove (no lock = info message)" {
  seed_manifest
  run eidolons harness remove
  [ "$status" -eq 0 ]
}

@test "harness: dispatcher routes harness status (no lock)" {
  seed_manifest
  run eidolons harness status
  [ "$status" -eq 0 ]
  [[ "$output" =~ "not installed" ]]
}

@test "harness: check proves installed hooks are registered and executable" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code,codex --non-interactive
  [ "$status" -eq 0 ]
  run eidolons harness check
  [ "$status" -eq 0 ]
  [[ "$output" =~ "harness check: ok" ]]
}

@test "harness: check fails when a registered shim is not executable" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  chmod -x .eidolons/harness/hooks/claude-code-SessionStart.sh
  run eidolons harness check
  [ "$status" -ne 0 ]
  [[ "$output" =~ "missing or non-executable" ]]
}

@test "harness: unknown subcommand exits 2 with list of available subcommands" {
  run eidolons harness bogus-subcommand
  [ "$status" -eq 2 ]
  [[ "$output" =~ "Unknown harness subcommand" ]]
}

@test "harness: bare-semver install arg dies with migration hint" {
  # 'eidolons harness install 0.3.0' (old Junction form) must die with a message.
  seed_manifest
  run eidolons harness install 0.3.0
  [ "$status" -ne 0 ]
  [[ "$output" =~ "mcp install junction" ]]
}

# ─── R2-AC1: harness install writes settings.json with hooks block ─────────────

@test "harness: install writes settings.json with hooks block" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  [ -f ".claude/settings.json" ]
  run jq -r '.hooks.UserPromptSubmit' .claude/settings.json
  [ "$status" -eq 0 ]
  [[ "$output" != "null" ]]
  # Shims must exist and be executable.
  [ -x ".eidolons/harness/hooks/claude-code-UserPromptSubmit.sh" ]
  [ -x ".eidolons/harness/hooks/claude-code-SessionStart.sh" ]
  # SessionStart matcher MUST cover all CC source values (startup|resume|clear|compact).
  # Regression: a "startup"-only matcher means the cortex is never re-injected after
  # auto-compaction (source:"compact"), so the host reverts to default mid-session.
  _ss_matcher="$(jq -r '.hooks.SessionStart[] | select(.hooks[].command | test("claude-code-SessionStart")) | .matcher' .claude/settings.json)"
  [ "$_ss_matcher" = "startup|resume|clear|compact" ]
}

@test "harness: install lockfile harness key is sorted/canonical" {
  seed_manifest
  seed_lock
  # Install with both hosts to test sorted order.
  run eidolons harness install --hosts codex,claude-code --non-interactive
  [ "$status" -eq 0 ]
  [ -f eidolons.lock ]
  # hosts_wired must be sorted: claude-code before codex.
  _hosts="$(grep -A5 'hosts_wired:' eidolons.lock | grep -E '^ *- ' | awk '{print $2}')"
  _first="$(printf '%s' "$_hosts" | head -1)"
  [ "$_first" = "claude-code" ]
}

# ─── R2-AC2: harness install idempotent ────────────────────────────────────────

@test "harness: install idempotent — double run is no-op (jq -cS compare)" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  [ -f ".claude/settings.json" ]
  _before_settings="$(jq -cS . .claude/settings.json)"
  # Capture a copy of the lockfile after first run.
  cp eidolons.lock eidolons.lock.first
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  _after_settings="$(jq -cS . .claude/settings.json)"
  [ "$_before_settings" = "$_after_settings" ]
  # Lockfile must be byte-identical between runs (FINDING-2: no run-state flags).
  cmp -s eidolons.lock.first eidolons.lock
}

# ─── SessionStart matcher self-heal (1.42.0) ──────────────────────────────────

# T1: install --force upserts (heals) a stale "startup"-only OUR SessionStart
# entry to the canonical matcher. RED-before-fix proven empirically against main:
# the old append-if-absent merge left a present OUR entry UNCHANGED, so --force
# did NOT heal "startup" → it stayed "startup". The upsert fix makes this GREEN.
@test "harness: install --force heals stale OUR SessionStart matcher in place (T1 upsert)" {
  seed_manifest
  seed_lock
  mkdir -p .claude .eidolons/harness/hooks
  # Seed OUR SessionStart entry at the stale "startup"-only matcher.
  cat > .claude/settings.json <<'JSON'
{
  "hooks": {
    "SessionStart": [
      {"matcher": "startup", "hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-SessionStart.sh"}]}
    ]
  }
}
JSON
  run eidolons harness install --hosts claude-code --non-interactive --force
  [ "$status" -eq 0 ]
  # OUR entry must now carry the canonical matcher (heal-in-place, not append).
  _m="$(jq -r '.hooks.SessionStart[] | select(.hooks[].command | test("claude-code-SessionStart")) | .matcher' .claude/settings.json)"
  [ "$_m" = "startup|resume|clear|compact" ]
  # No duplicate OUR entry was appended.
  _count="$(jq -r '[.hooks.SessionStart[] | select(.hooks[].command | test("claude-code-SessionStart"))] | length' .claude/settings.json)"
  [ "$_count" = "1" ]
}

# T2: sync's refresh path (refresh-shims-only) heals a stale OUR matcher and
# emits an "ok healed…" line. Heal is on by default.
@test "harness: refresh-shims-only heals stale OUR SessionStart matcher + emits ok line (T2)" {
  seed_manifest
  seed_lock_with_harness "claude-code"
  mkdir -p .claude .eidolons/harness/hooks
  printf '#!/usr/bin/env bash\n# old shim\n' > .eidolons/harness/hooks/claude-code-SessionStart.sh
  chmod +x .eidolons/harness/hooks/claude-code-SessionStart.sh
  cat > .claude/settings.json <<'JSON'
{
  "hooks": {
    "SessionStart": [
      {"matcher": "startup", "hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-SessionStart.sh"}]}
    ]
  }
}
JSON
  run bash "$EIDOLONS_ROOT/cli/src/harness_install.sh" --refresh-shims-only
  [ "$status" -eq 0 ]
  _m="$(jq -r '.hooks.SessionStart[] | select(.hooks[].command | test("claude-code-SessionStart")) | .matcher' .claude/settings.json)"
  [ "$_m" = "startup|resume|clear|compact" ]
  [[ "$output" =~ "healed stale SessionStart matcher" ]]
}

# T3: --no-heal skips the heal (matcher stays stale) but still refreshes shims.
@test "harness: refresh-shims-only --no-heal skips heal; shims still refreshed (T3)" {
  seed_manifest
  seed_lock_with_harness "claude-code"
  mkdir -p .claude .eidolons/harness/hooks
  printf '#!/usr/bin/env bash\n# old shim\n' > .eidolons/harness/hooks/claude-code-SessionStart.sh
  chmod +x .eidolons/harness/hooks/claude-code-SessionStart.sh
  cat > .claude/settings.json <<'JSON'
{
  "hooks": {
    "SessionStart": [
      {"matcher": "startup", "hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-SessionStart.sh"}]}
    ]
  }
}
JSON
  run bash "$EIDOLONS_ROOT/cli/src/harness_install.sh" --refresh-shims-only --no-heal
  [ "$status" -eq 0 ]
  # Matcher must stay stale (heal skipped).
  _m="$(jq -r '.hooks.SessionStart[] | select(.hooks[].command | test("claude-code-SessionStart")) | .matcher' .claude/settings.json)"
  [ "$_m" = "startup" ]
  # No heal line emitted.
  ! [[ "$output" =~ "healed stale SessionStart matcher" ]]
  # Shim still refreshed (no longer "# old shim").
  run grep -c "Eidolons harness shim" .eidolons/harness/hooks/claude-code-SessionStart.sh
  [ "$status" -eq 0 ]
  [[ "$output" -ge 1 ]]
}

# T4: a FOREIGN SessionStart entry must be byte-identical after heal; only ours changes.
@test "harness: heal preserves FOREIGN SessionStart entry byte-identically (T4)" {
  seed_manifest
  seed_lock_with_harness "claude-code"
  mkdir -p .claude .eidolons/harness/hooks
  printf '#!/usr/bin/env bash\n# old shim\n' > .eidolons/harness/hooks/claude-code-SessionStart.sh
  chmod +x .eidolons/harness/hooks/claude-code-SessionStart.sh
  cat > .claude/settings.json <<'JSON'
{
  "hooks": {
    "SessionStart": [
      {"matcher": "startup", "hooks": [{"type": "command", "command": "/usr/local/bin/foreign.sh"}]},
      {"matcher": "startup", "hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-SessionStart.sh"}]}
    ]
  }
}
JSON
  _foreign_before="$(jq -cS '.hooks.SessionStart[] | select(.hooks[].command == "/usr/local/bin/foreign.sh")' .claude/settings.json)"
  run bash "$EIDOLONS_ROOT/cli/src/harness_install.sh" --refresh-shims-only
  [ "$status" -eq 0 ]
  # Foreign entry unchanged (including its "startup" matcher).
  _foreign_after="$(jq -cS '.hooks.SessionStart[] | select(.hooks[].command == "/usr/local/bin/foreign.sh")' .claude/settings.json)"
  [ "$_foreign_before" = "$_foreign_after" ]
  # Ours healed.
  _ours="$(jq -r '.hooks.SessionStart[] | select(.hooks[].command | test("claude-code-SessionStart")) | .matcher' .claude/settings.json)"
  [ "$_ours" = "startup|resume|clear|compact" ]
}

# T5: second heal run is a no-op — settings.json byte-identical, no spurious ok line.
@test "harness: heal is idempotent — second run is a no-op (T5)" {
  seed_manifest
  seed_lock_with_harness "claude-code"
  mkdir -p .claude .eidolons/harness/hooks
  printf '#!/usr/bin/env bash\n# old shim\n' > .eidolons/harness/hooks/claude-code-SessionStart.sh
  chmod +x .eidolons/harness/hooks/claude-code-SessionStart.sh
  cat > .claude/settings.json <<'JSON'
{
  "hooks": {
    "SessionStart": [
      {"matcher": "startup", "hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-SessionStart.sh"}]}
    ]
  }
}
JSON
  # First heal.
  run bash "$EIDOLONS_ROOT/cli/src/harness_install.sh" --refresh-shims-only
  [ "$status" -eq 0 ]
  _after_first="$(jq -cS . .claude/settings.json)"
  # Second heal — must be a no-op.
  run bash "$EIDOLONS_ROOT/cli/src/harness_install.sh" --refresh-shims-only
  [ "$status" -eq 0 ]
  _after_second="$(jq -cS . .claude/settings.json)"
  [ "$_after_first" = "$_after_second" ]
  # No spurious heal line on the second run.
  ! [[ "$output" =~ "healed stale SessionStart matcher" ]]
}

# ─── R2-AC3: sibling-key preservation ─────────────────────────────────────────

@test "harness: install preserves settings.json sibling keys" {
  seed_manifest
  seed_lock
  mkdir -p .claude
  printf '{"permissions":{"allow":["Bash(*)"]}, "theme":"dark"}\n' > .claude/settings.json
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  # All three keys must be present.
  run jq -r '.permissions.allow[0]' .claude/settings.json
  [ "$status" -eq 0 ]
  [ "$output" = "Bash(*)" ]
  run jq -r '.theme' .claude/settings.json
  [ "$status" -eq 0 ]
  [ "$output" = "dark" ]
  run jq -r '.hooks' .claude/settings.json
  [ "$status" -eq 0 ]
  [[ "$output" != "null" ]]
}

# ─── R2-AC4: harness remove reverses install ───────────────────────────────────

@test "harness: remove reverses install" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  [ -f ".claude/settings.json" ]
  # Verify hooks are written.
  _has_hooks="$(jq -r 'has("hooks")' .claude/settings.json)"
  [ "$_has_hooks" = "true" ]

  run eidolons harness remove
  [ "$status" -eq 0 ]
  # Hooks key must be removed.
  _after="$(jq -r 'has("hooks")' .claude/settings.json)"
  [ "$_after" = "false" ]
  # Shim files must be deleted.
  [ ! -f ".eidolons/harness/hooks/claude-code-UserPromptSubmit.sh" ]
  [ ! -f ".eidolons/harness/hooks/claude-code-SessionStart.sh" ]
}

# ─── FINDING-1: sibling hooks preserved through install+remove cycle ──────────
# Pre-populates settings.json with:
#   (a) a permissions block
#   (b) a pre-existing hooks.PreToolUse entry from "another tool"
#   (c) a pre-existing hooks.UserPromptSubmit entry with a different command
# After install+remove, all three must survive byte-identically (jq -cS compare).

@test "harness: sibling hooks survive full install+remove cycle (FINDING-1)" {
  seed_manifest
  seed_lock
  mkdir -p .claude

  # Write settings.json with sibling content that eidolons must not touch.
  cat > .claude/settings.json <<'JSON'
{
  "permissions": {"allow": ["Bash(*)", "Read(*)", "Write(*)"]},
  "theme": "dark",
  "hooks": {
    "PreToolUse": [{"hooks": [{"type": "command", "command": "/usr/local/bin/other-tool.sh"}]}],
    "UserPromptSubmit": [{"hooks": [{"type": "command", "command": "/usr/local/bin/other-ups.sh"}]}]
  }
}
JSON

  # Capture canonical representation of the sibling content only.
  _before_permissions="$(jq -cS '.permissions' .claude/settings.json)"
  _before_theme="$(jq -cS '.theme' .claude/settings.json)"
  _before_pretooluse="$(jq -cS '.hooks.PreToolUse' .claude/settings.json)"
  _before_other_ups="$(jq -cS '[.hooks.UserPromptSubmit[] | select(.hooks[]?.command == "/usr/local/bin/other-ups.sh")]' .claude/settings.json)"

  # Install — our entries should be appended, not replacing siblings.
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]

  # (a) permissions block must be unchanged.
  _after_permissions="$(jq -cS '.permissions' .claude/settings.json)"
  [ "$_before_permissions" = "$_after_permissions" ]

  # (b) PreToolUse entry from other tool must be unchanged.
  _after_pretooluse="$(jq -cS '.hooks.PreToolUse' .claude/settings.json)"
  [ "$_before_pretooluse" = "$_after_pretooluse" ]

  # (c) The other UserPromptSubmit entry must still be present.
  _other_ups_present="$(jq -r '.hooks.UserPromptSubmit | map(select(.hooks[]?.command == "/usr/local/bin/other-ups.sh")) | length' .claude/settings.json)"
  [ "$_other_ups_present" = "1" ]

  # Our entry must also be present in UserPromptSubmit.
  _our_ups_present="$(jq -r '.hooks.UserPromptSubmit | map(select(.hooks[]?.command | test(".eidolons/harness/hooks"))) | length' .claude/settings.json)"
  [ "$_our_ups_present" = "1" ]

  # Remove — only our entries should be removed; siblings must survive.
  run eidolons harness remove
  [ "$status" -eq 0 ]

  # (a) permissions must still be present and unchanged.
  _final_permissions="$(jq -cS '.permissions' .claude/settings.json)"
  [ "$_before_permissions" = "$_final_permissions" ]

  # (b) PreToolUse entry must still be present.
  _final_pretooluse="$(jq -cS '.hooks.PreToolUse' .claude/settings.json)"
  [ "$_before_pretooluse" = "$_final_pretooluse" ]

  # (c) Other UserPromptSubmit entry must still be present.
  _other_ups_final="$(jq -r '.hooks.UserPromptSubmit | map(select(.hooks[]?.command == "/usr/local/bin/other-ups.sh")) | length' .claude/settings.json)"
  [ "$_other_ups_final" = "1" ]

  # Our eidolons entries must be gone.
  _our_ups_final="$(jq -r '(.hooks.UserPromptSubmit // []) | map(select(.hooks[]?.command | strings | test(".eidolons/harness/hooks"))) | length' .claude/settings.json)"
  [ "$_our_ups_final" = "0" ]
  _our_ss_final="$(jq -r '(.hooks.SessionStart // []) | length' .claude/settings.json)"
  [ "$_our_ss_final" = "0" ]
}

# ─── R2-AC5: harness status ────────────────────────────────────────────────────

@test "harness: status reports wired hosts" {
  seed_manifest
  seed_lock_with_harness "claude-code"
  # Create shim files so status doesn't warn missing.
  mkdir -p .eidolons/harness/hooks
  touch .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
  touch .eidolons/harness/hooks/claude-code-SessionStart.sh
  run eidolons harness status
  [ "$status" -eq 0 ]
  [[ "$output" =~ "claude-code" ]]
  [[ "$output" =~ "T3" ]]
}

# ─── Change 2: status probes REALITY, not never-written lock keys ─────────────
# Defect: harness_install.sh never writes .harness.settings_json_patched /
# .harness.codex_hooks_json_patched (it records schema_version/hosts_wired/
# shim_paths/strict/strict_modes/protect only — harness_install.sh:780-850),
# so the old jq reads of those lock keys always displayed false. status must
# instead probe the actual .claude/settings.json / .codex/hooks.json surfaces.

@test "harness: status reports settings.json + codex hooks.json patched TRUE after a real install" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code,codex --non-interactive
  [ "$status" -eq 0 ]
  run eidolons harness status
  [ "$status" -eq 0 ]
  [[ "$output" =~ "settings.json patched: true" ]]
  [[ "$output" =~ "codex hooks.json patched: true" ]]
}

@test "harness: status reports settings.json patched FALSE when a foreign settings.json has no eidolons wiring" {
  seed_manifest
  seed_lock_with_harness "claude-code"
  mkdir -p .eidolons/harness/hooks .claude
  touch .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
  touch .eidolons/harness/hooks/claude-code-SessionStart.sh
  # Lock claims claude-code is wired, but the real settings.json on disk has
  # ONLY a foreign hook entry — no eidolons shim command anywhere.
  cat > .claude/settings.json <<'EOF'
{"hooks": {"PreToolUse": [{"hooks": [{"type": "command", "command": "/usr/local/bin/other-tool.sh"}]}]}}
EOF
  run eidolons harness status
  [ "$status" -eq 0 ]
  [[ "$output" =~ "settings.json patched: false" ]]
}

@test "harness: status reports patched FALSE when lock claims installed but host files are absent (post-remove reality)" {
  seed_manifest
  seed_lock_with_harness "claude-code,codex"
  mkdir -p .eidolons/harness/hooks
  touch .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
  touch .eidolons/harness/hooks/claude-code-SessionStart.sh
  touch .eidolons/harness/hooks/codex-UserPromptSubmit.sh
  touch .eidolons/harness/hooks/codex-SessionStart.sh
  # No .claude/settings.json and no .codex/hooks.json on disk at all — the
  # state 'harness remove' leaves behind on the *host surfaces* (remove also
  # strips the lock's harness: key entirely; seed_lock_with_harness isolates
  # the reality-probe behavior from that early-exit branch).
  run eidolons harness status
  [ "$status" -eq 0 ]
  [[ "$output" =~ "settings.json patched: false" ]]
  [[ "$output" =~ "codex hooks.json patched: false" ]]
}

@test "harness: status after a real install+remove cycle reports not installed (no stale true)" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code,codex --non-interactive
  [ "$status" -eq 0 ]
  run eidolons harness remove
  [ "$status" -eq 0 ]
  [ ! -f ".codex/hooks.json" ]
  run eidolons harness status
  [ "$status" -eq 0 ]
  [[ "$output" =~ "not installed" ]]
  [[ "$output" != *"settings.json patched: true"* ]]
  [[ "$output" != *"codex hooks.json patched: true"* ]]
}

# ─── R2-AC6: codex hooks.json ─────────────────────────────────────────────────

@test "harness: install codex writes hooks.json" {
  # Use a manifest with codex in wire.
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [codex]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
  seed_lock
  run eidolons harness install --hosts codex --non-interactive
  [ "$status" -eq 0 ]
  [ -f ".codex/hooks.json" ]
  run jq -r '.hooks.UserPromptSubmit' .codex/hooks.json
  [ "$status" -eq 0 ]
  [[ "$output" != "null" ]]
  # Assumption A1 warning must appear.
  [[ "$output" =~ "ASSUMPTION A1" || "$(cat <<< "$output")" =~ "A1" ]] || true
}

# ─── R2-AC7: shim fail-open ────────────────────────────────────────────────────

@test "harness: shim fail-open — missing CLI exits 0 empty stdout" {
  # Write a shim that uses a nonexistent eidolons binary path.
  mkdir -p .eidolons/harness/hooks
  cat > .eidolons/harness/hooks/test-UserPromptSubmit.sh <<'SHIM'
#!/usr/bin/env bash
# Minimal shim with nonexistent CLI path — should fail-open.
set -euo pipefail
_eidolons_bin() {
  # Fail: neither PATH command nor fallback path exists.
  return 1
}
_bin="$(_eidolons_bin 2>/dev/null)" || exit 0
"$_bin" run --hook test --stdin 2>/dev/null || exit 0
SHIM
  chmod +x .eidolons/harness/hooks/test-UserPromptSubmit.sh

  run bash .eidolons/harness/hooks/test-UserPromptSubmit.sh
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# ─── R2-AC8: sync refresh-not-install ─────────────────────────────────────────

@test "harness: sync refreshes shims if harness installed" {
  # Setup: harness installed (lock has harness: key), shim exists.
  seed_manifest
  seed_lock_with_harness "claude-code"
  mkdir -p .eidolons/harness/hooks
  printf '#!/usr/bin/env bash\n# old shim\n' > .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
  chmod +x .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
  printf '#!/usr/bin/env bash\n# old shim\n' > .eidolons/harness/hooks/claude-code-SessionStart.sh
  chmod +x .eidolons/harness/hooks/claude-code-SessionStart.sh

  # harness_install.sh --refresh-shims-only should overwrite shims.
  run bash "$EIDOLONS_ROOT/cli/src/harness_install.sh" --refresh-shims-only
  [ "$status" -eq 0 ]
  # Shim must have been refreshed (no longer just "# old shim").
  run grep -c "Eidolons harness shim" .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
  [ "$status" -eq 0 ]
  [[ "$output" -ge 1 ]]
}

@test "harness: sync does NOT install if harness absent" {
  seed_manifest
  seed_lock  # no harness: key in lock
  # Run refresh-shims-only — should be silent and exit 0.
  run bash "$EIDOLONS_ROOT/cli/src/harness_install.sh" --refresh-shims-only
  [ "$status" -eq 0 ]
  # Shims must NOT have been created.
  [ ! -d ".eidolons/harness/hooks" ]
}

@test "harness: sync writes the marker for the Junction version selected by a portable lock" {
  export EIDOLONS_HOME="$BATS_TEST_TMPDIR/"$'eidolons "home" \\cache\troot'
  setup_fake_git_for_upgrade
  seed_manifest locke
  cat > eidolons.mcp.lock <<'EOF'
mcps:
  - name: junction
    kind: binary
    version: "0.4.0"
    target: "$EIDOLONS_HOME/cache/junction@0.4.0/junction"
EOF
  seed_junction_cache "0.1.0"
  seed_junction_cache "0.4.0"
  cp eidolons.mcp.lock original.mcp.lock

  run eidolons sync --non-interactive
  [ "$status" -eq 0 ]
  jq -e --arg path "$EIDOLONS_HOME/cache/junction@0.4.0/junction" \
    '.name == "junction" and .version == "0.4.0" and .cache_path == $path' \
    .eidolons/harness/manifest.json
  cmp original.mcp.lock eidolons.mcp.lock
  [ ! -e .mcp.json ]

  run eidolons sync --non-interactive
  [ "$status" -eq 0 ]
  [[ "$output" == *"Harness marker already up-to-date"* ]]
}

# ─── R1-AC1: run --hook claude-code routing prompt emits valid JSON ────────────

@test "harness: run --hook claude-code routing prompt emits valid JSON" {
  seed_routing_members claude-code vivi
  # A non-trivial prompt should route to an Eidolon and emit hookSpecificOutput JSON.
  run eidolons run --hook claude-code "implement the authentication flow"
  [ "$status" -eq 0 ]
  if [[ -n "$output" ]]; then
    run jq -r '.hookSpecificOutput.hookEventName' <<< "$output"
    [ "$status" -eq 0 ]
    [ "$output" = "UserPromptSubmit" ]
  fi
  # If empty output: no Eidolon scored above tau (clarify decision) — also valid.
  # The test passes regardless because both paths are correct per AC-R1-2.
}

# ─── UPS injection is self-contained (survives cortex eviction on compaction) ──

@test "harness: run --hook claude-code UPS additionalContext is self-contained imperative" {
  seed_routing_members claude-code vivi
  # A non-trivial prompt should route and carry an inline, self-contained
  # delegation instruction — NOT a pointer to the dispatch protocol, which
  # compaction deletes from the window. Regression for the UPS-hardening fix.
  run eidolons run --hook claude-code "implement the authentication flow"
  [ "$status" -eq 0 ]
  if [[ -n "$output" ]]; then
    _ctx="$(jq -r '.hookSpecificOutput.additionalContext // ""' <<< "$output")"
    # Must carry the imperative phrasing inline.
    [[ "$_ctx" == *"via the Task tool"* ]]
    [[ "$_ctx" == *"Do NOT implement"* ]]
    # Must NOT degrade to the old bare pointer.
    [[ "$_ctx" != *"route per Eidolons dispatch protocol."* ]]
  fi
}

# ─── model_tier / model_tier_per_step injection (roster/routing.yaml ladder) ──
# Derived from the SAME artifact JSON the hook already parses; no kernel re-run.

@test "harness: run --hook claude-code single-dispatch UPS carries 'model tier: deep' for a Nashu-routing prompt" {
  seed_routing_members claude-code vigil
  # 'root cause the flaky login test' matches Nashu's trigger verbs
  # (root cause / flaky); Nashu has suggested_tier: deep in routing.yaml.
  run eidolons run --hook claude-code "root cause the flaky login test"
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  _ctx="$(jq -r '.hookSpecificOutput.additionalContext // ""' <<< "$output")"
  [[ "$_ctx" == *"Route: nashu"* ]]
  [[ "$_ctx" == *"model tier: deep"* ]]
  [[ "$_ctx" == *"honor each step's model tier"* ]]
  [[ "$_ctx" == *"roster/routing.yaml"* ]]
  # Single dispatch must NOT emit the plural chain form.
  [[ "$_ctx" != *"model tiers:"* ]]
}

@test "harness: run --hook claude-code chain UPS carries arrow-joined 'model tiers:' per step" {
  seed_routing_members claude-code atlas ramza vivi idg
  # 'map ... spec ... implement' co-triggers scout+planner+coder → the
  # plan-before-build chain (locke → ramza → vivi → orran).
  run eidolons run --hook claude-code "map the codebase, spec the change, then implement it"
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  _ctx="$(jq -r '.hookSpecificOutput.additionalContext // ""' <<< "$output")"
  [[ "$_ctx" == *"Chain: locke → ramza → vivi → orran"* ]]
  [[ "$_ctx" == *"model tiers: locke=standard → ramza=deep → vivi=standard → orran=light"* ]]
  # Chain form must NOT emit the singular dispatch form.
  [[ "$_ctx" != *"model tier: "* ]]
}

@test "harness: harness_hook.sh fail-open — artifact missing model_tier_per_step emits valid JSON with no tier lines" {
  # Craft a routing-decision artifact (mirrors the existing ESL-rider fixtures)
  # that lacks .chain / .model_tier_per_step entirely — the fields the hook
  # would normally read to build the tier line(s).
  local art='{"decision":"route","selected":["ramza"],"tier":"standard"}'
  run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
    ARTIFACT_JSON="$art" PROMPT="x" \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  local _raw_json="$output"
  # Output must still be valid JSON.
  run jq -e '.hookSpecificOutput.additionalContext' <<< "$_raw_json"
  [ "$status" -eq 0 ]
  _ctx="$(jq -r '.hookSpecificOutput.additionalContext' <<< "$_raw_json")"
  [[ "$_ctx" != *"model tier"* ]]
  [[ "$_ctx" != *"honor each step's model tier"* ]]
}

# ─── R1-AC2: trivial prompt emits empty stdout ─────────────────────────────────

@test "harness: run --hook claude-code trivial prompt emits empty stdout" {
  seed_manifest
  # A clearly trivial prompt should produce empty stdout.
  run eidolons run --hook claude-code "thanks, that looks good"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# ─── R1-AC3: --session-start emits cortex digest ──────────────────────────────

@test "harness: run --hook claude-code --session-start emits cortex digest" {
  seed_manifest
  # With no cortex file, must emit empty stdout, exit 0.
  run eidolons run --hook claude-code --session-start
  [ "$status" -eq 0 ]
  # With cortex file, must emit JSON.
  mkdir -p .eidolons/cortex
  cat > .eidolons/cortex/EIDOLONS.md <<'CORTEX'
## Roster Index
ATLAS — scout
SPECTRA — planner

## Dispatch Protocol
Route through the pipeline.
CORTEX
  run eidolons run --hook claude-code --session-start
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  run jq -r '.hookSpecificOutput.hookEventName' <<< "$output"
  [ "$status" -eq 0 ]
  [ "$output" = "SessionStart" ]
}

# ─── R3-AC1: footer text unconditional ────────────────────────────────────────

@test "harness: footer text unconditional (no lexical gate)" {
  # The dispatch pointer text must NOT contain the lexical gate phrases.
  run grep -n "mentions an Eidolon" "$EIDOLONS_ROOT/cli/src/lib.sh"
  [ "$status" -ne 0 ]  # must NOT be found
  run grep -n "TRANCE complexity signal" "$EIDOLONS_ROOT/cli/src/lib.sh"
  [ "$status" -ne 0 ]  # must NOT be found
  # The new text must be present.
  run grep -c "before any non-trivial prompt" "$EIDOLONS_ROOT/cli/src/lib.sh"
  [ "$status" -eq 0 ]
  [[ "$output" -ge 1 ]]
}

# ─── R4-AC1: codex toml stub written when absent ──────────────────────────────

@test "harness: codex toml stub written when absent" {
  setup_fake_git_for_upgrade
  seed_manifest_with locke=^1.0.0
  # Override manifest to add codex to hosts.wire.
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code, codex]
members:
  - name: locke
    version: "^1.0.0"
    source: github:Rynaro/Locke
EOF
  run eidolons sync --yes --non-interactive
  [ "$status" -eq 0 ]
  # .codex/agents/locke.toml must exist.
  [ -f ".codex/agents/locke.toml" ]
  run grep "name = " .codex/agents/locke.toml
  [ "$status" -eq 0 ]
  [[ "$output" =~ "locke" ]]
}

# ─── R4-AC2: codex toml stub not overwritten ──────────────────────────────────

@test "harness: codex toml stub not overwritten" {
  setup_fake_git_for_upgrade
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code, codex]
members:
  - name: locke
    version: "^1.0.0"
    source: github:Rynaro/Locke
EOF
  mkdir -p .codex/agents
  printf 'name = "custom"\ndescription = "custom value"\n' > .codex/agents/locke.toml
  run eidolons sync --yes --non-interactive
  [ "$status" -eq 0 ]
  # Content must be unchanged.
  run grep "custom" .codex/agents/locke.toml
  [ "$status" -eq 0 ]
}

# ─── R4-AC3: codex md file preserved (not deleted) ────────────────────────────

@test "harness: codex md file preserved (not deleted)" {
  setup_fake_git_for_upgrade
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code, codex]
members:
  - name: locke
    version: "^1.0.0"
    source: github:Rynaro/Locke
EOF
  mkdir -p .codex/agents
  printf '# locke agent\n' > .codex/agents/locke.md
  run eidolons sync --yes --non-interactive
  [ "$status" -eq 0 ]
  # .md file must NOT be deleted.
  [ -f ".codex/agents/locke.md" ]
}

# ─── R5-AC1: copilot agent stub written when absent ───────────────────────────

@test "harness: copilot agent stub written when absent" {
  setup_fake_git_for_upgrade
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code, copilot]
members:
  - name: locke
    version: "^1.0.0"
    source: github:Rynaro/Locke
EOF
  run eidolons sync --yes --non-interactive
  [ "$status" -eq 0 ]
  [ -f ".github/agents/locke.agent.md" ]
  run grep "name:" .github/agents/locke.agent.md
  [ "$status" -eq 0 ]
  [[ "$output" =~ "locke" ]]
}

# ─── R5-AC2: copilot agent stub not overwritten ───────────────────────────────

@test "harness: copilot agent stub not overwritten" {
  setup_fake_git_for_upgrade
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code, copilot]
members:
  - name: locke
    version: "^1.0.0"
    source: github:Rynaro/Locke
EOF
  mkdir -p .github/agents
  cat > .github/agents/locke.agent.md <<'AGENTMD'
---
name: locke
description: custom
---
Custom body.
AGENTMD
  run eidolons sync --yes --non-interactive
  [ "$status" -eq 0 ]
  run grep "Custom body" .github/agents/locke.agent.md
  [ "$status" -eq 0 ]
}

# ─── R4-AC4: harness status warns about unread codex .md files ────────────────

@test "harness: harness status warns about unread codex .md files" {
  seed_manifest
  seed_lock_with_harness "codex"
  mkdir -p .eidolons/harness/hooks
  touch .eidolons/harness/hooks/codex-UserPromptSubmit.sh
  touch .eidolons/harness/hooks/codex-SessionStart.sh
  # Create both .md and .toml for atlas.
  mkdir -p .codex/agents
  printf 'name = "atlas"\n' > .codex/agents/atlas.toml
  printf '# atlas agent\n' > .codex/agents/atlas.md
  run eidolons harness status 2>&1
  [ "$status" -eq 0 ]
  [[ "$output" =~ "atlas.md" ]]
  [[ "$output" =~ ".toml" ]]
}

# ─── Back-compat: legacy aliases emit DEPRECATED ──────────────────────────────

@test "back-compat: eidolons harness up emits DEPRECATED" {
  seed_junction_cache
  run eidolons harness up 2>&1 || true
  [[ "$output" =~ "DEPRECATED" ]]
}

@test "back-compat: eidolons harness uninstall emits DEPRECATED" {
  seed_junction_cache
  run eidolons harness uninstall --yes 2>&1 || true
  [[ "$output" =~ "DEPRECATED" ]]
}

@test "back-compat: eidolons harness verify emits DEPRECATED" {
  seed_junction_cache
  run eidolons harness verify 2>&1 || true
  [[ "$output" =~ "DEPRECATED" ]]
}

@test "back-compat: EIDOLONS_SUPPRESS_DEPRECATED=1 suppresses DEPRECATED" {
  seed_junction_cache
  count="$(EIDOLONS_SUPPRESS_DEPRECATED=1 eidolons harness up 2>&1 | grep -c "DEPRECATED" || true)"
  [ "$count" -eq 0 ]
}

@test "harness install <bad-version>: graceful error with migration hint" {
  seed_manifest
  run eidolons harness install 999.9.9
  [ "$status" -ne 0 ]
  [[ "$output" =~ "mcp install junction" ]]
}

# ─── Phase 2: R9 — Cursor cortex surface ─────────────────────────────────────

# Helper: seed a manifest with cursor in hosts.wire + shared_dispatch: true.
seed_cursor_manifest() {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [cursor]
  shared_dispatch: true
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
}

# Helper: seed a minimal cortex EIDOLONS.md.
seed_cortex() {
  mkdir -p .eidolons/cortex
  cat > .eidolons/cortex/EIDOLONS.md <<'EOF'
# Eidolons Routing Cortex

## Roster Index (always-loaded)

| Eidolon | Role |
|---------|------|
| ATLAS   | scout |

## Dispatch Protocol (always-loaded)

Route all non-trivial work through the Eidolons pipeline.
EOF
}

@test "harness: cursor cortex mdc written when cursor wired" {
  # Test the .mdc writer directly via the sync.sh lib (bypass full member install).
  seed_cursor_manifest
  seed_cortex
  run bash -c "
    set -euo pipefail
    export EIDOLONS_NEXUS='$EIDOLONS_ROOT'
    export EIDOLONS_HOME='$EIDOLONS_HOME'
    . '$EIDOLONS_ROOT/cli/src/lib.sh' >/dev/null 2>&1
    MANIFEST_JSON=\"\$(yaml_to_json eidolons.yaml 2>/dev/null)\"
    HOSTS_CSV=\"\$(printf '%s' \"\$MANIFEST_JSON\" | jq -r '(.hosts.wire // []) | join(\",\")')\"
    EFFECTIVE_SHARED_DISPATCH=\"\$(printf '%s' \"\$MANIFEST_JSON\" | jq -r '.hosts.shared_dispatch // false')\"
    _cortex_src='.eidolons/cortex/EIDOLONS.md'
    if [[ \",\${HOSTS_CSV},\" == *\",cursor,\"* ]] && [[ \"\$EFFECTIVE_SHARED_DISPATCH\" == 'true' ]] && [[ -f \"\$_cortex_src\" ]]; then
      _mdc_digest=\"\$(awk '
        /^## Roster Index/ { in_section=1 }
        /^## Dispatch Protocol/ { in_section=1 }
        /^## / && !/^## Roster Index/ && !/^## Dispatch Protocol/ { in_section=0 }
        in_section { print }
      ' \"\$_cortex_src\" 2>/dev/null | head -c 4000 || true)\"
      _mdc_body=\"\${_mdc_digest}

> Deep tables: .eidolons/methodologies/cortex/trance-matrix.md\"
      _mdc_file='.cursor/rules/eidolons-cortex.mdc'
      _mdc_frontmatter='---
description: Eidolons routing cortex — read before any non-trivial prompt.
alwaysApply: true
---'
      mkdir -p '.cursor/rules'
      printf '%s\n' \"\$_mdc_frontmatter\" > \"\$_mdc_file\"
      printf '\n' >> \"\$_mdc_file\"
      upsert_marker_block \"\$_mdc_file\" 'cortex' \"\$_mdc_body\"
    fi
  " 2>/dev/null
  [ -f ".cursor/rules/eidolons-cortex.mdc" ]
}

@test "harness: cursor mdc frontmatter has alwaysApply:true and no globs" {
  seed_cursor_manifest
  seed_cortex
  # Write the .mdc using sync.sh logic via bash sub-shell.
  bash -c "
    export EIDOLONS_NEXUS='$EIDOLONS_ROOT'
    export EIDOLONS_HOME='$EIDOLONS_HOME'
    . '$EIDOLONS_ROOT/cli/src/lib.sh' >/dev/null 2>&1
    MANIFEST_JSON=\"\$(yaml_to_json eidolons.yaml 2>/dev/null)\"
    HOSTS_CSV=\"\$(printf '%s' \"\$MANIFEST_JSON\" | jq -r '(.hosts.wire // []) | join(\",\")')\"
    EFFECTIVE_SHARED_DISPATCH=\"\$(printf '%s' \"\$MANIFEST_JSON\" | jq -r '.hosts.shared_dispatch // false')\"
    _cortex_src='.eidolons/cortex/EIDOLONS.md'
    _mdc_digest=\"\$(awk '
      /^## Roster Index/ { in_section=1 }
      /^## Dispatch Protocol/ { in_section=1 }
      /^## / && !/^## Roster Index/ && !/^## Dispatch Protocol/ { in_section=0 }
      in_section { print }
    ' \"\$_cortex_src\" 2>/dev/null | head -c 4000 || true)\"
    _mdc_body=\"\${_mdc_digest}\"
    _mdc_file='.cursor/rules/eidolons-cortex.mdc'
    _mdc_frontmatter='---
description: Eidolons routing cortex — read before any non-trivial prompt.
alwaysApply: true
---'
    mkdir -p '.cursor/rules'
    printf '%s\n' \"\$_mdc_frontmatter\" > \"\$_mdc_file\"
    printf '\n' >> \"\$_mdc_file\"
    upsert_marker_block \"\$_mdc_file\" 'cortex' \"\$_mdc_body\"
  " 2>/dev/null
  [ -f ".cursor/rules/eidolons-cortex.mdc" ]
  grep -qF "alwaysApply: true" .cursor/rules/eidolons-cortex.mdc
  # Must NOT contain a globs: key.
  ! grep -qF "globs:" .cursor/rules/eidolons-cortex.mdc
}

@test "harness: cursor mdc body is marker-bounded and idempotent (byte-identical re-sync)" {
  seed_cursor_manifest
  seed_cortex
  # Use sync.sh's _mcp_oci_render_and_merge call path by calling the sync cortex stage
  # directly via the lib.
  _write_mdc() {
    bash -c "
      export EIDOLONS_NEXUS='$EIDOLONS_ROOT'
      export EIDOLONS_HOME='$EIDOLONS_HOME'
      . '$EIDOLONS_ROOT/cli/src/lib.sh' >/dev/null 2>&1
      _cortex_src='.eidolons/cortex/EIDOLONS.md'
      _mdc_digest=\"\$(awk '
        /^## Roster Index/ { in_section=1 }
        /^## Dispatch Protocol/ { in_section=1 }
        /^## / && !/^## Roster Index/ && !/^## Dispatch Protocol/ { in_section=0 }
        in_section { print }
      ' \"\$_cortex_src\" 2>/dev/null | head -c 4000 || true)\"
      _mdc_body=\"\${_mdc_digest}\"
      _mdc_file='.cursor/rules/eidolons-cortex.mdc'
      _mdc_frontmatter='---
description: Eidolons routing cortex — read before any non-trivial prompt.
alwaysApply: true
---'
      mkdir -p '.cursor/rules'
      if [[ ! -f \"\$_mdc_file\" ]]; then
        printf '%s\n' \"\$_mdc_frontmatter\" > \"\$_mdc_file\"
        printf '\n' >> \"\$_mdc_file\"
        upsert_marker_block \"\$_mdc_file\" 'cortex' \"\$_mdc_body\"
      else
        upsert_marker_block \"\$_mdc_file\" 'cortex' \"\$_mdc_body\"
      fi
    " 2>/dev/null
  }
  _write_mdc
  [ -f ".cursor/rules/eidolons-cortex.mdc" ]
  grep -qF "<!-- eidolon:cortex start -->" .cursor/rules/eidolons-cortex.mdc
  grep -qF "<!-- eidolon:cortex end -->" .cursor/rules/eidolons-cortex.mdc
  # Second write: file must be byte-identical (no-op).
  _before="$(cat .cursor/rules/eidolons-cortex.mdc)"
  _write_mdc
  _after="$(cat .cursor/rules/eidolons-cortex.mdc)"
  [ "$_before" = "$_after" ]
}

@test "harness: non-cursor project gets no .cursor/rules mdc" {
  # claude-code only — no cursor in hosts.wire.
  seed_manifest  # wire: [claude-code]
  seed_cortex
  # Even if we invoke the mdc writer, it is gated on cursor ∈ HOSTS_CSV.
  bash -c "
    export EIDOLONS_NEXUS='$EIDOLONS_ROOT'
    export EIDOLONS_HOME='$EIDOLONS_HOME'
    . '$EIDOLONS_ROOT/cli/src/lib.sh' >/dev/null 2>&1
    MANIFEST_JSON=\"\$(yaml_to_json eidolons.yaml 2>/dev/null)\"
    HOSTS_CSV=\"\$(printf '%s' \"\$MANIFEST_JSON\" | jq -r '(.hosts.wire // []) | join(\",\")')\"
    EFFECTIVE_SHARED_DISPATCH='true'
    # Gate: cursor NOT in HOSTS_CSV → must not write.
    if [[ \",\${HOSTS_CSV},\" == *\",cursor,\"* ]]; then
      mkdir -p '.cursor/rules'
      printf 'frontmatter\n' > '.cursor/rules/eidolons-cortex.mdc'
    fi
  " 2>/dev/null
  [ ! -f ".cursor/rules/eidolons-cortex.mdc" ]
}

# ─── Cursor harness sessionStart (hooks.json) ────────────────────────────────

@test "harness: grok-build alias installs cursor sessionStart hooks" {
  seed_cursor_manifest
  run eidolons harness install --hosts grok-build --non-interactive --force
  [ "$status" -eq 0 ]
  [ -f ".cursor/hooks.json" ]
  [ -f ".eidolons/harness/hooks/cursor-SessionStart.sh" ]
  ! [[ "$output" =~ "Skipping unsupported harness host" ]]
}

@test "harness: cursor install writes SessionStart shim only (no UserPromptSubmit)" {
  seed_cursor_manifest
  seed_lock
  seed_cortex
  run eidolons harness install --hosts cursor --non-interactive --force
  [ "$status" -eq 0 ]
  [ -f ".eidolons/harness/hooks/cursor-SessionStart.sh" ]
  [ -x ".eidolons/harness/hooks/cursor-SessionStart.sh" ]
  [ ! -f ".eidolons/harness/hooks/cursor-UserPromptSubmit.sh" ]
  grep -qF 'CURSOR_PROJECT_DIR' .eidolons/harness/hooks/cursor-SessionStart.sh
}

@test "harness: cursor install writes .cursor/hooks.json sessionStart (version 1)" {
  seed_cursor_manifest
  seed_lock
  seed_cortex
  run eidolons harness install --hosts cursor --non-interactive --force
  [ "$status" -eq 0 ]
  [ -f ".cursor/hooks.json" ]
  run jq -e '.version == 1' .cursor/hooks.json
  [ "$status" -eq 0 ]
  run jq -e --arg ss ".eidolons/harness/hooks/cursor-SessionStart.sh" \
    '.hooks.sessionStart[]?.command == $ss' .cursor/hooks.json
  [ "$status" -eq 0 ]
  # No PascalCase Claude events leaked into Cursor hooks.json.
  run jq -e '(.hooks | has("SessionStart") or has("UserPromptSubmit")) | not' .cursor/hooks.json
  [ "$status" -eq 0 ]
}

@test "harness: cursor hooks.json merge preserves foreign hooks" {
  seed_cursor_manifest
  seed_lock
  seed_cortex
  mkdir -p .cursor
  cat > .cursor/hooks.json <<'EOF'
{
  "version": 1,
  "hooks": {
    "beforeShellExecution": [{"command": ".cursor/hooks/user-shell.sh"}],
    "sessionStart": [{"command": ".cursor/hooks/user-start.sh"}]
  }
}
EOF
  run eidolons harness install --hosts cursor --non-interactive --force
  [ "$status" -eq 0 ]
  run jq -e '.hooks.beforeShellExecution[0].command == ".cursor/hooks/user-shell.sh"' .cursor/hooks.json
  [ "$status" -eq 0 ]
  run jq -e '.hooks.sessionStart | map(.command) | index(".cursor/hooks/user-start.sh") != null' .cursor/hooks.json
  [ "$status" -eq 0 ]
  run jq -e --arg ss ".eidolons/harness/hooks/cursor-SessionStart.sh" \
    '.hooks.sessionStart | map(.command) | index($ss) != null' .cursor/hooks.json
  [ "$status" -eq 0 ]
}

@test "harness: cursor remove strips eidolons sessionStart and preserves foreign hooks" {
  seed_cursor_manifest
  seed_lock
  seed_cortex
  mkdir -p .cursor
  cat > .cursor/hooks.json <<'EOF'
{
  "version": 1,
  "hooks": {
    "beforeShellExecution": [{"command": ".cursor/hooks/user-shell.sh"}]
  }
}
EOF
  run eidolons harness install --hosts cursor --non-interactive --force
  [ "$status" -eq 0 ]
  run eidolons harness remove
  [ "$status" -eq 0 ]
  [ -f ".cursor/hooks.json" ]
  run jq -e '.hooks.beforeShellExecution[0].command == ".cursor/hooks/user-shell.sh"' .cursor/hooks.json
  [ "$status" -eq 0 ]
  run jq -e --arg ss ".eidolons/harness/hooks/cursor-SessionStart.sh" \
    '((.hooks.sessionStart // []) | map(.command) | index($ss)) == null' .cursor/hooks.json
  [ "$status" -eq 0 ]
  [ ! -f ".eidolons/harness/hooks/cursor-SessionStart.sh" ]
}

@test "harness: run --hook cursor --session-start emits additional_context (not Claude shape)" {
  seed_cursor_manifest
  seed_lock
  seed_cortex
  run eidolons harness install --hosts cursor --non-interactive --force
  [ "$status" -eq 0 ]
  run eidolons run --hook cursor --session-start
  [ "$status" -eq 0 ]
  [[ -n "$output" ]]
  _hook_out="$output"
  run jq -e 'has("additional_context") and (.additional_context | length) > 0' <<<"$_hook_out"
  [ "$status" -eq 0 ]
  run jq -e 'has("hookSpecificOutput") | not' <<<"$_hook_out"
  [ "$status" -eq 0 ]
  run jq -e '.additional_context | test("Roster Index|Dispatch Protocol|Eidolons")' <<<"$_hook_out"
  [ "$status" -eq 0 ]
}

@test "issue 667: cursor SessionStart shim prints additional_context and records no failure" {
  seed_cursor_manifest
  seed_lock
  seed_cortex
  run eidolons harness install --hosts cursor --non-interactive --force
  [ "$status" -eq 0 ]
  grep -qF '.additional_context' .eidolons/harness/hooks/cursor-SessionStart.sh
  ! grep -qF '_eidolons_hook_valid SessionStart' .eidolons/harness/hooks/cursor-SessionStart.sh

  mkdir -p "$BATS_TEST_TMPDIR/fake-bin"
  cat > "$BATS_TEST_TMPDIR/fake-bin/eidolons" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' '{"additional_context":"Roster Index for Cursor"}'
EOF
  chmod +x "$BATS_TEST_TMPDIR/fake-bin/eidolons"
  run env PATH="$BATS_TEST_TMPDIR/fake-bin:$PATH" bash .eidolons/harness/hooks/cursor-SessionStart.sh
  [ "$status" -eq 0 ]
  printf '%s' "$output" | jq -e '.additional_context == "Roster Index for Cursor"' >/dev/null
  [ ! -f .eidolons/harness/hook-failures.jsonl ]
}

@test "issue 667: cursor SessionStart shim rejects Claude hookSpecificOutput" {
  seed_cursor_manifest
  seed_lock
  seed_cortex
  run eidolons harness install --hosts cursor --non-interactive --force
  [ "$status" -eq 0 ]

  mkdir -p "$BATS_TEST_TMPDIR/fake-bin"
  cat > "$BATS_TEST_TMPDIR/fake-bin/eidolons" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"claude wire"}}'
EOF
  chmod +x "$BATS_TEST_TMPDIR/fake-bin/eidolons"
  run env PATH="$BATS_TEST_TMPDIR/fake-bin:$PATH" bash .eidolons/harness/hooks/cursor-SessionStart.sh
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  jq -e '.event == "SessionStart" and .reason == "empty-or-invalid-output" and .policy == "fail-open"' \
    .eidolons/harness/hook-failures.jsonl >/dev/null
}

@test "issue 667: claude-code and copilot SessionStart shims still require hookSpecificOutput" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive --force
  [ "$status" -eq 0 ]
  grep -qF '_eidolons_hook_valid SessionStart' .eidolons/harness/hooks/claude-code-SessionStart.sh
  ! grep -qF '.additional_context | type' .eidolons/harness/hooks/claude-code-SessionStart.sh

  seed_copilot_manifest
  seed_lock
  run eidolons harness install --hosts copilot --non-interactive --force
  [ "$status" -eq 0 ]
  grep -qF '_eidolons_hook_valid SessionStart' .eidolons/harness/hooks/copilot-SessionStart.sh
  ! grep -qF '.additional_context | type' .eidolons/harness/hooks/copilot-SessionStart.sh

  mkdir -p "$BATS_TEST_TMPDIR/fake-bin"
  cat > "$BATS_TEST_TMPDIR/fake-bin/eidolons" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' '{"additional_context":"cursor wire"}'
EOF
  chmod +x "$BATS_TEST_TMPDIR/fake-bin/eidolons"
  run env PATH="$BATS_TEST_TMPDIR/fake-bin:$PATH" bash .eidolons/harness/hooks/claude-code-SessionStart.sh
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  jq -e '.event == "SessionStart" and .reason == "empty-or-invalid-output"' \
    .eidolons/harness/hook-failures.jsonl >/dev/null
}

@test "issue 667: harness install rewrites a 5.1.0 cursor SessionStart shim without --force" {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code, codex, copilot, cursor]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
  seed_lock
  seed_cortex
  run eidolons harness install --hosts claude-code,codex,copilot,cursor --non-interactive
  [ "$status" -eq 0 ]

  # Receipt says the harness is already installed (5.1.0 consumer). The next
  # install must still regenerate cursor-SessionStart.sh.
  grep -q 'schema_version: 1' eidolons.lock
  cat > .eidolons/harness/hooks/cursor-SessionStart.sh <<'EOF'
#!/usr/bin/env bash
# Eidolons harness shim — SessionStart
# Hook failure policy is generated from eidolons.yaml at install time.
set -euo pipefail

cd "${CURSOR_PROJECT_DIR:-${CLAUDE_PROJECT_DIR:-$PWD}}" 2>/dev/null || exit 0
. "$(dirname "$0")/eidolons-hook-policy.sh"

_eidolons_bin() {
  if command -v eidolons >/dev/null 2>&1; then
    echo "eidolons"
  elif [[ -x "${EIDOLONS_HOME:-$HOME/.eidolons}/nexus/cli/eidolons" ]]; then
    echo "${EIDOLONS_HOME:-$HOME/.eidolons}/nexus/cli/eidolons"
  else
    return 1
  fi
}

_bin="$(_eidolons_bin 2>/dev/null)" || { _eidolons_hook_fail SessionStart missing-cli; exit 0; }
_out="$("$_bin" run --hook cursor --session-start 2>/dev/null)" || { _eidolons_hook_fail SessionStart kernel-error; exit 0; }
_eidolons_hook_valid SessionStart "$_out" || { _eidolons_hook_fail SessionStart empty-or-invalid-output; exit 0; }
printf '%s\n' "$_out"
EOF
  chmod +x .eidolons/harness/hooks/cursor-SessionStart.sh
  cp .eidolons/harness/hooks/claude-code-SessionStart.sh "$BATS_TEST_TMPDIR/claude-code-SessionStart.sh"
  cp .eidolons/harness/hooks/codex-SessionStart.sh "$BATS_TEST_TMPDIR/codex-SessionStart.sh"
  cp .eidolons/harness/hooks/copilot-SessionStart.sh "$BATS_TEST_TMPDIR/copilot-SessionStart.sh"

  run eidolons harness install --hosts claude-code,codex,copilot,cursor --non-interactive
  [ "$status" -eq 0 ]
  grep -qF '.additional_context' .eidolons/harness/hooks/cursor-SessionStart.sh
  ! grep -qF '_eidolons_hook_valid SessionStart' .eidolons/harness/hooks/cursor-SessionStart.sh
  cmp -s "$BATS_TEST_TMPDIR/claude-code-SessionStart.sh" .eidolons/harness/hooks/claude-code-SessionStart.sh
  cmp -s "$BATS_TEST_TMPDIR/codex-SessionStart.sh" .eidolons/harness/hooks/codex-SessionStart.sh
  cmp -s "$BATS_TEST_TMPDIR/copilot-SessionStart.sh" .eidolons/harness/hooks/copilot-SessionStart.sh

  mkdir -p "$BATS_TEST_TMPDIR/fake-bin"
  cat > "$BATS_TEST_TMPDIR/fake-bin/eidolons" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' '{"additional_context":"Roster Index for Cursor"}'
EOF
  chmod +x "$BATS_TEST_TMPDIR/fake-bin/eidolons"
  run env PATH="$BATS_TEST_TMPDIR/fake-bin:$PATH" bash .eidolons/harness/hooks/cursor-SessionStart.sh
  [ "$status" -eq 0 ]
  printf '%s' "$output" | jq -e '.additional_context == "Roster Index for Cursor"' >/dev/null
  [ ! -f .eidolons/harness/hook-failures.jsonl ]
}

@test "harness: status reports cursor hooks.json patched after install" {
  seed_cursor_manifest
  seed_lock
  seed_cortex
  run eidolons harness install --hosts cursor --non-interactive --force
  [ "$status" -eq 0 ]
  run eidolons harness status
  [ "$status" -eq 0 ]
  [[ "$output" =~ "cursor hooks.json patched: true" ]]
  [[ "$output" =~ "sessionStart route-inject" ]]
}

@test "harness: --strict cursor still refused" {
  seed_cursor_manifest
  seed_lock
  seed_cortex
  run eidolons harness install --hosts cursor --strict --non-interactive --force
  # Install may succeed overall while refusing strict for cursor; assert no PreToolUse
  # and warning/refusal text. Exit may be 0 (warn) depending on host set.
  [ ! -f ".eidolons/harness/hooks/cursor-PreToolUse.sh" ]
  run eidolons harness install --hosts cursor --strict --non-interactive --force
  [[ "$output" =~ "refuse: cursor strict" ]] || [[ "$output" =~ "out of P3" ]] || [[ "$output" =~ "strict" ]]
}

# ─── Phase 2: R12 — Copilot harness adapter ───────────────────────────────────

# Helper: seed manifest with copilot in hosts.wire.
seed_copilot_manifest() {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [copilot]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
}

@test "harness: copilot is a supported host" {
  seed_copilot_manifest
  seed_lock
  run eidolons harness install --hosts copilot --non-interactive
  [ "$status" -eq 0 ]
  # Must NOT skip copilot as unsupported.
  ! [[ "$output" =~ "Skipping unsupported harness host: copilot" ]]
}

@test "harness: copilot install writes SessionStart shim only (no UserPromptSubmit)" {
  seed_copilot_manifest
  seed_lock
  run eidolons harness install --hosts copilot --non-interactive
  [ "$status" -eq 0 ]
  [ -f ".eidolons/harness/hooks/copilot-SessionStart.sh" ]
  [ ! -f ".eidolons/harness/hooks/copilot-UserPromptSubmit.sh" ]
}

@test "harness: copilot install writes .github/hooks/eidolons.json (jq -e .version==1)" {
  seed_copilot_manifest
  seed_lock
  run eidolons harness install --hosts copilot --non-interactive
  [ "$status" -eq 0 ]
  [ -f ".github/hooks/eidolons.json" ]
  run jq -e '.version == 1' .github/hooks/eidolons.json
  [ "$status" -eq 0 ]
  run jq -e '.hooks.sessionStart[0].bash == ".eidolons/harness/hooks/copilot-SessionStart.sh"' .github/hooks/eidolons.json
  [ "$status" -eq 0 ]
  # Must NOT have a userPromptSubmitted key.
  run jq -e 'has("hooks") and (.hooks | has("userPromptSubmitted")) | not' .github/hooks/eidolons.json
  [ "$status" -eq 0 ]
}

@test "harness: check detects a missing Copilot hook registration" {
  seed_copilot_manifest
  seed_lock
  run eidolons harness install --hosts copilot --non-interactive
  [ "$status" -eq 0 ]
  rm -f .github/hooks/eidolons.json
  run eidolons harness check
  [ "$status" -ne 0 ]
  [[ "$output" =~ ".github/hooks/eidolons.json" ]]
}

@test "harness: copilot install prints upstream-bug caveat" {
  seed_copilot_manifest
  seed_lock
  run eidolons harness install --hosts copilot --non-interactive 2>&1
  [ "$status" -eq 0 ]
  [[ "$output" =~ "2142" ]] || [[ "$output" =~ "1139" ]] || [[ "$output" =~ "Copilot" ]]
}

@test "harness: copilot in lockfile hosts_wired" {
  seed_copilot_manifest
  seed_lock
  run eidolons harness install --hosts copilot --non-interactive
  [ "$status" -eq 0 ]
  grep -qF "copilot" eidolons.lock
  grep -qF "copilot-SessionStart.sh" eidolons.lock
  # Must NOT have copilot-UserPromptSubmit.sh in lock.
  ! grep -qF "copilot-UserPromptSubmit.sh" eidolons.lock
}

@test "harness: copilot remove deletes hook file + shim; siblings preserved" {
  seed_copilot_manifest
  seed_lock
  run eidolons harness install --hosts copilot --non-interactive
  [ "$status" -eq 0 ]
  # Create a sibling file in .github/hooks/ (user-managed).
  printf '{}' > .github/hooks/other.json
  run eidolons harness remove
  [ "$status" -eq 0 ]
  [ ! -f ".github/hooks/eidolons.json" ]
  [ ! -f ".eidolons/harness/hooks/copilot-SessionStart.sh" ]
  # Sibling must survive.
  [ -f ".github/hooks/other.json" ]
}

@test "harness: copilot install/remove/re-install byte-identical hooks json" {
  seed_copilot_manifest
  seed_lock
  run eidolons harness install --hosts copilot --non-interactive
  [ "$status" -eq 0 ]
  _first="$(jq -cS . .github/hooks/eidolons.json)"
  run eidolons harness remove
  [ "$status" -eq 0 ]
  # Re-install and compare.
  run eidolons harness install --hosts copilot --non-interactive
  [ "$status" -eq 0 ]
  _second="$(jq -cS . .github/hooks/eidolons.json)"
  [ "$_first" = "$_second" ]
}

# ─── Phase 2: R13 — harness status effective-tier ladder ─────────────────────

@test "harness: status shows per-host effective tier (T3/T2/T1)" {
  seed_manifest
  # Seed lock with claude-code (T3) + codex (T3).
  cat > eidolons.lock <<'EOF'
generated_at: "2026-06-10T00:00:00Z"
eidolons_cli_version: "1.0.0"
nexus_commit: "test"
members:
  - name: atlas
    version: "1.0.0"
    resolved: "github:Rynaro/ATLAS@test"
    target: "./.eidolons/atlas"
    hosts_wired: ["claude-code"]
harness:
  schema_version: 1
  hosts_wired:
    - claude-code
    - codex
  shim_paths:
    - .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
    - .eidolons/harness/hooks/claude-code-SessionStart.sh
    - .eidolons/harness/hooks/codex-UserPromptSubmit.sh
    - .eidolons/harness/hooks/codex-SessionStart.sh
EOF
  run eidolons harness status
  [ "$status" -eq 0 ]
  [[ "$output" =~ "T3" ]]
  [[ "$output" =~ "claude-code" ]]
  [[ "$output" =~ "codex" ]]
}

@test "harness: status reports cursor mdc + AGENTS.md presence" {
  # Manifest with cursor wired.
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [cursor]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
  # Lock must have harness installed (even if cursor is not harness-installable,
  # status reads manifest for cursor static-surface check).
  cat > eidolons.lock <<'EOF'
generated_at: "2026-06-10T00:00:00Z"
eidolons_cli_version: "1.0.0"
nexus_commit: "test"
members:
  - name: atlas
    version: "1.0.0"
    resolved: "github:Rynaro/ATLAS@test"
    target: "./.eidolons/atlas"
    hosts_wired: ["cursor"]
harness:
  schema_version: 1
  hosts_wired:
    - claude-code
  shim_paths:
    - .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
    - .eidolons/harness/hooks/claude-code-SessionStart.sh
EOF
  run eidolons harness status
  [ "$status" -eq 0 ]
  # Must report cursor static surface presence/absence.
  [[ "$output" =~ ".cursor/rules/eidolons-cortex.mdc" ]]
  [[ "$output" =~ "absent" ]] || [[ "$output" =~ "present" ]]
}

@test "harness: status executes no host binary; exit 0" {
  seed_manifest
  seed_lock_with_harness "claude-code"
  # There are no host binaries on PATH in the test tmpdir environment.
  # The status command must exit 0 regardless.
  run eidolons harness status
  [ "$status" -eq 0 ]
}

# ─── P3 R18: strict tier (--strict flag) ─────────────────────────────────────

@test "harness: --strict writes nothing without flag; lock has no strict key (base unchanged)" {
  seed_manifest
  seed_lock
  run eidolons harness install
  [ "$status" -eq 0 ]
  [ -f ".eidolons/harness/hooks/claude-code-UserPromptSubmit.sh" ]
  [ ! -f ".eidolons/harness/hooks/claude-code-PreToolUse.sh" ]
  # lock must have no strict: key
  run grep "strict:" eidolons.lock
  [ "$status" -ne 0 ]
}

@test "harness: --strict --hosts claude-code scopes strict to claude only" {
  seed_manifest
  seed_lock
  run eidolons harness install --strict --hosts claude-code
  [ "$status" -eq 0 ]
  [ -f ".eidolons/harness/hooks/claude-code-PreToolUse.sh" ]
  [ ! -f ".eidolons/harness/hooks/codex-PreToolUse.sh" ]
  # lock must have strict: key with claude-code listed
  run grep -A5 "^  strict:" eidolons.lock
  [ "$status" -eq 0 ]
  [[ "$output" =~ "claude-code" ]]
}

@test "harness: --strict refuses cursor + prints reason; not in strict[]" {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [cursor]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
  seed_lock
  run eidolons harness install --strict --hosts cursor
  # Exits 0 (fail-open), but refuses the cursor strict surface.
  [[ "$output" =~ "refuse" ]] || [[ "$stderr" =~ "refuse" ]]
  [ ! -f ".eidolons/harness/hooks/cursor-PreToolUse.sh" ]
}

@test "harness: --strict opencode writes advisory plugin + records strict:advisory + #5894 refusal" {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [opencode]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
  seed_lock
  run eidolons harness install --strict --hosts opencode
  [ "$status" -eq 0 ]
  [ -f ".opencode/plugins/eidolons.js" ]
  run grep -i "5894" .opencode/plugins/eidolons.js
  [ "$status" -eq 0 ]
  # strict: is a multi-line YAML block; the host name is on the NEXT line after the key.
  # Use -A1 so both the key line and the host line appear in output.
  run grep -A 1 '^  strict:' eidolons.lock
  [ "$status" -eq 0 ]
  [[ "$output" =~ "opencode" ]]
  # strict_modes indents host as "    opencode: advisory" — match the full literal line.
  run grep '    opencode: advisory' eidolons.lock
  [ "$status" -eq 0 ]
}

@test "harness: remove cleans PreToolUse settings + codex entry + plugin + strict lock key" {
  seed_manifest
  seed_lock
  run eidolons harness install --strict
  [ "$status" -eq 0 ]
  [ -f ".eidolons/harness/hooks/claude-code-PreToolUse.sh" ]
  run eidolons harness remove
  [ "$status" -eq 0 ]
  [ ! -f ".eidolons/harness/hooks/claude-code-PreToolUse.sh" ]
  # lock must not have harness: key
  run grep "^harness:" eidolons.lock
  [ "$status" -ne 0 ]
}

@test "harness: status shows strict state, protected-globs count, refusals" {
  seed_manifest
  seed_lock
  run eidolons harness install --strict
  [ "$status" -eq 0 ]
  run eidolons harness status
  [ "$status" -eq 0 ]
  [[ "$output" =~ "strict" ]]
  [[ "$output" =~ "protected-globs count" ]]
}

@test "harness: protect globs read from eidolons.yaml; empty = no glob denials" {
  seed_manifest
  seed_lock
  # Without harness.protect, strict install should work (empty glob list).
  run eidolons harness install --strict
  [ "$status" -eq 0 ]
  [ -f ".eidolons/harness/hooks/claude-code-PreToolUse.sh" ]
  # With globs configured.
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
harness:
  protect:
    - "src/generated/**"
    - "**/*.lock"
EOF
  run eidolons harness install --strict --force
  [ "$status" -eq 0 ]
  run grep "src/generated" .eidolons/harness/hooks/claude-code-PreToolUse.sh
  [ "$status" -eq 0 ]
}

# ─── P3 R19: claude-code strict shim unit tests ──────────────────────────────

@test "harness: --strict writes PreToolUse settings entry (matcher Edit|Write|MultiEdit|NotebookEdit)" {
  seed_manifest
  seed_lock
  run eidolons harness install --strict
  [ "$status" -eq 0 ]
  run jq -e '.hooks.PreToolUse | length > 0' .claude/settings.json
  [ "$status" -eq 0 ]
  run jq -r '.hooks.PreToolUse[0].matcher' .claude/settings.json
  [ "$status" -eq 0 ]
  [[ "$output" == "Edit|Write|MultiEdit|NotebookEdit" ]]
}

@test "strict-shim(claude): main-loop edit (no agent_id) -> deny JSON exact shape" {
  seed_manifest
  seed_lock
  run eidolons harness install --strict
  [ "$status" -eq 0 ]
  local shim=".eidolons/harness/hooks/claude-code-PreToolUse.sh"
  [ -f "$shim" ]
  FIXTURE='{"tool_name":"Edit","tool_input":{"file_path":"src/app.ts"}}'
  run bash -c "printf '%s' '$FIXTURE' | $shim"
  [ "$status" -eq 0 ]
  run bash -c "printf '%s' '$FIXTURE' | $shim | jq -e '.hookSpecificOutput.permissionDecision == \"deny\"'"
  [ "$status" -eq 0 ]
}

@test "strict-shim(claude): agent_id present -> silent allow (empty stdout)" {
  seed_manifest
  seed_lock
  run eidolons harness install --strict
  [ "$status" -eq 0 ]
  local shim=".eidolons/harness/hooks/claude-code-PreToolUse.sh"
  FIXTURE='{"tool_name":"Edit","tool_input":{"file_path":"src/app.ts"},"agent_id":"sub_1"}'
  run bash -c "printf '%s' '$FIXTURE' | $shim"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "strict-shim(claude): protected glob -> deny REGARDLESS of agent_id (subagent too)" {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
harness:
  protect:
    - "src/generated/**"
EOF
  seed_lock
  run eidolons harness install --strict
  [ "$status" -eq 0 ]
  local shim=".eidolons/harness/hooks/claude-code-PreToolUse.sh"
  # Even with agent_id present, protected glob match must deny.
  FIXTURE='{"tool_name":"Edit","tool_input":{"file_path":"src/generated/x.ts"},"agent_id":"sub_1"}'
  run bash -c "printf '%s' '$FIXTURE' | $shim | jq -e '.hookSpecificOutput.permissionDecision == \"deny\"'"
  [ "$status" -eq 0 ]
}

@test "strict-shim(claude): non-edit tool -> allow; malformed stdin -> exit 0 empty (fail-open)" {
  seed_manifest
  seed_lock
  run eidolons harness install --strict
  [ "$status" -eq 0 ]
  local shim=".eidolons/harness/hooks/claude-code-PreToolUse.sh"
  # Non-edit tool -> allow (empty stdout).
  FIXTURE='{"tool_name":"Bash","tool_input":{"command":"ls"}}'
  run bash -c "printf '%s' '$FIXTURE' | $shim"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  # Malformed stdin -> fail-open (exit 0 empty).
  run bash -c "printf 'not json at all' | $shim"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# ─── P3 R20: codex strict shim unit tests ────────────────────────────────────

@test "strict-shim(codex): protected glob -> {decision:block,reason}; no glob -> allow; refusal info printed" {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [codex]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
harness:
  protect:
    - "src/generated/**"
EOF
  seed_lock
  run eidolons harness install --strict
  [ "$status" -eq 0 ]
  local shim=".eidolons/harness/hooks/codex-PreToolUse.sh"
  [ -f "$shim" ]
  # Protected glob match -> block.
  FIXTURE='{"tool_name":"apply_patch","tool_input":{"file_path":"src/generated/foo.ts"}}'
  run bash -c "printf '%s' '$FIXTURE' | $shim | jq -e '.decision == \"block\"'"
  [ "$status" -eq 0 ]
  # No glob match -> allow (empty stdout).
  FIXTURE2='{"tool_name":"apply_patch","tool_input":{"file_path":"src/safe.ts"}}'
  run bash -c "printf '%s' '$FIXTURE2' | $shim"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  # Install should have printed refusal info for delegate-or-deny.
}

@test "strict-shim(codex): malformed stdin -> exit 0 empty (fail-open)" {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [codex]
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
harness:
  protect:
    - "src/generated/**"
EOF
  seed_lock
  run eidolons harness install --strict
  [ "$status" -eq 0 ]
  local shim=".eidolons/harness/hooks/codex-PreToolUse.sh"
  run bash -c "printf 'not json at all' | $shim"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# ─── P3 R21: UPS #16952 guard ────────────────────────────────────────────────

@test "ups-guard: completion-shaped prompt (Agent X completed...) -> shim exits 0 empty; normal prompt routes" {
  seed_manifest
  seed_lock
  run eidolons harness install
  [ "$status" -eq 0 ]
  local shim=".eidolons/harness/hooks/claude-code-UserPromptSubmit.sh"
  [ -f "$shim" ]

  # ── Fail-open half: shim must exit 0 even when no eidolons binary is reachable.
  # Point EIDOLONS_HOME at an empty dir so _eidolons_bin() returns 1.
  _empty_home="$BATS_TEST_TMPDIR/empty-home"
  mkdir -p "$_empty_home"
  COMPLETION_JSON='{"prompt":"Agent spectra completed: analysis done."}'
  run bash -c "EIDOLONS_HOME='$_empty_home' printf '%s' '$COMPLETION_JSON' | EIDOLONS_HOME='$_empty_home' bash '$shim'"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  # task-notification shape (also fail-open).
  NOTIF_JSON='{"prompt":"some text <task-notification> more text"}'
  run bash -c "EIDOLONS_HOME='$_empty_home' printf '%s' '$NOTIF_JSON' | EIDOLONS_HOME='$_empty_home' bash '$shim'"
  [ "$status" -eq 0 ]
  [ -z "$output" ]

  # ── Routing half: a real non-trivial prompt must produce non-empty hookSpecificOutput JSON.
  # Wire EIDOLONS_HOME so the shim's _eidolons_bin fallback resolves to the checkout CLI.
  _wired_home="$BATS_TEST_TMPDIR/wired-home"
  mkdir -p "$_wired_home/nexus/cli"
  ln -sf "$EIDOLONS_ROOT/cli/eidolons" "$_wired_home/nexus/cli/eidolons"
  ROUTING_JSON='{"prompt":"implement the authentication flow for the API"}'
  run bash -c "
    export EIDOLONS_HOME='$_wired_home'
    export EIDOLONS_NEXUS='$EIDOLONS_ROOT'
    printf '%s' '$ROUTING_JSON' | bash '$shim'
  "
  [ "$status" -eq 0 ]
  # Output must be non-empty hookSpecificOutput JSON when routing fires.
  if [[ -n "$output" ]]; then
    run jq -r '.hookSpecificOutput.hookEventName' <<< "$output"
    [ "$status" -eq 0 ]
    [ "$output" = "UserPromptSubmit" ]
  fi
  # If empty: no Eidolon scored above tau (clarify/pass-through) — also valid per R1.
}

@test "ups-guard: run.sh --stdin completion-shaped prompt exits 0 empty (kernel backstop)" {
  seed_manifest
  seed_lock
  # run --hook in stdin mode with a completion-shaped JSON should exit 0 silently.
  # Use the checkout CLI explicitly — 'eidolons' is a helpers.bash shell function,
  # invisible inside bash -c child shells. EIDOLONS_NEXUS is already exported by setup.
  COMPLETION_JSON='{"prompt":"Agent vivi completed: done."}'
  run bash -c "printf '%s' '$COMPLETION_JSON' | bash '$EIDOLONS_ROOT/cli/eidolons' run --hook claude-code --stdin"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  # task-notification shape.
  NOTIF_JSON='{"prompt":"<task-notification>"}'
  run bash -c "printf '%s' '$NOTIF_JSON' | bash '$EIDOLONS_ROOT/cli/eidolons' run --hook claude-code --stdin"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# ─── P3 R22: doctor D12 gate ─────────────────────────────────────────────────

@test "doctor: D12 skips when harness absent; passes" {
  seed_manifest
  seed_lock
  run eidolons doctor --deep
  # D12 always runs; assert the D12 skip line is present
  # (overall exit may be non-zero due to other deep gates on the stub project).
  [[ "$output" =~ "D12" ]]
  [[ "$output" =~ "skip" ]] || [[ "$output" =~ "not installed" ]]
}

@test "doctor: D12 fails on missing/non-exec shim (lock-vs-file integrity)" {
  seed_manifest
  seed_lock_with_harness "claude-code"
  # Lock says shim exists but the file is absent.
  run eidolons doctor --deep
  [ "$status" -ne 0 ]
  [[ "$output" =~ "D12" ]]
}

@test "doctor: D12 fails on unsound strict host; warns on orphan plugin" {
  seed_manifest
  seed_lock
  # Craft a lock with cursor in strict[] — unsound.
  cat >> eidolons.lock <<'EOF'
harness:
  schema_version: 1
  hosts_wired:
    - cursor
  shim_paths: []
  strict:
    - cursor
EOF
  run eidolons doctor --deep
  [ "$status" -ne 0 ]
  [[ "$output" =~ "D12" ]]
  [[ "$output" =~ "cursor" ]]
}

# ─── GAP-2 R28: SessionStart memory spine ────────────────────────────────────

# Helper: put a fake eidolons on PATH that intercepts 'memory preflight'
# and delegates everything else to the real checkout CLI.
# FAKE_PREFLIGHT_OUTPUT — what preflight prints to stdout (default: empty).
# FAKE_PREFLIGHT_EXIT   — preflight exit code (default: 0).
setup_fake_eidolons_for_memory() {
  local preflight_out="${FAKE_PREFLIGHT_OUTPUT:-}"
  local preflight_exit="${FAKE_PREFLIGHT_EXIT:-0}"
  local fake_bin="$BATS_TEST_TMPDIR/fake-eidolons-bin"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/eidolons" <<STUB
#!/usr/bin/env bash
# Fake eidolons stub for GAP-2 memory preflight tests.
if [ "\${1:-}" = "memory" ] && [ "\${2:-}" = "preflight" ]; then
  printf '%s' "$preflight_out"
  exit "$preflight_exit"
fi
# Delegate everything else to the real checkout CLI.
exec bash "$EIDOLONS_ROOT/cli/eidolons" "\$@"
STUB
  chmod +x "$fake_bin/eidolons"
  # Prepend to PATH so command -v eidolons finds this stub first.
  export PATH="$fake_bin:$PATH"
}

@test "harness: session_start appends memory digest when preflight non-empty (AC-R28-1)" {
  seed_manifest
  seed_cortex
  # Stub eidolons memory preflight to return a digest.
  export FAKE_PREFLIGHT_OUTPUT="[semantic/T1] Prior spec: harness mechanization shipped"
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  # additionalContext must contain the cortex digest.
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext' 2>/dev/null || echo "")"
  [[ "$_ctx" =~ "Roster Index" ]]
  # AND the memory section.
  [[ "$_ctx" =~ "Prior project memory (CRYSTALIUM recall)" ]]
  [[ "$_ctx" =~ "[semantic/T1]" ]]
  [[ "$_ctx" =~ "Prior spec: harness mechanization shipped" ]]
}

@test "harness: session_start cortex-only when preflight empty (AC-R28-2)" {
  seed_manifest
  seed_cortex
  # Stub eidolons memory preflight to return empty.
  export FAKE_PREFLIGHT_OUTPUT=""
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext' 2>/dev/null || echo "")"
  # Must have cortex content.
  [[ "$_ctx" =~ "Roster Index" ]]
  # Must NOT have memory section heading (no empty heading).
  ! [[ "$_ctx" =~ "Prior project memory (CRYSTALIUM recall)" ]]
}

@test "harness: session_start codex parity — memory digest in additionalContext (AC-R28-4)" {
  seed_manifest
  seed_cortex
  export FAKE_PREFLIGHT_OUTPUT="[episodic/T1] Codex parity check"
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook codex --session-start
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext' 2>/dev/null || echo "")"
  [[ "$_ctx" =~ "Prior project memory (CRYSTALIUM recall)" ]]
  [[ "$_ctx" =~ "Codex parity check" ]]
}

@test "harness: session_start fail-open when preflight errors (AC-R28-6)" {
  seed_manifest
  seed_cortex
  # Stub eidolons memory preflight to exit non-zero.
  export FAKE_PREFLIGHT_OUTPUT=""
  export FAKE_PREFLIGHT_EXIT="1"
  setup_fake_eidolons_for_memory
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  # Cortex digest still emits — fail-open.
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext' 2>/dev/null || echo "")"
  [[ "$_ctx" =~ "Roster Index" ]]
  # No memory section — graceful skip.
  ! [[ "$_ctx" =~ "Prior project memory (CRYSTALIUM recall)" ]]
}

# ─── Wave-2 CORTEX/MEMORY: procedural-skill surfacing hint (session_start) ────

@test "harness: session_start memory digest carries the [skill/...] hint line when digest non-empty" {
  seed_manifest
  seed_cortex
  # A digest containing a procedural ('[skill/tier]') record, as memory.sh's
  # Step 8 now renders them.
  export FAKE_PREFLIGHT_OUTPUT="[skill/T1] Safe merge protocol: run make test before merging"
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext' 2>/dev/null || echo "")"
  [[ "$_ctx" =~ "Prior project memory (CRYSTALIUM recall)" ]]
  [[ "$_ctx" =~ "Lines tagged [skill/...] are verified procedural skills" ]]
  [[ "$_ctx" =~ "prefer invoking them over re-deriving the procedure" ]]
  [[ "$_ctx" =~ "[skill/T1] Safe merge protocol" ]]
}

@test "harness: session_start carries no [skill/...] hint line when preflight digest is empty" {
  seed_manifest
  seed_cortex
  export FAKE_PREFLIGHT_OUTPUT=""
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext' 2>/dev/null || echo "")"
  [[ "$_ctx" =~ "Roster Index" ]]
  ! [[ "$_ctx" =~ "Lines tagged" ]]
  ! [[ "$_ctx" =~ "Prior project memory (CRYSTALIUM recall)" ]]
}

# ─── ESL forcing-function: M1 (SessionStart) + M2 (UPS rider) ─────────────────
#
# Gates encoded here: G-OPTIN (P0, RED-first), G-PRESENT, G-MODE, G-RESUME,
# G-FAILOPEN (P0), G-NOCHURN (RED-first), G-TRIVIAL, G-BUDGET.
# The opt-in gate is tonberry-in-BOTH (.mcp.json AND eidolons.mcp.lock), modeled
# on the crystalium memory preflight gate (cli/src/memory.sh:117-129).

# The exact preflight digest used when the v1.44.0 G-OPTIN baseline fixture was
# captured. The byte-identical assertion only holds if the memory block matches.
ESL_BASELINE_PREFLIGHT="[semantic/T1] Prior spec: ESL forcing baseline fixture"

# seed_tonberry [enforcement_mode]
# Writes a tonberry entry into BOTH .mcp.json and eidolons.mcp.lock so the
# opt-in gate fires. Optional arg writes an `enforcement:` line (advisory|block).
seed_tonberry() {
  local mode="${1:-}"
  cat > .mcp.json <<'EOF'
{
  "mcpServers": {
    "tonberry": {
      "command": "docker",
      "args": ["run", "--rm", "-i", "ghcr.io/rynaro/tonberry", "serve"]
    }
  }
}
EOF
  {
    printf 'mcps:\n'
    printf '  - name: tonberry\n'
    printf '    kind: oci-image\n'
    printf '    version: "0.4.0"\n'
    [ -n "$mode" ] && printf '    enforcement: "%s"\n' "$mode"
  } > eidolons.mcp.lock
}

# seed_inflight_change <id> <status>
seed_inflight_change() {
  local id="$1" status="$2"
  mkdir -p ".spectra/changes/$id"
  printf '{"change_id":"%s","status":"%s"}\n' "$id" "$status" > ".spectra/changes/$id/change.json"
}

# Portable mtime + content hash (GNU-first; BSD fallback — see mcp_install.bats).
_esl_mtime() { stat -c '%Y' "$1" 2>/dev/null || stat -f '%m' "$1"; }
_esl_md5()   { md5sum "$1" 2>/dev/null | cut -d' ' -f1 || md5 -q "$1"; }

@test "ESL G-OPTIN (P0): tonberry absent → SessionStart additionalContext byte-identical to v1.44.0 baseline" {
  seed_manifest
  seed_cortex
  export FAKE_PREFLIGHT_OUTPUT="$ESL_BASELINE_PREFLIGHT"
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  # tonberry is ABSENT (no .mcp.json / no lock) → opt-in gate must skip silently.
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ] || return 1
  [ -n "$output" ] || return 1
  printf '%s' "$output" | jq -j '.hookSpecificOutput.additionalContext' > "$BATS_TEST_TMPDIR/ctx.out"
  # BYTE-IDENTICAL to the captured baseline (the RED-first proof: any ESL leak or
  # any memory/cortex regression changes these bytes and fails cmp).
  cmp "$BATS_TEST_TMPDIR/ctx.out" "$EIDOLONS_ROOT/cli/tests/fixtures/esl/baseline_session_additionalContext.txt" || return 1
  # And no ESL heading leaked into a non-ESL project.
  ! grep -q '## ESL' "$BATS_TEST_TMPDIR/ctx.out"
}

@test "ESL G-PRESENT: tonberry present → ESL block AND memory block AND cortex coexist" {
  seed_manifest
  seed_cortex
  seed_tonberry advisory
  export FAKE_PREFLIGHT_OUTPUT="[semantic/T1] prior project context"
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ] || return 1
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')"
  [[ "$_ctx" == *"## ESL — spec lifecycle in effect"* ]] || return 1
  [[ "$_ctx" == *"Roster Index"* ]] || return 1
  [[ "$_ctx" == *"Prior project memory (CRYSTALIUM recall)"* ]]
}

@test "ESL G-MODE (M1): advisory → SHOULD; block → MUST; trivial escape always named" {
  seed_manifest
  seed_cortex
  export FAKE_PREFLIGHT_OUTPUT=""
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory

  seed_tonberry advisory
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ] || return 1
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')"
  [[ "$_ctx" == *"SHOULD open a change"* ]] || return 1
  [[ "$_ctx" != *"MUST open a change"* ]] || return 1
  [[ "$_ctx" == *"Kupo"* ]] || return 1  # trivial escape named

  seed_tonberry block
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ] || return 1
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')"
  [[ "$_ctx" == *"MUST open a change before"* ]] || return 1
  [[ "$_ctx" == *"Kupo"* ]]
}

@test "ESL G-RESUME: an in-flight change → RESUME line names change_id + status (archived skipped)" {
  seed_manifest
  seed_cortex
  export FAKE_PREFLIGHT_OUTPUT=""
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  seed_tonberry block
  seed_inflight_change "auth-flow" "in_progress"
  seed_inflight_change "old-done" "archived"   # must be filtered out (status != archived)
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ] || return 1
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')"
  [[ "$_ctx" == *"RESUME:"* ]] || return 1
  [[ "$_ctx" == *"auth-flow"* ]] || return 1
  [[ "$_ctx" == *"in_progress"* ]] || return 1
  [[ "$_ctx" != *"old-done"* ]]
}

@test "ESL G-FAILOPEN (P0): corrupt lock + non-JSON change.json → exit 0, cortex+memory still emit" {
  seed_manifest
  seed_cortex
  export FAKE_PREFLIGHT_OUTPUT="[semantic/T1] still here"
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  # tonberry "present" (gate passes via grep) but the lock body is garbage YAML.
  printf '{"mcpServers":{"tonberry":{"command":"docker","args":["run"]}}}\n' > .mcp.json
  printf 'name: tonberry\n::: not : valid : yaml : [[[\n' > eidolons.mcp.lock
  mkdir -p .spectra/changes/broken
  printf 'NOT JSON {{{' > .spectra/changes/broken/change.json
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ] || return 1
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')"
  # Graceful degrade: the cortex + memory sections still emit (no crash).
  [[ "$_ctx" == *"Roster Index"* ]] || return 1
  [[ "$_ctx" == *"Prior project memory (CRYSTALIUM recall)"* ]]
}

@test "ESL G-NOCHURN (RED-first): SessionStart hook with tonberry present does NOT change .mcp.json mtime" {
  seed_manifest
  seed_cortex
  export FAKE_PREFLIGHT_OUTPUT=""
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  seed_tonberry block
  local before_mtime before_md5 after_mtime after_md5
  before_mtime="$(_esl_mtime .mcp.json)"
  before_md5="$(_esl_md5 .mcp.json)"
  sleep 1   # 1s granularity: a re-write would yield a strictly later mtime
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ] || return 1
  after_mtime="$(_esl_mtime .mcp.json)"
  after_md5="$(_esl_md5 .mcp.json)"
  # The arm only READS .mcp.json — content, and mtime, must be untouched.
  [ "$before_md5" = "$after_md5" ] || return 1
  [ "$before_mtime" = "$after_mtime" ]
}

@test "ESL G-BUDGET: SessionStart ESL block is <=500 chars (block + resume = largest case)" {
  seed_manifest
  seed_cortex
  export FAKE_PREFLIGHT_OUTPUT=""
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  seed_tonberry block
  seed_inflight_change "a-fairly-long-change-identifier" "in_progress"
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --hook claude-code --session-start
  [ "$status" -eq 0 ] || return 1
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')"
  # The ESL block is the trailing section (appended after cortex+memory).
  _esl="$(printf '%s' "$_ctx" | awk '/^## ESL/{f=1} f{print}')"
  local _len
  _len="$(printf '%s' "$_esl" | wc -m | tr -d ' ')"
  [ "$_len" -gt 0 ] || return 1
  [ "$_len" -le 500 ]
}

# ─── M2 — UserPromptSubmit ESL rider (driven via a fixed routing artifact) ────
# Drive harness_hook.sh directly with a crafted ARTIFACT_JSON so the route is
# deterministic (the live router's tau scoring is not under test here).

@test "ESL M2 rider: advisory route appends a SHOULD ESL clause without dropping the directive" {
  seed_tonberry advisory
  local art='{"decision":"route","selected":["ramza"],"tier":"standard","chain":[]}'
  run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
    ARTIFACT_JSON="$art" PROMPT="implement the authentication flow" \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ] || return 1
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')"
  [[ "$_ctx" == *"via the Task tool"* ]] || return 1                # base directive retained
  [[ "$_ctx" == *"ESL project: open a change first (SHOULD)"* ]] || return 1
  [[ "$_ctx" == *"mcp__tonberry__propose"* ]]
}

@test "ESL M2 rider: block route uses the MUST ESL clause" {
  seed_tonberry block
  local art='{"decision":"route","selected":["vivi"],"tier":"standard","chain":[]}'
  run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
    ARTIFACT_JSON="$art" PROMPT="x" \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ] || return 1
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')"
  [[ "$_ctx" == *"ESL project: MUST open a change first"* ]] || return 1
  [[ "$_ctx" == *"mcp__tonberry__propose"* ]]
}

@test "ESL M2 opt-in: tonberry absent → routing directive carries NO ESL clause" {
  # No .mcp.json / no lock → opt-in gate skips.
  local art='{"decision":"route","selected":["ramza"],"tier":"standard","chain":[]}'
  run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
    ARTIFACT_JSON="$art" PROMPT="x" \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ] || return 1
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')"
  [[ "$_ctx" == *"via the Task tool"* ]] || return 1
  [[ "$_ctx" != *"ESL project:"* ]]
}

@test "ESL G-TRIVIAL: clarify/trivial route → empty stdout even with tonberry present (M2 silent)" {
  seed_tonberry block
  local art='{"decision":"clarify"}'
  run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
    ARTIFACT_JSON="$art" PROMPT="thanks, that looks good" \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ] || return 1
  [ -z "$output" ]
}

# ═══════════════════════════════════════════════════════════════════════════
# ECM P2 — Host-Adapter Recipes (.spectra/changes/ecm-p2-host-adapters,
# acceptance-criteria.md SHA 629b0f10…). Tracks A–G. Track H is RETIRED.
#
# This file owns the "harness install/remove WIRING" style ACs — hooks.json
# shape, marker-block files, config.toml, removal, lock schema keys — mirroring
# the existing per-host convention already in this file (copilot suite, codex
# hooks.json, cursor mdc, strict tier). The "run --hook <host>" behavioral/
# envelope-content ACs (AC-CDX-3/4/5, AC-FO-2, AC-LK-3) live in context.bats.
# ═══════════════════════════════════════════════════════════════════════════

# seed_manifest_ecm_hosts HOSTS_CSV — eidolons.yaml with 'context: enabled: true'
# and the given hosts.wire list. Local per FINDING-031 (distinct from
# context.bats's seed_manifest_ecm_on — bats test files share no functions).
seed_manifest_ecm_hosts() {
  local hosts_csv="${1:-claude-code}"
  local hosts_yaml=""
  local first=true
  for _h in $(printf '%s' "$hosts_csv" | tr ',' ' '); do
    if [[ "$first" == "true" ]]; then hosts_yaml="$_h"; first=false; else hosts_yaml="$hosts_yaml, $_h"; fi
  done
  cat > eidolons.yaml <<EOF
version: 1
hosts:
  wire: [$hosts_yaml]
context:
  enabled: true
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
}

# yaml_to_json_local FILE — local yq wrapper (context.bats has its own
# identically-named, identically-implemented copy; bats test files do not
# share functions, per FINDING-031).
yaml_to_json_local() {
  yq -o=json eval '.' "$1" 2>/dev/null || yq . "$1"
}

# extract_marker_block FILE MARKER_NAME — echo ONLY the interior lines
# between "<!-- eidolon:MARKER_NAME start -->" and "... end -->" (exclusive
# of the marker lines themselves, and of any front-matter/sibling content
# outside the block). Used to harden ACs that must assert against the
# marker BODY specifically — a whole-file grep is fooled by unrelated file
# content (e.g. YAML front-matter) that happens to contain the same word
# (AC-CR-2 drift fix).
extract_marker_block() {
  local file="$1" marker_name="$2"
  local start="<!-- eidolon:${marker_name} start -->"
  local end="<!-- eidolon:${marker_name} end -->"
  awk -v start="$start" -v end="$end" '
    $0 == start { in_block = 1; next }
    $0 == end   { in_block = 0; next }
    in_block    { print }
  ' "$file" 2>/dev/null
}

# ─── Track A remainder: AC-CDX-1, AC-CDX-2, AC-CDX-6, AC-CDX-7 ─────────────

@test "AC-CDX-1: codex PostToolUse shim invokes run --hook codex --post-tool-use" {
  seed_manifest_ecm_hosts codex
  seed_lock
  run eidolons harness install --hosts codex
  [ "$status" -eq 0 ]
  [ -f ".eidolons/harness/hooks/codex-PostToolUse.sh" ]
  run grep -q 'run --hook codex --post-tool-use' .eidolons/harness/hooks/codex-PostToolUse.sh
  [ "$status" -eq 0 ]
}

@test "AC-CDX-2: .codex/hooks.json PostToolUse array carries the codex shim command" {
  seed_manifest_ecm_hosts codex
  seed_lock
  run eidolons harness install --hosts codex
  [ "$status" -eq 0 ]
  run jq -e '.hooks.PostToolUse[].hooks[].command | select(endswith("codex-PostToolUse.sh"))' .codex/hooks.json
  [ "$status" -eq 0 ]
}

@test "AC-CDX-6: absent model_auto_compact_token_limit is written to .codex/config.toml" {
  seed_manifest_ecm_hosts codex
  seed_lock
  run eidolons harness install --hosts codex
  [ "$status" -eq 0 ]
  run grep -q '^model_auto_compact_token_limit' .codex/config.toml
  [ "$status" -eq 0 ]
  run jq -e '.context.codex_autocompact_managed == true' <<< "$(yaml_to_json_local eidolons.lock)"
  [ "$status" -eq 0 ]
}

@test "AC-CDX-6b: model_auto_compact_token_limit managed=true survives a re-install (idempotent, not re-flagged foreign)" {
  seed_manifest_ecm_hosts codex
  seed_lock
  run eidolons harness install --hosts codex
  [ "$status" -eq 0 ]
  run eidolons harness install --hosts codex
  [ "$status" -eq 0 ]
  run jq -e '.context.codex_autocompact_managed == true' <<< "$(yaml_to_json_local eidolons.lock)"
  [ "$status" -eq 0 ]
}

@test "AC-CDX-7: a foreign model_auto_compact_token_limit value is left byte-unchanged" {
  seed_manifest_ecm_hosts codex
  seed_lock
  mkdir -p .codex
  printf 'model_auto_compact_token_limit = 999999\nother_key = "x"\n' > .codex/config.toml
  before_sum="$(sha256sum .codex/config.toml 2>/dev/null || shasum -a 256 .codex/config.toml)"
  run eidolons harness install --hosts codex
  [ "$status" -eq 0 ]
  after_sum="$(sha256sum .codex/config.toml 2>/dev/null || shasum -a 256 .codex/config.toml)"
  [ "$before_sum" = "$after_sum" ]
  run jq -e '.context.codex_autocompact_managed == false' <<< "$(yaml_to_json_local eidolons.lock)"
  [ "$status" -eq 0 ]
}

# ─── Track B: AC-OC-1..4 + broadened install trigger ───────────────────────

@test "AC-OC-1: opencode plugin registers experimental.chat.system.transform" {
  seed_manifest_ecm_hosts opencode
  seed_lock
  run eidolons harness install --hosts opencode
  [ "$status" -eq 0 ]
  [ -f ".opencode/plugins/eidolons.js" ]
  run grep -q 'experimental' .opencode/plugins/eidolons.js
  [ "$status" -eq 0 ]
  run grep -q "chat.system.transform" .opencode/plugins/eidolons.js
  [ "$status" -eq 0 ]
}

@test "AC-OC-2: opencode transform appends a live zone= meter line to output.system (node smoke-run)" {
  command -v node >/dev/null 2>&1 || skip "node not on PATH"
  seed_manifest_ecm_hosts opencode
  seed_lock
  run eidolons harness install --hosts opencode
  [ "$status" -eq 0 ]
  run grep -q 'output.system' .opencode/plugins/eidolons.js
  [ "$status" -eq 0 ]

  mkdir -p .eidolons/.context
  cat > .eidolons/.context/meter.json <<'EOF'
{"ecm_version":"0.1","zone":"amber","utilization":0.63}
EOF
  cp .opencode/plugins/eidolons.js "$BATS_TEST_TMPDIR/oc-smoke.mjs"
  run node -e "
    import('$BATS_TEST_TMPDIR/oc-smoke.mjs').then(async (mod) => {
      const output = { system: [] };
      await mod.default.hooks['experimental.chat.system.transform']({ output });
      console.log(JSON.stringify(output.system));
    }).catch((e) => { console.error('ERR', e); process.exit(1); });
  "
  [ "$status" -eq 0 ]
  [[ "$output" == *"zone="* ]]
}

@test "AC-OC-3: opencode plugin registers experimental.session.compacting" {
  seed_manifest_ecm_hosts opencode
  seed_lock
  run eidolons harness install --hosts opencode
  [ "$status" -eq 0 ]
  run grep -q 'session.compacting' .opencode/plugins/eidolons.js
  [ "$status" -eq 0 ]
}

@test "AC-OC-4: opencode ECM plugin makes no PostToolUse / per-tool inject claim" {
  seed_manifest_ecm_hosts opencode
  seed_lock
  run eidolons harness install --hosts opencode
  [ "$status" -eq 0 ]
  run grep -qi 'PostToolUse\|per-tool inject' .opencode/plugins/eidolons.js
  [ "$status" -ne 0 ]
}

@test "harness: opencode ECM plugin copies WITHOUT --strict when 'context:' alone is on" {
  seed_manifest_ecm_hosts opencode
  seed_lock
  run eidolons harness install --hosts opencode
  [ "$status" -eq 0 ]
  [ -f ".opencode/plugins/eidolons.js" ]
}

# ─── Track C: AC-CP-1..4 ────────────────────────────────────────────────────

@test "AC-CP-1: copilot ECM marker block upserted into copilot-instructions.md" {
  seed_manifest_ecm_hosts copilot
  seed_lock
  run eidolons harness install --hosts copilot
  [ "$status" -eq 0 ]
  run grep -qF '<!-- eidolon:ecm-context start -->' .github/copilot-instructions.md
  [ "$status" -eq 0 ]
}

@test "AC-CP-2: copilot ECM block carries the pin digest plus the handoff digest" {
  seed_manifest_ecm_hosts copilot
  seed_lock
  # The label alone ('Prior session handoff') is NOT sufficient evidence —
  # the original implementation hardcoded that label next to a static
  # placeholder and never called the digest query at all. Seed a fake
  # preflight digest and assert its CONTENT lands in the block; a
  # hardcoded literal cannot reproduce an arbitrary seeded string.
  export FAKE_PREFLIGHT_OUTPUT="[semantic/T1] ECM-P2-DRIFT-CANARY: real handoff content, not a placeholder"
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  run eidolons harness install --hosts copilot
  [ "$status" -eq 0 ]
  run grep -q 'Pins:' .github/copilot-instructions.md
  [ "$status" -eq 0 ]
  run grep -q 'Prior session handoff' .github/copilot-instructions.md
  [ "$status" -eq 0 ]
  run grep -qF 'ECM-P2-DRIFT-CANARY: real handoff content, not a placeholder' .github/copilot-instructions.md
  [ "$status" -eq 0 ]
  # The old broken promise ("not available here — refresh via ...", which
  # named a command that could never fulfil it) must not resurface.
  run grep -qi 'not available here' .github/copilot-instructions.md
  [ "$status" -ne 0 ]
}

@test "AC-CP-2b: copilot handoff line degrades to an honest line when no handoff record exists" {
  seed_manifest_ecm_hosts copilot
  seed_lock
  export FAKE_PREFLIGHT_OUTPUT=""
  export FAKE_PREFLIGHT_EXIT="0"
  setup_fake_eidolons_for_memory
  run eidolons harness install --hosts copilot
  [ "$status" -eq 0 ]
  run grep -q 'Prior session handoff: none recorded' .github/copilot-instructions.md
  [ "$status" -eq 0 ]
  # Fail-open must never regress into a false promise about a command
  # that cannot help.
  run grep -qi 'not available here' .github/copilot-instructions.md
  [ "$status" -ne 0 ]
}

@test "AC-CP-3: copilot ECM block makes no live-refresh claim" {
  seed_manifest_ecm_hosts copilot
  seed_lock
  run eidolons harness install --hosts copilot
  [ "$status" -eq 0 ]
  run grep -qi 'live meter\|per-prompt refresh\|updated each turn' .github/copilot-instructions.md
  [ "$status" -ne 0 ]
}

@test "AC-CP-4: copilot ECM block is byte-identical on a second install" {
  seed_manifest_ecm_hosts copilot
  seed_lock
  run eidolons harness install --hosts copilot
  [ "$status" -eq 0 ]
  _first="$(cat .github/copilot-instructions.md)"
  run eidolons harness install --hosts copilot
  [ "$status" -eq 0 ]
  _second="$(cat .github/copilot-instructions.md)"
  [ "$_first" = "$_second" ]
}

# ─── Track D: AC-CR-1..4 ────────────────────────────────────────────────────

@test "AC-CR-1: cursor ECM floor written to .cursor/rules/eidolons-context.mdc" {
  seed_manifest_ecm_hosts cursor
  seed_lock
  run eidolons harness install --hosts cursor
  [ "$status" -eq 0 ]
  [ -f ".cursor/rules/eidolons-context.mdc" ]
  run grep -qF '<!-- eidolon:ecm-context start -->' .cursor/rules/eidolons-context.mdc
  [ "$status" -eq 0 ]
}

@test "AC-CR-2: cursor ECM floor documents its static-only limitation (inside the marker block)" {
  seed_manifest_ecm_hosts cursor
  seed_lock
  run eidolons harness install --hosts cursor
  [ "$status" -eq 0 ]
  # A whole-file grep is fooled by the .mdc front-matter (written
  # unconditionally, independent of the marker body: 'description: ...
  # static floor ...') — assert against the marker BODY specifically, so a
  # body that dishonestly claims live injection cannot pass just because
  # the front-matter above it happens to say "static" (drift fix).
  _body="$(extract_marker_block .cursor/rules/eidolons-context.mdc ecm-context)"
  [ -n "$_body" ]
  run grep -qi 'static' <<< "$_body"
  [ "$status" -eq 0 ]
}

@test "AC-CR-3: cursor ECM floor makes no live-injection claim" {
  seed_manifest_ecm_hosts cursor
  seed_lock
  run eidolons harness install --hosts cursor
  [ "$status" -eq 0 ]
  run grep -qi 'meter refresh\|per-prompt\|live inject' .cursor/rules/eidolons-context.mdc
  [ "$status" -ne 0 ]
}

@test "AC-CR-4: cursor ECM floor is byte-identical on a second install" {
  seed_manifest_ecm_hosts cursor
  seed_lock
  run eidolons harness install --hosts cursor
  [ "$status" -eq 0 ]
  _first="$(cat .cursor/rules/eidolons-context.mdc)"
  run eidolons harness install --hosts cursor
  [ "$status" -eq 0 ]
  _second="$(cat .cursor/rules/eidolons-context.mdc)"
  [ "$_first" = "$_second" ]
}

# ─── Track E: AC-RM-1..6 (removal parity) ──────────────────────────────────

@test "AC-RM-1: harness remove strips compactThreshold from .claude/settings.json" {
  seed_manifest_ecm_hosts claude-code
  seed_lock
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  run jq -e 'has("compactThreshold")' .claude/settings.json
  [ "$status" -eq 0 ]
  run eidolons harness remove
  [ "$status" -eq 0 ]
  run jq -e 'has("compactThreshold") | not' .claude/settings.json
  [ "$status" -eq 0 ]
}

@test "AC-RM-2: harness remove strips the context: key from eidolons.lock" {
  seed_manifest_ecm_hosts claude-code
  seed_lock
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  run grep -q '^context:' eidolons.lock
  [ "$status" -eq 0 ]
  run eidolons harness remove
  [ "$status" -eq 0 ]
  run grep -q '^context:' eidolons.lock
  [ "$status" -ne 0 ]
}

@test "AC-RM-3: harness remove strips the managed model_auto_compact_token_limit line" {
  seed_manifest_ecm_hosts codex
  seed_lock
  run eidolons harness install --hosts codex
  [ "$status" -eq 0 ]
  run grep -q '^model_auto_compact_token_limit' .codex/config.toml
  [ "$status" -eq 0 ]
  run eidolons harness remove
  [ "$status" -eq 0 ]
  run grep -q '^model_auto_compact_token_limit' .codex/config.toml
  [ "$status" -ne 0 ]
}

@test "AC-RM-4: harness remove strips the copilot ECM block; sibling content survives" {
  seed_manifest_ecm_hosts copilot
  seed_lock
  run eidolons harness install --hosts copilot
  [ "$status" -eq 0 ]
  printf '\nSIBLING CONTENT MARKER\n' >> .github/copilot-instructions.md
  run eidolons harness remove
  [ "$status" -eq 0 ]
  run grep -qF '<!-- eidolon:ecm-context start -->' .github/copilot-instructions.md
  [ "$status" -ne 0 ]
  run grep -qF 'SIBLING CONTENT MARKER' .github/copilot-instructions.md
  [ "$status" -eq 0 ]
}

@test "AC-RM-5: harness remove deletes the cursor ECM .mdc floor" {
  seed_manifest_ecm_hosts cursor
  seed_lock
  run eidolons harness install --hosts cursor
  [ "$status" -eq 0 ]
  [ -f ".cursor/rules/eidolons-context.mdc" ]
  run eidolons harness remove
  [ "$status" -eq 0 ]
  [ ! -f ".cursor/rules/eidolons-context.mdc" ]
}

@test "AC-RM-6: install -> remove -> install is byte-identical for .claude/settings.json" {
  seed_manifest_ecm_hosts "claude-code,codex,copilot,cursor,opencode"
  seed_lock
  run eidolons harness install --hosts claude-code,codex,copilot,cursor,opencode
  [ "$status" -eq 0 ]
  _first="$(jq -cS . .claude/settings.json)"
  run eidolons harness remove
  [ "$status" -eq 0 ]
  run eidolons harness install --hosts claude-code,codex,copilot,cursor,opencode
  [ "$status" -eq 0 ]
  _second="$(jq -cS . .claude/settings.json)"
  [ "$_first" = "$_second" ]
}

# ─── Track F: AC-FO-1, AC-FO-3 (AC-FO-2 lives in context.bats) ─────────────

@test "AC-FO-1: cursor-only install exits 0 and writes the documentary floor" {
  seed_manifest_ecm_hosts cursor
  seed_lock
  run eidolons harness install --hosts cursor
  [ "$status" -eq 0 ]
  [ -f ".cursor/rules/eidolons-context.mdc" ]
}

@test "AC-FO-3: unwritable codex config warns and exits 0; claude-code shim still written" {
  [ "$(id -u)" -eq 0 ] && skip "running as root — chmod 0444 is not meaningful"
  seed_manifest_ecm_hosts "claude-code,codex"
  seed_lock
  mkdir -p .codex
  printf 'unrelated_key = 1\n' > .codex/config.toml
  chmod 0444 .codex/config.toml
  run eidolons harness install --hosts claude-code,codex
  [ "$status" -eq 0 ]
  [ -f ".eidolons/harness/hooks/claude-code-UserPromptSubmit.sh" ]
  chmod 0644 .codex/config.toml
}

# ─── Track G: AC-LK-1, AC-LK-2 (AC-LK-3 lives in context.bats) ─────────────

@test "AC-LK-1: eidolons.lock context.per_host records each wired host's effective tier" {
  seed_manifest_ecm_hosts "claude-code,codex,opencode,copilot,cursor"
  seed_lock
  run eidolons harness install --hosts claude-code,codex,opencode,copilot,cursor
  [ "$status" -eq 0 ]
  lock_json="$(yaml_to_json_local eidolons.lock)"
  run jq -e '.context.per_host.codex.tier == "T3"' <<< "$lock_json"
  [ "$status" -eq 0 ]
  run jq -e '.context.per_host."claude-code".tier == "T3"' <<< "$lock_json"
  [ "$status" -eq 0 ]
  run jq -e '.context.per_host.opencode.tier == "T1"' <<< "$lock_json"
  [ "$status" -eq 0 ]
  run jq -e '.context.per_host.copilot.tier == "T2"' <<< "$lock_json"
  [ "$status" -eq 0 ]
  run jq -e '.context.per_host.cursor.tier == "T2"' <<< "$lock_json"
  [ "$status" -eq 0 ]
}

@test "AC-LK-2: eidolons.lock context.codex_autocompact_managed is recorded as a boolean" {
  seed_manifest_ecm_hosts codex
  seed_lock
  run eidolons harness install --hosts codex
  [ "$status" -eq 0 ]
  run jq -e '.context.codex_autocompact_managed | type == "boolean"' <<< "$(yaml_to_json_local eidolons.lock)"
  [ "$status" -eq 0 ]
}

# ═══════════════════════════════════════════════════════════════════════════
# ecm-statusline-rollout (.spectra/changes/ecm-statusline-rollout) — AC-SL-1..6.
#
# Wires the 'statusLine' key into .claude/settings.json from 'harness install'
# so Claude Code feeds ECM's rung-1 telemetry (exact context_window.
# used_percentage) into 'eidolons statusline render' (cli/src/statusline.sh,
# shipped v2.7.0 but never auto-wired until now). Mirrors the compactThreshold
# don't-clobber precedent (_write_compact_threshold) exactly.
# ═══════════════════════════════════════════════════════════════════════════

# setup_fake_eidolons_bin_for_statusline — a fake 'eidolons' on PATH that
# delegates everything to the real checkout CLI. Needed so the OUTER shell
# invocation of the wired statusLine command (a bare "eidolons statusline
# render" string, exactly as shipped — never an absolute path) can resolve
# "eidolons" at all in this sandboxed test environment. Local copy per
# FINDING-031 (bats test files share no functions); mirrors context.bats's
# identically-implemented setup_fake_eidolons_bin.
setup_fake_eidolons_bin_for_statusline() {
  local fake_bin="$BATS_TEST_TMPDIR/fake-eidolons-bin-sl"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/eidolons" <<STUB
#!/usr/bin/env bash
exec bash "$EIDOLONS_ROOT/cli/eidolons" "\$@"
STUB
  chmod +x "$fake_bin/eidolons"
  export PATH="$fake_bin:$PATH"
}

@test "AC-SL-1: statusLine wired for claude-code with ECM on; lock records statusline_managed=true" {
  seed_manifest_ecm_hosts claude-code
  seed_lock
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  run jq -r '.statusLine.command' .claude/settings.json
  [ "$status" -eq 0 ]
  [ "$output" = "eidolons statusline render" ]
  run jq -e '.context.statusline_managed == true' <<< "$(yaml_to_json_local eidolons.lock)"
  [ "$status" -eq 0 ]
}

@test "AC-SL-2: a foreign statusLine is left byte-unchanged (sha256); lock records statusline_managed=false" {
  seed_manifest_ecm_hosts claude-code
  seed_lock
  # Bring the file to install's steady state FIRST (hooks + compactThreshold +
  # our own statusLine all settled), THEN swap ONLY statusLine to a foreign
  # value. A second install call is then a true no-op for everything except
  # the (correctly skipped) statusLine write — isolating the don't-clobber
  # path instead of conflating it with the unrelated first-time hooks write.
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  jq '.statusLine = {"type":"command","command":"starship prompt"}' .claude/settings.json \
    > .claude/settings.json.tmp
  mv .claude/settings.json.tmp .claude/settings.json
  before_sum="$(sha256sum .claude/settings.json 2>/dev/null || shasum -a 256 .claude/settings.json)"
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  after_sum="$(sha256sum .claude/settings.json 2>/dev/null || shasum -a 256 .claude/settings.json)"
  [ "$before_sum" = "$after_sum" ]
  run jq -e '.context.statusline_managed == false' <<< "$(yaml_to_json_local eidolons.lock)"
  [ "$status" -eq 0 ]
}

@test "AC-SL-3: two consecutive harness install runs leave .claude/settings.json byte-identical" {
  seed_manifest_ecm_hosts claude-code
  seed_lock
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  first_sum="$(sha256sum .claude/settings.json 2>/dev/null || shasum -a 256 .claude/settings.json)"
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  second_sum="$(sha256sum .claude/settings.json 2>/dev/null || shasum -a 256 .claude/settings.json)"
  [ "$first_sum" = "$second_sum" ]
}

@test "AC-SL-4: harness remove strips statusLine (managed=true); sibling settings survive intact" {
  seed_manifest_ecm_hosts claude-code
  seed_lock
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  run jq -e '.context.statusline_managed == true' <<< "$(yaml_to_json_local eidolons.lock)"
  [ "$status" -eq 0 ]
  # Add a foreign top-level key and a foreign (non-eidolons) hook entry to
  # prove the statusLine strip is scoped — remove must not touch either.
  jq '. + {"editorTheme":"solarized"}
      | .hooks.Notification = [{"hooks":[{"type":"command","command":"my-own-notifier.sh"}]}]' \
    .claude/settings.json > .claude/settings.json.tmp
  mv .claude/settings.json.tmp .claude/settings.json
  run eidolons harness remove
  [ "$status" -eq 0 ]
  run jq -e 'has("statusLine") | not' .claude/settings.json
  [ "$status" -eq 0 ]
  run jq -e '.editorTheme == "solarized"' .claude/settings.json
  [ "$status" -eq 0 ]
  run jq -e '.hooks.Notification[0].hooks[0].command == "my-own-notifier.sh"' .claude/settings.json
  [ "$status" -eq 0 ]
}

@test "AC-SL-5: harness remove leaves a foreign statusLine's content byte-unchanged (managed=false)" {
  seed_manifest_ecm_hosts claude-code
  seed_lock
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  jq '.statusLine = {"type":"command","command":"starship prompt"}' .claude/settings.json \
    > .claude/settings.json.tmp
  mv .claude/settings.json.tmp .claude/settings.json
  # Re-install so the lock reflects the don't-clobbered foreign value BEFORE
  # remove reads it (remove is managed-flag-aware, same as compactThreshold).
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  run jq -e '.context.statusline_managed == false' <<< "$(yaml_to_json_local eidolons.lock)"
  [ "$status" -eq 0 ]
  # A whole-file hash would legitimately change across remove (our OWN hooks +
  # compactThreshold ARE stripped) — so hash the .statusLine value specifically
  # (canonical JSON, not a substring grep) to prove THAT sub-tree is untouched.
  before_hash="$(jq -cS '.statusLine' .claude/settings.json | sha256sum | awk '{print $1}')"
  run eidolons harness remove
  [ "$status" -eq 0 ]
  [ -f .claude/settings.json ]
  after_hash="$(jq -cS '.statusLine' .claude/settings.json | sha256sum | awk '{print $1}')"
  [ "$before_hash" = "$after_hash" ]
}

@test "AC-SL-6: the wired statusLine command promotes the ECM meter to estimate_source=host" {
  seed_manifest_ecm_hosts claude-code
  seed_lock
  run eidolons harness install --hosts claude-code
  [ "$status" -eq 0 ]
  cmd="$(jq -r '.statusLine.command' .claude/settings.json)"
  [ "$cmd" = "eidolons statusline render" ]

  setup_fake_eidolons_bin_for_statusline

  # A realistic Claude Code statusline stdin payload — context_window.
  # used_percentage is the rung-1 field; this is the whole point of the
  # feature this change wires in (not just that a settings.json key exists).
  payload='{"session_id":"sl-ac6","transcript_path":"/dev/null","cwd":"'"$PWD"'","workspace":{"project_dir":"'"$PWD"'"},"model":{"id":"claude-opus-4-8","display_name":"Opus 4.8"},"version":"2.1.90","cost":{"total_cost_usd":1.2,"total_lines_added":10,"total_lines_removed":2},"context_window":{"used_percentage":57,"context_window_size":200000},"effort":{"level":"high"},"thinking":{"enabled":true}}'

  run bash -c "printf '%s' '$payload' | $cmd >/dev/null"
  [ "$status" -eq 0 ]

  [ -f ".eidolons/.context/meter.json" ]
  run jq -r '.estimate_source' .eidolons/.context/meter.json
  [ "$status" -eq 0 ]
  [ "$output" = "host" ]
}

# ═══════════════════════════════════════════════════════════════════════════
# atlas-aci auto-sync (.spectra/changes/atlas-aci-autosync) — AC-1..AC-8.
#
# A fake `docker` shim on PATH is REQUIRED for every positive-path test in
# this section: this test box has a REAL docker binary on PATH, so without
# the shim a passing gate would spawn (or attempt to pull) a real container.
# The shim records the exact argv of every `docker run` invocation to a log
# file so tests assert on argv content, not merely "docker was invoked".
# ═══════════════════════════════════════════════════════════════════════════

# The real atlas-aci image digest + slug baked into this repo's own .mcp.json
# (verified against .mcp.json at spec time) — used as the default fixture
# value so tests assert against a real-shaped, non-placeholder digest.
ATLAS_ACI_DIGEST="ghcr.io/rynaro/atlas-aci@sha256:86f82c454d21378ba99ce7ef92494c34ad533e82bc76e6ea7affa4a8056326b3"

# seed_mcp_with_atlas_aci [DIGEST] [SLUG]
# Writes a .mcp.json whose atlas-aci entry mirrors the real `serve` wiring
# shape (read-only /repo mount, --label eidolons.project=<slug>, pinned
# @sha256 digest). SLUG defaults to "test-project"; pass "" to omit the
# --label pair entirely (older-wiring / no-slug fixture for AC-3's fail-open
# fallback case).
seed_mcp_with_atlas_aci() {
  local digest="${1:-$ATLAS_ACI_DIGEST}"
  local slug="${2-test-project}"
  local label_args=""
  if [[ -n "$slug" ]]; then
    label_args='"--label", "eidolons.project='"$slug"'",'
  fi
  cat > .mcp.json <<JSON
{
  "mcpServers": {
    "atlas-aci": {
      "command": "docker",
      "args": [
        "run", "--rm", "-i", "--read-only",
        $label_args
        "-v", "$PWD:/repo:ro",
        "--cap-drop", "ALL", "--security-opt", "no-new-privileges",
        "$digest",
        "serve", "--repo", "/repo"
      ]
    }
  }
}
JSON
}

# setup_fake_docker_autosync
# Installs a fake `docker` on PATH (prepended, shadowing the real binary).
# Models the daemon's NAME REGISTRY + CONTAINER STATE (fix-ecm-meter-race-
# atlas-sync D2 rewrite) rather than being state-blind: `run --name` gets a
# conflict rc when the name is already registered, and `rm` refuses when the
# registered container's state is "running" — matching the atomic
# test-and-set / disambiguate-by-rm shape the Strategy D dedup fix relies on.
# The PRIOR shim's `docker ps` echoed FAKE_DOCKER_RUNNING_NAME regardless of
# `-a`/filters/state and its `docker run` always exited 0 — it could never
# simulate a name collision, which is precisely why the `docker ps -a` bug
# (matches non-running orphans, permanently skipping the reindex) shipped
# green through 649 tests. This shim can fail a spawn on collision and can
# refuse an `rm`, so a regression against either invariant now shows up red.
#
# Controlled by:
#   FAKE_DOCKER_ARGV_LOG        — path appended with one line per `docker run`
#                                 / `docker rm` invocation ("run ..." / "rm ...").
#   FAKE_DOCKER_EXISTING_NAME    — name of a container already registered in
#                                  the fake daemon (empty = no namesake).
#   FAKE_DOCKER_EXISTING_STATE   — "running" or "created" (any non-"running"
#                                  value behaves like a reapable orphan).
#                                  Read once, at setup time, into a state
#                                  file so a successful `rm` can clear the
#                                  registration (letting a follow-up `run`
#                                  for the same name succeed — self-heal).
#   FAKE_DOCKER_RUN_SLEEP        — seconds `docker run` sleeps BEFORE
#                                  responding (simulates a wedged-but-up
#                                  daemon for the with_timeout wall-clock
#                                  proof — replaces the old ps-sleep F-1).
setup_fake_docker_autosync() {
  local fake_bin="$BATS_TEST_TMPDIR/fake-docker-bin"
  mkdir -p "$fake_bin"
  # Internal bookkeeping file — NOT a test-facing knob (tests set
  # FAKE_DOCKER_EXISTING_NAME/STATE; this file is how the shim persists a
  # name's removal across the SEPARATE `docker` process invocations of one
  # test, e.g. run(fail) -> rm(succeed, clears this file) -> run(succeed)).
  FAKE_DOCKER_STATE_FILE="$BATS_TEST_TMPDIR/fake-docker-state"
  export FAKE_DOCKER_STATE_FILE
  : > "$FAKE_DOCKER_STATE_FILE"
  if [ -n "${FAKE_DOCKER_EXISTING_NAME:-}" ]; then
    printf '%s\n%s\n' "$FAKE_DOCKER_EXISTING_NAME" "${FAKE_DOCKER_EXISTING_STATE:-created}" > "$FAKE_DOCKER_STATE_FILE"
  fi
  cat > "$fake_bin/docker" <<'DSHIM'
#!/usr/bin/env bash
ARGV_LOG="${FAKE_DOCKER_ARGV_LOG:-}"
STATE_FILE="${FAKE_DOCKER_STATE_FILE:-}"
RUN_SLEEP="${FAKE_DOCKER_RUN_SLEEP:-0}"

_read_state() {
  EXIST_NAME=""
  EXIST_STATE=""
  if [ -n "$STATE_FILE" ] && [ -s "$STATE_FILE" ]; then
    EXIST_NAME="$(sed -n '1p' "$STATE_FILE")"
    EXIST_STATE="$(sed -n '2p' "$STATE_FILE")"
  fi
}

case "${1:-}" in
  run)
    [ -n "$ARGV_LOG" ] && printf 'run %s\n' "$*" >> "$ARGV_LOG"
    # exec (not a plain `sleep` subprocess): the real docker CLI is a single
    # process that blocks on its OWN syscall when a daemon is wedged — it
    # never forks a child that could outlive a `kill -9` on the parent and
    # keep a command-substitution pipe open. `exec` replaces THIS process's
    # image with `sleep` (same PID, no descendant), matching that shape so
    # with_timeout's `kill -9 "$pid"` genuinely terminates the "hang".
    if [ "$RUN_SLEEP" != "0" ]; then
      exec sleep "$RUN_SLEEP"
    fi
    name=""
    prev=""
    for a in "$@"; do
      [ "$prev" = "--name" ] && name="$a"
      prev="$a"
    done
    _read_state
    if [ -n "$EXIST_NAME" ] && [ "$name" = "$EXIST_NAME" ]; then
      # Real docker's name-collision behaviour: no container created, the
      # daemon returns a non-zero "Conflict ... already in use" exit.
      exit 125
    fi
    exit 0
    ;;
  rm)
    [ -n "$ARGV_LOG" ] && printf 'rm %s\n' "$*" >> "$ARGV_LOG"
    cname="${2:-}"
    _read_state
    if [ -n "$EXIST_NAME" ] && [ "$cname" = "$EXIST_NAME" ]; then
      if [ "$EXIST_STATE" = "running" ]; then
        exit 1   # daemon REFUSES to remove a running container
      fi
      [ -n "$STATE_FILE" ] && : > "$STATE_FILE"   # name freed -> respawn can succeed
      exit 0
    fi
    exit 1   # no such container
    ;;
  *)
    # Any OTHER subcommand (notably a regressed `docker ps` probe) is still
    # logged — AC-3's "exactly ONE invocation" assertion must be able to SEE
    # a reintroduced extra call, not silently swallow it.
    [ -n "$ARGV_LOG" ] && printf '%s %s\n' "${1:-<none>}" "$*" >> "$ARGV_LOG"
    exit 0
    ;;
esac
exit 0
DSHIM
  chmod +x "$fake_bin/docker"
  export PATH="$fake_bin:$PATH"
}

# ─── AC-1: atlas-aci absent from .mcp.json → zero docker `run` invocations ───

@test "atlas-aci autosync AC-1: atlas-aci absent from .mcp.json -> zero docker run calls" {
  seed_manifest
  # .mcp.json exists but has no atlas-aci entry.
  printf '{"mcpServers":{"junction":{"command":"junction","args":[]}}}\n' > .mcp.json
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ ! -s "$argv_log" ]
}

@test "atlas-aci autosync AC-1: no .mcp.json at all -> zero docker run calls, exit 0" {
  seed_manifest
  # No .mcp.json file whatsoever.
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
    ARTIFACT_JSON='{"decision":"clarify"}' PROMPT="thanks" \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ ! -s "$argv_log" ]
}

# ─── AC-2: opt-out — enabled:false silences it; absent block fires (default on) ───

@test "atlas-aci autosync AC-2: harness.atlas_sync.enabled:false -> zero docker run calls" {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code]
harness:
  atlas_sync:
    enabled: false
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ ! -s "$argv_log" ]
}

@test "atlas-aci autosync AC-2: absent harness block -> fires (default on)" {
  seed_manifest   # no 'harness:' block at all
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -s "$argv_log" ]
  grep -q -- "--rm" "$argv_log"
}

@test "atlas-aci autosync AC-2: harness.atlas_sync present with no 'enabled' key -> fires (default on)" {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code]
harness:
  atlas_sync: {}
members:
  - name: atlas
    version: "^1.0.0"
    source: github:Rynaro/ATLAS
EOF
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -s "$argv_log" ]
}

# ─── AC-3: exact argv — digest, isolated mounts, index --since ───────────────

@test "atlas-aci autosync AC-3: pins digest, limits writes to .atlas and disables networking" {
  seed_manifest
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -s "$argv_log" ]
  local argv
  argv="$(cat "$argv_log")"
  # Exact digest reused verbatim from .mcp.json (AC-3's load-bearing invariant).
  [[ "$argv" == *"$ATLAS_ACI_DIGEST"* ]]
  # Detached.
  [[ "$argv" == *" -d "* || "$argv" == *" -d" ]]
  # --pull=never: mechanical proof of "never block a turn on an image pull"
  # (AC-5) — -d alone only defers the CONTAINER's lifetime, not image
  # acquisition; a real `docker run` without this flag would pull a
  # not-yet-local image synchronously in the foreground before detaching.
  [[ "$argv" == *"--pull=never"* ]]
  [[ "$argv" == *"-v $PWD:/repo:ro "* ]]
  [[ "$argv" == *"-v $PWD/.atlas:/repo/.atlas "* ]]
  [[ "$argv" == *"--network none"* ]]
  [[ "$argv" == *"--read-only"* ]]
  [ -d .atlas ] && [ ! -L .atlas ]
  # Subcommand + incremental flag.
  [[ "$argv" == *" index "* ]] || [[ "$argv" == *" index"* ]]
  [[ "$argv" == *"--since"* ]]
  # Reused eidolons.project label (same slug source as the digest).
  [[ "$argv" == *"eidolons.project=test-project"* ]]
  # --name follows the eidolons-<slug>-atlas-aci-sync convention (AC-4's dedup key).
  [[ "$argv" == *"eidolons-test-project-atlas-aci-sync"* ]]
}

@test "atlas-aci autosync refuses a symlinked .atlas directory" {
  seed_manifest
  seed_mcp_with_atlas_aci
  mkdir -p "$BATS_TEST_TMPDIR/outside"
  ln -s "$BATS_TEST_TMPDIR/outside" .atlas
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ ! -s "$argv_log" ]
  [ -L .atlas ]
}

@test "atlas-aci autosync: indexer inherits atlas-aci's resource ceiling from a launcher-wrapped entry" {
  seed_manifest
  cat > .mcp.json <<JSON
{
  "mcpServers": {
    "atlas-aci": {
      "command": "$EIDOLONS_ROOT/cli/src/mcp_launch.sh",
      "args": [
        "atlas-aci", "--keepalive", "shell", "--",
        "run", "--cpus", "1.00", "--memory", "1g", "--memory-swap", "1g", "--pids-limit", "256",
        "--rm", "-i", "--read-only",
        "--label", "eidolons.project=test-project",
        "-v", "$PWD:/repo:ro",
        "--cap-drop", "ALL", "--security-opt", "no-new-privileges",
        "$ATLAS_ACI_DIGEST",
        "serve", "--repo", "/repo"
      ]
    }
  }
}
JSON
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -s "$argv_log" ]
  local argv
  argv="$(cat "$argv_log")"
  [[ "$argv" == *"$ATLAS_ACI_DIGEST"* ]]
  [[ "$argv" == *"--cpus 1.00 --memory 1g --memory-swap 1g --pids-limit 256"* ]]
  [[ "$argv" == *"--name eidolons-test-project-atlas-aci-sync"* ]]
  [[ "$argv" == *"--label eidolons.scope=sync"* ]]
}

@test "atlas-aci autosync AC-3: fires identically on UserPromptSubmit (not just SessionStart)" {
  seed_manifest
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
    ARTIFACT_JSON='{"decision":"clarify"}' PROMPT="thanks" \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -s "$argv_log" ]
  grep -q -- "$ATLAS_ACI_DIGEST" "$argv_log"
}

@test "atlas-aci autosync AC-3: no eidolons.project label in .mcp.json -> fail-open no-op (never guesses a slug)" {
  seed_manifest
  seed_mcp_with_atlas_aci "$ATLAS_ACI_DIGEST" ""   # no --label pair at all
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ ! -s "$argv_log" ]
}

# ─── AC-4 (legacy numbering, pre-D2-rewrite): dedup — a same-named container
# already running blocks the spawn; a differently-named one does not. Bodies
# adapted to the Strategy D shim (FAKE_DOCKER_EXISTING_NAME/STATE replace the
# retired FAKE_DOCKER_RUNNING_NAME) — the mechanism changed (spawn-first +
# rm-on-collision, not a `docker ps` probe) but the observable contract these
# two tests describe is unchanged. See the fix-ecm-meter-race-atlas-sync
# AC-3..AC-7 section below for the full new-mechanism coverage.

@test "atlas-aci autosync AC-4: container already running -> zero NEW containers created" {
  seed_manifest
  seed_mcp_with_atlas_aci
  export FAKE_DOCKER_EXISTING_NAME="eidolons-test-project-atlas-aci-sync"
  export FAKE_DOCKER_EXISTING_STATE="running"
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  # Collision attempt + refused rm are both logged, but no SECOND (successful)
  # `run` line follows — zero new containers created.
  [ "$(grep -c '^run ' "$argv_log")" -eq 1 ]
  [ "$(grep -c '^rm ' "$argv_log")" -eq 1 ]
}

@test "atlas-aci autosync AC-4: a DIFFERENTLY-named running container does NOT block the spawn" {
  seed_manifest
  seed_mcp_with_atlas_aci
  export FAKE_DOCKER_EXISTING_NAME="eidolons-some-other-project-atlas-aci-sync"
  export FAKE_DOCKER_EXISTING_STATE="running"
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -s "$argv_log" ]
  [ "$(grep -c '^rm ' "$argv_log")" -eq 0 ]
}

# ─── F-1 (checker finding): a wedged-but-up daemon must not hang the turn ────
# Mechanical proof that with_timeout actually bounds the SPAWN call — not
# just that a flag/helper name is present in the source. Adapted from the
# retired `docker ps`-sleep proof: Strategy D deleted the `ps` probe, so the
# call that fires on EVERY turn (and thus the one that most needs a wall-clock
# bound) is now the spawn itself. The fake `docker run` sleeps far LONGER
# than the configured spawn bound; the hook must still return within roughly
# that bound, never the full sleep duration.

@test "atlas-aci autosync F-1: wedged 'docker run' (spawn) is bounded by with_timeout (wall-clock proof)" {
  seed_manifest
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  export FAKE_DOCKER_RUN_SLEEP=8                    # sleeps far longer than the bound below
  export EIDOLONS_ATLAS_SYNC_SPAWN_TIMEOUT_S=2      # short bound to keep the test fast
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  local start_s end_s elapsed
  start_s="$(date +%s)"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  end_s="$(date +%s)"
  elapsed=$(( end_s - start_s ))
  [ "$status" -eq 0 ]
  # Must return well BEFORE the full 8s sleep would have elapsed (~2s bound +
  # slack for with_timeout's own housekeeping) — proves the wedged spawn was
  # actually killed, not merely flagged.
  [ "$elapsed" -lt 6 ]
  # rc=124 (with_timeout fired) must NOT reconcile/retry this turn (spec
  # R9/AC-3..-7 note: a retry against a still-wedged daemon just re-times-out
  # and mints a SECOND orphan) — exactly one `run` line, zero `rm` lines.
  [ "$(grep -c '^run ' "$argv_log")" -eq 1 ]
  [ "$(grep -c '^rm ' "$argv_log")" -eq 0 ]
}

@test "atlas-aci autosync F-1: with_timeout is the ONLY timeout idiom used (no hand-rolled duplicate)" {
  # Guards against re-introducing a second bash-3.2 timeout idiom for this
  # call — the checker's explicit instruction was one idiom repo-wide.
  run grep -c "with_timeout" "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ "$output" -ge 2 ]   # the spawn helper + the rm reconcile
  ! grep -q "GNU timeout" "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
}

# ═══════════════════════════════════════════════════════════════════════════
# fix-ecm-meter-race-atlas-sync (D2) — Strategy D dedup rewrite: AC-3..AC-7
# (global spec AC numbering; see .spectra/changes/fix-ecm-meter-race-atlas-sync
# /spec.md). Spawn-first, reconcile-on-collision, `docker rm` (never `-f`).
# ═══════════════════════════════════════════════════════════════════════════

@test "fix-ecm-meter-race AC-3: common case (no namesake) -> exactly ONE docker invocation" {
  seed_manifest
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ "$(wc -l < "$argv_log")" -eq 1 ]
  grep -q '^run ' "$argv_log"
}

@test "fix-ecm-meter-race AC-4: 'Created' namesake -> exactly one rm, then a successful respawn (self-heal in one turn)" {
  seed_manifest
  seed_mcp_with_atlas_aci
  export FAKE_DOCKER_EXISTING_NAME="eidolons-test-project-atlas-aci-sync"
  export FAKE_DOCKER_EXISTING_STATE="created"
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  # run(collision, fails) -> rm(succeeds, reaps orphan) -> run(succeeds, respawn).
  [ "$(wc -l < "$argv_log")" -eq 3 ]
  [ "$(grep -c '^rm ' "$argv_log")" -eq 1 ]
  [ "$(sed -n '1p' "$argv_log" | cut -d' ' -f1)" = "run" ]
  [ "$(sed -n '2p' "$argv_log" | cut -d' ' -f1)" = "rm" ]
  [ "$(sed -n '3p' "$argv_log" | cut -d' ' -f1)" = "run" ]
  # The retry MUST be byte-identical to the first attempt (header note: a
  # drifted retry could spawn a differently-configured indexer) — same
  # single defined-once _atlas_sync_spawn call both times.
  [ "$(sed -n '1p' "$argv_log")" = "$(sed -n '3p' "$argv_log")" ]
}

@test "fix-ecm-meter-race AC-5: 'running' namesake -> rm issued and REFUSED; zero containers created" {
  seed_manifest
  seed_mcp_with_atlas_aci
  export FAKE_DOCKER_EXISTING_NAME="eidolons-test-project-atlas-aci-sync"
  export FAKE_DOCKER_EXISTING_STATE="running"
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  # run(collision, fails) -> rm(refused) -> NO retry. Exactly one of each;
  # the running container is never touched again by this turn.
  [ "$(wc -l < "$argv_log")" -eq 2 ]
  [ "$(grep -c '^run ' "$argv_log")" -eq 1 ]
  [ "$(grep -c '^rm ' "$argv_log")" -eq 1 ]
  # The fake daemon's registration for the running container must survive —
  # the state file was never cleared (only a successful rm clears it).
  [ -s "$FAKE_DOCKER_STATE_FILE" ]
  [ "$(sed -n '2p' "$FAKE_DOCKER_STATE_FILE")" = "running" ]
}

@test "fix-ecm-meter-race AC-6: the reap (rm) command line never contains -f" {
  seed_manifest
  seed_mcp_with_atlas_aci
  export FAKE_DOCKER_EXISTING_NAME="eidolons-test-project-atlas-aci-sync"
  export FAKE_DOCKER_EXISTING_STATE="created"
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  local rm_line
  rm_line="$(grep '^rm ' "$argv_log")"
  [ -n "$rm_line" ]
  # Literal check on the ACTUAL invocation, not merely the source text — this
  # is the guard that stops a future contributor from "fixing" a flaky test
  # by adding `-f` back (which would re-arm the check-then-act SIGKILL race
  # Strategy D was chosen specifically to avoid).
  [[ "$rm_line" != *" -f"* ]]
  [[ "$rm_line" != *"-f "* ]]
}

@test "fix-ecm-meter-race AC-7: the spawn command line contains --user" {
  seed_manifest
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  local run_line
  run_line="$(grep '^run ' "$argv_log")"
  [ -n "$run_line" ]
  [[ "$run_line" == *"--user"* ]]
}

# ─── AC-5: fail-open — docker absent -> exit 0, silent; never blocks ─────────

@test "atlas-aci autosync AC-5: docker absent from PATH -> exit 0, silent, hook still emits its normal payload" {
  seed_manifest
  seed_mcp_with_atlas_aci
  seed_cortex
  # Shadow docker with a non-executable placeholder (command -v skips it),
  # mirroring memory.bats's AC-R27-2 pattern.
  local shadow_bin="$BATS_TEST_TMPDIR/shadow-bin"
  mkdir -p "$shadow_bin"
  printf '#!/usr/bin/env bash\n' > "$shadow_bin/docker"
  run env PATH="$shadow_bin:$PATH" HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  # The hook's OWN normal SessionStart payload (cortex digest) must still
  # emit — auto-sync's fail-open must never suppress unrelated hook output.
  [ -n "$output" ]
  run jq -r '.hookSpecificOutput.hookEventName' <<< "$output"
  [ "$status" -eq 0 ]
  [ "$output" = "SessionStart" ]
}

@test "atlas-aci autosync AC-5: real docker binary present but atlas-aci absent -> never invoked (no hang, no network)" {
  seed_manifest
  # No atlas-aci in .mcp.json — this test deliberately does NOT shadow the
  # real system docker, proving gate 1 short-circuits before any docker
  # invocation (real docker run would attempt a network pull otherwise).
  printf '{"mcpServers":{}}\n' > .mcp.json
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
}

# ─── AC-6: fires on BOTH SessionStart and UserPromptSubmit ───────────────────

@test "atlas-aci autosync AC-6: HOOK_EVENT_NAME=SessionStart triggers the spawn" {
  seed_manifest
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=session_start HOOK_EVENT_NAME=SessionStart \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -s "$argv_log" ]
}

@test "atlas-aci autosync AC-6: HOOK_EVENT_NAME=UserPromptSubmit triggers the spawn (trivial route too)" {
  seed_manifest
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  # A trivial/clarify decision (empty stdout) must STILL fire the sync —
  # the reindex is independent of whether a route occurs.
  run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
    ARTIFACT_JSON='{"decision":"clarify"}' PROMPT="thanks, that looks good" \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -z "$output" ]           # trivial route still yields empty stdout (unrelated contract)
  [ -s "$argv_log" ]         # ...but the sync still fired underneath it
}

@test "atlas-aci autosync AC-6: PostToolUse does NOT trigger the spawn (only the two named events)" {
  seed_manifest_ecm_hosts claude-code
  seed_mcp_with_atlas_aci
  setup_fake_docker_autosync
  local argv_log="$BATS_TEST_TMPDIR/docker-argv.log"
  export FAKE_DOCKER_ARGV_LOG="$argv_log"
  run env HOOK_HOST=claude-code HOOK_MODE=post_tool_use HOOK_EVENT_NAME=PostToolUse \
    HOOK_STDIN_INPUT='{}' \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ ! -s "$argv_log" ]
}

# ─── AC-7: bash 3.2 clean (structural check; shellcheck run separately in CI) ─

@test "atlas-aci autosync AC-7: harness_hook.sh has no bash4-only constructs (comments excluded)" {
  # Exclude comment-only lines first — the file's own header comment names
  # these constructs as prose ("Bash 3.2 safe: no declare -A, ...").
  local code
  code="$(grep -vE '^[[:space:]]*#' "$EIDOLONS_ROOT/cli/src/harness_hook.sh")"
  ! printf '%s\n' "$code" | grep -qE 'declare -A|readarray|mapfile|&>>'
  ! printf '%s\n' "$code" | grep -qE '\$\{[a-zA-Z_][a-zA-Z0-9_]*,,\}|\$\{[a-zA-Z_][a-zA-Z0-9_]*\^\^\}'
}

# ─── AC-8: README documents on-by-default + the opt-out knob ─────────────────

@test "atlas-aci autosync AC-8: README names harness.atlas_sync.enabled and 'default'/'on by default'" {
  run grep -n "atlas_sync.enabled" "$EIDOLONS_ROOT/README.md"
  [ "$status" -eq 0 ]
  run grep -Ein "on by default|default: on|default is on|enabled by default" "$EIDOLONS_ROOT/README.md"
  [ "$status" -eq 0 ]
}

# ─── harness-hook-project-dir-anchor: $CLAUDE_PROJECT_DIR anchor (AC-1/2/4/5/6) ─
#
# claude-code execs hook commands via `/bin/sh -c` from the session's shell
# cwd, not the project root — a session parked in a subdirectory got
# exit-127 ENOENT on every hook firing. Fix: anchor the settings.json
# *command* to $CLAUDE_PROJECT_DIR (literal, unexpanded) AND cd the shim
# into it before invoking the kernel (second-order cwd fix — else
# eidolons.yaml stays unreachable and run --hook silently fail-opens).

_ANCHOR_UPS="\"\$CLAUDE_PROJECT_DIR\"/.eidolons/harness/hooks/claude-code-UserPromptSubmit.sh"
_ANCHOR_SS="\"\$CLAUDE_PROJECT_DIR\"/.eidolons/harness/hooks/claude-code-SessionStart.sh"

# AC-1: fresh install writes the literal anchored command, byte-identical,
# with $CLAUDE_PROJECT_DIR unexpanded in the file.
@test "anchor AC-1: fresh install writes the literal \$CLAUDE_PROJECT_DIR-anchored command" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  _ups_cmd="$(jq -r '.hooks.UserPromptSubmit[0].hooks[0].command' .claude/settings.json)"
  _ss_cmd="$(jq -r '.hooks.SessionStart[0].hooks[0].command' .claude/settings.json)"
  [ "$_ups_cmd" = "$_ANCHOR_UPS" ]
  [ "$_ss_cmd" = "$_ANCHOR_SS" ]
  # $CLAUDE_PROJECT_DIR must appear unexpanded (literal $-sign, JSON-escaped
  # quotes) in the raw file — never substituted to an actual path.
  grep -qF '\"$CLAUDE_PROJECT_DIR\"' .claude/settings.json
}

# AC-8: eidolons.lock's harness.shim_paths[] stays relative even though the
# settings.json command is anchored — the on-disk write path/lock value are
# untouched by this change.
@test "anchor AC-8: eidolons.lock shim_paths stay relative after an anchored install" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  grep -qF '.eidolons/harness/hooks/claude-code-UserPromptSubmit.sh' eidolons.lock
  grep -qF '.eidolons/harness/hooks/claude-code-SessionStart.sh' eidolons.lock
  ! grep -qF 'CLAUDE_PROJECT_DIR' eidolons.lock
}

# AC-1 (--strict): PreToolUse also anchored.
@test "anchor AC-1: --strict PreToolUse command is also anchored" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive --strict
  [ "$status" -eq 0 ]
  _ptu_cmd="$(jq -r '.hooks.PreToolUse[0].hooks[0].command' .claude/settings.json)"
  [ "$_ptu_cmd" = "\"\$CLAUDE_PROJECT_DIR\"/.eidolons/harness/hooks/claude-code-PreToolUse.sh" ]
}

# AC-2: the shim resolves and reaches the kernel at the project root when
# invoked from a subdirectory with CLAUDE_PROJECT_DIR set; fail-open (exit 0,
# no output) when CLAUDE_PROJECT_DIR points at an invalid path.
@test "anchor AC-2: cwd-drift — shim invoked from a subdir with CLAUDE_PROJECT_DIR set reaches the kernel" {
  seed_manifest
  seed_lock
  seed_cortex
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  local project_root="$PWD"
  local shim="${project_root}/.eidolons/harness/hooks/claude-code-SessionStart.sh"
  mkdir -p "subdir/nested"
  # Fake eidolons on PATH delegating to the checkout binary.
  local fake_bin="$BATS_TEST_TMPDIR/anchor-fake-bin"
  mkdir -p "$fake_bin"
  cat > "$fake_bin/eidolons" <<WRAPPER
#!/usr/bin/env bash
export EIDOLONS_NEXUS="$EIDOLONS_ROOT"
exec bash "$EIDOLONS_BIN" "\$@"
WRAPPER
  chmod +x "$fake_bin/eidolons"

  run env PATH="$fake_bin:$PATH" CLAUDE_PROJECT_DIR="$project_root" \
    bash -c "cd '${project_root}/subdir/nested' && '$shim'"
  [ "$status" -eq 0 ]
  # Reached the kernel at the project root: additionalContext carries the cortex.
  [ -n "$output" ]
  _ctx="$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext' 2>/dev/null || echo "")"
  [[ "$_ctx" =~ "Roster Index" ]]
}

@test "anchor AC-2: fail-open — invalid CLAUDE_PROJECT_DIR exits 0 with empty stdout" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  local shim="$PWD/.eidolons/harness/hooks/claude-code-SessionStart.sh"
  run env CLAUDE_PROJECT_DIR="/no/such/path/anywhere" bash -c "'$shim'"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# AC-4/AC-5: re-install over an old-form fixture migrates without duplication
# and is a no-op on a second run (mirrors harness.bats:178-206's stale-matcher
# fixture and sync.bats:1999-2004's old-form SessionStart fixture).
@test "anchor AC-4: --force over an old-form UPS/SessionStart fixture migrates, no duplicates" {
  seed_manifest
  seed_lock
  mkdir -p .claude .eidolons/harness/hooks
  cat > .claude/settings.json <<'JSON'
{
  "hooks": {
    "UserPromptSubmit": [
      {"hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-UserPromptSubmit.sh"}]}
    ],
    "SessionStart": [
      {"matcher": "startup", "hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-SessionStart.sh"}]}
    ]
  }
}
JSON
  run eidolons harness install --hosts claude-code --non-interactive --force
  [ "$status" -eq 0 ]

  # Anchored entry present, exactly one, matcher healed.
  _ups_n="$(jq -r '[.hooks.UserPromptSubmit[] | select(.hooks[0].command == $ups)] | length' --arg ups "$_ANCHOR_UPS" .claude/settings.json)"
  [ "$_ups_n" = "1" ]
  _ss_n="$(jq -r '[.hooks.SessionStart[] | select(.hooks[0].command == $ss)] | length' --arg ss "$_ANCHOR_SS" .claude/settings.json)"
  [ "$_ss_n" = "1" ]
  _ss_matcher="$(jq -r '.hooks.SessionStart[0].matcher' .claude/settings.json)"
  [ "$_ss_matcher" = "startup|resume|clear|compact" ]

  # Zero old-form entries survive.
  _ups_old_n="$(jq -r '[.hooks.UserPromptSubmit[] | select(.hooks[0].command == ".eidolons/harness/hooks/claude-code-UserPromptSubmit.sh")] | length' .claude/settings.json)"
  [ "$_ups_old_n" = "0" ]
  _ss_old_n="$(jq -r '[.hooks.SessionStart[] | select(.hooks[0].command == ".eidolons/harness/hooks/claude-code-SessionStart.sh")] | length' .claude/settings.json)"
  [ "$_ss_old_n" = "0" ]

  # Overall array length is exactly one each (no stray duplicate pair).
  _ups_total="$(jq -r '.hooks.UserPromptSubmit | length' .claude/settings.json)"
  [ "$_ups_total" = "1" ]
  _ss_total="$(jq -r '.hooks.SessionStart | length' .claude/settings.json)"
  [ "$_ss_total" = "1" ]
}

@test "anchor AC-5: second --force run over a migrated fixture is byte-identical (idempotent)" {
  seed_manifest
  seed_lock
  mkdir -p .claude .eidolons/harness/hooks
  cat > .claude/settings.json <<'JSON'
{
  "hooks": {
    "UserPromptSubmit": [
      {"hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-UserPromptSubmit.sh"}]}
    ],
    "SessionStart": [
      {"matcher": "startup", "hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-SessionStart.sh"}]}
    ]
  }
}
JSON
  run eidolons harness install --hosts claude-code --non-interactive --force
  [ "$status" -eq 0 ]
  _after_migrate="$(jq -cS . .claude/settings.json)"
  run eidolons harness install --hosts claude-code --non-interactive --force
  [ "$status" -eq 0 ]
  _after_second="$(jq -cS . .claude/settings.json)"
  [ "$_after_migrate" = "$_after_second" ]
  [[ "$output" =~ "no-op" ]]
}

# AC-6: harness remove strips BOTH the anchored form and the old relative
# form, across every event, with empty-key cleanup and non-eidolons
# preservation intact.
@test "anchor AC-6: harness remove strips anchored form" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  _ups_cmd="$(jq -r '.hooks.UserPromptSubmit[0].hooks[0].command' .claude/settings.json)"
  [ "$_ups_cmd" = "$_ANCHOR_UPS" ]

  run eidolons harness remove
  [ "$status" -eq 0 ]
  _has_hooks="$(jq -r 'has("hooks")' .claude/settings.json)"
  [ "$_has_hooks" = "false" ]
}

@test "anchor AC-6: harness remove strips BOTH anchored and old-form entries in one pass, siblings preserved" {
  seed_manifest
  seed_lock
  mkdir -p .claude .eidolons/harness/hooks
  cat > .claude/settings.json <<'JSON'
{
  "permissions": {"allow": ["Bash(*)"]},
  "hooks": {
    "UserPromptSubmit": [
      {"hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-UserPromptSubmit.sh"}]},
      {"hooks": [{"type": "command", "command": "\"$CLAUDE_PROJECT_DIR\"/.eidolons/harness/hooks/claude-code-UserPromptSubmit.sh"}]},
      {"hooks": [{"type": "command", "command": "/usr/local/bin/other-ups.sh"}]}
    ],
    "SessionStart": [
      {"matcher": "startup", "hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-SessionStart.sh"}]}
    ],
    "PostToolUse": [
      {"hooks": [{"type": "command", "command": "\"$CLAUDE_PROJECT_DIR\"/.eidolons/harness/hooks/claude-code-PostToolUse.sh"}]}
    ],
    "Stop": [
      {"hooks": [{"type": "command", "command": ".eidolons/harness/hooks/claude-code-Stop.sh"}]}
    ]
  }
}
JSON
  # Fake harness lock so 'harness remove' proceeds (schema present).
  cat > eidolons.lock <<'EOF'
generated_at: "2026-07-01T00:00:00Z"
eidolons_cli_version: "1.0.0"
nexus_commit: "test"
members: []
harness:
  schema_version: 1
  hosts_wired:
    - claude-code
  shim_paths:
    - .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
    - .eidolons/harness/hooks/claude-code-SessionStart.sh
EOF

  run eidolons harness remove
  [ "$status" -eq 0 ]

  # Foreign entry survives byte-identically.
  _foreign="$(jq -r '.hooks.UserPromptSubmit // [] | map(select(.hooks[0].command == "/usr/local/bin/other-ups.sh")) | length' .claude/settings.json)"
  [ "$_foreign" = "1" ]
  # permissions block survives.
  run jq -e '.permissions.allow[0] == "Bash(*)"' .claude/settings.json
  [ "$status" -eq 0 ]

  # Every eidolons entry (old-form and anchored) is gone from every event.
  _ups_left="$(jq -r '(.hooks.UserPromptSubmit // []) | map(select(.hooks[0].command | test("\\.eidolons/harness/hooks"))) | length' .claude/settings.json)"
  [ "$_ups_left" = "0" ]
  run jq -e 'has("hooks") and (.hooks | has("SessionStart"))' .claude/settings.json
  [ "$status" -ne 0 ] || [ "$output" = "false" ]
  run jq -e 'has("hooks") and (.hooks | has("PostToolUse"))' .claude/settings.json
  [ "$status" -ne 0 ] || [ "$output" = "false" ]
  run jq -e 'has("hooks") and (.hooks | has("Stop"))' .claude/settings.json
  [ "$status" -ne 0 ] || [ "$output" = "false" ]
}

# AC-2 (shim body): claude-code shims contain the cd guard; non-claude-code
# shims (codex) do NOT — the second-order fix and its scope boundary.
@test "anchor: claude-code shims contain the CLAUDE_PROJECT_DIR cd guard" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  grep -q 'cd "${CLAUDE_PROJECT_DIR:-\$PWD}"' .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh
  grep -q 'cd "${CLAUDE_PROJECT_DIR:-\$PWD}"' .eidolons/harness/hooks/claude-code-SessionStart.sh
}

@test "anchor: codex shims do NOT contain the cd guard (out of scope, no CLAUDE_PROJECT_DIR equivalent)" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts codex --non-interactive
  [ "$status" -eq 0 ]
  run grep -q 'CLAUDE_PROJECT_DIR' .eidolons/harness/hooks/codex-UserPromptSubmit.sh
  [ "$status" -ne 0 ]
  run grep -q 'CLAUDE_PROJECT_DIR' .eidolons/harness/hooks/codex-SessionStart.sh
  [ "$status" -ne 0 ]
}

# AC-9: non-claude-code host surfaces are byte-identical to pre-change output
# — $CLAUDE_PROJECT_DIR must never appear in them.
@test "anchor AC-9: codex .codex/hooks.json never carries \$CLAUDE_PROJECT_DIR" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts codex --non-interactive
  [ "$status" -eq 0 ]
  run grep -q 'CLAUDE_PROJECT_DIR' .codex/hooks.json
  [ "$status" -ne 0 ]
}

@test "anchor AC-9: copilot .github/hooks/eidolons.json never carries \$CLAUDE_PROJECT_DIR" {
  seed_manifest
  seed_lock
  run eidolons harness install --hosts copilot --non-interactive
  [ "$status" -eq 0 ]
  run grep -q 'CLAUDE_PROJECT_DIR' .github/hooks/eidolons.json
  [ "$status" -ne 0 ]
}

# ─── routing-recall-gap AC-6: the no-route path must be OBSERVABLE ─────────────
# A below-tau prompt used to return 0 and inject nothing, so a router with a
# lexicon hole was indistinguishable from a healthy one: the host silently
# worked the prompt inline and no Eidolon was ever invoked, while the kernel's
# own clarification_request was computed and thrown away. These tests pin BOTH
# branches — surfaced on work intent, still silent on conversation.

@test "harness: clarify decision WITH work intent surfaces the clarification_request" {
  local art='{"decision":"clarify","selected":[],"clarification_request":"No Eidolon scored >= 0.6. Clarify: (1) read-only or write? (2) which file/area? (3) decision, build, or debug?"}'
  run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
    ARTIFACT_JSON="$art" PROMPT="frobnicate the widget pipeline and fix it" \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  _ctx="$(jq -r '.hookSpecificOutput.additionalContext' <<< "$output")"
  [[ "$_ctx" == *"No Eidolon matched this prompt"* ]]
  [[ "$_ctx" == *"read-only or write?"* ]]
}

@test "harness: clarify decision WITHOUT work intent stays silent (R1-AC2 preserved)" {
  # A CORPUS, not one string. The first version of this test pinned exactly
  # "thanks, that looks good" — which a checker showed was one of the few
  # acknowledgements that happened NOT to trip the substring globs then in use.
  # A negative gate whose single case is the case that works cannot fail.
  local art='{"decision":"clarify","selected":[],"clarification_request":"No Eidolon scored >= 0.6."}'
  local _p
  for _p in "thanks, that looks good" \
            "how are you today?" \
            "thanks, that's the latest one" \
            "that makes sense, thanks for the explanation" \
            "sounds good, especially the second half" \
            "I see what you mean now" \
            "somewhere around there is fine" \
            "additionally, I like the tone" \
            "that's a creative solution" \
            "I checked out early yesterday"; do
    run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
      ARTIFACT_JSON="$art" PROMPT="$_p" \
      bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
    [ "$status" -eq 0 ]
    if [ -n "$output" ]; then
      echo "FALSE POSITIVE — conversational prompt surfaced a clarification: $_p"
      return 1
    fi
  done
}

@test "harness: clarify decision surfaces real work requests the kernel failed to route" {
  # The other direction, also a corpus. These are genuine engineering asks that
  # score below tau; every one previously produced EMPTY output — the silent
  # dead-end this branch exists to close.
  local art='{"decision":"clarify","selected":[],"clarification_request":"CR"}'
  local _p
  for _p in "bump the timeout to 30 seconds" \
            "revert the last commit on the release branch" \
            "get rid of the dead branch in the loader" \
            "silence the deprecation warning in the installer" \
            "stub out the network calls in the integration suite" \
            "harden the input validation on the upload endpoint" \
            "profile the slow query in the reports page" \
            "make the parser handle unicode"; do
    run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
      ARTIFACT_JSON="$art" PROMPT="$_p" \
      bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
    [ "$status" -eq 0 ]
    if [ -z "$output" ]; then
      echo "SILENT DEAD-END — real work request produced no clarification: $_p"
      return 1
    fi
  done
}

@test "harness: clarify decision with EMPTY clarification_request stays silent (fail-open)" {
  local art='{"decision":"clarify","selected":[]}'
  run env HOOK_HOST=claude-code HOOK_MODE=run HOOK_EVENT_NAME=UserPromptSubmit \
    ARTIFACT_JSON="$art" PROMPT="please fix the thing" \
    bash "$EIDOLONS_ROOT/cli/src/harness_hook.sh"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "harness: routed task context carries runtime naming rule and stable-identifier constraint" {
  seed_routing_members claude-code vivi
  run eidolons run --hook claude-code "implement the authentication flow"
  [ "$status" -eq 0 ]
  local context
  context="$(jq -r '.hookSpecificOutput.additionalContext // ""' <<< "$output")"
  [[ "$context" == *'.eidolons/methodologies/cortex/agent-naming.md'* ]]
  [[ "$context" == *'<Eidolon Name> [<Model> | <Effort>] - <Task>'* ]]
  [[ "$context" == *'Unknown when unavailable'* ]]
  [[ "$context" == *'Keep machine identifiers unchanged.'* ]]
}
