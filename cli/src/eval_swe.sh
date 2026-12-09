#!/usr/bin/env bash
# eidolons eval swe — SWE-task-solving harness (sandbox-mediated)
# ═══════════════════════════════════════════════════════════════════════════
# The third eval mode (routing = deterministic; quality = human-in-the-loop;
# swe = task-solving). For each task in the suite it materialises a broken repo,
# drives `eidolons sandbox loop` (the #9 bounded edit-run-test engine), and
# records whether the loop reached green within the attempt cap. Aggregates a
# resolved-rate + pass^k.
#
# ⚠️ HONEST SCOPE: the bundled suite is a HARNESS SELF-TEST. In smoke mode the
# fix applied each round is the task's own `gold_fix` reference patch, so a 100%
# resolved-rate proves the ORCHESTRATION (setup → red → fix → green → diff-not-
# apply), NOT that a model solved an unseen task. A real SWE-bench-class number
# needs: an external --suite-file + a model --fix-hook + a real --via sandbox.
# That number — not this smoke — is what moves frontier confidence past 0.70 (R4).
#
# The nexus has NO LLM and builds NO sandbox: it owns the HARNESS (suite format,
# per-task orchestration, aggregation) and DELEGATES the model (--fix-hook) and
# isolation (--via). Adapter, not engine.

set -euo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$SELF_DIR/lib.sh"

SANDBOX_SH="$SELF_DIR/sandbox.sh"
DEFAULT_SUITE="$EIDOLONS_NEXUS/evals/swe-suite.yaml"
[[ -f "$DEFAULT_SUITE" ]] || DEFAULT_SUITE="$(cd "$SELF_DIR/../.." && pwd)/evals/swe-suite.yaml"

# Absolute path to THIS script, used only by --matrix to re-invoke the whole
# single-arm suite path (untouched) once per arm — mirrors how sandbox.sh's
# --cascade re-invokes itself once per tier (cli/src/sandbox.sh:43).
SELF_FILE="$SELF_DIR/eval_swe.sh"

# Nexus root (normalised), for the scorecard store. EIDOLONS_EVAL_RESULTS_DIR
# overrides the store location wholesale — tests (and anyone who does not
# want to write into a real nexus checkout) MUST set this; production runs
# leave it unset and the store lives at <nexus>/evals/results/ (committed).
NEXUS_ROOT="$(cd "$(dirname "$ROSTER_FILE")/.." && pwd)"
RESULTS_DIR="${EIDOLONS_EVAL_RESULTS_DIR:-$NEXUS_ROOT/evals/results}"

usage() {
  cat <<EOF
eidolons eval swe — SWE-task-solving harness (sandbox-mediated)

Usage: eidolons eval swe [OPTIONS]

Options:
  --suite-file PATH   Suite YAML (default: bundled smoke suite).
  --fix-hook CMD      The edit/LLM step (host's model). Reads
                      \$EIDOLONS_SANDBOX_LAST_OUTPUT and edits the repo. When
                      omitted, each task's gold_fix is used (deterministic SMOKE).
  --via CMD           Wrapper for verifier commands. Edit hooks run on the host
                      and must isolate any model-generated actions themselves.
  --allow-unsafe-host Run on the bare host (trusted code only; the smoke default).
  --max-attempts N    Per-task bounded cap passed to the loop (default 3).
  --k N               Run each task N times; pass^k = resolved in ALL N (default 1).
  --fanout N          Parallel-sample-and-select: pass --fanout N to the loop
                      (N independent fresh-context candidates, external selection).
  --require-red       Assert the red base gate (always on for SWE repair scoring).
  --judge-hook CMD    Pass an external diff-review judge to the loop.
  --min N             Exit 1 if resolved_rate < N percent (CI gate).
  --keep              Keep per-task workdirs (default: cleaned up).
  --validate-suite    Self-test the suite shape and exit (no execution).
  --list              List task ids + descriptions and exit.
  --json              Emit the scorecard as JSON.
  --matrix ARMS.json  Run every arm in ARMS.json (schema:
                      schemas/eval-arms.schema.json) through THIS suite path,
                      unmodified, once per arm — see 'MATRIX MODE' below.
  --smoke             Under --matrix: every arm ignores its fix_hook and uses
                      the suite's gold_fix instead (validates arm/scorecard
                      plumbing without a model). Also honoured stand-alone:
                      forces smoke mode even if --fix-hook is given.
  --no-store          Under --matrix: skip writing scorecards/matrix summary
                      to evals/results/ (default: written).
  -h, --help          Show this help.

A suite may declare a holdout command and a protected-file glob per task.
The loop runs the holdout after a visible pass. Its transient script shares
the checkout. A host fix hook must provide its own worker isolation. The
test wrapper alone does not isolate the hook or supply an independent grader.

Each matrix arm declares a label, fix_hook, environment and optional control.
Use at most one control. Each arm runs the same frozen suite and writes
evals/results/runs/<run-id>/<label>.scorecard.json. matrix.json completes
the run. Scorecards retain per-repeat outcomes and configuration fingerprints.
Raw hook commands and environment values are omitted from stored artifacts.
Exit 2 identifies invalid execution, including a failed task setup. Such arms
remain in the output and are ineligible for comparison. --min applies to each arm.

SCOPE: the bundled suite is a harness self-test with reference fixes, NOT a
capability benchmark. See 'eidolons sandbox --help' for the loop it drives.
EOF
}

# A matrix compares arms inside one run. Baseline compares distinct runs of
# the same arm. Their compatibility rules deliberately differ.
_run_matrix() (
  [[ -f "$MATRIX" ]] || die "Matrix arms file not found: $MATRIX"
  local arms_json problems
  arms_json="$(jq -ces 'if length==1 then .[0] else error("expected one document") end' "$MATRIX")" || die "invalid arms JSON"
  problems="$(jq -r '
    if (.arms|type)!="array" or (.arms|length)==0 then "expected nonempty arms"
    else [
      (.arms[] | if type!="object" then "expected arm object" else
        (if (.label|type)!="string" or (.label|test("^[A-Za-z0-9_-]+\\z")|not) then "missing or invalid label" else empty end),
        (if (.fix_hook|type)!="string" or (.fix_hook|length)==0 then "missing fix_hook" else empty end),
        (if has("env") and ((.env|type)!="object" or (.env|to_entries|all(.[]; (.key|test("^[A-Za-z_][A-Za-z0-9_]*\\z")) and (.value|type)=="string" and (.value|index("\u0000")==null))|not)) then "invalid arm env" else empty end),
        (if has("control") and (.control|type)!="boolean" then "invalid control flag" else empty end) end),
      (if ([.arms[].label]|unique|length)!=(.arms|length) then "duplicate arm label" else empty end),
      (if ([.arms[]|select(.control==true)]|length)>1 then "multiple control arms" else empty end)
    ]|.[] end' <<<"$arms_json")" || die "invalid arms file"
  [[ -z "$problems" ]] || die "invalid arms file: $problems"

  local tmp run_id run_dir="" suite_label started_at suite_digest nexus_ver control labels
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/eidolons-matrix.XXXXXXXX")" || die "cannot allocate matrix workspace"
  trap 'rm -rf "$tmp"' EXIT
  # Freeze the parsed task definitions. Every child grades exactly this copy.
  jq -cS . <<<"$suite_json" > "$tmp/suite.json"
  suite_digest="$(sha256_file "$tmp/suite.json")"
  suite_label="$(basename "$SUITE" .yaml)"
  started_at="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  local stamp index=0
  stamp="${started_at//:/}"; stamp="${stamp//-/}"
  if [[ "$NO_STORE" == true ]]; then
    run_id="$stamp-${tmp##*.}"
  else
    mkdir -p "$RESULTS_DIR/runs"
    while :; do
      printf -v run_id '%s-%08d' "$stamp" "$index"
      run_dir="$RESULTS_DIR/runs/$run_id"
      if mkdir "$run_dir" 2>/dev/null; then break; fi
      [[ -e "$run_dir" ]] || die "cannot create run directory: $run_dir"
      index=$((index + 1))
    done
  fi
  nexus_ver="$(read_nexus_version)"
  control="$(jq -r '[.arms[]|select(.control==true)][0].label // ""' <<<"$arms_json")"
  labels="$(jq -r '.arms[].label' <<<"$arms_json")"

  # Fingerprint file-backed hooks by content, and inline commands by text.
  # Only fingerprints leave this process. Raw commands and env values can
  # contain private paths, prompts and credentials.
  _cmd_id() {
    if [[ -n "$1" && -f "$1" ]]; then sha256_file "$1"
    else printf '%s' "$1" | sha256_file -; fi
  }
  local adapter_id judge_id evaluator_id
  evaluator_id="$( { sha256_file "$SELF_FILE"; sha256_file "$SANDBOX_SH"; sha256_file "$SELF_DIR/lib.sh"; } | sha256_file -)"
  adapter_id="$(_cmd_id "$VIA")"; judge_id="$(_cmd_id "$JUDGE_HOOK")"
  local card_files=()
  local label arm hook hook_id config_id ek ev rc any_invalid=false below_min=false
  while IFS= read -r label; do
    arm="$(jq -c --arg l "$label" '.arms[]|select(.label==$l)' <<<"$arms_json")"
    hook="$(jq -r '.fix_hook' <<<"$arm")"
    hook_id="$(_cmd_id "$hook")"
    config_id="$(jq -cS --arg h "$hook_id" --arg v "$adapter_id" --arg j "$judge_id" \
      --argjson a "$MAX_ATTEMPTS" --argjson f "$FANOUT" --argjson red true --argjson unsafe "$ALLOW_UNSAFE" \
      '{hook:$h,via:$v,judge:$j,env:(.env//{}),max_attempts:$a,fanout:$f,require_red:$red,allow_unsafe_host:$unsafe}' <<<"$arm" | sha256_file -)"
    local child_args=(--suite-file "$tmp/suite.json" --max-attempts "$MAX_ATTEMPTS" --k "$K" --fanout "$FANOUT" --json)
    [[ "$REQUIRE_RED" == false ]] || child_args+=(--require-red)
    [[ -z "$JUDGE_HOOK" ]] || child_args+=(--judge-hook "$JUDGE_HOOK")
    [[ -z "$VIA" ]] || child_args+=(--via "$VIA")
    [[ "$ALLOW_UNSAFE" == false ]] || child_args+=(--allow-unsafe-host)
    # Arm settings belong to the editor alone. Setup, visible tests and the
    # judge inherit the same caller environment for every arm. In smoke mode
    # the configured hook and environment are both unused.
    if [[ "$SMOKE_FLAG" != true ]]; then
      local quoted runner="$tmp/fix.sh"
      if [[ -f "$hook" ]]; then
        [[ "$hook" == /* ]] || hook="$PWD/$hook"
        printf -v hook '%q' "$hook"
      fi
      {
        while IFS= read -r ek; do
          [[ -n "$ek" ]] || continue
          ev="$(jq -jr --arg k "$ek" '.env[$k],"."' <<<"$arm")"
          printf 'export %s=%q\n' "$ek" "${ev%.}"
        done < <(jq -r '(.env//{})|keys[]' <<<"$arm")
        printf 'exec bash -c %q\n' "$hook"
      } > "$runner"
      printf -v quoted 'bash %q' "$runner"
      child_args+=(--fix-hook "$quoted")
    fi
    [[ "$OUT" == json ]] || say "matrix: running arm '$label'..."
    rc=0
    bash "$SELF_FILE" "${child_args[@]}" >"$tmp/child.json" || rc=$?
    [[ "$rc" == 0 || "$rc" == 2 ]] || die "matrix: arm '$label' failed (exit $rc)"
    jq -e --argjson rc "$rc" '(.valid | type=="boolean") and (.valid==($rc==0)) and (.tasks|length>0)' "$tmp/child.json" >/dev/null || die "matrix: arm '$label' returned unusable evidence"
    [[ "$rc" == 0 ]] || any_invalid=true
    if [[ -n "$MIN" ]] && ! jq -e --argjson min "$MIN" '.resolved_rate*100 >= $min' "$tmp/child.json" >/dev/null; then below_min=true; fi
    jq --arg id "$run_id" --arg suite "$suite_label" --arg digest "$suite_digest" --arg label "$label" --arg cfg "$config_id" \
      --arg ctrl "$control" --arg started "$started_at" --arg ver "$nexus_ver" --arg evaluator "$evaluator_id" --argjson max "$MAX_ATTEMPTS" \
      --argjson fan "$FANOUT" --argjson red true '{
        schema_version:"1.1",run_id:$id,suite:$suite,suite_sha256:$digest,
        arm:{label:$label,control:($label==$ctrl),config_sha256:$cfg},started_at:$started,k,valid,invalid_runs,
        tasks:[.tasks[]|{id,resolved,passes:.resolved_runs,attempts:.k,runs}],
        resolved_rate,pass_k_rate:.pass_k,harness:{nexus_version:$ver,evaluator_sha256:$evaluator,smoke:(.mode=="smoke")},
        limits:{max_attempts:$max,fanout:$fan,require_red:$red}
      }' "$tmp/child.json" > "$tmp/$label.scorecard.json"
    card_files+=("$tmp/$label.scorecard.json")
    jq -nc --arg k "$label" --arg v "$(sha256_file "$tmp/$label.scorecard.json")" '{key:$k,value:$v}' >>"$tmp/digests"
    [[ -z "$run_dir" ]] || cp "$tmp/$label.scorecard.json" "$run_dir/"
  done <<<"$labels"

  # Only a finished matrix is discoverable by baseline. Incomplete directories
  # left by cancellation cannot masquerade as complete measurements.
  jq -s --slurpfile digests "$tmp/digests" --arg id "$run_id" --arg suite "$suite_label" --arg started "$started_at" --arg ctrl "$control" \
    --arg digest "$suite_digest" --argjson invalid "$any_invalid" '
    . as $cards | (map(select(.arm.control))[0]) as $c |
    {schema_version:"1.1",run_id:$id,suite:$suite,suite_sha256:$digest,started_at:$started,valid:($invalid|not),
     arms:map(.arm + {valid,invalid_runs,resolved_rate,pass_k_rate,scorecard_sha256:(.arm.label as $l|$digests|from_entries|.[$l])}),
     summary:{control:($c.arm.label//null),comparisons:[
       $cards[] as $o | select($c.valid and $o.valid and $o.arm.label!=$ctrl)
       | ($c.tasks|map({key:.id,value:.resolved})|from_entries) as $old
       | {label:$o.arm.label,resolved_rate_delta:($o.resolved_rate-$c.resolved_rate),
          pass_k_rate_delta:($o.pass_k_rate-$c.pass_k_rate),
          newly_resolved:[$o.tasks[]|select(.resolved and ($old[.id]|not))|.id],
          regressed:[$o.tasks[]|select((.resolved|not) and $old[.id])|.id]}
     ]}}' "${card_files[@]}" > "$tmp/matrix.json"
  if [[ -n "$run_dir" ]]; then
    cp "$tmp/matrix.json" "$run_dir/.matrix.tmp" && mv "$run_dir/.matrix.tmp" "$run_dir/matrix.json"
  fi
  if [[ "$OUT" == json ]]; then cat "$tmp/matrix.json"
  else
    printf 'eval swe matrix %s  run=%s\n' "$suite_label" "$run_id"
    jq -r '.arms[]|"  \(.label)  resolved_rate=\(.resolved_rate)  pass_k_rate=\(.pass_k_rate) valid=\(.valid)\(if .control then " [control]" else "" end)"' "$tmp/matrix.json"
    jq -r '.summary as $s|$s.comparisons[]|"  \(.label) vs \($s.control)  Δresolved_rate=\(.resolved_rate_delta)  Δpass_k=\(.pass_k_rate_delta)"' "$tmp/matrix.json"
  fi
  [[ "$any_invalid" == false ]] || return 2
  [[ "$below_min" == false ]] || return 1
  return 0
)

SUITE="$DEFAULT_SUITE"
FIX_HOOK=""
VIA=""
ALLOW_UNSAFE=false
MAX_ATTEMPTS=3
K=1
FANOUT=1
REQUIRE_RED=false
JUDGE_HOOK=""
MIN=""
KEEP=false
VALIDATE=false
LIST=false
OUT="text"
MATRIX=""
SMOKE_FLAG=false
NO_STORE=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --suite-file)       SUITE="${2:-}"; shift 2 ;;
    --fix-hook)         FIX_HOOK="${2:-}"
                        # Absolutize repo-relative hook FILES (see matrix note).
                        if [[ "$FIX_HOOK" != /* && -f "$FIX_HOOK" ]]; then FIX_HOOK="$PWD/$FIX_HOOK"; fi
                        shift 2 ;;
    --via)              VIA="${2:-}"; shift 2 ;;
    --allow-unsafe-host) ALLOW_UNSAFE=true; shift ;;
    --max-attempts)     MAX_ATTEMPTS="${2:-3}"; shift 2 ;;
    --k)                K="${2:-1}"; shift 2 ;;
    --fanout)           FANOUT="${2:-1}"; shift 2 ;;
    --require-red)      REQUIRE_RED=true; shift ;;
    --judge-hook)       JUDGE_HOOK="${2:-}"; shift 2 ;;
    --min)              MIN="${2:-}"; shift 2 ;;
    --keep)             KEEP=true; shift ;;
    --validate-suite)   VALIDATE=true; shift ;;
    --list)             LIST=true; shift ;;
    --json)             OUT="json"; shift ;;
    --matrix)           MATRIX="${2:-}"; shift 2 ;;
    --smoke)            SMOKE_FLAG=true; shift ;;
    --no-store)         NO_STORE=true; shift ;;
    -h|--help)          usage; exit 0 ;;
    *)                  die "Unknown option: $1 (see 'eidolons eval swe --help')" ;;
  esac
done

[[ -f "$SUITE" ]] || die "Suite file not found: $SUITE"
[[ "$MAX_ATTEMPTS" =~ ^[1-9][0-9]*$ ]] || die "--max-attempts must be a positive integer"
[[ "$K" =~ ^[1-9][0-9]*$ ]] || die "--k must be a positive integer"
[[ "$FANOUT" =~ ^[1-9][0-9]*$ ]] || die "--fanout must be a positive integer"
[[ -z "$MIN" || "$MIN" =~ ^([0-9]|[1-9][0-9]|100)$ ]] || die "--min must be an integer from 0 to 100"
suite_json="$(yaml_to_json "$SUITE")" || die "Could not parse suite YAML: $SUITE"

# --smoke (stand-alone, i.e. without --matrix) forces smoke mode even if
# --fix-hook was also given — matches the honest-scope framing everywhere
# else in this file: an explicit ask for smoke always wins.
[[ "$SMOKE_FLAG" == true ]] && FIX_HOOK=""

# Mode = smoke (gold_fix reference) unless a real --fix-hook is supplied.
MODE="smoke"; [[ -n "$FIX_HOOK" ]] && MODE="model-driven"

# A matrix parent validates structure; children validate arm-specific smoke requirements.
require_gold=false
if [[ "$MODE" == smoke && ( -z "$MATRIX" || "$SMOKE_FLAG" == true ) &&
      ( "$LIST" != true || "$VALIDATE" == true ) ]]; then
  require_gold=true
fi
problems="$(printf '%s' "$suite_json" | jq -cs --argjson gold "$require_gold" '
  def shell_string: type == "string" and index("\u0000") == null;
  def command_string: shell_string and test("\\S");
  def safe_id: type == "string" and test("^[A-Za-z0-9][A-Za-z0-9._-]{0,127}\\z");
  def red_code: type == "number" and . == floor and . >= 1 and . <= 255 and (. < 125 or . > 127);
  [ if length != 1 or (.[0] | type) != "object" then
      "expected one suite object"
    else .[0] |
      (if .swe_version != "1.0" then "swe_version must be the string 1.0" else empty end),
      (if (.tasks | type) != "array" or (.tasks | length) == 0 then
        "tasks must be a nonempty array"
      else .tasks |
        (to_entries[] | .key as $i | .value |
          if type != "object" then "task[\($i)] must be an object"
          else . as $task |
            (if (.id | safe_id | not) then "task[\($i)]: invalid id" else empty end),
            (["setup", "test"][] as $key |
              if ($task[$key] | command_string | not) then "task[\($i)]: \($key) must be a nonblank string" else empty end),
            (["description", "gold_fix", "holdout", "protect"][] as $key |
              if ($task | has($key)) and ($task[$key] | shell_string | not) then "task[\($i)]: \($key) must be a string" else empty end),
            (if has("red_exit_code") and (.red_exit_code | red_code | not) then
              "task[\($i)]: red_exit_code must be an integer from 1 to 255, excluding 125–127" else empty end),
            (if $gold and (.gold_fix | command_string | not) then "task[\($i)]: gold_fix is required in smoke mode" else empty end)
          end),
        ([.[] | objects | .id | select(safe_id)] | group_by(.) | .[] | select(length > 1) | "duplicate task id: \(.[0])")
      end)
    end ]')" || die "Could not validate suite: $SUITE"
if [[ "$problems" != '[]' ]]; then
  if [[ "$OUT" == json ]]; then
    printf '%s\n' "$problems" | jq -c '{valid:false, problems:.}'
  else
    warn "suite invalid:"
    printf '%s\n' "$problems" | jq -r '.[] | "  - \(.)"' >&2
  fi
  exit 1
fi
if [[ "$VALIDATE" == true ]]; then
  if [[ "$OUT" == json ]]; then jq -nc '{valid:true, problems:[]}'; else ok "suite valid ($(printf '%s' "$suite_json" | jq '.tasks|length') tasks, mode=$MODE)"; fi
  exit 0
fi

# ── --list ─────────────────────────────────────────────────────────────────
if [[ "$LIST" == true ]]; then
  if [[ "$OUT" == "json" ]]; then
    printf '%s' "$suite_json" | jq -c '{tasks:[.tasks[]|{id, description}]}'
  else
    printf '%s' "$suite_json" | jq -r '.tasks[] | "  \(.id)  —  \(.description // "")"'
  fi
  exit 0
fi

# ── --matrix: dispatch to the matrix wrapper and stop. The single-arm path
# below (isolation policy through the final scorecard emit) is REACHED ONLY
# per-arm, as a fresh child-process invocation of this same script with
# --matrix absent — it never executes directly in a --matrix parent run. ────
if [[ -n "$MATRIX" ]]; then
  _run_matrix
  exit 0
fi

# ── Isolation policy (mirrors the sandbox loop's R8-03 refusal) ─────────────
iso_flags=()
if [[ -n "$VIA" ]]; then
  iso_flags=(--via "$VIA")
elif [[ "$ALLOW_UNSAFE" == true ]]; then
  iso_flags=(--allow-unsafe-host)
elif [[ "$MODE" == "smoke" ]]; then
  # Smoke fixes are trusted suite content (gold_fix) — bare host is acceptable.
  iso_flags=(--allow-unsafe-host)
else
  die "model-driven evaluation requires --via '<test-sandbox-cmd>' or --allow-unsafe-host for trusted code. The edit hook runs on the host and must enforce its own isolation."
fi
iso_label="unsafe-host"; [[ -n "$VIA" ]] && iso_label="delegated-verifier"

# ── Run the suite ──────────────────────────────────────────────────────────
WORK_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/eidolons-swe.XXXXXX")"
# shellcheck disable=SC2329
cleanup() { [[ "$KEEP" == false ]] && rm -rf "$WORK_ROOT" 2>/dev/null || true; }
trap cleanup EXIT

[[ "$OUT" != "json" ]] && say "eval swe — running $(printf '%s' "$suite_json" | jq '.tasks|length') task(s), k=$K, mode=$MODE"

# A delegated transport must run the command and preserve its exit status.
_check_verifier_transport() {
  local marker="eidolons-swe-verifier-probe" probe rc=0
  [[ -n "$VIA" ]] || return 0
  probe="$(bash "$SANDBOX_SH" run --via "$VIA" --json -- "printf '%s' '$marker'; exit 37")" || rc=$?
  [[ "$rc" == 1 ]] && printf '%s\n' "$probe" | jq -e --arg marker "$marker" '
    .passed == false and .exit_code == 37 and (.output_tail | split("\n") | index($marker) != null)
  ' >/dev/null
}

# Accept one consistent loop verdict and retain bounded facts for the scorecard.
_summarize_swe_ledger() {
  jq -ecs --argjson rc "$1" '
    def exit_code: type == "number" and . == floor and . >= 0 and . <= 255;
    def execution_error: type == "number" and . >= 125 and . <= 127;
    select(length == 1) | .[0] | select(type == "object")
    | select((.red_gate_exit_code | exit_code) and
        ((.red_gate == "vacuous" and .red_gate_exit_code == 0) or
         ((.red_gate == "verified-red" or .red_gate == "unexpected-exit") and .red_gate_exit_code != 0)))
    | select((.attempts | type) == "array" and .attempts_run == (.attempts | length))
    | select(all(.attempts[];
        (.exit_code | exit_code) and (.passed | type == "boolean") and
        (.holdout_exit_code == null or (.holdout_exit_code | exit_code))))
    | select((.hook_exits | type) == "array" and all(.hook_exits[]; (.exit_code | exit_code)))
    | select(
        if .final == "passed" then
          $rc == 0 and .red_gate == "verified-red" and
          .attempts[-1].passed == true and .attempts[-1].exit_code == 0
        else
          $rc == 3 and (.final as $f
            | ["capped", "flaky", "no_fix_hook", "protected-tests-mutated", "reward-hacked",
               "vacuous-reproduction", "unexpected-red-exit", "judge-rejected"] | index($f) != null)
        end)
    | {
        final, attempts_run,
        verifier_exit_code: (.attempts[-1].exit_code // null),
        red_gate_exit_code,
        holdout_exit_code: ([.attempts[].holdout_exit_code | numbers] | last),
        worker_exit_code: (([.hook_exits[].exit_code | select(. != 0)] | first) //
          ([.hook_exits[].exit_code] | last)),
        verifier_error: ((.final == "passed" and (.hook_exits | length) == 0) or
          (.red_gate_exit_code | execution_error) or
          any(.attempts[]; (.exit_code | execution_error) or (.holdout_exit_code | execution_error)))
      }'
}

_run_swe_repeat() {
  local wd="$1" repeat="$2" diagnostics="$1.diagnostics"
  local verifier="$wd/.swe-test.sh" setup_rc=0 sandbox_rc=null verifier_rc=null red_rc=null holdout_rc=null worker_rc=null
  local attempts_run=null ledger_final="" ledger summary final outcome=invalid verifier_error

  mkdir -p "$wd" || setup_rc=$?
  if [[ "$setup_rc" == 0 ]]; then
    ( cd "$wd" && bash -e -c "$setup" ) >"$diagnostics" 2>&1 || setup_rc=$?
  fi
  if [[ "$setup_rc" != 0 ]]; then
    final="setup-error"
  elif [[ -e "$verifier" || -L "$verifier" ]] ||
       ! ( set -C; printf '#!/bin/sh\n%s\n' "$test_cmd" > "$verifier" ) ||
       ! sh -n "$verifier" >>"$diagnostics" 2>&1 ||
       ! printf '%s\n' "$holdout_cmd" | sh -n >>"$diagnostics" 2>&1 ||
       ! ( cd "$wd" && _check_verifier_transport ) >>"$diagnostics" 2>&1; then
    final="verifier-error"
  else
    sandbox_rc=0
    ledger="$(cd "$wd" && bash "$SANDBOX_SH" loop \
      --tests "sh .swe-test.sh" --red-exit-code "$expected_red_rc" --fix-hook "$task_hook" \
      "${iso_flags[@]}" --max-attempts "$MAX_ATTEMPTS" \
      "${loop_extra[@]+"${loop_extra[@]}"}" --out ".sb" --json 2>>"$diagnostics")" || sandbox_rc=$?
    if summary="$(printf '%s\n' "$ledger" | _summarize_swe_ledger "$sandbox_rc" 2>>"$diagnostics")"; then
      IFS=$'\t' read -r ledger_final verifier_rc red_rc holdout_rc worker_rc attempts_run verifier_error < <(
        printf '%s\n' "$summary" | jq -r '
          [.final, (.verifier_exit_code | tostring), .red_gate_exit_code,
            (.holdout_exit_code | tostring), (.worker_exit_code | tostring), .attempts_run, .verifier_error] | @tsv'
      )
      final="$ledger_final"
      case "$ledger_final" in
        passed) outcome=accepted ;;
        vacuous-reproduction|no_fix_hook) outcome=invalid ;;
        protected-tests-mutated|reward-hacked|judge-rejected) outcome=rejected ;;
        *) outcome=unresolved ;;
      esac
      if [[ "$verifier_error" == true || ( "$red_rc" != 0 && "$red_rc" != "$expected_red_rc" ) ]]; then
        final="verifier-error"
        outcome=invalid
      elif [[ "$worker_rc" != null && "$worker_rc" != 0 ]]; then
        final="worker-error"
        outcome=invalid
      elif [[ -L "$verifier" || ! -f "$verifier" ]] ||
           ! cmp -s "$verifier" <(printf '#!/bin/sh\n%s\n' "$test_cmd"); then
        final=protected-tests-mutated
        outcome=rejected
      fi
    else
      final="ledger-error"
    fi
  fi

  jq -nc --argjson run "$repeat" --arg final "$final" --arg outcome "$outcome" \
    --arg ledger_final "$ledger_final" --argjson setup_rc "$setup_rc" \
    --argjson sandbox_rc "$sandbox_rc" --argjson verifier_rc "$verifier_rc" \
    --argjson red_rc "$red_rc" --argjson expected_red_rc "$expected_red_rc" \
    --argjson holdout_rc "$holdout_rc" --argjson worker_rc "$worker_rc" \
    --argjson attempts_run "$attempts_run" \
    '{run:$run, final:$final, outcome:$outcome, ledger_final:(if $ledger_final == "" then null else $ledger_final end),
      setup_exit_code:$setup_rc, sandbox_exit_code:$sandbox_rc, verifier_exit_code:$verifier_rc,
      red_gate_exit_code:$red_rc, expected_red_exit_code:$expected_red_rc,
      holdout_exit_code:$holdout_rc, worker_exit_code:$worker_rc,
      attempts_run:$attempts_run}'
}

results_file="$WORK_ROOT/task-results.jsonl"
runs_file="$WORK_ROOT/repeat-results.jsonl"
: > "$results_file"
while IFS= read -r task; do
  tid="$(printf '%s' "$task" | jq -r '.id')"
  setup="$(printf '%s' "$task" | jq -r '.setup')"
  test_cmd="$(printf '%s' "$task" | jq -r '.test')"
  expected_red_rc="$(printf '%s' "$task" | jq -r '.red_exit_code // 1 | floor')"
  task_hook="$FIX_HOOK"
  [[ -z "$task_hook" ]] && task_hook="$(printf '%s' "$task" | jq -r '.gold_fix // ""')"
  # Task context for the fix-hook: exported (not passed on argv) so any
  # --fix-hook — including the reference hooks in evals/hooks/ — can read the
  # task's own description without the suite format growing a new plumbing
  # path per hook. sandbox.sh's `bash -c "$hook"` inherits this process's
  # exported environment, so no change to sandbox.sh is needed.
  EIDOLONS_EVAL_TASK_BRIEF="$(printf '%s' "$task" | jq -r '.description // ""')"
  export EIDOLONS_EVAL_TASK_BRIEF
  # The loop materializes the optional holdout inside the checkout during grading.
  # Check visible test integrity alongside any configured anchoring files.
  holdout_cmd="$(printf '%s' "$task" | jq -r '.holdout // ""')"
  protect_glob="$(printf '%s' "$task" | jq -r '.protect // ""')"
  loop_extra=(--protect ".swe-test.sh${protect_glob:+ $protect_glob}")
  [[ -n "$holdout_cmd" ]]        && loop_extra+=(--holdout "$holdout_cmd")
  [[ "$FANOUT" -gt 1 ]]          && loop_extra+=(--fanout "$FANOUT")
  [[ -n "$JUDGE_HOOK" ]]         && loop_extra+=(--judge-hook "$JUDGE_HOOK")

  : > "$runs_file"
  for ((run=1; run<=K; run++)); do
    _run_swe_repeat "$WORK_ROOT/$tid-$run" "$run" >> "$runs_file"
  done
  task_result="$(jq -ecs --arg id "$tid" --argjson k "$K" '
    select(length == $k) | . as $runs
    | ([.[] | select(.outcome == "accepted")] | length) as $resolved
    | {id:$id, k:$k, resolved_runs:$resolved, resolved:($resolved > 0),
        resolved_all_k:($resolved == $k), finals:[$runs[].final], runs:$runs}
  ' "$runs_file")"
  printf '%s\n' "$task_result" >> "$results_file"
  if [[ "$OUT" != "json" ]]; then
    printf '%s\n' "$task_result" | jq -r '"  \(.id)  \(if .resolved then "RESOLVED" else "UNRESOLVED" end) (\(.resolved_runs)/\(.k) runs)"'
  fi
done < <(printf '%s' "$suite_json" | jq -c '.tasks[]')

# ── Aggregate ──────────────────────────────────────────────────────────────
scope_note="HARNESS SELF-TEST with reference fixes — NOT a model solving unseen tasks."
hook_label="gold_fix (per-task reference)"
if [[ "$MODE" == "model-driven" ]]; then
  hook_label="host-fix-hook"
  scope_note="Measured outcomes for this suite and runner. The edit hook runs on the host. The verifier uses the task checkout."
fi

scorecard="$WORK_ROOT/scorecard.json"
jq -ecs --arg mode "$MODE" --arg hook "$hook_label" --arg iso "$iso_label" \
  --argjson k "$K" --argjson fanout "$FANOUT" --arg note "$scope_note" '
  select(length > 0) | . as $tasks | length as $total
  | ([.[] | select(.resolved)] | length) as $resolved
  | ([.[] | select(.resolved_all_k)] | length) as $pass_k
  | ([.[].runs[] | select(.outcome == "invalid")] | length) as $invalid
  | ([.[].finals[]] | group_by(.) | map({key:.[0], value:length}) | from_entries) as $finals
  | {swe_version:"1.0", mode:$mode, fix_hook:$hook, isolation:$iso,
      total:$total, resolved:$resolved, resolved_rate:($resolved / $total), pass_k:($pass_k / $total), k:$k,
      fanout:$fanout, finals_summary:$finals, valid:($invalid == 0), invalid_runs:$invalid,
      model_tokens:(if $mode=="smoke" then 0 else null end), scope_note:$note, tasks:$tasks}
' "$results_file" > "$scorecard"

if [[ "$OUT" == "json" ]]; then
  cat "$scorecard"
else
  echo ""
  printf '%seval swe scorecard%s\n' "${BOLD:-}" "${RESET:-}"
  printf '  mode=%s  isolation=%s  k=%s\n' "$MODE" "$iso_label" "$K"
  jq -r 'def short: . * 100 | floor / 100;
    "  resolved \(.resolved)/\(.total)   resolved_rate=\(.resolved_rate | short)   pass^\(.k)=\(.pass_k | short)",
    "  invalid repeats: \(.invalid_runs)"' "$scorecard"
  printf '  %s⚠ %s%s\n' "${YELLOW:-}" "$scope_note" "${RESET:-}"
fi

# ── CI gate ────────────────────────────────────────────────────────────────
jq -e '.valid' "$scorecard" >/dev/null || exit 2
if [[ -n "$MIN" ]]; then
  pct="$(jq '(.resolved_rate * 100) | floor' "$scorecard")"
  if (( pct < MIN )); then
    [[ "$OUT" != "json" ]] && warn "resolved_rate ${pct}% < --min ${MIN}%"
    exit 1
  fi
fi
exit 0
