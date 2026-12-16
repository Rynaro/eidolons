#!/usr/bin/env bash
# eidolons canary — Layer 3 methodology integrity (behavioral smoke)
# ═══════════════════════════════════════════════════════════════════════════════════
#
# Prints an Eidolon's canary mission prompt, or validates a saved LLM response
# against the mission's structured criteria.  Human-in-the-loop: the CLI never
# invokes an LLM itself; it bridges prompt-print → manual-run → validate-from-file.
#
# Modes:
#   eidolons canary <name>                     → prompt mode  (print prompt + criteria)
#   eidolons canary <name> --validate <file>   → validate mode
#   eidolons canary --list                     → list mode    (cache scan)
#   eidolons canary --memory                   → memory mode  (crystalium liveness probe)
#
# Bash 3.2 compatible: no associative arrays, no mapfile/readarray,
# no ${var,,}, no &>>, no process-substitution with exit-code dependence.

set -euo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Capture whether the CALLER explicitly set ECM_MEMORY_TIMEOUT_S before
# lib_context.sh forces its own 1.5s hook-path default (":=" below never
# fires once a value is set) — bash 3.2: "${VAR+x}" set-check, not "-v".
if [ -z "${ECM_MEMORY_TIMEOUT_S+x}" ]; then
  _CANARY_TIMEOUT_CALLER_SET=false
else
  _CANARY_TIMEOUT_CALLER_SET=true
fi

# shellcheck disable=SC1091
. "$SELF_DIR/lib.sh"
# shellcheck disable=SC1091
. "$SELF_DIR/lib_memory_probe.sh"
# shellcheck disable=SC1091
. "$SELF_DIR/lib_context.sh"

# ─── Usage ────────────────────────────────────────────────────────────────────
usage() {
  cat <<'EOF'
eidolons canary — Layer 3 integrity: print canary prompt or validate LLM output
against an Eidolon's per-version canary mission.

Usage:
  eidolons canary <name>                       Print canary prompt + criteria
  eidolons canary <name> --validate <file>     Validate saved LLM output
  eidolons canary --list                       List Eidolons with/without missions
  eidolons canary --memory                     Crystalium memory liveness probe
  eidolons canary --context-handoff            ECM P1 session-handoff round-trip probe
  eidolons canary --host <h>                   Harness lock⇄reality PASS/FAIL/SKIP for host h
  eidolons canary --all-hosts                  Same, iterated over all known hosts

Options:
  --validate <file>    Validate LLM response from file against mission criteria
  --list               Scan cache; report mission availability per Eidolon
  --mission <id>       Select non-default mission by ID
  --memory             Crystalium memory round-trip probe: commit -> recall ->
                        forget (SKIP when crystalium is not gated in .mcp.json
                        + eidolons.mcp.lock; liveness-only fallback when the
                        installed crystalium predates 1.7's `commit` verb)
  --context-handoff    ECM P1 (AC-4/AC-9): compose a session_handoff brief via
                        'eidolons context handoff', crystalium_ingest it, then
                        recall it back via 'eidolons memory preflight' — once
                        plain, once flagged contains_tool_origin=true (the D5
                        quarantine-vs-recall regression). SKIP when crystalium
                        is not gated in.
  --host <h>           Harness canary for one host (claude-code, codex, copilot,
                        cursor, opencode) — see 'What --host/--all-hosts check' below
  --all-hosts          Harness canary for every known host
  --json               Emit machine-readable JSON on stdout
  -h, --help           Show this help

Exit codes:
  0   Prompt printed / validation PASS (or INCONCLUSIVE only) / list printed /
      --memory SKIP or PASS or INCONCLUSIVE / --context-handoff SKIP or PASS /
      --host,--all-hosts all PASS or SKIP
  1   Validation had ≥1 FAIL criterion / --memory FAIL / --context-handoff FAIL /
      --host,--all-hosts any FAIL
  2   Misuse: unknown name, missing file, unknown flag, unknown host

What it does:
  1. 'eidolons canary <name>' reads <cache>/evals/canary-missions.md and prints
     the mission prompt + expected output shape + validation criteria.
  2. User runs the prompt in their LLM environment of choice and saves the response.
  3. 'eidolons canary <name> --validate <file>' checks the saved output against
     the structured criteria (MUST/SHOULD × 4 verbs).
  4. '--list' scans the per-version cache for every lock member and reports
     which have canary missions authored.
  5. '--memory' probes the live crystalium store via the same docker transform
     as 'eidolons memory preflight' / doctor D13. When the installed
     crystalium is >= 1.7 (has the one-shot `commit` CLI verb, checked via a
     `commit --help` capability probe first), this is a TRUE write->recall
     round trip: commit a uniquely-tokened canary record, recall it back by
     that token, then best-effort forget it. When the capability probe fails
     (crystalium < 1.7, no `commit` verb), this degrades to the ORIGINAL
     RECALL-ONLY liveness check (crystalium reachable + probe recall
     non-empty) and says so explicitly. Either way, crystalium's own
     `canary` CLI subcommand (a 10-mission A/B eval against a fresh EPHEMERAL
     store, not the live project store) is deliberately not surfaced here.

What --host/--all-hosts check:
  Compares the EFFECTIVE harness state on disk against eidolons.lock's
  harness.{hosts_wired,strict,strict_modes,shim_paths} claim, mirroring the
  probes doctor's D12 (deep_check_harness_consistency in cli/src/lib.sh)
  derives — shims present+executable, host settings/hooks file present+valid
  (+wired entries for claude-code/codex), strict recorded backed by a
  PreToolUse shim (+ opencode's advisory strict_modes). Unlike D12 (which
  aggregates every host into one pass/fail count), this emits one PASS/FAIL/
  SKIP verdict per host:
    PASS — lock claims host is wired AND every probe for it is backed by reality.
    FAIL — lock claims host is wired but reality does not back the claim.
    SKIP — lock does not claim host is wired (or no harness: key at all).

Validation DSL verbs:
  MUST|SHOULD contain heading: <pattern>
  MUST|SHOULD contain phrase: <regex>
  MUST|SHOULD mention paths: <path1>, <path2>, ...
  MUST|SHOULD have token count between X and Y

MUST criteria: FAIL on mismatch → exit 1
SHOULD criteria: downgraded to INCONCLUSIVE on mismatch (never FAIL)
Unrecognized criteria: INCONCLUSIVE ("unrecognized criterion")
EOF
}

# ─── Argument parsing ─────────────────────────────────────────────────────────
NAME=""
VALIDATE_FILE=""
LIST_MODE=false
MEMORY_MODE=false
CONTEXT_HANDOFF_MODE=false
HOST_NAME=""
ALL_HOSTS_MODE=false
MISSION_ID=""
JSON=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --list)
      LIST_MODE=true
      shift
      ;;
    --memory)
      MEMORY_MODE=true
      shift
      ;;
    --context-handoff)
      CONTEXT_HANDOFF_MODE=true
      shift
      ;;
    --host)
      [[ $# -gt 1 ]] || { printf 'canary: --host requires a host argument\n' >&2; exit 2; }
      HOST_NAME="$2"
      shift 2
      ;;
    --all-hosts)
      ALL_HOSTS_MODE=true
      shift
      ;;
    --validate)
      [[ $# -gt 1 ]] || { printf 'canary: --validate requires a file argument\n' >&2; exit 2; }
      VALIDATE_FILE="$2"
      shift 2
      ;;
    --mission)
      [[ $# -gt 1 ]] || { printf 'canary: --mission requires an ID argument\n' >&2; exit 2; }
      MISSION_ID="$2"
      shift 2
      ;;
    --json)
      JSON=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      printf 'canary: unknown flag: %s\n' "$1" >&2
      exit 2
      ;;
    *)
      if [[ -z "$NAME" ]]; then
        NAME="$1"
      fi
      shift
      ;;
  esac
done

if [[ -n "$HOST_NAME" ]]; then
  HOST_NAME="$(canonical_host "$HOST_NAME")"
fi

# ─── canary-missions.md parser helpers ────────────────────────────────────────

# first_mission_id FILE → echo the ID of the first "## Mission: <id>" heading.
# Uses awk to avoid grep exit-code propagation under set -euo pipefail.
# Returns empty string when no matching heading found (non-conforming format).
first_mission_id() {
  local file="$1"
  awk '/^## Mission:/{sub(/^## Mission:[[:space:]]*/,""); gsub(/[[:space:]]/, ""); print; exit}' "$file" 2>/dev/null || true
}

# list_mission_ids FILE → echo each mission ID on its own line.
# Uses awk to avoid grep exit-code propagation under set -euo pipefail.
list_mission_ids() {
  local file="$1"
  awk '/^## Mission:/{sub(/^## Mission:[[:space:]]*/,""); print}' "$file" 2>/dev/null || true
}

# extract_mission FILE MISSION_ID → echo the block from "## Mission: ID" to next
# "## " heading or EOF.  Outputs the header line too.
extract_mission() {
  local file="$1" target="$2"
  awk -v target="## Mission: $target" '
    /^## / {
      if (in_block) { exit }
      if ($0 == target) { in_block=1 }
    }
    in_block { print }
  ' "$file"
}

# extract_subsection BLOCK_FILE SUBSECTION_NAME → echo lines between
# "### <name>" and next "### " or EOF.  Trims leading/trailing blank lines.
# Uses awk exclusively for trimming (BSD sed compat — no multi-command labels).

extract_subsection_from_file() {
  local file="$1" section="$2"
  # Extract section body, then trim leading/trailing blank lines via awk.
  awk -v target="### $section" '
    /^### / {
      if (in_section) { exit }
      if ($0 == target) { in_section=1; next }
    }
    in_section { lines[n++]=$0 }
    END {
      # Find first non-blank line
      start=0
      while (start < n && lines[start] ~ /^[[:space:]]*$/) start++
      # Find last non-blank line
      end=n-1
      while (end >= start && lines[end] ~ /^[[:space:]]*$/) end--
      for (i=start; i<=end; i++) print lines[i]
    }
  ' "$file"
}

# extract_subsection_from_block_str: given a mission block already extracted to
# a tmpfile, extract a named subsection.
extract_subsection_block() {
  local tmpfile="$1" section="$2"
  extract_subsection_from_file "$tmpfile" "$section"
}

# ─── Criterion evaluator ──────────────────────────────────────────────────────

# evaluate_criterion VERB ARG OUTPUT_FILE → echos PASS or FAIL
# VERB: "contain heading" | "contain phrase" | "mention paths" | "have token count"
evaluate_criterion() {
  local verb="$1" arg="$2" output_file="$3"
  case "$verb" in
    "contain heading")
      # grep -Fxq against lines stripped of leading whitespace
      if sed 's/^[[:space:]]*//' "$output_file" | grep -Fxq -- "$arg" 2>/dev/null; then
        echo "PASS"
      else
        echo "FAIL"
      fi
      ;;
    "contain phrase")
      # `--` guard: mission phrases legitimately start with dashes (`--verify`)
      if grep -Eq -- "$arg" "$output_file" 2>/dev/null; then
        echo "PASS"
      else
        echo "FAIL"
      fi
      ;;
    "mention paths")
      # ALL comma-separated tokens must match
      local result="PASS"
      local token
      local IFS_orig="$IFS"
      IFS=','
      set -f
      # shellcheck disable=SC2086
      for token in $arg; do
        IFS="$IFS_orig"
        set +f
        token="$(printf '%s' "$token" | sed 's/^[[:space:]]*//' | sed 's/[[:space:]]*$//')"
        if [[ -n "$token" ]]; then
          if ! grep -Fq -- "$token" "$output_file" 2>/dev/null; then
            result="FAIL"
            break
          fi
        fi
        IFS=','
      done
      IFS="$IFS_orig"
      set +f
      echo "$result"
      ;;
    "have token count")
      # Argument: "between X and Y"
      local low high
      low="$(printf '%s' "$arg" | sed 's/between[[:space:]]*//' | awk '{print $1}')"
      high="$(printf '%s' "$arg" | awk '{print $NF}')"
      # word count × 4/3 ≈ token count
      local word_count
      word_count="$(wc -w < "$output_file" | tr -d '[:space:]')"
      local token_count
      # Use awk for arithmetic (bash 3.2 has no float; scale by 4/3 with integer math)
      token_count="$(awk -v w="$word_count" 'BEGIN{ print int(w * 4 / 3) }')"
      if [[ -n "$low" && -n "$high" ]] && \
         [ "$token_count" -ge "$low" ] 2>/dev/null && \
         [ "$token_count" -le "$high" ] 2>/dev/null; then
        echo "PASS"
      else
        echo "FAIL"
      fi
      ;;
    *)
      echo "UNKNOWN"
      ;;
  esac
}

# parse_criterion LINE → sets _crit_severity, _crit_verb, _crit_arg
# Returns 1 if line doesn't match any known pattern.
parse_criterion() {
  local line="$1"
  _crit_severity=""
  _crit_verb=""
  _crit_arg=""

  # Strip leading "- " and optional whitespace
  local body
  body="$(printf '%s' "$line" | sed 's/^-[[:space:]]*//')"

  # Extract severity
  case "$body" in
    MUST\ *)
      _crit_severity="MUST"
      body="${body#MUST }"
      ;;
    SHOULD\ *)
      _crit_severity="SHOULD"
      body="${body#SHOULD }"
      ;;
    *)
      return 1
      ;;
  esac

  # Extract verb + arg
  case "$body" in
    "contain heading: "*)
      _crit_verb="contain heading"
      _crit_arg="${body#contain heading: }"
      ;;
    "contain phrase: "*)
      _crit_verb="contain phrase"
      _crit_arg="${body#contain phrase: }"
      ;;
    "mention paths: "*)
      _crit_verb="mention paths"
      _crit_arg="${body#mention paths: }"
      ;;
    "have token count between "*)
      _crit_verb="have token count"
      _crit_arg="${body#have token count }"
      ;;
    *)
      return 1
      ;;
  esac

  # Mission files author args wrapped in markdown backticks for readability
  # (`## Scope`, `ramza-rightsize`) — the shipped SPECTRA/RAMZA missions all do.
  # Two authoring conventions are honoured here:
  #   1. `X` OR `Y` [OR `Z`]  →  ERE alternation (X|Y|Z)   (contain phrase only)
  #   2. a single surrounding backtick pair is stripped so the matcher sees the
  #      bare pattern. Not applied to token counts, which are never backticked.
  # bash 3.2: no ${var:0:-1}, no arrays needed.
  if [[ "$_crit_verb" == "contain phrase" && "$_crit_arg" == *'` OR `'* ]]; then
    local _alts="" _rest="$_crit_arg"
    while [[ "$_rest" == *" OR "* ]]; do
      _alts="${_alts}${_rest%% OR *}|"
      _rest="${_rest#* OR }"
    done
    _alts="${_alts}${_rest}"
    _alts="$(printf '%s' "$_alts" | tr -d '\140')"
    _crit_arg="(${_alts})"
  elif [[ "$_crit_verb" != "have token count" ]]; then
    case "$_crit_arg" in
      \`*\`)
        _crit_arg="${_crit_arg#\`}"
        _crit_arg="${_crit_arg%\`}"
        ;;
    esac
  fi

  return 0
}

# ─── Resolve name → lock version → cache path ─────────────────────────────────

resolve_member_cache() {
  local name="$1"
  local version
  name="$(installed_member_name "$name")"
  version="$(lock_member_version "$name")"

  if [[ -z "$version" ]]; then
    printf 'canary: %s is not in eidolons.lock. Run '"'"'eidolons add %s'"'"'.\n' "$name" "$name" >&2
    exit 2
  fi

  local cache_dir="$CACHE_DIR/$name@$version"
  # If cache is missing, try to fetch (prompt+validate modes only; list mode skips)
  if [[ ! -d "$cache_dir/.git" ]]; then
    warn "Cache for $name@$version not found. Run 'eidolons sync' to populate."
    printf 'canary: cache for %s@%s missing. Run '"'"'eidolons sync'"'"' first.\n' "$name" "$version" >&2
    exit 2
  fi

  echo "$cache_dir"
}

# ─── JSON emitters ────────────────────────────────────────────────────────────

_json_string() {
  # Minimal JSON string escaping via python3 (always available) or sed fallback.
  local s="$1"
  if command -v python3 >/dev/null 2>&1; then
    python3 -c "import json,sys; print(json.dumps(sys.argv[1]))" "$s"
  else
    # Fallback: escape backslash, double-quote, newline
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\n'/\\n}"
    printf '"%s"' "$s"
  fi
}

# ─── MODE: list ───────────────────────────────────────────────────────────────

run_list_mode() {
  # Gather member list: prefer lock, fall back to roster
  local members=""
  local using_lock=true
  if [[ -f "$PROJECT_LOCK" ]]; then
    members="$(yaml_to_json "$PROJECT_LOCK" | jq -r '(.members // []) | map(.name) | .[]')"
  else
    warn "No eidolons.lock found; listing roster members instead."
    members="$(roster_list_names)"
    using_lock=false
  fi

  if [[ -z "$members" ]]; then
    warn "No members found in lock or roster."
    exit 0
  fi

  local parsed_count=0
  local legacy_count=0
  local miss_count=0
  local list_lines=""

  while IFS= read -r name; do
    [[ -z "$name" ]] && continue

    local version=""
    if [[ "$using_lock" == "true" ]]; then
      version="$(lock_member_version "$name")"
    fi
    if [[ -z "$version" ]]; then
      # Fall back to roster latest
      version="$(roster_get "$name" 2>/dev/null | jq -r '.versions.latest // "unknown"' 2>/dev/null || echo "unknown")"
    fi

    local cache_dir="$CACHE_DIR/$name@$version"
    local missions_file="$cache_dir/evals/canary-missions.md"

    if [[ -f "$missions_file" ]]; then
      local ids
      ids="$(list_mission_ids "$missions_file" | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
      local count
      # Use awk for counting to avoid grep exit-code 1 on empty input under pipefail
      count="$(list_mission_ids "$missions_file" | awk 'NF{n++} END{print n+0}')"
      if [[ "$count" -gt 0 ]]; then
        list_lines="${list_lines}PARSED|${name}|${version}|${count}|${ids}"$'\n'
        parsed_count=$((parsed_count + 1))
      else
        list_lines="${list_lines}LEGACY|${name}|${version}|0|"$'\n'
        legacy_count=$((legacy_count + 1))
      fi
    else
      if [[ ! -d "$cache_dir/.git" ]]; then
        list_lines="${list_lines}NOCACHE|${name}|${version}|0|"$'\n'
      else
        list_lines="${list_lines}MISS|${name}|${version}|0|"$'\n'
      fi
      miss_count=$((miss_count + 1))
    fi
  done <<< "$members"

  if [[ "$JSON" == "true" ]]; then
    # Build JSON output
    local json_entries=""
    local first=true
    while IFS='|' read -r jstate jname jver jcount jids; do
      [[ -z "$jstate" ]] && continue
      local jstatus
      case "$jstate" in
        PARSED)  jstatus="parsed" ;;
        LEGACY)  jstatus="legacy" ;;
        *)       jstatus="missing" ;;
      esac
      local entry
      entry="$(printf '{"name":%s,"version":%s,"status":%s,"mission_count":%s,"mission_ids":%s}' \
        "$(_json_string "$jname")" \
        "$(_json_string "$jver")" \
        "$(_json_string "$jstatus")" \
        "$jcount" \
        "$(_json_string "$jids")")"
      if [[ "$first" == "true" ]]; then
        json_entries="$entry"
        first=false
      else
        json_entries="$json_entries,$entry"
      fi
    done <<< "$list_lines"
    printf '{"schema_version":"1.1","mode":"list","summary":{"parsed":%d,"legacy":%d,"missing":%d},"members":[%s]}\n' \
      "$parsed_count" "$legacy_count" "$miss_count" "$json_entries"
    return 0
  fi

  # Human output — reprint with real symbols
  printf 'Canary mission status:\n'
  while IFS= read -r name; do
    [[ -z "$name" ]] && continue
    local version=""
    if [[ "$using_lock" == "true" ]]; then
      version="$(lock_member_version "$name")"
    fi
    if [[ -z "$version" ]]; then
      version="$(roster_get "$name" 2>/dev/null | jq -r '.versions.latest // "unknown"' 2>/dev/null || echo "unknown")"
    fi
    local cache_dir="$CACHE_DIR/$name@$version"
    local missions_file="$cache_dir/evals/canary-missions.md"
    if [[ -f "$missions_file" ]]; then
      local ids
      ids="$(list_mission_ids "$missions_file" | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
      local count
      count="$(list_mission_ids "$missions_file" | awk 'NF{n++} END{print n+0}')"
      if [[ "$count" -gt 0 ]]; then
        # ✓ U+2713 = \xe2\x9c\x93
        printf '  \xe2\x9c\x93 %s@%s  (%d mission(s): %s)\n' "$name" "$version" "$count" "$ids"
      else
        # ⚠ U+26A0 = \xe2\x9a\xa0
        printf '  \xe2\x9a\xa0 %s@%s  (file present, 0 missions in v1.13.0 DSL format)\n' "$name" "$version"
      fi
    else
      if [[ ! -d "$cache_dir/.git" ]]; then
        # · U+00B7 = \xc2\xb7
        printf '  \xc2\xb7 %s@%s  (cache not populated; run '"'"'eidolons sync'"'"')\n' "$name" "$version"
      else
        # · U+00B7 = \xc2\xb7
        printf '  \xc2\xb7 %s@%s  (no canary missions authored)\n' "$name" "$version"
      fi
    fi
  done <<< "$members"

  printf '\n%d with parseable missions, %d with file-only (legacy format), %d with no file\n' \
    "$parsed_count" "$legacy_count" "$miss_count"
}

# ─── MODE: memory ─────────────────────────────────────────────────────────────
#
# Crystalium memory ROUND-TRIP probe, reusing the same gate + docker-args
# transform as 'eidolons memory preflight' and doctor D13
# (deep_check_memory_recallability), via lib_memory_probe.sh.
#
# crystalium 1.7 adds a one-shot `commit` CLI verb (previously the write path
# was MCP-only — server.py handlers, unreachable from a one-shot CLI
# invocation, so only a recall-only liveness check was buildable from bash).
# That constraint is now gone: this mode first runs a CAPABILITY PROBE
# (`commit --help`) to check whether the installed crystalium image is new
# enough to have the verb at all.
#
#   - capability probe exits 0 (>= 1.7)  -> TRUE round trip: commit a
#     uniquely-tokened canary record, recall it back by that token, then
#     best-effort forget it (cleanup failure never changes the verdict).
#   - capability probe exits non-zero (< 1.7, e.g. click's "No such command")
#     -> falls back to the ORIGINAL recall-only liveness check (crystalium
#     reachable + probe recall non-empty) and says so explicitly in the
#     PASS/INCONCLUSIVE reason text.
#
# Investigated crystalium's own `canary` CLI subcommand too (python -m
# crystalium canary): it dispatches to evals.ab_memory_onoff.run_all, which
# runs a 10-mission memory-on/off A/B ablation eval against a FRESH EPHEMERAL
# data_dir it creates per run — not the live, mounted project store this
# command is meant to check. Surfacing its result here would silently answer
# a different question than the one asked ("is THIS project's live memory
# reachable and read/write-capable?"), so it is deliberately not invoked
# either way.
#
# PASS/FAIL/SKIP/INCONCLUSIVE, consistent with the vocabulary used by the
# --validate mode's criteria evaluator:
#   crystalium not gated in        -> SKIP  (exit 0)
#   docker not on PATH             -> SKIP  (exit 0)
#   invocation cannot be built     -> FAIL  (exit 1)
#   commit-capable (>= 1.7):
#     commit fails / malformed     -> FAIL  (exit 1)
#     recall doesn't find token    -> FAIL  (exit 1)
#     recall finds token           -> PASS  (exit 0)
#   liveness fallback (< 1.7):
#     docker unreachable / timeout /
#     malformed output             -> FAIL  (exit 1)
#     probe recall returns 0 records -> INCONCLUSIVE (exit 0)
#     probe recall returns >0 records -> PASS (exit 0)
run_memory_mode() {
  local project_root; project_root="$(pwd)"

  printf '═══════════════════════════════════════════════════════════════\n'
  printf 'canary --memory — crystalium memory round-trip probe\n'
  printf '═══════════════════════════════════════════════════════════════\n'
  printf '\n'
  printf 'What this checks (crystalium >= 1.7, has the `commit` CLI verb):\n'
  printf '  - a true write -> recall round trip against the live, mounted project\n'
  printf '    store: commit a uniquely-tokened canary record via the crystalium\n'
  printf '    `commit` CLI verb, recall it back by that token, then best-effort\n'
  printf '    forget it. PASS iff the committed record is found on recall.\n'
  printf '\n'
  printf 'Fallback recall-only liveness probe (crystalium < 1.7, no `commit`\n'
  printf 'verb — checked via a `commit --help` capability probe first):\n'
  printf '  - crystalium CLI reachability via the docker transform + a probe\n'
  printf '    recall (--k 3) against the live, mounted project store. This is\n'
  printf '    the ONLY check this mode could run before crystalium 1.7 shipped\n'
  printf '    a commit verb, and it does NOT check a true write -> recall\n'
  printf '    round trip.\n'
  printf '\n'
  printf 'Deliberately not checked either way:\n'
  printf '  - crystalium'"'"'s own `canary` CLI subcommand, which runs a 10-mission\n'
  printf '    A/B eval against a fresh EPHEMERAL store (not the live project\n'
  printf '    store), so it is not surfaced here.\n'
  printf '\n'

  if ! memory_probe_gated_in "$project_root"; then
    printf 'SKIP — crystalium not gated in (.mcp.json + eidolons.mcp.lock)\n'
    exit 0
  fi

  if ! command -v docker >/dev/null 2>&1; then
    printf 'SKIP — docker not on PATH\n'
    exit 0
  fi

  # ── Capability probe: does this crystalium CLI have a `commit` verb? ───────
  local cap_script cap_exit=0
  cap_script="$(mktemp)"
  if ! memory_probe_build_docker_script "$project_root" "commit --help" "$cap_script"; then
    printf "FAIL — could not resolve a crystalium invocation ('serve' not found in .mcp.json crystalium args)\n"
    rm -f "$cap_script"
    exit 1
  fi
  with_timeout 10 bash "$cap_script" >/dev/null 2>&1 || cap_exit=$?
  rm -f "$cap_script"

  if [[ "$cap_exit" -ne 0 ]]; then
    _run_memory_mode_liveness_fallback "$project_root"
    return
  fi

  _run_memory_mode_roundtrip "$project_root"
}

# _run_memory_mode_liveness_fallback PROJECT_ROOT — the ORIGINAL recall-only
# liveness check (crystalium reachable + probe recall non-empty), run when
# the commit capability probe indicates the installed crystalium predates
# 1.7. Exits directly (never returns) to mirror run_memory_mode's contract.
_run_memory_mode_liveness_fallback() {
  local project_root="$1"
  local fallback_note=" — liveness only: crystalium CLI has no commit verb (< 1.7); round-trip unavailable"

  local slug q_query q_slug recall_args script
  slug="$(memory_probe_project_slug "$project_root")"
  q_query="$(memory_probe_quote "project")"
  q_slug="$(memory_probe_quote "$slug")"
  recall_args="recall --query $q_query --scope-project $q_slug --k 3 --format json"

  script="$(mktemp)"
  if ! memory_probe_build_docker_script "$project_root" "$recall_args" "$script"; then
    printf "FAIL — could not resolve a recall invocation ('serve' not found in .mcp.json crystalium args)\n"
    rm -f "$script"
    exit 1
  fi

  local out exit_code=0
  out="$(with_timeout 10 bash "$script" 2>/dev/null)" || exit_code=$?
  rm -f "$script"

  if [[ "$exit_code" -ne 0 ]]; then
    printf 'FAIL — crystalium unreachable for probe (exit %s)\n' "$exit_code"
    exit 1
  fi

  if ! printf '%s' "$out" | jq empty >/dev/null 2>&1; then
    printf 'FAIL — crystalium unreachable for probe (malformed output)\n'
    exit 1
  fi

  local count
  count="$(printf '%s' "$out" | jq -r '(.records // []) | length' 2>/dev/null || echo "0")"
  if [[ "$count" -eq 0 ]]; then
    printf 'INCONCLUSIVE — crystalium reachable; 0 records returned by probe recall (store may be empty/mis-scoped)%s\n' "$fallback_note"
    exit 0
  fi

  printf 'PASS — crystalium reachable; probe recall returned %s record(s)%s\n' "$count" "$fallback_note"
  exit 0
}

# _run_memory_mode_roundtrip PROJECT_ROOT — the TRUE write->recall->cleanup
# round trip, run when the commit capability probe indicates the installed
# crystalium is >= 1.7. Exits directly (never returns).
_run_memory_mode_roundtrip() {
  local project_root="$1"

  local slug q_slug
  slug="$(memory_probe_project_slug "$project_root")"
  q_slug="$(memory_probe_quote "$slug")"

  local epoch token q_token
  epoch="$(date +%s 2>/dev/null || echo "0")"
  token="eidolons-canary-${epoch}-$$"
  q_token="$(memory_probe_quote "$token")"

  # Deliberately long/sentence-shaped so it clears crystalium's mechanical
  # summary-quality gate (min length + content words).
  local summary q_summary
  summary="Eidolons nexus memory canary probe ${token}: mechanical round-trip verification record written by eidolons canary to confirm commit and recall work end to end."
  q_summary="$(memory_probe_quote "$summary")"

  # ── Commit ──────────────────────────────────────────────────────────────
  local commit_args commit_script commit_exit=0 commit_out
  commit_args="commit --summary $q_summary --scope-project $q_slug --source environment --author-agent eidolons-canary --format json"
  commit_script="$(mktemp)"
  if ! memory_probe_build_docker_script "$project_root" "$commit_args" "$commit_script"; then
    printf "FAIL — could not resolve a commit invocation ('serve' not found in .mcp.json crystalium args)\n"
    rm -f "$commit_script"
    exit 1
  fi

  commit_out="$(with_timeout 10 bash "$commit_script" 2>/dev/null)" || commit_exit=$?
  rm -f "$commit_script"

  if [[ "$commit_exit" -ne 0 ]]; then
    printf 'FAIL — commit-capable crystalium refused the canary write (exit %s)\n' "$commit_exit"
    exit 1
  fi

  local committed_id
  committed_id="$(printf '%s' "$commit_out" | jq -r '.id // empty' 2>/dev/null || true)"
  if [[ -z "$committed_id" ]]; then
    printf 'FAIL — commit-capable crystalium refused the canary write (malformed commit output, no id)\n'
    exit 1
  fi

  # ── Recall ──────────────────────────────────────────────────────────────
  local recall_args recall_script recall_exit=0 recall_out
  recall_args="recall --query $q_token --scope-project $q_slug --format json --k 5"
  recall_script="$(mktemp)"
  local found=false
  if memory_probe_build_docker_script "$project_root" "$recall_args" "$recall_script"; then
    recall_out="$(with_timeout 10 bash "$recall_script" 2>/dev/null)" || recall_exit=$?
    if [[ "$recall_exit" -eq 0 ]] && printf '%s' "$recall_out" | jq empty >/dev/null 2>&1; then
      if printf '%s' "$recall_out" \
        | jq -e --arg t "$token" '(.records // []) | any(.summary // "" | contains($t))' \
        >/dev/null 2>&1; then
        found=true
      fi
    fi
  fi
  rm -f "$recall_script"

  # ── Cleanup (best-effort; never changes the verdict) ────────────────────
  _memory_mode_cleanup "$project_root" "$committed_id"

  if [[ "$found" == "true" ]]; then
    printf 'PASS — memory round-trip verified (commit → recall → found)\n'
    exit 0
  fi

  printf 'FAIL — round-trip broken: canary record committed (id %s) but recall did not return it\n' "$committed_id"
  exit 1
}

# _memory_mode_cleanup PROJECT_ROOT ID — best-effort `forget` of the canary
# record written by _run_memory_mode_roundtrip. Never affects the mode's
# verdict; failures are WARNed to stderr only (per memory_probe_* convention,
# each call site owns its own messaging).
_memory_mode_cleanup() {
  local project_root="$1" id="$2"
  [[ -z "$id" ]] && return 0

  local q_id q_reason forget_args script exit_code=0
  q_id="$(memory_probe_quote "$id")"
  q_reason="$(memory_probe_quote "eidolons canary cleanup")"
  forget_args="forget $q_id --reason $q_reason --yes"

  script="$(mktemp)"
  if ! memory_probe_build_docker_script "$project_root" "$forget_args" "$script"; then
    warn "canary --memory cleanup: could not resolve a forget invocation for canary record $id — leaving it in the store"
    rm -f "$script"
    return 0
  fi

  with_timeout 10 bash "$script" >/dev/null 2>&1 || exit_code=$?
  rm -f "$script"

  if [[ "$exit_code" -ne 0 ]]; then
    warn "canary --memory cleanup: forget failed for canary record $id (exit $exit_code) — leaving it in the store"
  fi
  return 0
}

# ─── MODE: context-handoff (ECM P1, AC-4/AC-9) ────────────────────────────────
#
# Reuses the '--memory' round-trip machinery (capability-probe + docker-
# transform via lib_memory_probe.sh): write a session_handoff brief in
# "session N" via 'eidolons context handoff' (crystalium_ingest canonical
# persist path, context_handoff.sh), recall it back in "session N+1" via
# 'eidolons memory preflight' (the SAME reuse the SessionStart harness recipe
# uses, FINDING-015) — matched by a unique per-run token embedded in the
# brief's task-state.
#
# Runs the check TWICE: once plain (AC-4), once with --contains-tool-origin
# set (AC-9 — the D5 quarantine-vs-recall regression: a flagged brief MUST
# still surface on default recall; if quarantine excludes it, the round-trip
# breaks whenever a session touched tool output — nearly always). A failure
# here means the remedy is a SCOPED recall flag for session_handoff records,
# NOT a reversal to a commit-based persist path (D5 reversal-condition).
#
#   crystalium not gated in / docker absent -> SKIP (exit 0)
#   both round trips found                  -> PASS (exit 0)
#   either round trip not found             -> FAIL (exit 1)
run_context_handoff_mode() {
  local project_root; project_root="$(pwd)"

  # A cold `docker run` container boot alone can exceed the 1.5s hook-path
  # default (lib_context.sh, CC2 fail-open by design — NOT changed here);
  # bump to a canary-appropriate 60s for these two legs' ingest/recall
  # one-shots, but only when the caller hasn't explicitly set the env var.
  if [ "$_CANARY_TIMEOUT_CALLER_SET" = "false" ]; then
    ECM_MEMORY_TIMEOUT_S=60
    export ECM_MEMORY_TIMEOUT_S
  fi

  printf '═══════════════════════════════════════════════════════════════\n'
  printf 'canary --context-handoff — ECM P1 session-handoff round-trip probe\n'
  printf '═══════════════════════════════════════════════════════════════\n'
  printf '\n'
  printf 'What this checks:\n'
  printf '  - AC-4: a session_handoff brief composed + crystalium_ingest-ed in\n'
  printf '    "session N" is recalled via eidolons memory preflight in "session\n'
  printf '    N+1", matched by a unique per-run token.\n'
  printf '  - AC-9 (D5 regression): a brief flagged contains_tool_origin=true\n'
  printf '    MUST still surface on default recall (quarantine-vs-recall).\n'
  printf '\n'

  if ! memory_probe_gated_in "$project_root"; then
    printf 'SKIP — crystalium not gated in (.mcp.json + eidolons.mcp.lock)\n'
    exit 0
  fi
  if ! command -v docker >/dev/null 2>&1; then
    printf 'SKIP — docker not on PATH\n'
    exit 0
  fi

  local overall=true

  if _canary_context_handoff_round_trip "$project_root" false "AC-4 (plain round-trip)"; then
    printf 'PASS — AC-4 plain round-trip: brief recalled by token\n'
  else
    printf 'FAIL — AC-4 plain round-trip: brief NOT recalled by token\n'
    overall=false
  fi

  if _canary_context_handoff_round_trip "$project_root" true "AC-9 (contains_tool_origin regression)"; then
    printf 'PASS — AC-9 tool-origin brief recalled (quarantine did not exclude it)\n'
  else
    printf 'FAIL — AC-9 REGRESSION: contains_tool_origin=true brief NOT recalled —\n'
    printf '  quarantine is excluding session_handoff records from default recall.\n'
    printf '  Remedy: a scoped recall flag for session_handoff, NOT a switch to\n'
    printf '  a commit-based persist path (D5 reversal-condition).\n'
    overall=false
  fi

  if [[ "$overall" == "true" ]]; then
    printf '\nPASS — context-handoff round-trip verified (AC-4 + AC-9)\n'
    exit 0
  fi
  printf '\nFAIL — context-handoff round-trip broken (see above)\n'
  exit 1
}

# _canary_context_handoff_round_trip PROJECT_ROOT TOOL_ORIGIN(true|false) LABEL
# Composes a session_handoff brief (via context_handoff.sh, uniquely tokened),
# then recalls it via memory.sh preflight with a query built from the token.
# Returns 0 iff the token is found in the recalled digest.
_canary_context_handoff_round_trip() {
  local project_root="$1" tool_origin="$2" label="$3"
  local epoch token
  epoch="$(date +%s 2>/dev/null || echo 0)"
  token="ecmcanary${epoch}$$"

  printf '\n[%s] token=%s\n' "$label" "$token"

  local handoff_out handoff_exit=0
  if [[ "$tool_origin" == "true" ]]; then
    handoff_out="$(cd "$project_root" && bash "$SELF_DIR/context_handoff.sh" \
      --task-state "eidolons canary --context-handoff probe: ${token}" \
      --contains-tool-origin --json 2>/dev/null)" || handoff_exit=$?
  else
    handoff_out="$(cd "$project_root" && bash "$SELF_DIR/context_handoff.sh" \
      --task-state "eidolons canary --context-handoff probe: ${token}" \
      --json 2>/dev/null)" || handoff_exit=$?
  fi

  if [[ "$handoff_exit" -ne 0 ]] || [[ -z "$handoff_out" ]]; then
    warn "canary --context-handoff [$label]: 'context handoff' produced no output (exit $handoff_exit)"
    return 1
  fi

  local ingest_ok
  ingest_ok="$(printf '%s' "$handoff_out" | jq -r '.ingest_ok // false' 2>/dev/null || echo false)"
  if [[ "$ingest_ok" != "true" ]]; then
    warn "canary --context-handoff [$label]: crystalium_ingest did not succeed — cannot verify recall"
    return 1
  fi

  # "session N+1": recall via the SAME memory.sh preflight path the
  # SessionStart harness recipe uses (FINDING-015), queried by the token.
  local digest
  digest="$(cd "$project_root" && bash "$SELF_DIR/memory.sh" preflight \
    --query "session_handoff ${token}" --no-cache 2>/dev/null || true)"

  if [[ "$digest" == *"$token"* ]]; then
    return 0
  fi
  return 1
}

# ─── MODE: host / all-hosts ───────────────────────────────────────────────────
#
# Compares the EFFECTIVE on-disk harness state against eidolons.lock's
# harness.{hosts_wired,strict,strict_modes,shim_paths} claim, mirroring the
# probes doctor's D12 (deep_check_harness_consistency, cli/src/lib.sh) derives
# — shims present+executable, host settings/hooks file present+valid (+wired
# entries for claude-code), strict recorded backed by a PreToolUse shim (+
# opencode's advisory-only strict_modes rule; cursor strict is unsound/out of
# scope, mirroring D12's err there). Unlike D12 (one aggregate pass/fail
# count across every host), this emits ONE PASS/FAIL/SKIP verdict per host:
#   SKIP — lock does not claim the host is wired (or no harness: key at all).
#   FAIL — lock claims the host is wired but reality does not back the claim.
#   PASS — lock claims the host is wired and every probe for it is backed.

_CANARY_KNOWN_HOSTS="claude-code codex copilot cursor opencode"

_canary_known_host() {
  local h="$1" k
  for k in $_CANARY_KNOWN_HOSTS; do
    [[ "$h" == "$k" ]] && return 0
  done
  return 1
}

# _canary_host_probe HOST LOCK_JSON → sets _HOST_VERDICT (PASS|FAIL|SKIP) and
# _HOST_REASONS (semicolon-joined) as PLAIN GLOBALS. Call as a bare statement
# — NEVER via $(...) — command substitution runs the function body in a
# subshell, and its variable assignments would never reach the caller.
_canary_host_probe() {
  local host="$1" lock_json="$2"
  _HOST_VERDICT=""
  _HOST_REASONS=""

  local schema
  schema="$(printf '%s' "$lock_json" | jq -r '.harness.schema_version // "absent"' 2>/dev/null || echo "absent")"
  if [[ "$schema" == "absent" ]]; then
    _HOST_REASONS="harness not installed (no harness: key in eidolons.lock)"
    _HOST_VERDICT="SKIP"
    return 0
  fi

  local hosts_wired
  hosts_wired="$(printf '%s' "$lock_json" | jq -r '(.harness.hosts_wired // []) | join(",")' 2>/dev/null || echo "")"
  if ! printf '%s' ",$hosts_wired," | grep -q ",$host,"; then
    _HOST_REASONS="lock does not claim $host is wired (not in harness.hosts_wired)"
    _HOST_VERDICT="SKIP"
    return 0
  fi

  local strict_wired is_strict
  strict_wired="$(printf '%s' "$lock_json" | jq -r '(.harness.strict // []) | join(",")' 2>/dev/null || echo "")"
  is_strict=false
  printf '%s' ",$strict_wired," | grep -q ",$host," && is_strict=true

  local fail_count=0

  if [[ "$host" == "cursor" && "$is_strict" == true ]]; then
    _HOST_REASONS="${_HOST_REASONS}cursor in strict[] is unsound (out of P3 scope); "
    fail_count=$((fail_count + 1))
  fi

  # Shim checks: every shim_path in the lock whose basename is prefixed
  # "<host>-" must exist and be executable.
  local sp
  while IFS= read -r sp; do
    [[ -z "$sp" ]] && continue
    case "$(basename "$sp")" in
      "${host}-"*) : ;;
      *) continue ;;
    esac
    if [[ ! -f "$sp" ]]; then
      _HOST_REASONS="${_HOST_REASONS}shim missing: $sp; "
      fail_count=$((fail_count + 1))
    elif [[ ! -x "$sp" ]]; then
      _HOST_REASONS="${_HOST_REASONS}shim not executable: $sp; "
      fail_count=$((fail_count + 1))
    fi
  done < <(printf '%s' "$lock_json" | jq -r '(.harness.shim_paths // [])[]' 2>/dev/null)

  case "$host" in
    claude-code)
      if [[ ! -f .claude/settings.json ]]; then
        _HOST_REASONS="${_HOST_REASONS}.claude/settings.json missing; "
        fail_count=$((fail_count + 1))
      elif ! jq empty .claude/settings.json 2>/dev/null; then
        _HOST_REASONS="${_HOST_REASONS}.claude/settings.json is not valid JSON; "
        fail_count=$((fail_count + 1))
      else
        local ups_n
        ups_n="$(harness_ups_anchor_count .claude/settings.json)"
        if [[ "$ups_n" == "0" ]]; then
          _HOST_REASONS="${_HOST_REASONS}.claude/settings.json missing eidolons UserPromptSubmit entry; "
          fail_count=$((fail_count + 1))
        fi
      fi
      if [[ "$is_strict" == true ]] && [[ ! -x .eidolons/harness/hooks/claude-code-PreToolUse.sh ]]; then
        _HOST_REASONS="${_HOST_REASONS}strict recorded but claude-code-PreToolUse.sh missing/not-executable; "
        fail_count=$((fail_count + 1))
      fi
      ;;
    codex)
      if [[ ! -f .codex/hooks.json ]]; then
        _HOST_REASONS="${_HOST_REASONS}.codex/hooks.json missing; "
        fail_count=$((fail_count + 1))
      elif ! jq empty .codex/hooks.json 2>/dev/null; then
        _HOST_REASONS="${_HOST_REASONS}.codex/hooks.json is not valid JSON; "
        fail_count=$((fail_count + 1))
      fi
      if [[ "$is_strict" == true ]] && [[ ! -x .eidolons/harness/hooks/codex-PreToolUse.sh ]]; then
        _HOST_REASONS="${_HOST_REASONS}strict recorded but codex-PreToolUse.sh missing/not-executable; "
        fail_count=$((fail_count + 1))
      fi
      ;;
    copilot)
      if [[ ! -x .eidolons/harness/hooks/copilot-SessionStart.sh ]]; then
        _HOST_REASONS="${_HOST_REASONS}copilot-SessionStart.sh missing/not-executable; "
        fail_count=$((fail_count + 1))
      fi
      ;;
    opencode)
      if [[ "$is_strict" == true ]]; then
        local oc_mode
        oc_mode="$(printf '%s' "$lock_json" | jq -r '.harness.strict_modes.opencode // "absent"' 2>/dev/null || echo "absent")"
        if [[ "$oc_mode" != "advisory" ]]; then
          _HOST_REASONS="${_HOST_REASONS}strict_modes.opencode != advisory (got: $oc_mode); "
          fail_count=$((fail_count + 1))
        fi
        if [[ ! -f .opencode/plugins/eidolons.js ]]; then
          _HOST_REASONS="${_HOST_REASONS}strict recorded but .opencode/plugins/eidolons.js missing; "
          fail_count=$((fail_count + 1))
        fi
      fi
      ;;
    cursor)
      : # base tier has no dedicated on-disk surface (no shims, no settings
        # file) — hosts_wired membership + the strict[] check above are all
        # D12 checks for cursor.
      ;;
  esac

  if [[ "$fail_count" -eq 0 ]]; then
    _HOST_VERDICT="PASS"
  else
    _HOST_VERDICT="FAIL"
  fi
  return 0
}

_canary_load_lock_json() {
  if [[ -f "$PROJECT_LOCK" ]]; then
    yaml_to_json "$PROJECT_LOCK" 2>/dev/null || echo '{}'
  else
    echo '{}'
  fi
}

run_host_mode() {
  local host="$1"
  if ! _canary_known_host "$host"; then
    printf 'canary: unknown host: %s (want one of: %s)\n' "$host" "$_CANARY_KNOWN_HOSTS" >&2
    exit 2
  fi

  local lock_json
  lock_json="$(_canary_load_lock_json)"
  _canary_host_probe "$host" "$lock_json"
  local verdict="$_HOST_VERDICT" reasons="$_HOST_REASONS"

  if [[ "$JSON" == "true" ]]; then
    printf '{"schema_version":"1.0","mode":"host","results":[{"host":%s,"verdict":%s,"reason":%s}]}\n' \
      "$(_json_string "$host")" "$(_json_string "$verdict")" "$(_json_string "$reasons")"
  else
    printf 'eidolons canary --host %s\n' "$host"
    printf '  %s — %s\n' "$verdict" "${reasons:-lock claim backed by on-disk reality}"
  fi

  [[ "$verdict" == "FAIL" ]] && exit 1
  exit 0
}

run_all_hosts_mode() {
  local lock_json any_fail=false
  lock_json="$(_canary_load_lock_json)"

  [[ "$JSON" == "true" ]] || printf 'eidolons canary --all-hosts\n'

  local json_entries="" first=true
  local h verdict reasons
  for h in $_CANARY_KNOWN_HOSTS; do
    _canary_host_probe "$h" "$lock_json"
    verdict="$_HOST_VERDICT"
    reasons="$_HOST_REASONS"
    [[ "$verdict" == "FAIL" ]] && any_fail=true
    if [[ "$JSON" == "true" ]]; then
      local entry
      entry="$(printf '{"host":%s,"verdict":%s,"reason":%s}' \
        "$(_json_string "$h")" "$(_json_string "$verdict")" "$(_json_string "$reasons")")"
      if [[ "$first" == "true" ]]; then json_entries="$entry"; first=false; else json_entries="$json_entries,$entry"; fi
    else
      printf '  %-12s %s — %s\n' "$h" "$verdict" "${reasons:-lock claim backed by on-disk reality}"
    fi
  done

  if [[ "$JSON" == "true" ]]; then
    printf '{"schema_version":"1.0","mode":"all-hosts","results":[%s]}\n' "$json_entries"
  fi

  [[ "$any_fail" == "true" ]] && exit 1
  exit 0
}

# ─── MODE: prompt ─────────────────────────────────────────────────────────────

run_prompt_mode() {
  local name="$1"
  # Verify name is in lock (require lock for prompt mode)
  if [[ ! -f "$PROJECT_LOCK" ]]; then
    printf 'canary: no eidolons.lock found. Run '"'"'eidolons add %s'"'"'.\n' "$name" >&2
    exit 2
  fi

  # Check name is in roster (for unknown name detection)
  if ! (roster_get "$name") >/dev/null 2>&1; then
    printf 'canary: %s is not a known Eidolon.\n' "$name" >&2
    exit 2
  fi

  local version
  name="$(installed_member_name "$name")"
  version="$(lock_member_version "$name")"
  if [[ -z "$version" ]]; then
    printf 'canary: %s is not in eidolons.lock. Run '"'"'eidolons add %s'"'"'.\n' "$name" "$name" >&2
    exit 2
  fi

  local cache_dir="$CACHE_DIR/$name@$version"
  if [[ ! -d "$cache_dir/.git" ]]; then
    printf 'canary: cache for %s@%s missing. Run '"'"'eidolons sync'"'"' first.\n' "$name" "$version" >&2
    exit 2
  fi

  local missions_file="$cache_dir/evals/canary-missions.md"
  if [[ ! -f "$missions_file" ]]; then
    warn "Canary missions not available for $name@$version"
    warn "  This Eidolon has not authored evals/canary-missions.md yet."
    exit 0
  fi

  # Resolve mission ID
  local mission_id="$MISSION_ID"
  if [[ -z "$mission_id" ]]; then
    mission_id="$(first_mission_id "$missions_file")"
  fi

  if [[ -z "$mission_id" ]]; then
    warn "No missions found in $missions_file."
    exit 0
  fi

  # Extract the mission block to a tmpfile
  local mission_tmp
  mission_tmp="$(mktemp /tmp/canary-mission-XXXXXX)"
  extract_mission "$missions_file" "$mission_id" > "$mission_tmp"

  if [[ ! -s "$mission_tmp" ]]; then
    local avail_ids
    avail_ids="$(list_mission_ids "$missions_file" | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
    rm -f "$mission_tmp"
    printf 'canary: Mission '"'"'%s'"'"' not found in %s. Available: %s\n' \
      "$mission_id" "$missions_file" "$avail_ids" >&2
    exit 2
  fi

  # Extract subsections
  local prompt_body shape_body crit_body
  prompt_body="$(extract_subsection_block "$mission_tmp" "Prompt")"
  shape_body="$(extract_subsection_block "$mission_tmp" "Expected output shape")"
  crit_body="$(extract_subsection_block "$mission_tmp" "Validation criteria")"

  rm -f "$mission_tmp"

  if [[ "$JSON" == "true" ]]; then
    printf '{"schema_version":"1.0","mode":"prompt","eidolon":%s,"version":%s,"mission_id":%s,"prompt":%s,"expected_output_shape":%s,"validation_criteria":%s}\n' \
      "$(_json_string "$name")" \
      "$(_json_string "$version")" \
      "$(_json_string "$mission_id")" \
      "$(_json_string "$prompt_body")" \
      "$(_json_string "$shape_body")" \
      "$(_json_string "$crit_body")"
    return 0
  fi

  printf '═══════════════════════════════════════════════════════════════\n'
  printf 'Eidolon: %s@%s — Mission: %s\n' "$name" "$version" "$mission_id"
  printf '═══════════════════════════════════════════════════════════════\n'
  printf '\n'
  printf '─── Prompt ─────────────────────────────────────────────────────\n'
  printf '%s\n' "$prompt_body"
  printf '\n'
  printf '─── Expected output shape ──────────────────────────────────────\n'
  printf '%s\n' "$shape_body"
  printf '\n'
  printf '─── Validation criteria ────────────────────────────────────────\n'
  printf '%s\n' "$crit_body"
  printf '\n'
  printf '═══════════════════════════════════════════════════════════════\n'
  printf 'Copy the prompt above into your LLM, save the response, then run:\n'
  printf '  eidolons canary %s --validate <file>\n' "$name"
  printf '═══════════════════════════════════════════════════════════════\n'
}

# ─── MODE: validate ───────────────────────────────────────────────────────────

run_validate_mode() {
  local name="$1" validate_file="$2"

  # File must exist and be readable
  if [[ ! -f "$validate_file" ]]; then
    printf 'canary: validation file not found: %s\n' "$validate_file" >&2
    exit 2
  fi
  if [[ ! -r "$validate_file" ]]; then
    printf 'canary: validation file not readable: %s\n' "$validate_file" >&2
    exit 2
  fi

  # Verify name is in lock
  if [[ ! -f "$PROJECT_LOCK" ]]; then
    printf 'canary: no eidolons.lock found. Run '"'"'eidolons add %s'"'"'.\n' "$name" >&2
    exit 2
  fi

  if ! (roster_get "$name") >/dev/null 2>&1; then
    printf 'canary: %s is not a known Eidolon.\n' "$name" >&2
    exit 2
  fi

  local version
  name="$(installed_member_name "$name")"
  version="$(lock_member_version "$name")"
  if [[ -z "$version" ]]; then
    printf 'canary: %s is not in eidolons.lock. Run '"'"'eidolons add %s'"'"'.\n' "$name" "$name" >&2
    exit 2
  fi

  local cache_dir="$CACHE_DIR/$name@$version"
  if [[ ! -d "$cache_dir/.git" ]]; then
    printf 'canary: cache for %s@%s missing. Run '"'"'eidolons sync'"'"' first.\n' "$name" "$version" >&2
    exit 2
  fi

  local missions_file="$cache_dir/evals/canary-missions.md"
  if [[ ! -f "$missions_file" ]]; then
    warn "Canary missions not available for $name@$version"
    warn "  This Eidolon has not authored evals/canary-missions.md yet."
    exit 0
  fi

  local mission_id="$MISSION_ID"
  if [[ -z "$mission_id" ]]; then
    mission_id="$(first_mission_id "$missions_file")"
  fi

  if [[ -z "$mission_id" ]]; then
    warn "No missions found in $missions_file."
    exit 0
  fi

  local mission_tmp
  mission_tmp="$(mktemp /tmp/canary-mission-XXXXXX)"
  extract_mission "$missions_file" "$mission_id" > "$mission_tmp"

  if [[ ! -s "$mission_tmp" ]]; then
    local avail_ids
    avail_ids="$(list_mission_ids "$missions_file" | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
    rm -f "$mission_tmp"
    printf 'canary: Mission '"'"'%s'"'"' not found in %s. Available: %s\n' \
      "$mission_id" "$missions_file" "$avail_ids" >&2
    exit 2
  fi

  local crit_body
  crit_body="$(extract_subsection_block "$mission_tmp" "Validation criteria")"
  rm -f "$mission_tmp"

  # Check for empty validate file
  local output_size
  output_size="$(wc -c < "$validate_file" | tr -d '[:space:]')"
  if [[ "$output_size" -eq 0 ]]; then
    warn "Validation file is empty — reporting all criteria as INCONCLUSIVE"
    # Report all criteria as INCONCLUSIVE
    local inc_count=0
    local json_criteria=""
    local first=true
    if [[ -n "$crit_body" ]]; then
      while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        case "$line" in
          -\ MUST\ *|-\ SHOULD\ *)
            inc_count=$((inc_count + 1))
            printf '  [INCONCLUSIVE] %s (empty file)\n' "$line"
            if [[ "$JSON" == "true" ]]; then
              local entry
              entry="$(printf '{"criterion":%s,"severity":"MUST","result":"INCONCLUSIVE","reason":"empty file"}' \
                "$(_json_string "$line")")"
              if [[ "$first" == "true" ]]; then json_criteria="$entry"; first=false;
              else json_criteria="$json_criteria,$entry"; fi
            fi
            ;;
        esac
      done <<< "$crit_body"
    fi
    printf '\n0 pass, 0 fail, %d inconclusive\n' "$inc_count"
    if [[ "$JSON" == "true" ]]; then
      printf '{"schema_version":"1.0","mode":"validate","eidolon":%s,"version":%s,"mission_id":%s,"summary":{"pass":0,"fail":0,"inconclusive":%d},"criteria":[%s]}\n' \
        "$(_json_string "$name")" "$(_json_string "$version")" "$(_json_string "$mission_id")" \
        "$inc_count" "$json_criteria"
    fi
    exit 0
  fi

  # Run through criteria
  local pass_count=0 fail_count=0 inc_count=0
  local report_lines=""
  local json_criteria=""
  local json_first=true

  if [[ -n "$crit_body" ]]; then
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      # Only process lines that look like criteria
      case "$line" in
        -\ MUST\ *|-\ SHOULD\ *)
          : ;;
        *)
          continue
          ;;
      esac

      local _crit_severity="" _crit_verb="" _crit_arg=""
      local parsed=true
      parse_criterion "$line" || parsed=false

      local result reason
      if [[ "$parsed" == "false" || -z "$_crit_verb" ]]; then
        result="INCONCLUSIVE"
        reason="unrecognized criterion"
      else
        result="$(evaluate_criterion "$_crit_verb" "$_crit_arg" "$validate_file")"
        reason=""
        # Downgrade SHOULD FAIL → INCONCLUSIVE
        if [[ "$_crit_severity" == "SHOULD" && "$result" == "FAIL" ]]; then
          result="INCONCLUSIVE"
          reason="SHOULD criterion failed"
        fi
      fi

      local display_line
      if [[ -n "$reason" ]]; then
        display_line="$(printf '  [%s] %s (%s)' "$result" "$line" "$reason")"
      else
        display_line="$(printf '  [%s] %s' "$result" "$line")"
      fi
      report_lines="${report_lines}${display_line}"$'\n'

      case "$result" in
        PASS)        pass_count=$((pass_count + 1)) ;;
        FAIL)        fail_count=$((fail_count + 1)) ;;
        INCONCLUSIVE) inc_count=$((inc_count + 1)) ;;
      esac

      if [[ "$JSON" == "true" ]]; then
        local sev="${_crit_severity:-UNKNOWN}"
        local entry
        entry="$(printf '{"criterion":%s,"severity":%s,"result":%s,"reason":%s}' \
          "$(_json_string "$line")" \
          "$(_json_string "$sev")" \
          "$(_json_string "$result")" \
          "$(_json_string "$reason")")"
        if [[ "$json_first" == "true" ]]; then
          json_criteria="$entry"; json_first=false
        else
          json_criteria="$json_criteria,$entry"
        fi
      fi
    done <<< "$crit_body"
  fi

  if [[ "$JSON" == "true" ]]; then
    printf '{"schema_version":"1.0","mode":"validate","eidolon":%s,"version":%s,"mission_id":%s,"summary":{"pass":%d,"fail":%d,"inconclusive":%d},"criteria":[%s]}\n' \
      "$(_json_string "$name")" "$(_json_string "$version")" "$(_json_string "$mission_id")" \
      "$pass_count" "$fail_count" "$inc_count" "$json_criteria"
    if [[ "$fail_count" -gt 0 ]]; then exit 1; fi
    exit 0
  fi

  printf '%s' "$report_lines"
  printf '\n%d pass, %d fail, %d inconclusive\n' "$pass_count" "$fail_count" "$inc_count"

  if [[ "$fail_count" -gt 0 ]]; then exit 1; fi
  exit 0
}

# ─── Main dispatch ────────────────────────────────────────────────────────────

nexus_refresh

if [[ "$LIST_MODE" == "true" ]]; then
  run_list_mode
  exit 0
fi

if [[ "$MEMORY_MODE" == "true" ]]; then
  run_memory_mode
fi

if [[ "$CONTEXT_HANDOFF_MODE" == "true" ]]; then
  run_context_handoff_mode
fi

if [[ "$ALL_HOSTS_MODE" == "true" ]]; then
  run_all_hosts_mode
fi

if [[ -n "$HOST_NAME" ]]; then
  run_host_mode "$HOST_NAME"
fi

if [[ -z "$NAME" ]]; then
  usage >&2
  exit 2
fi

if [[ -n "$VALIDATE_FILE" ]]; then
  run_validate_mode "$NAME" "$VALIDATE_FILE"
else
  run_prompt_mode "$NAME"
fi
