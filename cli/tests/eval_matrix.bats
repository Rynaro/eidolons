#!/usr/bin/env bats
# cli/tests/eval_matrix.bats — Wave-5 measurement instruments:
#   - `eidolons eval swe --matrix <arms.json>` (matrix runner + scorecard store)
#   - `eidolons eval baseline <suite>` (regression diff over the store)
#   - evals/hooks/{keep-bare,keep-system}.sh (shellcheck-clean + guard-only)
#
# The matrix/baseline tests NEVER touch the real evals/results/ store — every
# test sets EIDOLONS_EVAL_RESULTS_DIR to an isolated tmp dir (see eval_swe.sh /
# eval_baseline.sh headers). The hook tests NEVER invoke `claude` — they only
# exercise the EIDOLONS_EVAL_MODEL guard and the missing-binary guard, both of
# which return before any model call, mirroring eval_compliance.bats's
# EIDOLONS_COMPLIANCE_NO_LIVE hard safety-net discipline (never spawn a real,
# billed model call in tests).

load helpers

_mx_results_dir() {
  RESULTS_DIR="$BATS_TEST_TMPDIR/results"
  export EIDOLONS_EVAL_RESULTS_DIR="$RESULTS_DIR"
}

_mx_two_arms() {  # $1 = path to write arms.json to
  cat > "$1" <<'JSON'
{
  "arms": [
    {"label": "arm-a", "fix_hook": "true", "env": {}, "control": true},
    {"label": "arm-b", "fix_hook": "true", "env": {"FOO": "bar"}, "control": false}
  ]
}
JSON
}

# jq-only structural check against schemas/eval-scorecard.schema.json's
# required shape (mirrors the rest of the suite's "schema-valid" convention —
# no external JSON-Schema validator dependency; see eval_compliance.bats /
# telemetry_export.bats for the same jq-assertion pattern).
_assert_scorecard_schema_valid() {
  local f="$1"
  [ -f "$f" ]
  run jq -e '
    (.schema_version | type == "string") and
    (.suite | type == "string") and
    (.arm.label | type == "string") and
    (.arm.config_sha256 | test("^[0-9a-f]{64}$")) and
    (.arm | has("env") or has("fix_hook") | not) and
    (.suite_sha256 | test("^[0-9a-f]{64}$")) and
    (.arm.control | type == "boolean") and
    (.started_at | type == "string") and
    (.k | type == "number") and
    (.tasks | type == "array") and
    (.tasks | all(.[]; (.id|type=="string") and (.resolved|type=="boolean") and (.passes|type=="number") and (.attempts|type=="number"))) and
    (.resolved_rate | type == "number") and
    (.pass_k_rate | type == "number") and
    (.harness.nexus_version | type == "string") and
    (.harness.smoke | type == "boolean")
  ' "$f"
  [ "$status" -eq 0 ]
}

@test "eval matrix: --smoke over the 2-task swe-suite writes 2 scorecards + 1 matrix summary, all schema-valid" {
  _mx_results_dir
  local arms="$BATS_TEST_TMPDIR/arms.json"
  _mx_two_arms "$arms"

  run eidolons eval swe --matrix "$arms" --smoke --json
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.schema_version and .suite and .started_at and .arms and .summary' >/dev/null

  local run_dir="$RESULTS_DIR/runs/$(jq -r '.run_id' <<<"$output")"
  local sc_a="$run_dir/arm-a.scorecard.json" sc_b="$run_dir/arm-b.scorecard.json" mx="$run_dir/matrix.json"

  _assert_scorecard_schema_valid "$sc_a"
  _assert_scorecard_schema_valid "$sc_b"
  [ -f "$mx" ]

  # Smoke arms resolve every task via gold_fix (harness self-test, honest scope).
  [ "$(jq -r '.harness.smoke' "$sc_a")" = "true" ]
  [ "$(jq -r '.resolved_rate' "$sc_a")" = "1" ]
  [ "$(jq -r '.arm.control' "$sc_a")" = "true" ]
  [ "$(jq -r '.arm.control' "$sc_b")" = "false" ]
  [ "$(jq -r '.tasks[0].runs[0].outcome' "$sc_b")" = accepted ]

  # Matrix summary: pairwise vs the control arm, no flips (both arms resolve
  # every task under smoke).
  [ "$(jq -r '.summary.control' "$mx")" = "arm-a" ]
  [ "$(jq -r '.summary.comparisons | length' "$mx")" = "1" ]
  [ "$(jq -r '.summary.comparisons[0].label' "$mx")" = "arm-b" ]
  [ "$(jq -r '.summary.comparisons[0].resolved_rate_delta' "$mx")" = "0" ]
  [ "$(jq -r '.summary.comparisons[0].regressed | length' "$mx")" = "0" ]
}

@test "eval matrix: --no-store writes nothing to the results dir" {
  _mx_results_dir
  local arms="$BATS_TEST_TMPDIR/arms.json"
  _mx_two_arms "$arms"

  run eidolons eval swe --matrix "$arms" --smoke --no-store --json
  [ "$status" -eq 0 ]
  [ ! -d "$RESULTS_DIR" ]
}

@test "eval matrix: text output prints the arm table + control comparison" {
  _mx_results_dir
  local arms="$BATS_TEST_TMPDIR/arms.json"
  _mx_two_arms "$arms"

  run eidolons eval swe --matrix "$arms" --smoke
  [ "$status" -eq 0 ]
  [[ "$output" =~ "arm-a" ]]
  [[ "$output" =~ "arm-b" ]]
  [[ "$output" =~ "[control]" ]]
}

@test "eval matrix: an arms file with no control:true arm skips the comparison (warns, still exits 0)" {
  _mx_results_dir
  local arms="$BATS_TEST_TMPDIR/arms.json"
  cat > "$arms" <<'JSON'
{"arms": [{"label": "solo", "fix_hook": "true"}]}
JSON
  run eidolons eval swe --matrix "$arms" --smoke --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.summary.control')" = "null" ]
  [ "$(echo "$output" | jq -r '.summary.comparisons | length')" = "0" ]
}

@test "eval matrix: arms file missing a required field is rejected" {
  _mx_results_dir
  local arms="$BATS_TEST_TMPDIR/bad-arms.json"
  cat > "$arms" <<'JSON'
{"arms": [{"label": "no-hook"}]}
JSON
  run eidolons eval swe --matrix "$arms" --smoke
  [ "$status" -ne 0 ]
  [[ "$output" =~ "missing fix_hook" ]]
}

@test "eval matrix: duplicate arm labels are rejected" {
  _mx_results_dir
  local arms="$BATS_TEST_TMPDIR/dup-arms.json"
  cat > "$arms" <<'JSON'
{"arms": [{"label": "x", "fix_hook": "true"}, {"label": "x", "fix_hook": "true"}]}
JSON
  run eidolons eval swe --matrix "$arms" --smoke
  [ "$status" -ne 0 ]
  [[ "$output" =~ "duplicate arm label" ]]
}

@test "eval: baseline is a recognised subcommand + listed in help" {
  run eidolons eval --help
  [ "$status" -eq 0 ]
  [[ "$output" =~ "baseline" ]]
  run eidolons eval baseline --help
  [ "$status" -eq 0 ]
  [[ "$output" =~ "baseline" ]]
}

# ─── eval baseline: crafted-fixture exit-0 / exit-5 paths ─────────────────────

_bl_scorecard() {  # $1=path $2=date $3=resolved_t1 $4=resolved_t2 $5=rate
  cat > "$1" <<EOF
{"schema_version":"1.0","suite":"swe-suite","arm":{"label":"arm-a","fix_hook":"true","env":{},"control":true},
 "started_at":"${2}T00:00:00Z","k":1,
 "tasks":[{"id":"t1","resolved":${3},"passes":$([ "${3}" = "true" ] && echo 1 || echo 0),"attempts":1},
          {"id":"t2","resolved":${4},"passes":$([ "${4}" = "true" ] && echo 1 || echo 0),"attempts":1}],
 "resolved_rate":${5},"pass_k_rate":${5},
 "harness":{"nexus_version":"1.0.0","smoke":true}}
EOF
}

@test "eval baseline: no regression (rate steady, no task flips backward) exits 0" {
  _mx_results_dir
  mkdir -p "$RESULTS_DIR"
  _bl_scorecard "$RESULTS_DIR/2026-06-30-swe-suite-arm-a.scorecard.json" 2026-06-30 true false 0.5
  _bl_scorecard "$RESULTS_DIR/2026-07-01-swe-suite-arm-a.scorecard.json" 2026-07-01 true true 1

  run eidolons eval baseline swe-suite --allow-legacy --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.regression')" = "false" ]
  [ "$(echo "$output" | jq -r '.newly_resolved[0]')" = "t2" ]
}

@test "eval baseline: a regressed task (old resolved, new unresolved) exits 5" {
  _mx_results_dir
  mkdir -p "$RESULTS_DIR"
  _bl_scorecard "$RESULTS_DIR/2026-06-30-swe-suite-arm-a.scorecard.json" 2026-06-30 true true 1
  _bl_scorecard "$RESULTS_DIR/2026-07-01-swe-suite-arm-a.scorecard.json" 2026-07-01 true false 0.5

  run eidolons eval baseline swe-suite --allow-legacy --json
  [ "$status" -eq 5 ]
  [ "$(echo "$output" | jq -r '.regression')" = "true" ]
  [ "$(echo "$output" | jq -r '.regressed[0]')" = "t2" ]
}

@test "eval baseline: rejects a reported rate that disagrees with the observed tasks" {
  _mx_results_dir
  mkdir -p "$RESULTS_DIR"
  _bl_scorecard "$RESULTS_DIR/2026-06-30-swe-suite-arm-a.scorecard.json" 2026-06-30 true true 1
  _bl_scorecard "$RESULTS_DIR/2026-07-01-swe-suite-arm-a.scorecard.json" 2026-07-01 true true 0.9

  run eidolons eval baseline swe-suite --allow-legacy
  [ "$status" -eq 1 ]
  [[ "$output" == *"disagree with task evidence"* ]]
}

@test "eval baseline: --against diffs the latest scorecard vs an explicit file" {
  _mx_results_dir
  mkdir -p "$RESULTS_DIR"
  local against="$BATS_TEST_TMPDIR/external-baseline.scorecard.json"
  _bl_scorecard "$against" 2026-01-01 true false 0.5
  _bl_scorecard "$RESULTS_DIR/2026-07-01-swe-suite-arm-a.scorecard.json" 2026-07-01 true true 1

  run eidolons eval baseline swe-suite --allow-legacy --against "$against" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.old_file')" -ef "$against" ]
}

@test "eval baseline: fewer than 2 scorecards for (suite,label) is a misuse error (exit 1)" {
  _mx_results_dir
  mkdir -p "$RESULTS_DIR"
  _bl_scorecard "$RESULTS_DIR/2026-07-01-swe-suite-arm-a.scorecard.json" 2026-07-01 true true 1

  run eidolons eval baseline swe-suite --allow-legacy
  [ "$status" -eq 1 ]
  [[ "$output" =~ "need >= 2 scorecards" ]]
}

@test "eval baseline: multiple labels for a suite requires --label" {
  _mx_results_dir
  mkdir -p "$RESULTS_DIR"
  _bl_scorecard "$RESULTS_DIR/2026-06-30-swe-suite-arm-a.scorecard.json" 2026-06-30 true true 1
  cat > "$RESULTS_DIR/2026-06-30-swe-suite-arm-b.scorecard.json" <<'EOF'
{"schema_version":"1.0","suite":"swe-suite","arm":{"label":"arm-b","fix_hook":"true","env":{},"control":false},
 "started_at":"2026-06-30T00:00:00Z","k":1,
 "tasks":[{"id":"t1","resolved":true,"passes":1,"attempts":1}],
 "resolved_rate":1,"pass_k_rate":1,
 "harness":{"nexus_version":"1.0.0","smoke":true}}
EOF

  run eidolons eval baseline swe-suite --allow-legacy
  [ "$status" -eq 1 ]
  [[ "$output" =~ "pass --label" ]]
}

# ─── evals/hooks/*.sh: shellcheck-clean + guard-only (NEVER invoke claude) ─────

@test "hooks: keep-bare.sh and keep-system.sh are shellcheck -x -S error clean" {
  command -v shellcheck >/dev/null 2>&1 || skip "shellcheck not on PATH"
  run shellcheck -x -S error "$EIDOLONS_ROOT/evals/hooks/keep-bare.sh" "$EIDOLONS_ROOT/evals/hooks/keep-system.sh"
  [ "$status" -eq 0 ]
}

@test "hooks: keep-bare.sh refuses to run without EIDOLONS_EVAL_MODEL (never reaches claude)" {
  run env -u EIDOLONS_EVAL_MODEL bash "$EIDOLONS_ROOT/evals/hooks/keep-bare.sh"
  [ "$status" -ne 0 ]
  [[ "$output" =~ "EIDOLONS_EVAL_MODEL" ]]
}

@test "hooks: keep-system.sh refuses to run without EIDOLONS_EVAL_MODEL (never reaches claude)" {
  run env -u EIDOLONS_EVAL_MODEL bash "$EIDOLONS_ROOT/evals/hooks/keep-system.sh"
  [ "$status" -ne 0 ]
  [[ "$output" =~ "EIDOLONS_EVAL_MODEL" ]]
}

# Restrict the hook to its preflight dependencies, independent of where Bash
# is installed. Homebrew's Bash directory has no cat; a system bin directory
# can contain an unrelated installed claude. Neither is a valid absence fixture.
_hooks_path_without_claude() {
  HOOK_PATH="$BATS_TEST_TMPDIR/hook-bin"
  mkdir -p "$HOOK_PATH"
  local tool
  for tool in bash cat; do
    ln -s "$(command -v "$tool")" "$HOOK_PATH/$tool"
  done
  run env -i PATH="$HOOK_PATH" bash -c 'command -v claude'
  [ "$status" -eq 1 ]
}

@test "hooks: keep-bare.sh with EIDOLONS_EVAL_MODEL set but no 'claude' binary on PATH never attempts a call" {
  _hooks_path_without_claude
  run env -i PATH="$HOOK_PATH" HOME="$BATS_TEST_TMPDIR/hook-home" \
    EIDOLONS_HOME="$BATS_TEST_TMPDIR/hook-home/.eidolons" EIDOLONS_EVAL_MODEL="haiku" \
    bash "$EIDOLONS_ROOT/evals/hooks/keep-bare.sh"
  [ "$status" -eq 1 ]
  [ "$output" = "keep-bare.sh: 'claude' binary not found on PATH" ]
}

@test "hooks: keep-system.sh with EIDOLONS_EVAL_MODEL set but no 'claude' binary on PATH never attempts a call" {
  _hooks_path_without_claude
  run env -i PATH="$HOOK_PATH" HOME="$BATS_TEST_TMPDIR/hook-home" \
    EIDOLONS_HOME="$BATS_TEST_TMPDIR/hook-home/.eidolons" EIDOLONS_EVAL_MODEL="haiku" \
    bash "$EIDOLONS_ROOT/evals/hooks/keep-system.sh"
  [ "$status" -eq 1 ]
  [ "$output" = "keep-system.sh: 'claude' binary not found on PATH" ]
}

@test "hooks: evals/arms/h-win.json is valid JSON conforming to eval-arms shape" {
  run jq -e '(.arms | length) == 2 and (.arms | map(.label) | index("bare-standard")) and (.arms | map(.label) | index("system-light")) and ([.arms[] | select(.control == true)] | length) == 1' "$EIDOLONS_ROOT/evals/arms/h-win.json"
  [ "$status" -eq 0 ]
}

# ─── relative fix-hook absolutization (H-WIN probe regression, 2026-07-03) ──
# The loop invokes the hook from the ephemeral workdir; a repo-relative hook
# path resolved to nothing (exit 127) and the arm silently scored UNRESOLVED.

@test "matrix: invokes a repo-relative file hook from the fresh task directory" {
  mkdir -p "$BATS_TEST_TMPDIR/relative/hooks"
  cd "$BATS_TEST_TMPDIR/relative"
  cat > hooks/fix.sh <<'H'
#!/bin/sh
test "$ARM_SETTING" = enabled || exit 1
printf 'fixed\n' > answer
H
  chmod +x hooks/fix.sh
  echo '{"arms":[{"label":"rel","fix_hook":"hooks/fix.sh","control":true,"env":{"ARM_SETTING":"enabled"}}]}' > arms.json
  cat > fixture.yaml <<'YAML'
swe_version: "1.0"
tasks:
  - id: relative-file
    setup: "git init -q && git config user.email t@example.com && git config user.name t && echo broken > answer && git add answer && git commit -qm base"
    test: 'test -z "${ARM_SETTING:-}" && grep -q fixed answer'
YAML
  export EIDOLONS_EVAL_RESULTS_DIR="$PWD/results"
  run eidolons eval swe --suite-file fixture.yaml --matrix arms.json --allow-unsafe-host --json
  [ "$status" -eq 0 ]
  jq -e '.valid and .arms[0].resolved_rate==1' <<< "$output"
  local id
  id="$(jq -r '.run_id' <<< "$output")"
  jq -e '(.arm|has("fix_hook")|not) and (.tasks[0].runs[0].outcome=="accepted")' "results/runs/$id/rel.scorecard.json"
}

@test "eval matrix: two runs retain private matched evidence and ignore unfinished runs" {
  _mx_results_dir
  local arms="$BATS_TEST_TMPDIR/arms.json" id prior
  cat > "$arms" <<'JSON'
{"arms":[{"label":"one","fix_hook":"printf command-value-private","control":true,"env":{"PRIVATE_TEST_TOKEN":"env-value-private"}}]}
JSON
  for rep in 1 2; do
    run eidolons eval swe --matrix "$arms" --smoke --k 2 --json
    [ "$status" -eq 0 ]
    id="$(jq -er '.run_id' <<< "$output")"
    [ -f "$RESULTS_DIR/runs/$id/matrix.json" ]
    jq -e '.valid and .limits.require_red and (.tasks[0].runs | length==2)' "$RESULTS_DIR/runs/$id/one.scorecard.json"
    if [ "$rep" = 1 ]; then prior="$id"; else [ "$id" != "$prior" ]; fi
  done
  run grep -R -E 'env-value-private|command-value-private|PRIVATE_TEST_TOKEN' "$RESULTS_DIR"
  [ "$status" -eq 1 ]
  mkdir "$RESULTS_DIR/runs/unfinished"
  cp "$RESULTS_DIR/runs/$id/one.scorecard.json" "$RESULTS_DIR/runs/unfinished/"
  run eidolons eval baseline swe-suite --json
  [ "$status" -eq 0 ]
  jq -e --arg prior "$prior" --arg current "$id" '
    .evidence=="matched_fingerprints" and (.regression|not)
    and (.old_file|contains($prior)) and (.new_file|contains($current))' <<<"$output"
  run eidolons eval baseline swe-suite --against "$RESULTS_DIR/./runs/unfinished/one.scorecard.json" --json
  [ "$status" -eq 1 ]; [[ "$output" == *"incomplete matrix run"* ]]
  # Explicit comparisons cannot quietly change the grading conditions.
  local card="$RESULTS_DIR/runs/$prior/one.scorecard.json" diff="$BATS_TEST_TMPDIR/different.json"
  local filter
  for filter in '.harness.smoke=false' '.valid=false' '.arm.label="different"' '.arm.config_sha256=("a"*64)' '.suite_sha256=("b"*64)' '.tasks[0].id="other"' '.schema_version="1.2"' '.tasks[0].runs[0].setup_exit_code=9' '.tasks[0].runs[0].worker_exit_code=9' '.tasks[0].runs[0].expected_red_exit_code=17' '.harness.evaluator_sha256=("c"*64)' 'del(.limits)' '.started_at="2099-01-01T00:00:00Z"'; do
    jq "$filter" "$card" > "$diff"
    run eidolons eval baseline swe-suite --against "$diff" --json
    [ "$status" -eq 1 ]
  done
  run eidolons eval baseline swe-suite --against "$RESULTS_DIR/runs/$id/one.scorecard.json" --json
  [ "$status" -eq 1 ]
  printf ' ' >> "$card"
  run eidolons eval baseline swe-suite --json
  [ "$status" -eq 1 ]; [[ "$output" == *"does not match its completed matrix"* ]]
}

@test "eval matrix: failed setup persists invalid evidence and suppresses comparisons" {
  _mx_results_dir
  local arms="$BATS_TEST_TMPDIR/arms.json" suite="$BATS_TEST_TMPDIR/invalid.yaml"
  _mx_two_arms "$arms"
  cat > "$suite" <<'YAML'
swe_version: "1.0"
tasks:
  - id: failed-setup
    setup: "exit 9"
    test: "true"
    gold_fix: "true"
YAML
  run eidolons eval swe --suite-file "$suite" --matrix "$arms" --smoke --json
  [ "$status" -eq 2 ]
  jq -e '.valid==false and all(.arms[]; (.valid|not) and .invalid_runs==1) and (.summary.comparisons|length)==0' <<< "$output"
  local id
  id="$(jq -r '.run_id' <<<"$output")"
  jq -e '.tasks[0].runs[0] | .outcome=="invalid" and .setup_exit_code==9' "$RESULTS_DIR/runs/$id/arm-a.scorecard.json"
}

@test "eval matrix: safe labels valid types and a unique control before running" {
  _mx_results_dir
  local expr arms="$BATS_TEST_TMPDIR/arms.json"
  for expr in '.[0].label="not/a/filename"' '.[0].label="line\n"' '.[0].env={"9bad":"value"}' '.[0].env={"N":false}' '.[0].control="true"' '.[1].control=true'; do
    jq -n --arg expr "$expr" '[{label:"one",control:true,fix_hook:"true"},{label:"two",fix_hook:"true"}]' | jq "$expr|{arms:.}" > "$arms"
    run eidolons eval swe --matrix "$arms" --smoke
    [ "$status" -ne 0 ]; [ ! -e "$RESULTS_DIR" ]
  done
}

@test "eval baseline: declining all-repeat success is a regression even when every task still resolves" {
  _mx_results_dir; mkdir -p "$RESULTS_DIR"
  local a="$RESULTS_DIR/2026-08-01-swe-suite-arm-a.scorecard.json" b="$RESULTS_DIR/2026-08-02-swe-suite-arm-a.scorecard.json"
  _bl_scorecard "$a" 2026-08-01 true true 1
  jq '.k=2|(.tasks[]|.passes,.attempts)=2' "$a" > "$a.new"; mv "$a.new" "$a"
  jq '.started_at="2026-08-02T00:00:00Z"|.tasks[0].passes=1|.pass_k_rate=0.5' "$a" > "$b"
  run eidolons eval baseline swe-suite --json
  [ "$status" -eq 1 ]
  run eidolons eval baseline swe-suite --allow-legacy --json
  [ "$status" -eq 5 ]
  jq -e '.regression and .resolved_rate_delta==0 and .pass_k_rate_delta== -0.5 and .evidence=="legacy_unpinned"' <<<"$output"
}
