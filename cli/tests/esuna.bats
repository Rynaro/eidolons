#!/usr/bin/env bats
load helpers

isolate_esuna() {
  export HOME="$BATS_TEST_TMPDIR/home"
  export ESUNA_DATA_DIR="$HOME/data" ESUNA_RECALL_DIR="$HOME/recall"
  unset ESUNA_DISABLED ESUNA_CODEX_AUTO_ALLOW ESUNA_BIN CLAUDE_CONFIG_DIR CODEX_HOME
  mkdir -p "$HOME"
}

# Capture argv so CI needs neither Rust nor a network connection.
fake_esuna() {
  isolate_esuna
  mkdir -p "$HOME/bin"
  cat > "$HOME/bin/esuna" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$HOME/args"
if [[ "$1" == doctor ]]; then
  printf '%s\n' "$REPORT"
elif [[ "$1" == init && "$4" == codex && "$*" != *--dry-run* && "${ESUNA_TEST_EXIT:-0}" == 0 ]]; then
  mkdir -p .codex
elif [[ "$1" == records ]]; then
  cat
  printf 'diagnostic\n' >&2
fi
exit "${ESUNA_TEST_EXIT:-0}"
EOF
  chmod +x "$HOME/bin/esuna"
  export PATH="$HOME/bin:$PATH"
}

@test "esuna: discoverable without a binary, no fallback execution when missing" {
  export PATH="/usr/bin:/bin"
  run eidolons help
  [[ "$output" == *"esuna <sub>"* ]]
  run eidolons esuna --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"ESUNA_CODEX_AUTO_ALLOW"* ]]
  run eidolons esuna run touch unintended
  [ "$status" -ne 0 ]
  [[ "$output" == *"eidolons esuna install"* ]]
  [ ! -e unintended ]
}

@test "esuna: install preview and execution use the same locked source revision" {
  fake_esuna
  cp "$HOME/bin/esuna" "$HOME/bin/cargo"
  run eidolons esuna install --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" =~ ^cargo\ install\ --locked\ --git\ https://github.com/Rynaro/esuna.git\ --rev\ [a-f0-9]{40}\ esuna$ ]]
  [ ! -f "$HOME/args" ]
  local preview="$output"
  eidolons esuna install
  [ "cargo $(paste -sd ' ' "$HOME/args")" = "$preview" ]
  [ ! -d "$EIDOLONS_HOME/cache" ]
}

@test "esuna: run preserves stdin, stderr, argv boundaries and partial-result exit" {
  fake_esuna
  export ESUNA_TEST_EXIT=3
  printf 'input\n' > input
  run bash -c '"$EIDOLONS_BIN" esuna run -- records --select "/two words" --where /id "a; echo wrong" <input 2>errors'
  [ "$status" -eq 3 ]
  [ "$output" = input ]
  [ "$(cat errors)" = diagnostic ]
  [ "$(cat "$HOME/args")" = "$(printf '%s\n' records --select '/two words' --where /id 'a; echo wrong')" ]
}

@test "esuna: only explicit project hook operations reach the selected adapter" {
  fake_esuna
  local pair
  for pair in claude-code:claude cursor:cursor grok:cursor grok-build:cursor codex:codex opencode:opencode; do
    eidolons esuna enable --host "${pair%:*}" --dry-run
    [ "$(paste -sd ' ' "$HOME/args")" = "init --project --agent ${pair#*:} --dry-run" ]
    eidolons esuna disable --dry-run --host "${pair%:*}"
    [ "$(paste -sd ' ' "$HOME/args")" = "init --project --agent ${pair#*:} --uninstall --dry-run" ]
  done
  [ ! -d "$EIDOLONS_HOME/cache" ]
  export ESUNA_TEST_EXIT=7
  run eidolons esuna enable --host cursor
  [ "$status" -eq 7 ]
}

@test "esuna: missing, unsupported, multiple or global hook targets never invoke Esuna" {
  fake_esuna
  local args
  for args in "enable" "disable --host" "enable --host all" "enable --host copilot" \
    "enable --host codex,cursor" "enable --host codex --host cursor" \
    "enable --host cursor --global" "run -- init" "install --host codex" "run" \
    "disable --host codex --workspace-storage" "enable --host cursor --workspace-storage"; do
    # shellcheck disable=SC2086
    run eidolons esuna $args
    [ "$status" -ne 0 ]
  done
  [ ! -e "$HOME/args" ]
}

require_tomllib() {
  python3 -c 'import tomllib' 2>/dev/null || skip "workspace storage requires Python 3.11+"
}

@test "esuna: Codex workspace storage is opt-in, private and reversible" {
  require_tomllib
  fake_esuna
  mkdir "space here"
  cd "space here"
  git init -q
  run eidolons esuna enable --host codex --workspace-storage --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"ESUNA_RECALL_DIR"* ]]
  [ ! -e .codex ]
  [ ! -e .eidolons ]
  ESUNA_TEST_EXIT=7 run eidolons esuna enable --host codex --workspace-storage
  [ "$status" -eq 7 ]
  [ ! -e .codex ]
  [ ! -e .eidolons ]
  eidolons esuna enable --host codex --workspace-storage
  [ "$(paste -sd ' ' "$HOME/args")" = "init --project --agent codex" ]
  python3 - <<'PY'
from pathlib import Path
import tomllib
data = Path.cwd() / ".eidolons/.esuna"
assert data.stat().st_mode & 0o777 == 0o700
settings = tomllib.loads(Path(".codex/config.toml").read_text())
assert settings["shell_environment_policy"]["set"] == {
    "ESUNA_DATA_DIR": str(data), "ESUNA_RECALL_DIR": str(data / "recall")
}
PY
  touch .eidolons/.esuna/esuna.db
  git check-ignore .eidolons/.esuna/esuna.db
  git check-ignore .eidolons/.esuna/recall/output
  cp .codex/config.toml managed
  eidolons esuna enable --host codex --workspace-storage
  eidolons esuna disable --host codex --dry-run
  cmp managed .codex/config.toml
  eidolons esuna disable --host codex
  [ ! -e .codex/config.toml ]
  [ -e .eidolons/.esuna/esuna.db ]
}

@test "esuna: Codex setup preserves tables, comments and missing final newlines" {
  require_tomllib
  fake_esuna
  mkdir .codex
  local original
  for original in '' $'[agents]\nmax_threads = 3' '[shell_environment_policy]' \
    '[shell_environment_policy.set]' $'[shell_environment_policy.set] # local\nEXTRA = "keep"'; do
    printf '%s' "$original" > before
    cp before .codex/config.toml
    eidolons esuna enable --host codex --workspace-storage
    grep -q '^# eidolons:esuna workspace ' .codex/config.toml
    eidolons esuna disable --host codex
    cmp before .codex/config.toml
  done
  eidolons esuna enable --host codex --workspace-storage
  awk '{printf "%s\r\n", $0}' .codex/config.toml > crlf
  mv crlf .codex/config.toml
  eidolons esuna disable --host codex
  [ "$(tr -d '\r' <.codex/config.toml)" = "$original" ]
}

@test "esuna: conflicting, edited and symlinked Codex settings stay user-owned" {
  require_tomllib
  fake_esuna
  mkdir .codex
  printf '%s\n' 'shell_environment_policy.set.ESUNA_DATA_DIR = "/mine"' > before
  ln -s ../before .codex/config.toml
  run eidolons esuna enable --host codex --workspace-storage
  [ "$status" -ne 0 ]
  mv .codex/config.toml link
  cp before .codex/config.toml
  run eidolons esuna enable --host codex --workspace-storage
  [ "$status" -ne 0 ]
  cmp before .codex/config.toml
  [ ! -e "$HOME/args" ]
  [ ! -e .eidolons ]
  printf 'shell_environment_policy = false\n' > .codex/config.toml
  run eidolons esuna enable --host codex --workspace-storage
  [ "$status" -ne 0 ]
  [[ "$output" != *Traceback* ]]
  : > .codex/config.toml
  eidolons esuna enable --host codex --workspace-storage
  sed 's/\.esuna/edited/' .codex/config.toml > edited
  cp edited .codex/config.toml
  run eidolons esuna disable --host codex
  [ "$status" -eq 0 ]
  [[ "$output" == *"preserving edited"* ]]
  [ "$(paste -sd ' ' "$HOME/args")" = "init --project --agent codex --uninstall" ]
  cmp edited .codex/config.toml
}

@test "esuna: unsafe or unusable workspace storage fails before hook installation" {
  require_tomllib
  fake_esuna
  mkdir -p .eidolons/.esuna
  local data=.eidolons/.esuna
  chmod 755 "$data"
  run eidolons esuna enable --host codex --workspace-storage
  [ "$status" -ne 0 ]
  chmod 700 "$data"
  ln -s "$HOME" "$data/recall"
  run eidolons esuna enable --host codex --workspace-storage --dry-run
  [ "$status" -ne 0 ]
  mv "$data/recall" link
  touch "$data/recall"
  run eidolons esuna enable --host codex --workspace-storage
  [ "$status" -ne 0 ]
  mv "$data/recall" file
  mkdir "$data/esuna.db"
  run eidolons esuna enable --host codex --workspace-storage
  [ "$status" -ne 0 ]
  [ ! -e "$HOME/args" ]
}

@test "esuna: project hook writes cannot target global or symlinked settings directories" {
  fake_esuna
  ln -s "$HOME" .codex
  mkdir .opencode
  ln -s "$HOME" .opencode/plugins
  run eidolons esuna enable --host codex
  [ "$status" -ne 0 ]
  run eidolons esuna disable --host opencode
  [ "$status" -ne 0 ]
  CLAUDE_CONFIG_DIR="$PWD/.claude" run eidolons esuna enable --host claude-code
  [ "$status" -ne 0 ]
  cd "$HOME"
  run eidolons esuna enable --host claude-code
  [ "$status" -ne 0 ]
  [ ! -e "$HOME/args" ]
}

@test "esuna: harness removal keeps a shared Claude matcher group's other handlers" {
  seed_manifest
  seed_lock
  eidolons harness install --hosts claude-code --strict --non-interactive
  jq '.hooks.PreToolUse[0] |= (.matcher += "|Bash" |
    .hooks += [{"type":"command","command":"esuna hook claude"}])' .claude/settings.json > mixed
  mv mixed .claude/settings.json
  eidolons harness remove
  jq -e '.hooks.PreToolUse[0].hooks == [{"type":"command","command":"esuna hook claude"}]' .claude/settings.json
}

@test "esuna: check rejects global-only, mismatched, unsupported and disabled reports" {
  fake_esuna
  export REPORT='{"schema":"esuna.doctor.v1","version":"0.15.0","binary":"/private/path","ready":true,"hosts":[{"agent":"codex","project":{"status":"missing"},"global":{"status":"installed"}}]}'
  run eidolons esuna check --host codex --json
  [ "$status" -eq 1 ]
  [ "$(paste -sd ' ' "$HOME/args")" = "doctor --agent codex --json" ]
  jq -e '.ok == false and .project == "missing" and .global == "installed" and (has("binary") | not)' <<< "$output"
  REPORT="${REPORT/missing/installed}"
  run eidolons esuna check --host codex --json
  [ "$status" -eq 0 ]
  jq -e '.ok and .host == "codex"' <<< "$output"
  run eidolons esuna check --host cursor
  [ "$status" -ne 0 ]
  ESUNA_CODEX_AUTO_ALLOW=0 run eidolons esuna check --host codex --json
  [ "$status" -eq 1 ]
  jq -e '.disabled_by == "ESUNA_CODEX_AUTO_ALLOW"' <<< "$output"
  ESUNA_DISABLED=true run eidolons esuna check --host codex --json
  [ "$status" -eq 1 ]
  jq -e '.disabled_by == "ESUNA_DISABLED"' <<< "$output"
  REPORT="${REPORT/codex/claude}"
  mkdir .claude
  printf '{"disableAllHooks":true}\n' > .claude/settings.json
  run eidolons esuna check --host claude-code
  [ "$status" -eq 1 ]
  [[ "$output" == *"disableAllHooks"* ]]
  REPORT="${REPORT/doctor.v1/doctor.v2}"
  run eidolons esuna check --host claude-code
  [ "$status" -ne 0 ]
  [[ "$output" == *"unexpected"* ]]
}

@test "esuna: real hooks survive harness reinstall and removal in either order" {
  command -v esuna >/dev/null || skip "optional Esuna CLI unavailable"
  isolate_esuna
  seed_manifest
  seed_lock
  local host hosts=claude-code,codex,cursor,opencode
  for host in claude-code codex cursor opencode; do
    eidolons esuna enable --host "$host" --dry-run
    [ ! -e ".${host%-code}" ]
    eidolons esuna enable --host "$host"
  done
  eidolons harness install --hosts "$hosts" --strict --non-interactive
  eidolons harness install --hosts "$hosts" --strict --non-interactive
  eidolons harness check
  eidolons harness remove
  for host in claude-code codex cursor opencode; do
    eidolons esuna check --host "$host"
    eidolons esuna disable --host "$host"
  done
  eidolons harness install --hosts "$hosts" --strict --non-interactive
  for host in claude-code codex cursor opencode; do
    eidolons esuna enable --host "$host"
    eidolons esuna check --host "$host"
    eidolons esuna disable --host "$host" --dry-run
    eidolons esuna check --host "$host"
    eidolons esuna disable --host "$host"
    run eidolons esuna check --host "$host"
    [ "$status" -eq 1 ]
  done
  eidolons harness check
  [ -f .opencode/plugins/eidolons.js ]
  jq -e '.hooks.sessionStart | length == 1' .cursor/hooks.json
}

@test "esuna: real shortened output is recoverable via the printed raw path" {
  command -v esuna >/dev/null || skip "optional Esuna CLI unavailable"
  isolate_esuna
  awk 'BEGIN {for (i=1; i<=1000; i++) print i, "esuna-needle"}' > input
  eidolons esuna run grep esuna-needle input > preview
  [ "$(wc -c <preview)" -lt "$(wc -c <input)" ]
  local archive
  archive="$(sed -n 's/^raw: \(.*\) bytes=.*/\1/p' preview)"
  [ -f "$archive" ]
  eidolons esuna run recall "$archive" > recovered
  cmp input recovered
  run eidolons esuna run grep missing-pattern input
  [ "$status" -eq 1 ]
}

@test "esuna: real Codex hook and workspace settings support filtered output and recall" {
  command -v esuna >/dev/null || skip "optional Esuna CLI unavailable"
  require_tomllib
  isolate_esuna
  unset ESUNA_DATA_DIR ESUNA_RECALL_DIR ESUNA_HISTORY
  eidolons esuna enable --host codex --workspace-storage
  eidolons esuna check --host codex
  printf '%s\n' '{"session_id":"test","tool_name":"Bash","tool_input":{"command":"grep needle fixture.txt"}}' |
    esuna hook codex | jq -e '.hookSpecificOutput |
      .permissionDecision == "allow" and (.updatedInput.command | endswith("esuna grep needle fixture.txt"))'

  # Apply the same environment as the Codex shell. Never evaluate hook output.
  awk 'BEGIN {for (i=1; i<=1000; i++) print "needle", i, "simple-line"}' > fixture.txt
  python3 - <<'PY'
import os
from pathlib import Path
import subprocess
import tomllib
settings = tomllib.loads(Path(".codex/config.toml").read_text())
env = {**os.environ, **settings["shell_environment_policy"]["set"]}
cmd = [env["EIDOLONS_BIN"], "esuna", "run"]
preview = subprocess.check_output([*cmd, "grep", "needle", "fixture.txt"], env=env)
content = Path("fixture.txt").read_bytes()
assert len(preview) < len(content)
archive = preview.split(b"raw: ", 1)[1].split(b" bytes=", 1)[0].decode()
assert Path(archive).parent == Path.cwd() / ".eidolons/.esuna/recall"
assert subprocess.check_output([*cmd, "recall", archive], env=env) == content
PY
  eidolons esuna disable --host codex
  [ ! -f .codex/config.toml ]
  [ -f .eidolons/.esuna/esuna.db ]
}
