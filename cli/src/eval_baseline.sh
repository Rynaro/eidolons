#!/usr/bin/env bash
# eidolons eval baseline — regression diff over the evals/results/ scorecard store
# ═══════════════════════════════════════════════════════════════════════════
# Reads scorecards written by `eidolons eval swe --matrix <arms.json>`
# (schemas/eval-scorecard.schema.json, evals/results/README.md) and diffs the
# two most recent for a given (suite, label) — or the latest vs an explicit
# --against file. jq-only, mechanical: no LLM judge, no re-execution.
#
#   eidolons eval baseline <suite> [--label <l>] [--against <file>] [--json]
#
# Exit codes:
#   0   no regression in resolution, repeat reliability or per-task results
#   5   regression detected
#   1   misuse (bad args, suite/label not found, <2 scorecards to diff)

set -euo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$SELF_DIR/lib.sh"

NEXUS_ROOT="$(cd "$(dirname "$ROSTER_FILE")/.." && pwd)"
RESULTS_DIR="${EIDOLONS_EVAL_RESULTS_DIR:-$NEXUS_ROOT/evals/results}"

usage() {
  cat <<EOF
eidolons eval baseline — diff the two most recent evals/results/ scorecards

Usage: eidolons eval baseline <suite> [OPTIONS]

<suite>  The suite identifier recorded in the scorecard, e.g. "swe-suite"
         or "kupo-keep-suite" (see evals/results/README.md).

Options:
  --label L      Arm label recorded in the scorecard.
                 If omitted and exactly one label exists in the store for
                 this suite, it is used automatically; if more than one
                 exists, --label is required.
  --against FILE Diff the latest scorecard for (suite,label) against this
                 explicit file instead of the second-most-recent stored one.
  --allow-legacy Compare two historical 1.0 cards using their recorded metadata.
                 They cannot establish suite or hook content identity.
  --json         Emit the diff as JSON (default: human text).
  -h, --help     Show this help.

Diffs resolved_rate and pass_k_rate deltas plus a per-task flip table
(newly_resolved / regressed) between the OLD (earlier) and NEW (later)
scorecard. Exits 5 on regression (resolved_rate or pass_k_rate dropped, or a task regressed) so it composes as a CI gate; 0 otherwise.
EOF
}

SUITE=""
LABEL=""
AGAINST=""
ALLOW_LEGACY=false
OUT="text"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --label)   LABEL="${2:-}"; shift 2 ;;
    --allow-legacy) ALLOW_LEGACY=true; shift ;;
    --against) AGAINST="${2:-}"; shift 2 ;;
    --json)    OUT="json"; shift ;;
    -h|--help) usage; exit 0 ;;
    -*)        die "Unknown option: $1 (see 'eidolons eval baseline --help')" ;;
    *)
      if [[ -z "$SUITE" ]]; then SUITE="$1"; else die "Unexpected extra argument: $1"; fi
      shift
      ;;
  esac
done

[[ -n "$SUITE" ]] || { usage >&2; die "eval baseline needs a <suite> argument (see 'eidolons eval baseline --help')"; }
[[ -d "$RESULTS_DIR" ]] || die "no scorecard store found at $RESULTS_DIR — run 'eidolons eval swe --matrix <arms.json>' first"

RESULTS_DIR="$(cd "$RESULTS_DIR" && pwd -P)"
# Include historical date-prefixed cards and runs completed by the matrix
# writer. Identify arms from the stored JSON, since suite names may contain
# the same hyphenated components as labels.
tmp="$(mktemp -d "${TMPDIR:-/tmp}/eidolons-baseline.XXXXXXXX")"
trap 'rm -rf "$tmp"' EXIT
: > "$tmp/index"
for f in "$RESULTS_DIR"/*.scorecard.json "$RESULTS_DIR"/runs/*/*.scorecard.json; do
  [[ -f "$f" ]] || continue
  [[ "${f%/*}" == "$RESULTS_DIR" || -f "${f%/*}/matrix.json" ]] || continue
  jq -c --arg f "$f" --arg s "$SUITE" '
    select(.suite==$s and (.arm.label|type=="string"))
    | {file:$f,label:.arm.label,time:.started_at,id:(.run_id//"")}' "$f" >>"$tmp/index" || die "invalid scorecard: $f"
done
if [[ -z "$LABEL" ]]; then
  n_labels="$(jq -s 'map(.label)|unique|length' "$tmp/index")"
  [[ "$n_labels" -gt 0 ]] || die "no scorecards found for suite '$SUITE'"
  [[ "$n_labels" -eq 1 ]] || die "multiple arm labels found for suite '$SUITE' — pass --label"
  LABEL="$(jq -sr '.[0].label' "$tmp/index")"
fi
jq -sc --arg l "$LABEL" 'map(select(.label==$l))|sort_by(.time,.id,.file)|reverse' "$tmp/index" > "$tmp/matches"
NEW_FILE="$(jq -r '.[0].file // empty' "$tmp/matches")"
if [[ -n "$AGAINST" ]]; then
  [[ -f "$AGAINST" && -n "$NEW_FILE" ]] || die "missing scorecard for --against comparison"
  OLD_FILE="$(cd "$(dirname "$AGAINST")" && pwd -P)/$(basename "$AGAINST")"
  # Artifacts taken directly from the run store require a completion marker.
  case "$OLD_FILE" in
    "$RESULTS_DIR"/runs/*/*.scorecard.json) [[ -f "${OLD_FILE%/*}/matrix.json" ]] || die "incomplete matrix run" ;;
  esac
else
  OLD_FILE="$(jq -r '.[1].file // empty' "$tmp/matches")"
  [[ -n "$OLD_FILE" ]] || die "need >= 2 scorecards for suite='$SUITE' label='$LABEL'"
fi
# For a stored 1.1 run, verify the exact scorecard the completion marker
# committed. Explicitly imported standalone cards undergo logical checks only.
_check_completion() {
  local path="$1" dir label id sum
  dir="${path%/*}"
  [[ "${dir%/*}" == "$RESULTS_DIR/runs" ]] || return 0
  [[ -f "$dir/matrix.json" ]] || die "incomplete matrix run"
  id="${dir##*/}"
  label="$(basename "$path" .scorecard.json)"
  sum="$(sha256_file "$path")"
  jq -e --arg id "$id" --arg l "$label" --arg hash "$sum" '
    .run_id==$id and any(.arms[]; .label==$l and .scorecard_sha256==$hash)' "$dir/matrix.json" >/dev/null &&
    jq -e --arg id "$id" --arg l "$label" '.run_id==$id and .arm.label==$l' "$path" >/dev/null ||
    die "scorecard does not match its completed matrix run"
}
_check_completion "$OLD_FILE"
_check_completion "$NEW_FILE"
[[ ! "$OLD_FILE" -ef "$NEW_FILE" ]] || die "same run cannot serve as its own baseline"
diff_doc="$(jq -ne --slurpfile old "$OLD_FILE" --slurpfile new "$NEW_FILE" \
  --argjson allow_legacy "$ALLOW_LEGACY" --arg suite "$SUITE" --arg label "$LABEL" --arg oldf "$OLD_FILE" --arg newf "$NEW_FILE" \
  -f "$SELF_DIR/eval_compare.jq")" || die "cannot compare these scorecards"
is_regression="$(jq -r '.regression' <<< "$diff_doc")"
if [[ "$OUT" == "json" ]]; then
  printf '%s\n' "$diff_doc"
else
  printf '%seidolons eval baseline%s  suite=%s  label=%s\n' "${BOLD:-}" "${RESET:-}" "$SUITE" "$LABEL"
  printf '  evidence: %s\n' "$(jq -r '.evidence' <<< "$diff_doc")"
  printf '  old: %s (%s)\n' "$(basename "$OLD_FILE")" "$(jq -r '.old_started_at' <<< "$diff_doc")"
  printf '  new: %s (%s)\n' "$(basename "$NEW_FILE")" "$(jq -r '.new_started_at' <<< "$diff_doc")"
  printf '  Δresolved_rate=%s  Δpass_k_rate=%s\n' \
    "$(printf '%s' "$diff_doc" | jq -r '.resolved_rate_delta')" \
    "$(printf '%s' "$diff_doc" | jq -r '.pass_k_rate_delta')"
  printf '  newly_resolved: %s\n' "$(printf '%s' "$diff_doc" | jq -r '.newly_resolved | join(", ")')"
  printf '  regressed:      %s\n' "$(printf '%s' "$diff_doc" | jq -r '.regressed | join(", ")')"
  if [[ "$is_regression" == true ]]; then
    warn "REGRESSION — exit 5"
  else
    ok "no regression"
  fi
fi

[[ "$is_regression" == true ]] && exit 5
exit 0
