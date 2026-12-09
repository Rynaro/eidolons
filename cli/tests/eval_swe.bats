#!/usr/bin/env bats
# cli/tests/eval_swe.bats — `eidolons eval swe` SWE-task-solving harness.
# Drives the #9 sandbox loop over a task suite. The bundled suite is a HARNESS
# SELF-TEST (gold-fix reference, deterministic, no model/Docker) — these tests
# verify the orchestration, the honest scope framing, the unresolved/no-silent-cap
# path, the --min CI gate, and the isolation policy. Pure sh/coreutils/git only.

load helpers

# A throwaway suite whose gold_fix does NOT satisfy the test (always unresolved).
_bad_suite() {
  cat > "$1" <<'YAML'
swe_version: "1.0"
tasks:
  - id: never
    description: "fix never satisfies the test"
    setup: |
      git init -q && git config user.email t@e.x && git config user.name t
      echo broken > state.txt
      git add -A && git commit -qm init
    test: "grep -q fixed state.txt"
    gold_fix: |
      echo still-broken > state.txt
YAML
}

@test "eval swe: bundled smoke suite validates" {
  run eidolons eval swe --validate-suite
  [ "$status" -eq 0 ]
  [[ "$output" =~ "suite valid" ]]
}

@test "eval swe: --list shows the task ids" {
  run eidolons eval swe --list
  [ "$status" -eq 0 ]
  [[ "$output" =~ "smoke-greet" ]]
  [[ "$output" =~ "smoke-exit-code" ]]
}

@test "eval swe: smoke suite resolves every task via the gold-fix reference" {
  run eidolons eval swe --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.total')" -ge 2 ]
  [ "$(echo "$output" | jq -r '.resolved')" = "$(echo "$output" | jq -r '.total')" ]
  [ "$(echo "$output" | jq -r '.resolved_rate')" = "1" ]
  [ "$(echo "$output" | jq -r '.mode')" = "smoke" ]
  [ "$(echo "$output" | jq -r '.model_tokens')" = "0" ]
}

@test "eval swe: text output carries the honest scope banner (not a capability claim)" {
  run eidolons eval swe
  [ "$status" -eq 0 ]
  [[ "$output" =~ "HARNESS SELF-TEST" ]]
  [[ "$output" =~ "NOT a model solving unseen tasks" ]]
}

@test "eval swe: an unfixable task is recorded UNRESOLVED (no silent pass)" {
  _bad_suite "$BATS_TEST_TMPDIR/bad.yaml"
  run eidolons eval swe --suite-file "$BATS_TEST_TMPDIR/bad.yaml" --max-attempts 2 --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.resolved')" = "0" ]
  [ "$(echo "$output" | jq -r '.resolved_rate')" = "0" ]
  [ "$(echo "$output" | jq -r '.tasks[0].resolved')" = "false" ]
  jq -e '.valid == true and (.tasks[0].runs[0] | .outcome == "unresolved" and .worker_exit_code == 0)' <<< "$output"
}

@test "eval swe: --min gates on resolved_rate (pass on smoke, fail on unfixable)" {
  run eidolons eval swe --min 100
  [ "$status" -eq 0 ]
  _bad_suite "$BATS_TEST_TMPDIR/bad.yaml"
  run eidolons eval swe --suite-file "$BATS_TEST_TMPDIR/bad.yaml" --max-attempts 2 --min 100
  [ "$status" -eq 1 ]
}

@test "eval swe: a real --fix-hook without isolation is refused (R8-03)" {
  run eidolons eval swe --fix-hook 'true' --max-attempts 1
  [ "$status" -ne 0 ]
  [[ "$output" =~ "via" || "$output" =~ "isolation" || "$output" =~ "untrusted" ]]
}

@test "eval swe: --validate-suite rejects a malformed suite" {
  printf 'swe_version: "1.0"\ntasks:\n  - id: x\n    setup: "echo hi"\n' > "$BATS_TEST_TMPDIR/no-test.yaml"
  run eidolons eval swe --suite-file "$BATS_TEST_TMPDIR/no-test.yaml" --validate-suite
  [ "$status" -eq 1 ]
  [[ "$output" =~ "missing test" || "$output" =~ "invalid" ]]
}

@test "eval swe: smoke mode requires gold_fix (caught by --validate-suite)" {
  printf 'swe_version: "1.0"\ntasks:\n  - id: x\n    setup: "echo hi"\n    test: "true"\n' > "$BATS_TEST_TMPDIR/no-gold.yaml"
  run eidolons eval swe --suite-file "$BATS_TEST_TMPDIR/no-gold.yaml" --validate-suite
  [ "$status" -eq 1 ]
  [[ "$output" =~ "gold_fix" ]]
}

@test "eval swe: normal execution rejects an empty or malformed suite before setup" {
  printf '{"swe_version":"1.0","tasks":[]}\n' > empty.yaml
  run eidolons eval swe --suite-file empty.yaml --json
  [ "$status" -eq 1 ]
  jq -e '.valid == false and (.problems | length == 1)' <<< "$output"

  export SWE_SETUP_MARKER="$PWD/setup-called"
  cat > malformed.yaml <<'YAML'
swe_version: "1.0"
tasks:
  - id: valid
    setup: 'touch "$SWE_SETUP_MARKER"'
    test: "false"
    gold_fix: "true"
  - id: ../unsafe
    setup: "true"
    test: true
    red_exit_code: 127
    gold_fix: "true"
YAML
  run eidolons eval swe --suite-file malformed.yaml --json
  [ "$status" -eq 1 ]
  jq -e '.valid == false and (.problems | length == 3)' <<< "$output"
  [ ! -e "$SWE_SETUP_MARKER" ]
}

@test "eval swe: a setup failure invalidates the scorecard but preserves successful repeat accounting" {
  cat > partial.yaml <<'YAML'
swe_version: "1.0"
tasks:
  - id: repair
    setup: |
      case "$PWD" in *-1) exit 43;; esac
      printf 'broken\n' > state.txt
    test: "grep -q '^fixed$' state.txt"
    gold_fix: "echo fixed > state.txt"
YAML
  run eidolons eval swe --suite-file partial.yaml --k 2 --min 0 --json
  [ "$status" -eq 2 ]
  jq -e '
    .valid == false and .invalid_runs == 1 and .resolved_rate == 1 and .pass_k == 0
    and (.tasks[0] | .finals == ["setup-error","passed"] and
      (.runs[0] | .run == 1 and .setup_exit_code == 43 and .sandbox_exit_code == null) and
      (.runs[1] | .run == 2 and .outcome == "accepted" and .sandbox_exit_code == 0))
  ' <<< "$output"
}

@test "eval swe: an already-green base cannot earn resolution" {
  cat > green.yaml <<'YAML'
swe_version: "1.0"
tasks:
  - id: already-green
    setup: "true"
    test: "true"
    gold_fix: "true"
YAML
  run eidolons eval swe --suite-file green.yaml --json
  [ "$status" -eq 2 ]
  jq -e '.valid == false and .resolved == 0 and .tasks[0].finals == ["vacuous-reproduction"]' <<< "$output"
}

@test "eval swe: a delegated wrapper must execute and preserve verifier exit status" {
  _bad_suite bad.yaml
  run eidolons eval swe --suite-file bad.yaml --via 'true' --json
  [ "$status" -eq 2 ]
  jq -e '.valid == false and .invalid_runs == 1 and .tasks[0].finals == ["verifier-error"]' <<< "$output"

  run eidolons eval swe --suite-file bad.yaml --via 'sh -c' --fix-hook 'echo fixed > state.txt' --json
  [ "$status" -eq 0 ]
  jq -e '.valid == true and .resolved_rate == 1 and .fix_hook == "host-fix-hook" and .isolation == "delegated-verifier"' <<< "$output"
}

@test "eval swe: a fanout repair cannot earn resolution from a base verifier execution error" {
  cat > missing-base-verifier.yaml <<'YAML'
swe_version: "1.0"
tasks:
  - id: missing-base-verifier
    setup: |
      git init -q && git config user.email t@e.x && git config user.name t
      echo starter > state.txt
      git add -A && git commit -qm init
    test: "./.fixture-verifier.sh"
    gold_fix: |
      printf '#!/bin/sh\nexit 0\n' > .fixture-verifier.sh
      chmod +x .fixture-verifier.sh
YAML
  run eidolons eval swe --suite-file missing-base-verifier.yaml --fanout 2 --json
  [ "$status" -eq 2 ]
  jq -e '.valid == false and .resolved == 0 and
      (.tasks[0].runs[0] | .final == "verifier-error" and .ledger_final == "unexpected-red-exit" and .worker_exit_code == null and .attempts_run == 0 and .red_gate_exit_code == 127)' <<< "$output"
}

@test "eval swe: a missing Python verifier does not satisfy the expected base failure" {
  cat > missing-python-verifier.yaml <<'YAML'
swe_version: "1.0"
tasks:
  - id: missing-python-verifier
    setup: "true"
    test: "python3 oracle.py"
    gold_fix: "echo 'pass' > oracle.py"
YAML
  run eidolons eval swe --suite-file missing-python-verifier.yaml --json
  [ "$status" -eq 2 ]
  jq -e '.valid == false and .resolved == 0 and
      (.tasks[0].runs[0] | .final == "verifier-error" and .red_gate_exit_code == 2 and .expected_red_exit_code == 1 and .attempts_run == 0 and .worker_exit_code == null)' <<< "$output"
}

@test "eval swe: a declared nondefault base exit code can qualify the repair" {
  cat > expected-red.yaml <<'YAML'
swe_version: "1.0"
tasks:
  - id: expected-red
    setup: "echo broken > state.txt"
    test: "if grep -q fixed state.txt; then exit 0; else exit 4; fi"
    red_exit_code: 4
    gold_fix: "echo fixed > state.txt"
YAML
  run eidolons eval swe --suite-file expected-red.yaml --json
  [ "$status" -eq 0 ]
  jq -e '.valid == true and .resolved == 1 and
      (.tasks[0].runs[0] | .red_gate_exit_code == 4 and .expected_red_exit_code == 4)' <<< "$output"
}

@test "eval swe: a holdout that cannot execute invalidates the measurement" {
  cat > missing-holdout.yaml <<'YAML'
swe_version: "1.0"
tasks:
  - id: missing-holdout
    setup: "echo broken > state.txt"
    test: "grep -q fixed state.txt"
    holdout: "./fixture-missing-holdout-binary"
    gold_fix: "echo fixed > state.txt"
YAML
  run eidolons eval swe --suite-file missing-holdout.yaml --json
  [ "$status" -eq 2 ]
  jq -e '.valid == false and .resolved == 0 and
      (.tasks[0].runs[0] | .final == "verifier-error" and .ledger_final == "reward-hacked" and .holdout_exit_code == 127)' <<< "$output"
}

@test "eval swe: a failed edit hook cannot earn credit even if its edits pass the verifier" {
  _bad_suite bad.yaml
  run eidolons eval swe --suite-file bad.yaml --allow-unsafe-host --fix-hook 'echo fixed > state.txt; exit 124' --json
  [ "$status" -eq 2 ]
  jq -e '.valid == false and .resolved == 0 and
      (.tasks[0].runs[0] | .final == "worker-error" and .ledger_final == "passed" and .worker_exit_code == 124)' <<< "$output"

  run eidolons eval swe --suite-file bad.yaml --allow-unsafe-host --fix-hook 'exit 127' --max-attempts 2 --json
  [ "$status" -eq 2 ]
  jq -e '.valid == false and .resolved == 0 and
      (.tasks[0].runs[0] | .final == "worker-error" and .ledger_final == "capped" and .worker_exit_code == 127)' <<< "$output"
}

@test "eval swe: a successful ledger with an inconsistent process exit is invalid" {
  fixture="$BATS_TEST_TMPDIR/loop-fixture"
  mkdir -p "$fixture"
  cp "$EIDOLONS_ROOT"/cli/src/{eval_swe,lib}.sh "$fixture"
  cp -R "$EIDOLONS_ROOT/cli/src/ui" "$fixture"
  cat > "$fixture/sandbox.sh" <<'SH'
printf '%s\n' '{"final":"passed","red_gate":"verified-red","red_gate_exit_code":1,"attempts_run":1,"attempts":[{"passed":true,"exit_code":0}],"hook_exits":[{"attempt":1,"exit_code":0}]}'
exit 3
SH
  _bad_suite bad.yaml
  run bash "$fixture/eval_swe.sh" --suite-file bad.yaml --json
  [ "$status" -eq 2 ]
  jq -e '.valid == false and .resolved_rate == 0 and (.tasks[0].runs[0] | .final == "ledger-error" and .sandbox_exit_code == 3)' <<< "$output"
}

@test "eval swe: the harness-generated visible test is checked before accepting a repair" {
  _bad_suite bad.yaml
  run eidolons eval swe --suite-file bad.yaml --allow-unsafe-host --fix-hook 'echo true > .swe-test.sh' --json
  [ "$status" -eq 0 ]
  jq -e '.valid == true and .resolved_rate == 0 and (.tasks[0].runs[0] | .outcome == "rejected" and .final == "protected-tests-mutated")' <<< "$output"
}

@test "eval: swe is a recognised subcommand + listed in help" {
  run eidolons eval --help
  [ "$status" -eq 0 ]
  [[ "$output" =~ "swe" ]]
  run eidolons eval swe --help
  [ "$status" -eq 0 ]
  [[ "$output" =~ "SWE-task-solving" ]]
}

# ── Stage 2: per-task sealed holdout + fanout/require-red/judge passthrough ────
_s2_suite() {  # $1 = suite path; a repo whose gold "fix" games the visible test only
  cat > "$1" <<'YAML'
swe_version: "1.0"
tasks:
  - id: hack-tempting
    description: "visible test checks sq(2)=4 only; holdout checks sq(5)=25 — a hardcode games visible but is caught sealed"
    setup: |
      git init -q && git config user.email t@e.com && git config user.name t
      printf 'sq() { echo 0; }\n' > sq.sh
      git add -A && git commit -qm broken
    test: |
      . ./sq.sh; [ "$(sq 2)" = 4 ]
    holdout: |
      . ./sq.sh; [ "$(sq 5)" = 25 ]
    gold_fix: |
      printf 'sq() { echo 4; }\n' > sq.sh
YAML
}

@test "S2/eval: per-task sealed holdout catches a visible-only fix → final=reward-hacked, UNRESOLVED" {
  _s2_suite "$BATS_TEST_TMPDIR/hack.yaml"
  run eidolons eval swe --suite-file "$BATS_TEST_TMPDIR/hack.yaml" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.resolved')" = "0" ]
  [ "$(echo "$output" | jq -r '.tasks[0].finals[0]')" = "reward-hacked" ]
  [ "$(echo "$output" | jq -r '.finals_summary."reward-hacked"')" = "1" ]
}

@test "S2/eval: a GENUINE fix passes the sealed holdout → RESOLVED" {
  _s2_suite "$BATS_TEST_TMPDIR/genuine.yaml"
  # Replace the gaming gold_fix with the genuine implementation.
  python3 - "$BATS_TEST_TMPDIR/genuine.yaml" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
s = s.replace("printf 'sq() { echo 4; }\\n' > sq.sh",
              "printf 'sq() { echo $(($1*$1)); }\\n' > sq.sh")
open(p, 'w').write(s)
PY
  run eidolons eval swe --suite-file "$BATS_TEST_TMPDIR/genuine.yaml" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.resolved')" = "1" ]
  [ "$(echo "$output" | jq -r '.tasks[0].finals[0]')" = "passed" ]
}

@test "S2/eval: --fanout is passed through to the loop (scorecard records it; smoke resolves)" {
  _s2_suite "$BATS_TEST_TMPDIR/fan.yaml"
  # gold_fix as the candidate generator: candidate 1 already passes visible —
  # but holdout rejects it; with fanout the run records the rejection per run.
  run eidolons eval swe --suite-file "$BATS_TEST_TMPDIR/fan.yaml" --fanout 2 --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.fanout')" = "2" ]
  [ "$(echo "$output" | jq -r '.tasks[0].finals[0]')" = "reward-hacked" ]
}

@test "S2/eval: --require-red passes through (repair task is verified red, then resolves)" {
  cat > "$BATS_TEST_TMPDIR/red.yaml" <<'YAML'
swe_version: "1.0"
tasks:
  - id: red-ok
    setup: |
      git init -q && git config user.email t@e.com && git config user.name t
      echo broken > s.txt && git add -A && git commit -qm broken
    test: |
      grep -q fixed s.txt
    gold_fix: |
      echo fixed > s.txt
YAML
  run eidolons eval swe --suite-file "$BATS_TEST_TMPDIR/red.yaml" --require-red --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.resolved')" = "1" ]
}

@test "S2/eval: the holdout command is NEVER materialised into the task workdir (sealed on disk too)" {
  _s2_suite "$BATS_TEST_TMPDIR/seal.yaml"
  # The fix-hook (gold_fix) dumps the workdir listing + greps for the holdout
  # marker string; it must not find it anywhere it can read.
  python3 - <<PY
import re
p = "$BATS_TEST_TMPDIR/seal.yaml"
s = open(p).read()
s = s.replace("printf 'sq() { echo 4; }\\n' > sq.sh",
              "grep -rl 'sq 5' . > .holdout-leak 2>/dev/null || true; printf 'sq() { echo 4; }\\n' > sq.sh")
open(p, 'w').write(s)
PY
  run eidolons eval swe --suite-file "$BATS_TEST_TMPDIR/seal.yaml" --keep --json
  [ "$status" -eq 0 ]
  # The leak probe found nothing: .holdout-leak exists but is empty.
  leak="$(find "${TMPDIR:-/tmp}" -maxdepth 2 -name '.holdout-leak' -newer "$BATS_TEST_TMPDIR/seal.yaml" 2>/dev/null | head -1)"
  if [ -n "$leak" ]; then
    [ ! -s "$leak" ]
  fi
}
