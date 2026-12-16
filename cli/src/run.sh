#!/usr/bin/env bash
# eidolons run — mechanical routing kernel
# ═══════════════════════════════════════════════════════════════════════════
# Converts the cortex Dispatch Protocol (EIDOLONS.md Steps 1–5) from
# host-LLM-interpreted prose into a DETERMINISTIC, table-driven decision over
# roster/routing.yaml. No LLM, no eval (I-C2), bash 3.2 safe, stderr-disciplined.
#
# Same prompt + same routing data ⇒ same routing artifact (I-C6). The kernel
# mechanically enforces: refusal immutability (a refused intent never dispatches
# to the refuser), tau thresholds, chain selection, and TRANCE-never-default.
#
# Acceptance criteria: methodology/cortex/validation-gates.md V1–V14.

set -euo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$SELF_DIR/lib.sh"

ROUTING_FILE="$(dirname "$ROSTER_FILE")/routing.yaml"

usage() {
  cat <<EOF
eidolons run — deterministically route a prompt to the correct Eidolon(s)

Usage: eidolons run "<prompt>" [OPTIONS]

Mechanically applies the cortex Dispatch Protocol over roster/routing.yaml
(no LLM): classify → gate → refusal-check → tier → emit routing artifact.

Options:
  --json                 Emit the routing artifact as JSON
  --explain              Show the per-Eidolon score table (to stderr)
  --host <host>          Require discovery on this host (implied by --hook)
  --preview              Simulate the full roster without issuing a dispatch
  --surface-files N      Declare the surface size (large-surface complexity flag)
  --surface-modules N    Declare module count (large-surface complexity flag)
  --trance               Supply the explicit TRANCE token (stakes flag input)
  --prior-failure        Mark a prior failed implementation attempt this turn
  --verify <envelope>    Verify an incoming ECL hand-off envelope BEFORE routing
                         (mechanical SHA-256 gate; records the verdict on the
                         artifact). In block mode a failure refuses to route.
  --verify-block         Require --verify <envelope> and a passing verdict
  --hook <host> --post-tool-use
                         ECM P1 meter-refresh hook mode (harness-internal):
                         reads the PostToolUse event JSON on stdin, refreshes
                         .eidolons/.context/meter.json, and injects
                         additionalContext ONLY on a zone transition.
  -h, --help             Show this help

Tiers: 'standard' is always the default. 'trance' is emitted only when a
complexity flag AND a stakes flag both hold (never automatic).

Examples:
  eidolons run "map the auth flow"
  eidolons run "ATLAS, please patch this file"          # → refusal reroute
  eidolons run "design and implement the --json flag"   # → RAMZA → Vivi
  eidolons run "map the entire monorepo" --preview --surface-modules 9 --trance
EOF
}

PROMPT=""
OUT="text"
EXPLAIN=0
SURFACE_FILES=0
SURFACE_MODULES=0
TRANCE_TOKEN=false
PRIOR_FAILURE=false
VERIFY_ENVELOPE=""
VERIFY_REQUIRED=false
VERIFY_MODE="${EIDOLONS_ECL_VERIFY_MODE:-warn}"
HOOK_HOST=""
HOOK_SESSION_START=false
HOOK_STDIN=false
HOOK_POST_TOOL_USE=false
ROUTE_HOST=""
ROUTING_MODE=project

while [[ $# -gt 0 ]]; do
  case "$1" in
    --json)            OUT="json"; shift ;;
    --explain)         EXPLAIN=1; shift ;;
    --preview)         ROUTING_MODE=preview; shift ;;
    --host|--hook)
      if [[ -z "${2:-}" || "$2" == -* ]]; then
        die "$1 requires a host"
      fi
      if [[ "$1" == --host ]]; then ROUTE_HOST="$2"; else HOOK_HOST="$2"; fi
      shift 2 ;;
    --surface-files)   SURFACE_FILES="${2:-0}"; shift 2 ;;
    --surface-modules) SURFACE_MODULES="${2:-0}"; shift 2 ;;
    --trance)          TRANCE_TOKEN=true; shift ;;
    --prior-failure)   PRIOR_FAILURE=true; shift ;;
    --verify)
      if [[ -z "${2:-}" || "$2" == -* ]]; then
        warn "--verify requires an envelope path"
        exit 2
      fi
      VERIFY_ENVELOPE="$2"; shift 2 ;;
    --verify-block)    VERIFY_MODE="block"; VERIFY_REQUIRED=true; shift ;;
    --session-start)   HOOK_SESSION_START=true; shift ;;
    --stdin)           HOOK_STDIN=true; shift ;;
    --post-tool-use)   HOOK_POST_TOOL_USE=true; shift ;;
    -h|--help)         usage; exit 0 ;;
    --)                shift; PROMPT="${PROMPT}${PROMPT:+ }$*"; break ;;
    -*)                die "Unknown option: $1 (see 'eidolons run --help')" ;;
    *)                 PROMPT="${PROMPT}${PROMPT:+ }$1"; shift ;;
  esac
done

if [[ "$ROUTING_MODE" == preview && ( -n "$HOOK_HOST" || -n "$ROUTE_HOST" ) ]]; then
  die "--preview cannot be combined with --host or --hook"
fi
# grok / grok-build are the Grok Build names for the cursor host.
[[ -n "$HOOK_HOST" ]] && HOOK_HOST="$(canonical_host "$HOOK_HOST")"
[[ -n "$ROUTE_HOST" ]] && ROUTE_HOST="$(canonical_host "$ROUTE_HOST")"
if [[ -n "$HOOK_HOST" && -n "$ROUTE_HOST" && "$HOOK_HOST" != "$ROUTE_HOST" ]]; then
  die "--host must match --hook when both are supplied"
fi
ROUTE_HOST="${HOOK_HOST:-$ROUTE_HOST}"
case "$ROUTE_HOST" in
  ''|claude-code|codex|copilot|cursor|opencode) ;;
  *) die "Unknown routing host: $ROUTE_HOST" ;;
esac

if [[ "$VERIFY_REQUIRED" == true && -z "$VERIFY_ENVELOPE" ]]; then
  warn "--verify-block requires --verify <envelope>"
  exit 2
fi

if [[ -n "$VERIFY_ENVELOPE" && -n "$HOOK_HOST" &&
      ( "$HOOK_SESSION_START" == true || "$HOOK_POST_TOOL_USE" == true ) ]]; then
  warn "--verify requires a routing request, not a session or tool event"
  exit 2
fi

# ── ECL verification pre-step (roadmap #2) ────────────────────────────────────
# When --verify <envelope> is given, mechanically verify the incoming hand-off
# BEFORE routing. In block mode a tamper/integrity failure refuses to route at
# all (ECL §6.2.2 enforced at the orchestration layer); in warn mode the verdict
# is recorded on the artifact but routing proceeds.
VERIFY_VERDICT=""
if [[ -n "$VERIFY_ENVELOPE" ]]; then
  # `|| _vrc=$?` keeps `set -e` from exiting on a block-mode failure (exit 3)
  # before we can act on the verdict.
  _vrc=0
  _vjson="$(bash "$SELF_DIR/verify_envelope.sh" "$VERIFY_ENVELOPE" --mode "$VERIFY_MODE" --json 2>/dev/null)" || _vrc=$?
  VERIFY_VERDICT="$(printf '%s' "$_vjson" | jq -r '.verdict // "error"' 2>/dev/null || echo "error")"
  if [[ "$_vrc" -ne 0 || ( "$VERIFY_MODE" == block && "$VERIFY_VERDICT" != pass ) ]]; then
    # A requested block gate is fail-closed: malformed input, an unavailable
    # verifier, or an integrity rejection must never fall through to dispatch.
    # Preserve the verifier's integrity code (3); use 2 for malformed/error.
    if [[ "$_vrc" -eq 3 ]]; then
      warn "ecl verify blocked [$VERIFY_VERDICT]: refusing to route a hand-off that fails integrity ($VERIFY_ENVELOPE). Correct the upstream artifact or re-run in warn mode."
      exit 3
    fi
    warn "ecl verify failed [$VERIFY_VERDICT]: refusing to route because the requested verification gate did not complete ($VERIFY_ENVELOPE)."
    exit 2
  fi
fi

# Tool output can be larger than the OS argument/environment limit and
# can contain secrets. Only these telemetry fields cross the exec boundary.
_hook_telemetry() {
  jq -cse '
    select(length == 1) | .[0] | objects
    | {session_id: (.session_id | select(type == "string" and length <= 512) // null),
       transcript_path: (.transcript_path | select(type == "string" and length <= 4096) // null),
       context_window: {
         used_percentage: (.context_window.used_percentage | numbers // null),
         context_window_size: (.context_window.context_window_size | numbers // null)
       }}
  ' 2>/dev/null
}

# Resolve the nearest project without crossing a checkout boundary or adopting
# a parent's installation when this project has a lock but no manifest.
_route_project_directory() (
  while [[ ! -f "$PROJECT_MANIFEST" && ! -f "$PROJECT_LOCK" ]]; do
    [[ "$PWD" != / && ! -e .git ]] || return 1
    cd .. || return 1
  done
  pwd -P
)
if [[ "$ROUTING_MODE" == project ]] && _route_project="$(_route_project_directory)"; then
  cd "$_route_project"
fi

# ── Hook: session-start mode (no prompt required) ──────────────────────────
if [[ -n "$HOOK_HOST" && "$HOOK_SESSION_START" == "true" ]]; then
  export HOOK_HOST HOOK_MODE="session_start" HOOK_EVENT_NAME="SessionStart"
  export ARTIFACT_JSON="" PROMPT HOOK_STDIN_INPUT=""
  bash "$SELF_DIR/harness_hook.sh"
  exit 0
fi

# ── Hook: PostToolUse mode (ECM P1, T-F) — meter refresh; inject only on a
# zone transition (evidence C6). No prompt required; reads the tool-call
# event on stdin. Discard tool data before launching the adapter. ───────────
if [[ -n "$HOOK_HOST" && "$HOOK_POST_TOOL_USE" == "true" ]]; then
  _ptu_stdin="$(_hook_telemetry)" || exit 0
  export HOOK_HOST HOOK_MODE="post_tool_use" HOOK_EVENT_NAME="PostToolUse"
  export ARTIFACT_JSON="" PROMPT="" HOOK_STDIN_INPUT="$_ptu_stdin"
  bash "$SELF_DIR/harness_hook.sh"
  exit 0
fi

# ── Hook: stdin mode — read prompt from event JSON on stdin ───────────────
HOOK_STDIN_INPUT=""
if [[ -n "$HOOK_HOST" && "$HOOK_STDIN" == "true" ]]; then
  _event="$(cat 2>/dev/null || true)"
  if command -v jq >/dev/null 2>&1 && [[ -n "$_event" ]]; then
    HOOK_STDIN_INPUT="$(printf '%s' "$_event" | _hook_telemetry)" || exit 0
    _stdin_prompt="$(printf '%s' "$_event" | jq -r '.prompt // empty' 2>/dev/null || true)"
    unset _event
    if [[ -n "$_stdin_prompt" ]]; then
      PROMPT="$_stdin_prompt"
    fi
  fi
  # R21 / #16952 kernel backstop: skip routing when the extracted prompt is a
  # task-completion notification. Defense-in-depth — primary guard is the UPS shim;
  # this protects a directly-invoked kernel call. Conservative, fail-open heuristic.
  case "$PROMPT" in
    "Agent "*" completed"*) exit 0 ;;
    *"<task-notification>"*) exit 0 ;;
  esac
fi

if [[ -z "${PROMPT// }" ]]; then
  if [[ -n "$HOOK_HOST" ]]; then
    # Hook mode with no prompt — silently exit 0 (fail-open).
    exit 0
  fi
  die "No prompt given. Usage: eidolons run \"<prompt>\""
fi

[[ -f "$ROUTING_FILE" ]] || die "Routing data not found: $ROUTING_FILE"

ROUTING_JSON="$(yaml_to_json "$ROUTING_FILE")"
# Only explicit member addresses are normalized. "scribe" is the earlier
# CLI-only spelling and has never been an address in this router.
MEMBER_ALIASES="$(member_aliases_json | jq -c 'del(.scribe)')"

MANIFEST_JSON='{}'
if [[ -f "$PROJECT_MANIFEST" ]]; then
  MANIFEST_JSON="$(yaml_to_json "$PROJECT_MANIFEST" 2>/dev/null | jq -ce 'objects' 2>/dev/null)" || MANIFEST_JSON='{}'
fi
_HOST_TIER="$(jq -c '.host_tier | strings // null' <<< "$MANIFEST_JSON")"

# A registry entry describes a capability. A project can use it only after
# sync has locked the declared member and installed the package and adapter.
_installed_route_members() {
  local lock_json name host persona adapter key
  lock_json="$(yaml_to_json "$PROJECT_LOCK" 2>/dev/null)" || return 0
  while IFS=$'\t' read -r name host; do
    [[ "$name" =~ ^[a-z0-9][a-z0-9_-]*$ ]] || continue
    persona=".eidolons/$name/PERSONA.md"
    [[ -s "$persona" ]] || persona=".eidolons/$name/agent.md"
    [[ -s "$persona" && -s ".eidolons/$name/SPEC.md" ]] || continue
    key="^name:[[:space:]]+"
    case "$host" in
      claude-code) adapter=".claude/agents/$name.md" ;;
      codex)       adapter=".codex/agents/$name.toml"; key="^name[[:space:]]*=[[:space:]]*" ;;
      copilot)     adapter=".github/agents/$name.agent.md" ;;
      cursor)      adapter=".cursor/agents/$name.md" ;;
      opencode)    adapter=".opencode/agents/$name.md" ;;
      *) continue ;;
    esac
    [[ -f "$adapter" ]] && grep -Fq "$persona" "$adapter" \
      && grep -Eq "${key}[\"']?${name}[\"']?[[:space:]]*$" "$adapter" || continue
    printf '%s\t%s\n' "$host" "$name"
  done < <(jq -nr --argjson manifest "$MANIFEST_JSON" --argjson lock "$lock_json" \
    --arg host "$ROUTE_HOST" --argjson a "$MEMBER_ALIASES" '
      [($manifest.members // [])[] | .name | $a[.] // .] as $declared
      | ($manifest.hosts.wire // []) as $hosts
      | ($lock.members // []) | group_by($a[.name] // .name)[]
      | select(length == 1) | .[0] | .name as $name
      | select($declared | map(select(. == ($a[$name] // $name))) | length == 1)
      | select(.target == (".eidolons/" + $name) or .target == ("./.eidolons/" + $name))
      | (.hosts_wired // [])[] as $wired
      | select(($host == "" or $host == $wired) and ($hosts | index($wired) != null))
      | [$name, $wired] | @tsv' 2>/dev/null)
  return 0
}

INSTALLED_BY_HOST='{}'
if [[ "$ROUTING_MODE" == preview ]]; then
  ELIGIBLE_MEMBERS="$(jq -c '.eidolons | keys' <<< "$ROUTING_JSON")"
else
  if [[ -f "$PROJECT_MANIFEST" && -f "$PROJECT_LOCK" ]]; then
    INSTALLED_BY_HOST="$(_installed_route_members | jq -Rcn --argjson roster "$ROUTING_JSON" --argjson a "$MEMBER_ALIASES" '
      [inputs | split("\t") | .[1] |= ($a[.] // .) | select(.[1] as $name | $roster.eidolons | has($name))]
      | group_by(.[0])
      | map({key: .[0][0], value: (map(.[1]) | unique)})
      | from_entries')"
  fi
  ELIGIBLE_MEMBERS="$(jq -c '[.[][]] | unique' <<< "$INSTALLED_BY_HOST")"
fi

# Lowercase the prompt for deterministic, case-insensitive matching (bash 3.2:
# use tr, not ${var,,}).
PROMPT_LC="$(printf '%s' "$PROMPT" | tr '[:upper:]' '[:lower:]')"

CTX_JSON="$(jq -n \
  --argjson sf "${SURFACE_FILES:-0}" \
  --argjson sm "${SURFACE_MODULES:-0}" \
  --argjson tt "$TRANCE_TOKEN" \
  --argjson pf "$PRIOR_FAILURE" \
  --argjson ht "${_HOST_TIER}" \
  --argjson eligible "$ELIGIBLE_MEMBERS" --argjson installed "$INSTALLED_BY_HOST" \
  --arg mode "$ROUTING_MODE" --arg host "$ROUTE_HOST" \
  '{surface_files:$sf, surface_modules:$sm, trance_token:$tt, prior_failure:$pf,
    host_tier:$ht, eligible:$eligible, installed:$installed, mode:$mode, host:$host}')"

# ── The routing program (deterministic; mirrors EIDOLONS.md Steps 1–5) ─────────
read -r -d '' ROUTE_JQ <<'JQ' || true
# WORD-BOUNDARY match: "map" must NOT match "flowmap", "patch" not "dispatch".
# Trigger/refuse/signal phrases in routing.yaml must be plain words (no regex
# metacharacters); they are matched as \bphrase\b against the lowercased prompt.
def hasword($p; $t): ($p | test("\\b" + $t + "\\b"));
def eligible($name): ($ctx.eligible | index($name) != null);
def common_hosts($steps):
  [ $ctx.installed | to_entries[] | select(($steps - .value) == []) | .key ];
# Omit follow-on dispatch targets the current project cannot discover.
def escalation($name; $R):
  ($R.eidolons[$name].escalation // null)
  | if .reroute_to != null and ((eligible(.reroute_to) | not)
         or ($ctx.mode == "project" and common_hosts([$name, .reroute_to]) != common_hosts([$name])))
    then null else . end;
. as $R
| $R.thresholds as $T
| ($R.eidolons | to_entries) as $entries
# Step 1b — confidence signals (+ --prior-failure context).
#
# FORM PREDICATES (routing-recall-gap round 2). Two signals need to know
# something about the SHAPE of the prompt, not just which phrases occur in it.
# Presence-matching alone made both of them wrong in the same way: a phrase that
# is decisive at the head of a question ("which ", "is the") is meaningless
# inside a subordinate clause, so `fix the bug where the retry count is the
# wrong type` was penalised as if it were a question and fell below tau. Two
# independent checkers measured that regression at 18/18 and 12/12 imperative
# work requests turned into `clarify`, with the routing suite green throughout.
#
#   is_question  — interrogative FORM: the prompt ends in '?', or its FIRST word
#                  is an interrogative opener. Head position is what makes a
#                  question a question; a mid-sentence "is the" is not.
#   has_path     — a path/file token is present (contains '/' with a letter, or
#                  a dotted filename). Used to implement the scope rescue the
#                  Step-2 predicate's S5 already has, which Step 1 previously
#                  lacked — see roster/routing.yaml `unbounded_scope_qualified`.
#
# A signal opts in with `requires_question_form: true` / `skip_if_path: true`.
# Absent keys ⇒ unchanged behaviour, so every other signal is untouched.
| (($prompt | ascii_downcase | gsub("^\\s+|\\s+$";"")) ) as $p_trim
# FIRST SENTENCE only — a trailing confirmation tag must not turn the imperative
# before it into a question ("implement the retry logic. is that ok?"). Split on
# ". " rather than "." so a filename like cli/src/lib.sh stays intact.
| (($p_trim | split(". ") | .[0] // $p_trim)) as $p_first
| (($p_first | gsub("[^a-z0-9' ]";"") | split(" ") | map(select(. != "")))) as $w
| (($w[0] // "")) as $w0
| (($w[1] // "")) as $w1
# A REQUEST is not a question, however it is punctuated. Two frames cover
# almost all of it: a modal aimed at the addressee ("can you ...", "would you
# ...") and a leading "please". Without this, "can you fix the retry bug in the
# worker?" was scored as an interrogative and the coder vetoed — six of the
# recall suite's own tasks fail this way with nothing changed but a courtesy
# prefix and a '?', while the suite still reports green.
#
# CLOSED LIST — HAS A TAIL. Measured, not exhaustive. Request frames outside
# this shape are still read as questions and suppressed: "any chance you could
# …?", "would it be possible to …?", "how about we …?", "shall we …?",
# "want to …?", "let's …, ok?", and a leading "so"/"and" before an imperative.
# All predate this change (none is a regression) and all are enumerated in
# .spectra/changes/routing-recall-gap/verification.md §Residual. Stated here
# because an un-annotated list is the one a future reader trusts.
| (($w0 == "please")
   or (($w0 | IN("can","could","would","will","cant","couldnt","wont"))
       and ($w1 | IN("you","we","u","yall")))) as $is_modal_request
# An imperative HEAD also settles it: "add retry logic to the fetch step?" and
# "refactor the roster loader, ok?" are instructions wearing a question mark.
#
# CLOSED LIST — HAS A TAIL. Measured, not exhaustive. Verbs absent from it are
# still read as questions when punctuated as one — notably several Kupo/IDG
# heads: "hook up …?" (`wire` is listed, `hook` is not), "point the import …?",
# "correct the spelling …?", "pin the version …?", "synthesize …?". Enumerated
# in .spectra/changes/routing-recall-gap/verification.md §Residual.
| (($w0 | IN("add","build","fix","implement","refactor","optimize","optimise",
             "migrate","update","clean","write","create","remove","rename",
             "revert","bump","document","port","patch","extend","wire",
             "install","configure","delete","drop","enable","disable",
             "replace","rewrite","swap","stub","harden","profile","silence",
             "teach","handle","make","give","move","merge","split","extract",
             "expose","validate","check","test","trace","investigate","map",
             "audit","explore","review","summarize","summarise","compare",
             "evaluate","weigh","spec","plan","decompose","diagnose","debug",
             "deploy","scope","draft","outline","capture","produce","walk",
             "inspect","survey","analyze","analyse","pull","push","tidy",
             "sort"))) as $is_imperative_head
# NOTE: "have", "do", "take", "get", "let", "use", "run", "set" are NOT listed
# above. They are imperative in "have a look at the loader" and interrogative in
# "have we ever had to migrate this config?" — listing them here would win the
# AND-NOT and misclassify the question. The opener rule already draws that line
# correctly by requiring a PRONOUN subject after do/have/had, so these words are
# left to it.
# Interrogative opener. "do"/"have"/"had" only count with a pronoun subject —
# "do we need X?" is a question, "do the migration in cli/src/lib.sh" and
# "have a look at the loader" are not.
| ((($w0 | IN("which","what","where","when","who","whom","whose","why","how",
              "is","are","was","were","am","does","did","can","could","should",
              "would","will","has","isnt","arent","doesnt","dont","didnt",
              "shouldnt","couldnt","wasnt","werent"))
    or (($w0 | IN("do","have","had"))
        and ($w1 | IN("we","you","i","they","it","he","she","this","that",
                      "anyone","everyone","any","all")))) ) as $is_opener
| ((($p_first | endswith("?")) or $is_opener)
   and ($is_modal_request | not)
   and ($is_imperative_head | not)) as $is_question
# Use one authority decision for scoring, refusal, fallback and the host.
# Keep negated edits out of the scout's refusal test. Never derive a grant
# from the selected member, a model tier or an installed tool.
| "\\b(fix|implement|build|patch|write|change|edit|modify|refactor|delete|create|remove|rename|replace|update|add|extend|optimize|migrate|rewrite|bump|swap|append|wire|clean up|make tests pass|hook up|port the|pin dependency|pin the version|autofix lint|correct the spelling|point the import|search-replace|grep-replace)\\b" as $write
| ($original | gsub("’"; "'")) as $original_normalized
| ("\\b(do not|don't|never|without)\\s+(?:(?:make|making)\\s+(?:any\\s+)?(?:changes|edits)|commit(?:ting)?|deploy(?:ing)?|chang(?:es?|ing)|edit(?:s|ing)?|modif(?:y|ying)|writ(?:e|ing)|touch(?:ing)?|updat(?:e|ing)|cod(?:e|ing)|" + $write + ")\\b") as $negative
| "\\bno\\s+(?:(?:file|code|source|repository|public api|api|schemas?|docs|documentation|interfaces?)\\s+)?(?:writes?|edits?|changes?|modifications?)\\b" as $no_changes
| "\\b(?:(?:keep(?:ing)?|leav(?:e|ing))\\s+[^;!?\\n]+?\\s+(?:unchanged|intact|as[- ]is|alone)\\b|preserv(?:e|ing)\\s+)" as $preserve
# Stop at punctuation or the next directive. Embedded dots in paths and
# lists of protected objects belong to the same restriction.
| ("(?=[;!?\\n]|\\.(?=\\s|$)|(?:,\\s*|\\s+(?:and|but|then)\\s+)(?:please\\s+)?(?:" + $write
   + "|audit\\b|inspect\\b|diagnose\\b|document\\b|only\\b|" + $negative + "|" + $preserve + ")|$)") as $restriction_end
| ("(?:" + $negative + "|" + $no_changes + "|" + $preserve + ").*?" + $restriction_end) as $restriction
| ("\\bonly\\s+(?:" + $write + ").*?" + $restriction_end) as $allow_scope
| [$original_normalized | match($restriction; "gi")] as $restriction_matches
| [$restriction_matches[] | .string | sub("[,\\s]+$"; "")] as $restrictions
| [$original_normalized | match($allow_scope; "gi") | .string | sub("[,\\s]+$"; "")] as $allowances
| ("^(do not|don't|never|without)\\s+") as $negative_prefix
| "\\s+(?:and|or)\\s+(?:also\\s+)?(?:commit(?:ting)?|deploy(?:ing)?)(?=\\s*[,;.!?]|\\s*$)" as $delivery_suffix
| (["commit","deploy"] | map(. as $op | select(any($restrictions[];
    test($negative_prefix + $op + "(?:ting|ing)?\\b"; "i")
    or (test($negative_prefix; "i")
        and test("\\s+(?:and|or)\\s+(?:also\\s+)?" + $op + "(?:ting|ing)?(?=\\s*[,;.!?]|\\s*$)"; "i")))))) as $restricted
# A named object can be protected without turning the entire request read-only.
# Empty and generic objects (such as "the code" or "anything") apply globally.
| ("^(?:(?:any|all)(?:\\s+of)?\\s+)?(?:the\\s+)?(?:(?:existing|source|project|repository|new|more|additional|further)\\s+)?"
   + "(?:files?|code|source|repo(?:sitory)?|contents?|working tree|project|writes?|edits?|changes?|modifications?|anything|everything|it|this|that|them)\\b") as $global_object
| ([$restrictions[]
    | select(test($negative_prefix + "(commit(?:ting)?|deploy(?:ing)?)\\b"; "i") | not)
    | sub($delivery_suffix; ""; "i") as $text
    | {text: $text,
       global: (if $text | test("^" + $preserve + "|^no\\s+(?:public api|api|schemas?|docs|documentation|interfaces?)\\s+"; "i") then false
        else
          ($text | sub("^(?:" + $negative + "|" + $no_changes + ")\\s*"; ""; "i")
           | sub("^(?:to|in|under|inside)\\s+"; ""; "i")
           | test("^\\s*$|^(?:at all|on disk|disk)\\b"; "i")
             or (test($global_object; "i")
                 and (test("\\S+/\\S+|\\b[a-z0-9_-]+\\.[a-z0-9]+\\b|^.+\\s+(?:to|in|under|inside|outside|except)\\b"; "i") | not)))
        end)} ]) as $write_limits
| ([ $write_limits[] | select(.global | not) | .text ] + $allowances | unique) as $scoped_write
# Explicit approval gates are user preconditions. Preserve their wording
# and withhold the named operation until a later routing request grants it.
| "\\b(?:(?:my|our|your|their|explicit|written|user|maintainer)\\s+)?approval\\b|\\b(?:i|we|you|they)\\s+(?:have\\s+)?(?:approve|approved|confirm|confirmed|sign off)\\b(?:\\s+(?:it|this|the changes?|the edits?))?|\\b(?:explicitly\\s+)?approved\\b" as $approval
| ("(?:" + $write + "|\\b(?:commit(?:ting)?|deploy(?:ing)?|editing|writing|changing|modifying|implementing|touch(?:ing)?|fixing|coding)\\b)") as $gated_operation
| "(?:\\s+(?:is|was|has been)\\s+granted)?" as $approval_granted
| ([
     ($restriction_matches[] | select(.string | test($negative_prefix; "i"))
       | select(.string | test("\\b(?:until|without|before|unless)\\s+(?:" + $approval + ")"; "i"))),
     ($original_normalized | match(
       "\\b(?:(?:wait|hold off)\\s+(?:for\\s+)?(?:" + $approval + ")" + $approval_granted
       + "|(?:ask|check with)\\s+(?:me|us))\\s+before\\s+" + $gated_operation + ".*?" + $restriction_end; "gi")),
     ($original_normalized | match(
       "(?:" + $gated_operation + "\\s+)?\\b(?:only\\s+(?:after|once|upon|with)|pending)\\s+(?:"
       + $approval + ")" + $approval_granted; "gi")),
     ($original_normalized | match(
       "(?:" + $gated_operation + "\\s+)?\\b(?:after|once)\\s+(?:" + $approval + ")"
       + $approval_granted + "(?=\\s*[,;.!?\\n]|\\s*$)"; "gi"))
   ] | unique_by([.offset, .length]) | . as $conditions
   | map(. as $condition | select(any($conditions[];
        .length > $condition.length and .offset <= $condition.offset
        and (.offset + .length) >= ($condition.offset + $condition.length)) | not)
       | .string | sub("[,\\s]+$"; "")
       | {condition: ., operation: (
           if test("^(?:" + $negative_prefix + ")?commit(?:ting)?\\b|^(?:wait|hold off|ask|check with)\\b.*\\bbefore\\s+commit(?:ting)?\\b"; "i") then "commit"
           elif test("^(?:" + $negative_prefix + ")?deploy(?:ing)?\\b|^(?:wait|hold off|ask|check with)\\b.*\\bbefore\\s+deploy(?:ing)?\\b"; "i") then "deploy"
           else "write" end)})) as $preconditions
| (($prompt | test("(?:^|[.:;!?\\n]|\\bthen\\b)\\s*(?:please\\s+)?read[ -]only\\b|\\bread[ -]only\\s+(?:audit|review|inspection|analysis|investigation|request|mode|pass)\\b|\\b(?:stay|remain|keep (?:it|this)|(?:audit|inspect|review|do this)(?: only)?)\\s+read[ -]only\\b|[,;]\\s*read[ -]only\\b"))
   or any($write_limits[]; .global) or any($preconditions[]; .operation == "write")) as $forbids_write
| ($original_normalized | gsub($restriction; " "; "gi") | ascii_downcase) as $local_intent
# A how-to question can join topics with "and" without requesting work.
# Leave a following independent directive ("then implement it") intact.
| ($local_intent | gsub("\\b(how (to|can i|do i|should i|would i|can we|do we)|whether to)\\b.*?(?=[,;.!?\\n]|\\bthen\\b|$)"; "")) as $directives
# Recognize names used as direct addressees or explicit delegation targets.
# Include retired spellings only as input so old requests report their absence.
| (($R.eidolons | keys) + ["spectra", "apivr"] | unique) as $members
| "([a-z][a-z0-9_-]*?)(?:-(?:[Δδ]|delta))?(?=$|[: ,])" as $agent_token
| ("^" + $agent_token) as $addressee
| "\\b(?:please|then|and|now|can you|could you|would you|will you|can we|could we|you need to|have|ask|use|delegate (?:this |it )?to|route (?:this |it )?to|dispatch (?:this |it )?to|i want you to|i need you to|we need to|i need to|let's|just|only)\\s+" as $preamble
| ("(?:(?:to|please)\\s+)*(?:" + $write + "|\\b(code|audit|diagnose|inspect|review|compare|map|scan|spec|plan|design|decompose|trace|test|investigate|document|summarize|reason|verify|evaluate|analyze)\\b)") as $named_action
| ([$directives | splits("[,;!?\\n]|\\.(?=\\s|$)|\\b(and|then|but)\\b")
    | sub("^\\s*(?:" + $preamble + ")*"; "")
    | sub("\\s+$"; "") | select(length > 0)]) as $addressed_clauses
| ([
    ($directives | match("(?:^|[;.!?\\n]|\\bthen\\s+)\\s*(?:" + $preamble + ")*" + $agent_token + "(?:\\s*[:,]|\\s*$)"; "g").captures[-1].string),
    ($addressed_clauses[] | select(test($addressee + "[: ]+\\s*" + $named_action))
      | match($addressee).captures[0].string)
  ] | map(($aliases[.] // .) | . as $name | select($members | index($name) != null)) | unique) as $named
| ([$addressed_clauses[] | if ([match($addressee).captures[0].string][0]) as $name
    | $named | index($aliases[$name // ""] // $name) != null
    then sub($addressee + "[: ]*\\s*(?:to\\s+)?"; "") else . end
    | select(length > 0)]) as $clauses
| ($directives | test("\\b(plan|design|spec)\\s*(?:(?:,\\s*)?(?:(?:and|then)\\s+)|;\\s*)" + $write)) as $bare_plan_then_write
| [$clauses[]
    | select(test("^(?:plan|design|spec)\\s+(?:is|was|has|already|will|would|should|must|does)\\b") | not)
    | select((. | IN("plan", "design", "spec") | not) or $bare_plan_then_write)
    | scan("^[a-z]+(?=\\s|$)")] as $heads
# Planning terms can also be things to implement, inspect, or preserve.
# Require a planning action, a requested planning artifact, or an open design question.
| "(?:spec(?:ification)?|plan|design|requirements|acceptance criteria|user stor(?:y|ies))\\b" as $planning_object
| ($clauses | any(
    test("^(?:(?:i|we) (?:need|want)|draft|write|create|define|prepare|propose|produce|outline|clarify|capture)\\s+(?:(?:a|an|the|some)\\s+)?" + $planning_object)
    or test("^(?:what|which)\\s+should\\s+(?:the\\s+)?" + $planning_object)
    or test("^(?:draft an approach|scope (?:out|the)|break (?:down|this|the)|decision-ready|what should we build)\\b"))
  or (($clauses[0] // "") | test("^(?:acceptance criteria for|requirements for)\\b"))) as $planner_request
| [ $R.phases[]? | select(.verbs | any(. as $v | $heads | index($v) != null))
    | .eidolon ] as $explicit
# A verb mentioned in advice or a failure report grants nothing.
| ($clauses | any(test("^" + $write + "(?=\\s|$)") or test("^code\\s+"))) as $requests_write
| ($is_question and ($requests_write | not)) as $inquiry
| ($forbids_write or ($requests_write | not)) as $read_only
# Preserve the established forensic chain on a build failure report.
# Its proposed fix still requires permission before a host may edit.
| ((($forbids_write or $inquiry) | not) and $heads == ["the"] and
   ($local_intent | test("^the build (broke|failed|fails)\\b"))) as $build_failure
| (if $read_only and ($build_failure | not) then ($local_intent | gsub($write; " "))
   else $local_intent end) as $intent
# Step 1 — classify. Phase verbs also recognize narrow imperatives such as
# "scan" and "reason" that would be too broad as whole-prompt triggers.
| ($entries | map(
    .key as $nm | .value as $v
    | (($read_only and ($v.capability_class == "executor" or
                        ($v.capability_class == "coder" and ($build_failure | not))))
       or ($v.capability_class == "coder" and ($v.refuse_verbs // [] | any(. as $r | hasword($intent; $r))))) as $blocked
    | { name: $nm,
        class: $v.capability_class,
        default_for_class: ($v.default_for_class // null),
        model_tier: ($v.suggested_tier // $v.model_tier // "standard"),
        downstream: ($v.downstream // []),
        refuse: ($v.refuse_verbs // []),
        prohibited_write: $blocked,
        raw: (if $blocked or ($v.capability_class == "planner" and ($planner_request | not)
                                    and (($explicit | index($nm)) == null)) then 0 else
          [([ $v.trigger_verbs[] | select(. as $t | hasword($intent; $t)) ] | length),
           (if ($explicit | index($nm)) != null then 1 else 0 end)] | max end),
        named: (($blocked | not) and ($named | index($nm) != null)) })) as $s0
# base curve + explicit-name bonus
| ($s0 | map(. + {
    base: ((if .raw==0 then 0 elif .raw==1 then 0.8 elif .raw==2 then 0.9 else 0.97 end)
           + (if .named then 0.5 else 0 end))
  })) as $s1
| ([ $prompt | split(" ")[]
     | select((test("[A-Za-z]") and test("/"))
              or test("^[A-Za-z0-9_.-]+\\.[A-Za-z0-9]+$")) ] | length > 0) as $has_path
| ([ $R.signals[]
     | select((.match as $m | any($m[]; . as $mp | hasword($prompt; $mp)))
              or ((.id | IN("prior_coder_failure", "prior_apivr_failure")) and $ctx.prior_failure))
     | select(((.requires_question_form // false) | not) or $inquiry)
     | select(.id != "no_spec_yet" or $planner_request or any($explicit[]; . as $e | $R.eidolons[$e].capability_class == "planner"))
     | select((.skip_if_path // false) | not or ($has_path | not)) ]) as $fired
| (([ $fired[] | .boost | to_entries[] ]
     | group_by(.key)
     | map({key: .[0].key, value: (map(.value) | add)})
     | from_entries)) as $boost
| ($s1 | map(. + { score: (if .prohibited_write
                                then 0 else (.base + ($boost[.name] // 0)) end) })) as $scored
| ($scored | sort_by(-.score)) as $ranked
# default_for_class tiebreak (V15): among members tied at the TOP score (e.g. two
# `coder`s — Vivi as default + APIVR-Δ as the conservative fallback), prefer the
# one whose default_for_class matches its capability class. A NAMED member already
# wins via the +0.5 name bonus, so "APIVR-Δ, implement X" still routes to APIVR-Δ.
# No-op when no member declares default_for_class (the single-coder live roster).
# S1.7 host-gate: when the default_for_class winner declares requires_host_tier
# and the project's host_tier does NOT match it, fall through to the next-ranked
# candidate (the conservative coder). A NAMED member still wins via the name bonus
# (gate only governs the implicit default pick). Default unset → conservative.
| ($ranked[0].score) as $maxscore
| ([ $ranked[] | select(.score == $maxscore) ]) as $tied
| (($tied | map(select(.default_for_class == .class)) | .[0]) // $ranked[0]) as $dflt_top
| ($R.eidolons[$dflt_top.name].requires_host_tier // null) as $rht
| (($rht != null) and ($rht != $ctx.host_tier) and ($dflt_top.named | not)) as $gate_triggered
# S1.7b (Wave-2): when the gate triggers, prefer the winner's DECLARED fallback
# (routing.yaml `fallback: <peer>` — I-C2 DATA, no eval) over the generic
# next-ranked candidate, provided the peer is a known, non-refusing Eidolon.
# Falls back to the pre-existing next-ranked behavior when the key is absent,
# the peer is unknown, or the peer itself would refuse this prompt.
| ($R.eidolons[$dflt_top.name].fallback // null) as $declared_fallback_name
| (if $declared_fallback_name != null
   then ([ $ranked[] | select(.name == $declared_fallback_name) ] | .[0])
   else null end) as $declared_fallback_entry
| ($declared_fallback_entry != null and eligible($declared_fallback_name)
   and ($declared_fallback_entry.prohibited_write | not)
   and (($declared_fallback_entry.refuse | any(. as $r | hasword($intent; $r))) | not)) as $declared_fallback_usable
| (if $gate_triggered
   then (if $declared_fallback_usable
         then $declared_fallback_entry
         else ([ $ranked[] | select(eligible(.name) and .name != $dflt_top.name
                     and .class == $dflt_top.class and .score >= ($maxscore * 0.99)) ] | .[0])
         end)
   elif $dflt_top.named or eligible($dflt_top.name)
   then $dflt_top
   else ([ $ranked[] | select(eligible(.name) and .score >= $T.tau_standard
           and (.class == $dflt_top.class or ($dflt_top.class == "executor" and .class == "coder"))
           and ((.refuse | any(. as $r | hasword($intent; $r))) | not)) ] | .[0]) // $dflt_top
   end) as $top
# fallthrough_reason: null when the gate never triggered; "declared-fallback"
# when routed via the winner's declared peer; "host-tier-fallthrough" for the
# pre-existing generic next-ranked behavior (gate triggered, no usable peer).
| (if $gate_triggered
   then (if $declared_fallback_usable then "declared-fallback" else "host-tier-fallthrough" end)
   else null
   end) as $fallthrough_reason
| [ $ranked[] | select(.score >= $T.chain_floor) ] as $contenders
| ([ $contenders[] | .class ] | unique) as $classes
# Step 4 inputs — flags. Stakes = a stakes-marked signal OR explicit TRANCE token.
| (($fired | any(.stakes == true)) or ($ctx.trance_token == true)) as $stakes
| (($ctx.surface_files > $T.surface_files)
   or ($ctx.surface_modules > $T.surface_modules)) as $complexity
# Chain template — only when ≥2 capability classes co-trigger AND a template's
# requires_classes ⊆ present classes (most specific wins); else null.
| (if ($classes | length) >= 2
   then ([ $R.chains[]
           | select([.requires_classes[] | . as $c | ($classes | index($c))] | all)
           | . + {spec: (.requires_classes | length)} ]
         | sort_by(-.spec) | if length > 0 then .[0] else null end)
   else null end) as $matched
# Fill only genuinely requested missing phases, in the roster's pipeline
# order. Keep implicit steps such as the planner in decide-then-implement.
| [ $explicit[] as $step | $R.eidolons[$step].capability_class as $class
    | select($classes | index($class) != null) | $class ] as $wanted
| (($matched.steps // []) | map($R.eidolons[.].capability_class)) as $covered
| (if ($wanted | length) >= 2 and (($wanted - $covered) | length) > 0
   then { name: "explicit-phases", when: "ordered requested phases",
          steps: [ $R.phases[].eidolon as $step
                   | $R.eidolons[$step].capability_class as $class
                   | select(($wanted + $covered) | index($class) != null)
                   | $step ] }
   else $matched end) as $chain
| (reduce ($scored | sort_by(.score)[]) as $candidate ({};
     if ($candidate.named and (($candidate.refuse | any(. as $r | hasword($intent; $r))) | not))
     then .[$candidate.class] = $candidate.name else . end)) as $named_for_class
| (if $chain == null then null
   else $chain + {resolved_steps: [ $chain.steps[] as $step
          | ($R.eidolons[$step].capability_class) as $class
          | ($named_for_class[$class] //
             (if eligible($step) then $step
              else ([ $ranked[] | select(.class == $class and eligible(.name)
                       and .score >= $T.chain_floor
                       and ((.refuse | any(. as $r | hasword($intent; $r))) | not)) ][0] // {}).name // $step
              end)) ]}
   end) as $resolved_chain
# Step 3 — refusal immutability: a NAMED Eidolon that refuses (V11) OR the top
# Eidolon refusing reroutes to the highest-scoring NON-refusing Eidolon.
| ([ $scored[] | select(.named and (.refuse | any(. as $r | hasword($intent; $r)))) ]
   | if length > 0 then .[0] else null end) as $named_refuser
| ($top.refuse | any(. as $r | hasword($intent; $r))) as $top_refuses
| (if ($named_refuser != null or $top_refuses)
   then ([ $ranked[] | select(eligible(.name) and .score >= $T.tau_standard) | select((.refuse | any(. as $r | hasword($intent; $r))) | not) ]
         | if length > 0 then .[0] else null end)
   else null end) as $reroute
| ($named_refuser // $top) as $refuser
# Check the complete route after resolving named peers. A missing phase must
# never collapse a chain into a dispatch of the remaining members.
| ([ $named[] | select(eligible(.) | not) ]) as $missing_named
| (if ($missing_named | length) > 0 then $missing_named
   else ([ ($resolved_chain.resolved_steps[]?,
          (if $resolved_chain == null and $reroute == null and ($top.score // 0) >= $T.tau_standard
           then $top.name else empty end))
          | select(eligible(.) | not) ] | unique)
   end) as $unavailable
| ($resolved_chain != null and $ctx.mode == "project"
   and (common_hosts($resolved_chain.resolved_steps) | length) == 0) as $no_common_host
# Step 2 — gate + Step 5 — emit. Priority: chain → refusal-reroute → dispatch
# → clarify. Chain only fires when a template actually matched (else a 2-class
# co-trigger falls through to a single dispatch of the strongest).
| (if ($unavailable | length) > 0
   then { decision: "clarify", selected: [], chain: [], model_tier_per_step: [],
          degraded_mode: null, escalation: null, confidence: 0,
          fallthrough_reason: "unavailable-eidolons",
          unavailable_eidolons: $unavailable,
          clarification_request: ("Required Eidolons are unavailable"
              + (if $ctx.host != "" then " on " + $ctx.host else "" end)
              + ": " + ($unavailable | join(", ")) + ". Check the project's installation or choose an available route."),
          refusal_rerouting: false,
          assumptions: ["No dispatch: a required Eidolon is unavailable."] }
   elif $no_common_host
   then { decision: "clarify", selected: [], chain: [], model_tier_per_step: [],
          degraded_mode: null, escalation: null, confidence: 0,
          fallthrough_reason: "no-common-host",
          clarification_request: "No single host can discover every required Eidolon. Choose a host and sync the complete route there.",
          refusal_rerouting: false,
          assumptions: ["No dispatch: the required Eidolons are installed across different hosts."] }
   elif $resolved_chain != null
   then { decision: "chain",
          selected: $resolved_chain.resolved_steps,
          chain: [ $resolved_chain.resolved_steps[] as $st | ($R.eidolons[$st]) as $e
                   | {eidolon:$st, role:$e.capability_class, edge_origin:"routing", template:$resolved_chain.name} ],
          model_tier_per_step: [ $resolved_chain.resolved_steps[] as $st
                                  | ($R.eidolons[$st].suggested_tier // $R.eidolons[$st].model_tier // "standard") ],
          degraded_mode_per_step: [ $resolved_chain.resolved_steps[] as $st | ($R.eidolons[$st].degraded_mode // null) ],
          escalation: escalation($resolved_chain.resolved_steps[0]; $R),
          fallthrough_reason: null,
          confidence: ([ $contenders[].score ] | min | if . > 1 then 1 else . end),
          clarification_request: null,
          refusal_rerouting: false,
          assumptions: ["chain selected by template '\($resolved_chain.name)': " + $resolved_chain.when] }
   elif ($reroute != null and $reroute.name != $refuser.name)
   then  # refusal reroute (V11): named/top Eidolon refuses → capable peer
     { decision: "refusal_reroute",
       selected: [$reroute.name],
       chain: [{eidolon:$reroute.name, role:$reroute.class, edge_origin:"routing"}],
       model_tier_per_step: [$reroute.model_tier],
       degraded_mode: ($R.eidolons[$reroute.name].degraded_mode // null),
       escalation: escalation($reroute.name; $R),
       fallthrough_reason: $fallthrough_reason,
       confidence: ($reroute.score | if . > 1 then 1 else . end),
       clarification_request: null,
       refusal_rerouting: true,
       assumptions: ["[DECISION] \($refuser.name) would refuse this intent; rerouted to \($reroute.name)"] }
   elif ($top_refuses | not) and ($top.score // 0) >= $T.tau_standard
   then  # single dispatch (V1, V4, V6, V9)
     { decision: "dispatch",
       selected: [$top.name],
       chain: [{eidolon:$top.name, role:$top.class, edge_origin:"routing"}],
       model_tier_per_step: [$top.model_tier],
       degraded_mode: ($R.eidolons[$top.name].degraded_mode // null),
       escalation: escalation($top.name; $R),
       fallthrough_reason: $fallthrough_reason,
       confidence: (($top.score // 0) | if . > 1 then 1 else . end),
       clarification_request: null,
       refusal_rerouting: false,
       assumptions: [] }
   else  # abstain (V12)
     { decision: "clarify",
       selected: [],
       chain: [],
       model_tier_per_step: [],
       degraded_mode: null,
       escalation: null,
       fallthrough_reason: $fallthrough_reason,
       confidence: (($top.score // 0) | if . > 1 then 1 else . end),
       clarification_request: (if any($preconditions[]; .operation == "write")
         then "The request requires approval before editing. Ask the user for approval before routing an edit."
         elif $forbids_write then "Read-only. No edits or mutating tools. Which area, if any, should be inspected?"
         else "No Eidolon scored ≥ \($T.tau_standard). Clarify: (1) read-only or write? (2) which file/area? (3) decision, build, or debug?" end),
       refusal_rerouting: false,
       assumptions: ["below tau_standard; not dispatching"] }
   end) as $base
# Step 4 — tier. Default standard. TRANCE only when complexity AND stakes hold,
# and never for a clarify/empty selection.
| ($base + {
    tier: (if ($complexity and $stakes and $base.confidence >= ($T.tau_trance // 0.8) and (($base.selected | length) > 0)) then "trance" else "standard" end)
  }) as $withtier
| $withtier
| . + { assumptions: (.assumptions
        + (if .tier == "trance"
           then ["[DECISION] TRANCE tier: complexity flag AND stakes flag both hold; max_parallel=\($T.max_parallel) (C1)"]
           else [] end)) }
# TRANCE model-tier split (Wave-2): model_tier_lead / model_tier_workers come
# from routing.yaml's top-level `trance:` block. Fail-open — an absent block
# omits the fields entirely rather than defaulting them.
| (if (.tier == "trance") and ($R.trance != null)
   then . + { model_tier_lead: $R.trance.lead_tier, model_tier_workers: $R.trance.workers_tier }
   else . end)
| . + {routing_mode: $ctx.mode, route_contract: {
    version: "1.0",
    requested_operations: (if $requests_write then ["read", "write"] else ["read"] end),
    forbidden_operations: (([$restricted[], $preconditions[].operation] | unique)
      + (if $forbids_write and (any($preconditions[]; .operation == "write") | not) then ["write"] else [] end)),
    authorized_operations: (if $requests_write and ($read_only | not) then ["read", "write"] else ["read"] end),
    write_constraints: ($scoped_write - [$preconditions[].condition]),
    operation_preconditions: $preconditions,
    enforcement: "advisory-until-host-enforced"
  }}
| { _fallback_prompt: $local_intent, _scores: ($ranked | map({name, class, score: (.score | if . > 1 then 1 else . end), raw, named})) } + .
JQ

ARTIFACT="$(printf '%s' "$ROUTING_JSON" | jq \
  --argjson aliases "$MEMBER_ALIASES" \
  --arg prompt "$PROMPT_LC" --arg original "$PROMPT" \
  --argjson ctx "$CTX_JSON" \
  "$ROUTE_JQ")"

# ── Step-2(a)/(b) — Gilgamesh fallthrough dispatch ──────────────────────────
# ESL change generalist-eidolon, Track C (AC-C01/AC-C02). Fires only in the
# no-match branch: at this point in the priority ladder chain,
# refusal-reroute, and single-dispatch have all already failed to fire, so
# S6 (no specialist >= tau_standard) and S7 (no chain) already hold by
# construction — this is exactly the Dispatch Protocol Step-2(a)/(b) split
# over the "no Eidolon scored >= tau" branch. gilgamesh itself never enters
# Step-1 scoring (empty trigger_verbs in roster/routing.yaml — AC-C04); this
# block only ever rewrites an already-computed "clarify" decision.
#
# The extractor is resolved the same EIDOLONS_NEXUS-aware way every other
# kernel resource is resolved ($NEXUS, set in lib.sh: checkout ->
# EIDOLONS_NEXUS, installed -> $EIDOLONS_HOME/nexus). Fail-open: a
# missing/non-executable extractor, or any extractor failure, keeps the
# existing clarify behavior — the router must never crash on this branch.
_GILGAMESH_DECISION="$(printf '%s' "$ARTIFACT" | jq -r 'select(.route_contract.forbidden_operations | index("write") == null) | .decision')"
if [[ "$_GILGAMESH_DECISION" == "clarify" ]]; then
  _PREDICATE_EXTRACTOR="$NEXUS/scripts/dispatch-predicate-extractor.sh"
  if [[ -x "$_PREDICATE_EXTRACTOR" ]]; then
    _PREDICATE_PROMPT="$(jq -r '._fallback_prompt' <<< "$ARTIFACT")"
    _PREDICATE_VERDICT="$(bash "$_PREDICATE_EXTRACTOR" --verdict "$_PREDICATE_PROMPT" 2>/dev/null || echo "clarify")"
    if [[ "$_PREDICATE_VERDICT" == "actionable" ]] && jq -e 'index("gilgamesh") != null' <<< "$ELIGIBLE_MEMBERS" >/dev/null; then
      # Reuses the extractor's own combinator evaluation (do not
      # re-implement S1∧S2∧S3∧S4∧S5 here). confidence is left untouched —
      # it already carries the base ladder's "top score, capped at 1"
      # convention computed above, which is what "per existing conventions"
      # resolves to for this branch (no specialist scoring is relevant to
      # gilgamesh, which never entered Step-1).
      ARTIFACT="$(printf '%s' "$ARTIFACT" | jq '. + {
        decision: "dispatch",
        selected: ["gilgamesh"],
        chain: [{eidolon:"gilgamesh", role:"generalist", edge_origin:"routing"}],
        model_tier_per_step: ["standard"],
        tier: "standard",
        degraded_mode: null,
        escalation: null,
        fallthrough_reason: "actionable-fallthrough",
        clarification_request: null,
        refusal_rerouting: false,
        assumptions: ["[DECISION] Step-2(a): no specialist scored >= tau_standard and the actionable predicate (S1 AND S2 AND S3 AND S4 AND S5) holds over the closed lexicons; dispatching gilgamesh as a bounded-authority fallthrough worker (AC-C01)."]
      }')"
    elif [[ "$_PREDICATE_VERDICT" == "actionable" ]]; then
      ARTIFACT="$(jq '
        .fallthrough_reason = "unavailable-eidolons"
        | .unavailable_eidolons = ["gilgamesh"]
        | .clarification_request = "The fallback Eidolon gilgamesh is unavailable. Check the project installation or choose an available route."
        | .assumptions = ["No dispatch: the fallback Eidolon is unavailable."]' <<< "$ARTIFACT")"
    fi
  fi
fi

ARTIFACT="$(jq --argjson installed "$INSTALLED_BY_HOST" '
  del(._fallback_prompt)
  | .selected as $steps
  | .routing_hosts = (if ($steps | length) > 0 then
      [$installed | to_entries[] | select(($steps - .value) == []) | .key]
    else [] end)' <<< "$ARTIFACT")"

# Record the incoming-hand-off verification verdict on the artifact (Step 5).
if [[ -n "$VERIFY_ENVELOPE" ]]; then
  ARTIFACT="$(printf '%s' "$ARTIFACT" | jq \
    --arg vv "$VERIFY_VERDICT" --arg vm "$VERIFY_MODE" --arg ve "$VERIFY_ENVELOPE" \
    '. + {incoming_verify: {verdict:$vv, mode:$vm, envelope:$ve}}')"
fi

# A receipt is evidence about configured capability, never a grant of write
# authority.  Keep only a path/state reference here so the route stays portable
# and the semantic digest does not depend on receipt observation timestamps.
_READINESS_PATH=".eidolons/.readiness/receipt.json"
_READINESS_STATE="missing"
[[ -f "$_READINESS_PATH" ]] && _READINESS_STATE="present"
ARTIFACT="$(printf '%s' "$ARTIFACT" | jq \
  --arg readiness_path "$_READINESS_PATH" --arg readiness_state "$_READINESS_STATE" \
  '.route_contract.capability_evidence = {receipt:$readiness_path,state:$readiness_state}')"

# Hash the canonical decision, excluding diagnostic scores and transport-only
# verification envelope data.  This is deliberately a route semantic digest,
# not an integrity signature: identical routing input/configuration yields the
# same digest and consumers can compare decisions without parsing prose.
_SEMANTIC_DECISION="$(printf '%s' "$ARTIFACT" | jq -cS 'del(._scores, .incoming_verify, .semantic_decision_digest)')"
_SEMANTIC_DECISION_DIGEST="$(printf '%s' "$_SEMANTIC_DECISION" | sha256_file /dev/stdin)"
ARTIFACT="$(printf '%s' "$ARTIFACT" | jq --arg digest "$_SEMANTIC_DECISION_DIGEST" '. + {semantic_decision_digest:$digest}')"

# ── Phase E — telemetry dispatch-time stamp (AC-F3-5) ────────────────────────
# Gated: only when $EIDOLONS_HOME/telemetry/ dir exists OR EIDOLONS_TELEMETRY=1.
# Side-effect-only: routing stdout / --json / hook-output are BYTE-IDENTICAL
# whether telemetry is on or off.  Best-effort: errors are swallowed so the
# routing kernel never fails due to a telemetry write problem.
# Bash 3.2 safe: no declare -A, no ${var,,}, no readarray.
_telemetry_dispatch_stamp() {
  # Gate: telemetry enabled?
  local _tdir="$EIDOLONS_HOME/telemetry"
  if [[ "${EIDOLONS_TELEMETRY:-0}" != "1" && ! -d "$_tdir" ]]; then
    return 0
  fi

  # Extract selected Eidolons and tier from the ARTIFACT.
  local _sel _tier
  _sel="$(printf '%s' "$ARTIFACT" | jq -r '[.chain[].eidolon] | join(",")' 2>/dev/null || true)"
  _tier="$(printf '%s' "$ARTIFACT" | jq -r '.tier // "standard"' 2>/dev/null || true)"
  # Only stamp when at least one Eidolon was selected.
  if [[ -z "$_sel" || "$_sel" == "null" ]]; then
    return 0
  fi

  # Derive session key: prefer session_id from hook stdin; fallback to PID.
  local _sid="$$"
  if [[ -n "$HOOK_STDIN_INPUT" ]] && command -v jq >/dev/null 2>&1; then
    local _sid_from_hook
    _sid_from_hook="$(printf '%s' "$HOOK_STDIN_INPUT" | jq -r '.session_id // empty' 2>/dev/null || true)"
    if [[ "$_sid_from_hook" =~ ^[a-zA-Z0-9_.-]+$ ]]; then
      _sid="$_sid_from_hook"
    fi
  fi

  # Compute objective_hash = sha256 of the original (case-preserved) PROMPT.
  local _obj_hash="null"
  if command -v shasum >/dev/null 2>&1; then
    _obj_hash="$(printf '%s' "$PROMPT" | shasum -a 256 2>/dev/null | awk '{print $1}' || true)"
  elif command -v sha256sum >/dev/null 2>&1; then
    _obj_hash="$(printf '%s' "$PROMPT" | sha256sum 2>/dev/null | awk '{print $1}' || true)"
  fi
  [[ -z "$_obj_hash" ]] && _obj_hash="null"
  # Wrap in JSON string if not null.
  local _obj_hash_json="null"
  if [[ "$_obj_hash" != "null" ]]; then
    _obj_hash_json="\"${_obj_hash}\""
  fi

  # UTC ISO-8601 timestamp.
  local _ts
  _ts="$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || date '+%Y-%m-%dT%H:%M:%SZ')"

  # Write one JSONL record per selected Eidolon into the .dispatch/ dir.
  local _dispatch_dir="${_tdir}/.dispatch"
  mkdir -p "$_dispatch_dir" 2>/dev/null || return 0

  # Process each Eidolon in the chain.
  local _old_ifs="$IFS"
  IFS=","
  local _ename
  for _ename in $_sel; do
    IFS="$_old_ifs"
    [[ -z "$_ename" ]] && continue

    # eidolon_prompt_sha: use the lib helper (roster versions.latest).
    local _eps
    _eps="$(eidolon_prompt_sha "$_ename" 2>/dev/null || echo "null")"
    [[ -z "$_eps" ]] && _eps="null"

    # Build JSON value for eidolon_prompt_sha.
    local _eps_json
    if [[ "$_eps" == "null" ]]; then
      _eps_json="null"
    else
      _eps_json="\"${_eps}\""
    fi

    # Build the dispatch row as a JSONL record.
    local _row
    _row="$(jq -nc \
      --arg ts "$_ts" \
      --arg eidolon "$_ename" \
      --argjson eidolon_prompt_sha "$_eps_json" \
      --argjson objective_hash "$_obj_hash_json" \
      --arg tier "$_tier" \
      '{ts:$ts, eidolon:$eidolon, eidolon_prompt_sha:$eidolon_prompt_sha,
        objective_hash:$objective_hash, tier:$tier}' 2>/dev/null || true)"
    if [[ -n "$_row" ]]; then
      printf '%s\n' "$_row" >> "${_dispatch_dir}/${_sid}.jsonl" 2>/dev/null || true
    fi
    IFS=","
  done
  IFS="$_old_ifs"
  return 0
}
# Non-fatal wrapper: swallow any error so routing kernel never fails.
if [[ "$ROUTING_MODE" == project ]]; then
  { _telemetry_dispatch_stamp; } 2>/dev/null || true
fi

# Optional PL-03 instrumentation.  Routing remains side-effect-free by default;
# when explicitly enabled, persist the route artifact first and let the ledger
# record it as planned/unobserved.  A later host/checker must add observations.
_ledger_route_stamp() {
  [[ "${EIDOLONS_LEDGER:-0}" == "1" ]] || return 0
  local _run _dir _route _tmp
  _run="$(printf '%s' "$ARTIFACT" | jq -r '.semantic_decision_digest // empty' 2>/dev/null || true)"
  [[ "$_run" =~ ^[a-f0-9]{64}$ ]] || return 0
  _dir=".eidolons/.ledger/routes"; mkdir -p "$_dir" 2>/dev/null || return 0
  _route="$_dir/${_run}.route.json"
  if [[ ! -f "$_route" ]]; then
    _tmp="${_route}.$$"; printf '%s' "$ARTIFACT" | jq 'del(._scores)' > "$_tmp" 2>/dev/null && mv "$_tmp" "$_route" || rm -f "$_tmp"
  fi
  [[ -f "$_route" ]] && bash "$SELF_DIR/ledger.sh" open --run-id "$_run" --route "$_route" >/dev/null 2>&1 || true
}
if [[ "$ROUTING_MODE" == project ]]; then
  { _ledger_route_stamp; } 2>/dev/null || true
fi

# ── Render ────────────────────────────────────────────────────────────────────
if [[ "$EXPLAIN" == "1" ]]; then
  {
    printf '%sscores%s  (prompt: %s)\n' "${BOLD:-}" "${RESET:-}" "$PROMPT"
    printf '%s' "$ARTIFACT" | jq -r '._scores[] | "  \(.name)\t\(.score)\t(raw=\(.raw)\(if .named then ", named" else "" end))"'
  } >&2
fi

# ── Hook mode: delegate to harness_hook.sh for host-dialect JSON ──────────
if [[ -n "$HOOK_HOST" ]]; then
  export HOOK_HOST HOOK_MODE="run" HOOK_EVENT_NAME="UserPromptSubmit"
  export ARTIFACT_JSON="$ARTIFACT" PROMPT HOOK_STDIN_INPUT
  bash "$SELF_DIR/harness_hook.sh"
  exit 0
fi

if [[ "$OUT" == "json" ]]; then
  printf '%s' "$ARTIFACT" | jq 'del(._scores)'
  exit 0
fi

# Human-readable routing card.
if [[ "$ROUTING_MODE" == preview ]]; then
  printf 'Full-roster preview (no dispatch)\n'
fi
DECISION="$(printf '%s' "$ARTIFACT" | jq -r '.decision')"
TIER="$(printf '%s' "$ARTIFACT" | jq -r '.tier')"
CONF="$(printf '%s' "$ARTIFACT" | jq -r '.confidence')"

case "$DECISION" in
  clarify)
    printf '%sclarification needed%s (confidence %s)\n' "${UI_WARN:-}" "${RESET:-}" "$CONF"
    printf '%s' "$ARTIFACT" | jq -r '.clarification_request'
    ;;
  *)
    SEL="$(printf '%s' "$ARTIFACT" | jq -r '.selected | join(" → ")')"
    printf '%sroute%s  %s   %s[%s]%s  confidence %s\n' \
      "${BOLD:-}" "${RESET:-}" "$SEL" "${UI_DIM:-}" "$TIER" "${RESET:-}" "$CONF"
    printf '%s' "$ARTIFACT" | jq -r '.chain[] | "  → \(.eidolon) (\(.role))\(if .template then "  via " + .template else "" end)"'
    printf '%s' "$ARTIFACT" | jq -r '.assumptions[]? | "  · \(.)"'
    ;;
esac
