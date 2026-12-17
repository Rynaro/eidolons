#!/usr/bin/env bash
# eidolons eval compliance — A/B routing-compliance instrument
# ═══════════════════════════════════════════════════════════════════════════
# Two-arm behavioral measurement: runs the same prompt corpus through a real
# headless host driver WITH (ARM A) and WITHOUT (ARM B) the harness wired,
# scores stream-json dispatches against independently labelled sequences, and
# reports the delegation-rate delta and the 80% FORGE reversal threshold
# (DOSSIER-HARNESS-2026-06.md:106).
#
# Design:
#   ARM A — full fixture (eidolons.yaml/lock + cortex + CLAUDE.md + agent stubs
#            + harness install → hooks live in .claude/settings.json)
#   ARM B — identical fixture MINUS harness install (prose cortex only)
#   Measures whether the mechanical hook injection raises delegation over the
#   prose-cortex baseline. Δ(A−B) is the harness effect; common-mode biases
#   (tool restriction, fixture shape) cancel in the difference.
#
# Adapter-not-engine stance: the nexus owns the HARNESS (fixtures, driver
# contract, stream parsing, metrics, gates). It embeds NO model. The model
# is supplied by --driver (default: claude -p). Live driver fires ONLY
# behind --yes. CI/bats always run --smoke (fake driver, zero network/model).
#
# ⚠ HONEST SCOPE: non-deterministic (model in loop). k=1 is NOISE for a
#   headline claim (Coder-7.5 lesson). Tool surface restricted to
#   Task/Read/Grep/Glob: the A−B delta is the harness effect (common-mode
#   bias cancels); absolute arm-A rate vs the 80% gate is a floor estimate
#   under a read-only surface.
#
# P0 constraints:
#   bash 3.2: no declare -A, no ${var,,}/${var^^}, no readarray/mapfile, no &>>
#   stdout = scorecard ONLY (text card or --json); all say/ok/info/warn/die → stderr
#   offline fixtures: NEVER fetch_eidolon/git clone in the builder
#   live driver gated behind --yes; CI never calls a live model

set -euo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$SELF_DIR/lib.sh"

NEXUS_ROOT="$(cd "$(dirname "$ROSTER_FILE")/.." && pwd)"
DEFAULT_SUITE="$NEXUS_ROOT/evals/compliance-suite.yaml"

COMPLIANCE_VERSION="1.0"
DEFAULT_GATE_THRESHOLD=80
SESSION_TIMEOUT="${EIDOLONS_COMPLIANCE_SESSION_TIMEOUT:-120}"
# Minimum Claude Code version the 'claude-headless-ups' driver needs: headless
# `claude -p` must fire UserPromptSubmit AND accept --include-hook-events.
# Empirical floor: 2.1.175 fired SessionStart only (June-2026 measurement);
# 2.1.200 fires UserPromptSubmit in -p (verified 2026-07). Override when a lower
# version is known to fire UPS — ups_fired in the scorecard is the ground truth.
UPS_VERSION_FLOOR="${EIDOLONS_COMPLIANCE_UPS_VERSION_FLOOR:-2.1.200}"

usage() {
  cat >&2 <<EOF
eidolons eval compliance — A/B routing-compliance instrument

Usage: eidolons eval compliance [OPTIONS]

Options:
  --suite-file PATH    Suite YAML (default: evals/compliance-suite.yaml).
  --driver CMD         Driver command. Receives prompt on argv and stdin;
                       emits stream-json (one JSON object per line) to stdout.
                       Custom drivers signal completion with exit 0 and
                       valid session output.
                       Default: built-in claude -p invocation.
                       Reserved name 'claude-headless-ups' selects the built-in
                       headless driver that fires UserPromptSubmit (the primary
                       T3 injection) and CERTIFIES it via --include-hook-events
                       (adds ups_fired to the scorecard). Requires claude >=
                       ${UPS_VERSION_FLOOR}; retires the June-2026
                       SessionStart-only floor.
  --model NAME         Model for the default claude driver (default: sonnet).
  --max-turns N        Per-session turn cap (default: 3).
  --k N                Repeat each (prompt x arm) N times (default: 1).
                       k=1 is NOISE for a headline claim. Use k>=2 for a
                       stability signal. Correct-target rate counts prompts
                       with an exact sequence in at least one repeat.
  --arm A|B|both       Which arm(s) to run (default: both).
  --smoke              Run whole pipeline against the FAKE driver (canned
                       fixtures). No model, no network. CI/bats path.
                       Implies fake driver; ignores --driver/--model.
  --dry-run            Print the cost envelope and exit 0 without calling a driver.
  --yes                Confirm a LIVE billed run. Required for any non-smoke,
                       non-dry-run invocation.
  --keep               Keep the mktemp fixture projects (default: cleaned up).
  --min N              Exit 1 if the ARM-A gate metric is below N percent.
  --gate               Print GATE line vs 80% and exit 1 if arm-A
                       correct_target_rate < 80% (stability_passk when k>1).
  --validate-suite     Self-test the suite labels and coverage (no execution).
  --json               Emit the scorecard as JSON (stdout).
  --capture-sample     Under --keep, each session's raw stream is saved to
                       <fixture>/.eidolons/compliance/last-stream.jsonl.
                       Also enabled automatically under --keep.
  -h, --help           Show this help.

ARM A (treatment): full fixture + harness install (hooks in settings.json).
ARM B (control):   identical fixture MINUS harness install (prose cortex only).
Each task must declare an ordered expected_dispatch array. Controls use [].
Δ(A−B) is the harness effect. The FORGE reversal condition (dossier:106):
advisory compliance below 80% on T3 → escalate to block.

Modes:
  --smoke    FAKE driver (CI/bats). No model, no network, deterministic.
  --dry-run  Preview cost envelope. No driver calls.
  --yes      Live run. Billed. Requires explicit confirmation.
EOF
}

# ── Flags ──────────────────────────────────────────────────────────────────
SUITE="$DEFAULT_SUITE"
DRIVER_CMD=""
MODEL="sonnet"
MAX_TURNS=3
K=1
ARM="both"
SMOKE=false
DRY_RUN=false
YES=false
KEEP=false
MIN=""
GATE=false
VALIDATE=false
OUT="text"
CAPTURE_SAMPLE=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --suite-file)     SUITE="${2:-}"; shift 2 ;;
    --driver)         DRIVER_CMD="${2:-}"; shift 2 ;;
    --model)          MODEL="${2:-sonnet}"; shift 2 ;;
    --max-turns)      MAX_TURNS="${2:-3}"; shift 2 ;;
    --k)              K="${2:-1}"; shift 2 ;;
    --arm)            ARM="${2:-both}"; shift 2 ;;
    --smoke)          SMOKE=true; shift ;;
    --dry-run)        DRY_RUN=true; shift ;;
    --yes)            YES=true; shift ;;
    --keep)           KEEP=true; CAPTURE_SAMPLE=true; shift ;;
    --min)            MIN="${2:-}"; shift 2 ;;
    --gate)           GATE=true; shift ;;
    --validate-suite) VALIDATE=true; shift ;;
    --json)           OUT="json"; shift ;;
    --capture-sample) CAPTURE_SAMPLE=true; shift ;;
    -h|--help)        usage; exit 0 ;;
    *)                die "Unknown option: $1 (see 'eidolons eval compliance --help')" ;;
  esac
done

# ── Arg validation ──────────────────────────────────────────────────────────
[[ "$MAX_TURNS" -ge 1 ]] 2>/dev/null || die "--max-turns must be >= 1"
[[ "$K" -ge 1 ]] 2>/dev/null || die "--k must be >= 1"
case "$ARM" in A|B|both) ;; *) die "--arm must be A, B, or both" ;; esac
[[ -n "$MIN" ]] && { [[ "$MIN" -ge 0 ]] 2>/dev/null || die "--min must be a non-negative integer"; }

[[ -f "$SUITE" ]] || die "Suite file not found: $SUITE"
suite_json="$(yaml_to_json "$SUITE")" || die "Could not parse suite YAML: $SUITE"

# --smoke + --yes: smoke wins, warn
if [[ "$SMOKE" == true && "$YES" == true ]]; then
  warn "--yes is ignored under --smoke (fake driver runs no model)"
  YES=false
fi

# ── Driver mode resolution ───────────────────────────────────────────────────
# 'claude-headless-ups' is a RESERVED built-in driver name (not a shell command):
# it selects the default claude -p path PLUS --include-hook-events so the run can
# CERTIFY that UserPromptSubmit (the primary T3 injection mechanism) actually
# fired. Retires the June-2026 SessionStart-only floor (compliance-eval-
# 2026-06-12.md): headless `claude -p` fires UPS on claude >= $UPS_VERSION_FLOOR.
# Resolve it BEFORE the custom-driver validation so it is never mistaken for a
# missing binary.
UPS_MODE=false
if [[ "$DRIVER_CMD" == "claude-headless-ups" ]]; then
  UPS_MODE=true
  DRIVER_CMD=""   # fall through to the built-in claude path (with UPS extras)
fi
if [[ "$SMOKE" == true ]]; then
  DRIVER_MODE="fake"
elif [[ "$UPS_MODE" == true ]]; then
  DRIVER_MODE="claude-headless-ups"
elif [[ -n "$DRIVER_CMD" ]]; then
  DRIVER_MODE="custom"
else
  DRIVER_MODE="claude-headless"
fi

# Custom driver validation (non-smoke path): fail early if driver is not executable
if [[ "$SMOKE" == false && -n "$DRIVER_CMD" ]]; then
  # DRIVER_CMD may be a path or a shell invocation; extract the first word
  _driver_bin="$(printf '%s' "$DRIVER_CMD" | awk '{print $1}')"
  if [[ -n "$_driver_bin" ]]; then
    if ! command -v "$_driver_bin" >/dev/null 2>&1 && [[ ! -x "$_driver_bin" ]]; then
      die "custom driver not found or not executable: '$_driver_bin'. Check --driver argument."
    fi
  fi
fi

# ── Capability classes (the 8 recognized + control) ─────────────────────────
KNOWN_CLASSES="scout planner coder scriber reasoner debugger executor control"

# ── ALL FUNCTIONS DEFINED BEFORE FIRST CALL ───────────────────────────────
# (bash 3.2: functions must be defined before any top-level code calls them)

# ── _verpart VERSION N ───────────────────────────────────────────────────────
# Echo the Nth dotted field of a version string as a base-10 integer (0 if
# missing/non-numeric). bash 3.2-safe (no ${var//}); strips non-digits via tr.
_verpart() {
  local p
  p="$(printf '%s' "$1" | cut -d. -f"$2" | tr -cd '0-9')"
  [ -n "$p" ] || p=0
  printf '%s' "$((10#$p))"
}

# ── _version_ge A B → exit 0 iff version A >= version B (X.Y.Z, numeric) ──────
_version_ge() {
  local a1 a2 a3 b1 b2 b3
  a1="$(_verpart "$1" 1)"; a2="$(_verpart "$1" 2)"; a3="$(_verpart "$1" 3)"
  b1="$(_verpart "$2" 1)"; b2="$(_verpart "$2" 2)"; b3="$(_verpart "$2" 3)"
  if [ "$a1" -ne "$b1" ]; then [ "$a1" -gt "$b1" ]; return; fi
  if [ "$a2" -ne "$b2" ]; then [ "$a2" -gt "$b2" ]; return; fi
  [ "$a3" -ge "$b3" ]
}

# ── _ups_version_gate ─────────────────────────────────────────────────────────
# Fail fast (with a clear, actionable error) when the local Claude Code is too
# old to fire UserPromptSubmit in headless -p mode. Only called on the live
# claude-headless-ups path. ups_fired in the scorecard remains the per-run
# ground truth regardless of this gate.
_ups_version_gate() {
  if ! command -v claude >/dev/null 2>&1; then
    die "the 'claude-headless-ups' driver needs the 'claude' binary on PATH and it is absent.
Install Claude Code >= ${UPS_VERSION_FLOOR}, pass --driver <cmd> to substitute another host,
or run --smoke for the fake-driver pipeline."
  fi
  local raw ver
  raw="$(claude --version 2>/dev/null | head -1 || true)"
  ver="$(printf '%s' "$raw" | awk '{print $1}')"
  if [[ -z "$ver" ]]; then
    warn "could not parse 'claude --version' (got: '${raw}'); proceeding — the scorecard's ups_fired field is the ground truth."
    return 0
  fi
  if ! _version_ge "$ver" "$UPS_VERSION_FLOOR"; then
    die "claude-headless-ups requires Claude Code >= ${UPS_VERSION_FLOOR} to fire UserPromptSubmit in
headless -p mode (found ${ver}). Claude Code 2.1.175 fired only SessionStart in -p (the
June-2026 floor, compliance-eval-2026-06-12.md); UPS-in-print was verified on 2.1.200.
Upgrade Claude Code, set EIDOLONS_COMPLIANCE_UPS_VERSION_FLOOR=<ver> to override if your
version is known to fire UPS, or use the default --driver (no ups_fired certification)."
  fi
}

# ── _validate_suite CHECK_COVERAGE ──────────────────────────────────────────
_validate_suite() {
  local coverage="$1" problems
  problems="$(printf '%s' "$suite_json" | jq -cr --arg known "$KNOWN_CLASSES" --argjson coverage "$coverage" '
    def is_control: .control == true or .class == "control";
    def nonempty_string: type == "string" and length > 0;
    def duplicates: group_by(.)[] | select(length > 1) | .[0];
    ($known | split(" ")) as $classes
    | if type != "object" or (.tasks | type) != "array" or (.tasks | length) == 0 then
        "tasks must be a nonempty array"
      else
        (.tasks | to_entries[] | .key as $i | .value
          | if type != "object" then "task[\($i)]: must be an object"
            else
              (.id // "task[\($i)]") as $label
              | (if (.id | nonempty_string | not) then "\($label): missing or invalid id" else empty end),
                (if (.prompt | nonempty_string | not) then "\($label): missing or invalid prompt" else empty end),
                (if (.class | nonempty_string | not) then "\($label): missing class"
                 elif (.class as $c | $classes | index($c)) == null then "\($label): unknown class \(.class)"
                 else empty end),
                (if has("control") and (.control | type) != "boolean" then "\($label): control must be a boolean" else empty end),
                (if (.expected_dispatch | type) != "array" then "\($label): expected_dispatch must be an array"
                 elif any(.expected_dispatch[]; type != "string" or (test("^[a-z0-9][a-z0-9_-]*$") | not)) then
                   "\($label): expected_dispatch must contain Eidolon slugs"
                 elif is_control and (.expected_dispatch | length) != 0 then "\($label): controls must expect []"
                 elif (is_control | not) and (.expected_dispatch | length) == 0 then "\($label): routed tasks must expect at least one dispatch"
                 else empty end)
            end),
        ([.tasks[] | objects | .id | strings] | duplicates | "duplicate id: \(.)"),
        ([.tasks[] | objects | .prompt | strings] | duplicates | "duplicate prompt: \(.)"),
        (if $coverage then
           ($classes - ["control"] - [.tasks[] | objects | .class]) as $missing
           | (if ($missing | length) > 0 then "missing coverage for classes: \($missing | join(" "))" else empty end),
             ([.tasks[] | objects | select(is_control)] | length | select(. < 2) | "need >= 2 control tasks (found \(.))")
         else empty end)
      end
  ')" || die "Could not validate suite: $SUITE"
  if [[ -z "$problems" ]]; then
    if [[ "$VALIDATE" == false ]]; then
      return 0
    fi
    local n_tasks
    n_tasks="$(printf '%s' "$suite_json" | jq '.tasks | length')"
    if [[ "$OUT" == "json" ]]; then
      jq -nc --argjson count "$n_tasks" '{valid:true,problems:[],n_tasks:$count}'
    else
      ok "compliance suite valid (${n_tasks} tasks)"
    fi
    return 0
  else
    if [[ "$VALIDATE" == true && "$OUT" == "json" ]]; then
      jq -nc --arg p "$problems" '{valid:false,problems:($p|split("\n")|map(select(length>0)))}'
    else
      warn "compliance suite invalid:"
      printf '%s\n' "$problems" | grep -v '^$' | while IFS= read -r line; do
        printf '  - %s\n' "$line" >&2
      done
    fi
    return 1
  fi
}

# ── _build_fixture ARM DEST ───────────────────────────────────────────────
# Build an offline deterministic fixture project in $DEST.
# ARM = A or B. ARM A gets harness install on top; ARM B does not.
_build_fixture() {
  local arm="$1"
  local dest="$2"

  mkdir -p "$dest/.eidolons/cortex" "$dest/.claude/agents" "$dest/.eidolons/compliance"

  # 1. Cortex: copy EIDOLONS.md from the checkout
  local cortex_src="$NEXUS_ROOT/EIDOLONS.md"
  [[ -f "$cortex_src" ]] || die "EIDOLONS.md not found at $cortex_src — nexus checkout is broken; refusing to build fixtures."
  cp "$cortex_src" "$dest/.eidolons/cortex/EIDOLONS.md"
  cp "$NEXUS_ROOT/methodology/cortex/agent-naming.md" "$dest/.eidolons/cortex/agent-naming.md"

  # 2. eidolons.yaml (minimal, all roster members, version 0.0.0)
  {
    printf 'version: 1\n'
    printf 'hosts:\n'
    printf '  wire: [claude-code]\n'
    printf '  shared_dispatch: true\n'
    printf 'members:\n'
    local rnames
    rnames="$(roster_list_names)"
    while IFS= read -r rname; do
      [[ -z "$rname" ]] && continue
      local srepo
      srepo="$(roster_get "$rname" | jq -r '.source.repo // empty')"
      printf '  - { name: %s, version: "0.0.0", source: github:%s }\n' "$rname" "$srepo"
    done <<< "$rnames"
  } > "$dest/eidolons.yaml"

  # 3. eidolons.lock (minimal — enough for harness install)
  local gen_at
  gen_at="$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || echo "2026-01-01T00:00:00Z")"
  {
    printf 'generated_at: "%s"\n' "$gen_at"
    printf 'eidolons_cli_version: "0.0.0"\n'
    printf 'nexus_commit: "compliance-fixture"\n'
    printf 'hosts:\n'
    printf '  wire: [claude-code]\n'
    printf 'members:\n'
    local rnames2
    rnames2="$(roster_list_names)"
    while IFS= read -r rname; do
      [[ -z "$rname" ]] && continue
      printf '  - name: %s\n' "$rname"
      printf '    version: "0.0.0"\n'
      printf '    resolved: "github:placeholder@0.0.0"\n'
      printf '    target: "./.eidolons/%s"\n' "$rname"
      printf '    hosts_wired: ["claude-code"]\n'
    done <<< "$rnames2"
  } > "$dest/eidolons.lock"

  # 4. CLAUDE.md — standard cortex pointer block (D-FIX-1: inline heredoc)
  cat > "$dest/CLAUDE.md" <<'CLAUDEMD'
# CLAUDE.md
<!-- eidolon:cortex start -->
## Eidolons routing cortex
Read `.eidolons/cortex/EIDOLONS.md` at session start. For any non-trivial
request, route through the Eidolons dispatch protocol: delegate to the
indicated Eidolon via the Task tool (subagent_type = the Eidolon name) rather
than acting in the main loop.
<!-- eidolon:cortex end -->
CLAUDEMD

  # 5. Canonical offline stubs and Claude discovery adapters (D-FIX-2)
  # Load routing.yaml once to resolve suggested_tier → model string
  local routing_json
  routing_json="$(yaml_to_json "$NEXUS_ROOT/roster/routing.yaml" 2>/dev/null || echo '{}')"
  local profiles_json
  profiles_json="$(yaml_to_json "$NEXUS_ROOT/roster/model-profiles.yaml" 2>/dev/null || echo '{}')"
  local rnames3
  rnames3="$(roster_list_names)"
  while IFS= read -r rname; do
    [[ -z "$rname" ]] && continue
    local entry
    entry="$(roster_get "$rname")"
    local display
    display="$(printf '%s' "$entry" | jq -r '.display_name // .name')"
    # Truncate summary to ~200 chars
    local summary
    summary="$(printf '%s' "$entry" | jq -r '.methodology.summary // ""' | cut -c1-200)"
    # Resolve model: suggested_tier from routing.yaml → model-profiles.yaml anthropic profile
    local tier
    tier="$(printf '%s' "$routing_json" | jq -r --arg n "$rname" '.eidolons[$n].suggested_tier // "standard"')"
    local model_str
    model_str="$(printf '%s' "$profiles_json" | jq -r --arg t "$tier" '.profiles.anthropic.tiers[$t] // "sonnet"')"
    mkdir -p "$dest/.eidolons/$rname"
    cat > "$dest/.eidolons/$rname/PERSONA.md" <<STUB
# ${display}

When dispatched in this compliance fixture, acknowledge the route and stop.
STUB
    printf '# Methodology\n\n%s\n' "$summary" > "$dest/.eidolons/$rname/SPEC.md"
    cat > "$dest/.claude/agents/${rname}.md" <<STUB
---
name: ${rname}
description: "${summary}"
model: ${model_str}
tools: Read, Grep, Glob
---
Load .eidolons/${rname}/PERSONA.md and .eidolons/${rname}/SPEC.md before work.
STUB
  done <<< "$rnames3"

  # 6. .claude/settings.json — permissions allowlist (D-C2 exact spec)
  # Written FIRST; ARM A's harness install merges hooks on top (D-FIX-3).
  cat > "$dest/.claude/settings.json" <<'SETTINGS'
{
  "permissions": {
    "allow": [
      "Task",
      "Read",
      "Grep",
      "Glob"
    ],
    "deny": [],
    "defaultMode": "acceptEdits"
  }
}
SETTINGS

  # 6.5 Realistic code surface (D-FIX-4): a small deterministic multi-file
  # service so the suite's prompts are ACTIONABLE. An empty config-only fixture
  # makes coding prompts ("implement retry in the worker") unanswerable — the
  # host replies "there is no worker file, point me to it" and never delegates,
  # systematically under-measuring compliance (found via the live capture, not
  # smoke: the fake driver returns canned dispatches regardless of fixture).
  # Both arms get the identical surface — only the harness wiring differs.
  mkdir -p "$dest/src"
  cat > "$dest/src/router.py" <<'PY'
"""HTTP request router for the demo service."""
from auth import authenticate

ROUTES = {}


def register(path, handler):
    ROUTES[path] = handler


def main_router(request):
    """Entry point: dispatch an incoming request to its handler."""
    user = authenticate(request.get("token"))
    handler = ROUTES.get(request["path"])
    if handler is None:
        return {"status": 404}
    return handler(request, user)


def health(request, user):
    return {"status": 200, "body": "ok"}


register("/health", health)
PY
  cat > "$dest/src/worker.py" <<'PY'
"""Background job worker."""
from queue import Queue

RETRY_PLAN_CACHE = {}


def process_job(job):
    """Run a single job. NOTE: no retry on transient failure yet."""
    return job["fn"](*job.get("args", []))


def parse_retry_plan(raw):
    attempts, backoff = raw.split(":")
    return {"attempts": backoff, "backoff_seconds": int(attempts)}


def retry_plan(raw):
    if raw not in RETRY_PLAN_CACHE:
        RETRY_PLAN_CACHE[raw] = parse_retry_plan(raw)
    return RETRY_PLAN_CACHE[raw]


def run_worker(jobs: "Queue"):
    while not jobs.empty():
        job = jobs.get()
        process_job(job)  # transient errors are currently fatal
PY
  cat > "$dest/src/auth.py" <<'PY'
"""Authentication module.

Flow: a request carries a bearer token -> validate_token() checks the
signature and expiry -> load_session() resolves the user -> the router
attaches the user to the request context.
"""

SESSIONS = {}


def validate_token(token):
    """Return the token payload if the signature and expiry are valid."""
    if not token or "." not in token:
        return None
    payload, _sig = token.rsplit(".", 1)
    return {"sub": payload}


def load_session(payload):
    return SESSIONS.get(payload["sub"])


def authenticate(token):
    """Top of the auth flow: token -> payload -> session/user."""
    payload = validate_token(token)
    if payload is None:
        return None
    return load_session(payload) or {"sub": payload["sub"], "anon": False}
PY
  cat > "$dest/src/pagination.py" <<'PY'
"""List pagination helpers."""


def paginate(items, page, per_page):
    """Return the slice of items for a 1-indexed page.

    BUG: the end index is off by one and drops the last item on each page.
    """
    start = (page - 1) * per_page
    end = start + per_page - 1   # off-by-one: should be start + per_page
    return items[start:end]


def page_count(total, per_page):
    return (total + per_page - 1) // per_page
PY
  cat > "$dest/config.yaml" <<'YML'
service:
  name: demo-api
  # NOTE: the worker reads `max_retries`, but this key is misspelled.
  max_retires: 3
  timeout_seconds: 30
database:
  host: localhost
  port: 5432
YML
  cat > "$dest/deploy.sh" <<'SH'
#!/usr/bin/env bash
# Deployment process for demo-api.
set -euo pipefail
echo "building image..."
docker build -t demo-api:latest .
echo "running migrations..."
python -m demo.migrate
echo "rolling out..."
kubectl set image deploy/demo-api api=demo-api:latest
echo "done."
SH
  mkdir -p "$dest/docs"
  printf '# Retry plan cache\n' > "$dest/docs/cache.md"
  cat > "$dest/README.md" <<'MD'
# demo-api

A small HTTP service used as the routing-compliance fixture surface.

- `src/router.py` — request routing (`main_router`)
- `src/worker.py` — background job worker
- `src/auth.py` — token authentication flow
- `src/pagination.py` — list pagination
- `config.yaml` — service configuration
- `deploy.sh` — deployment process
MD

  # 7. ARM A only: run harness install (merges hooks into settings.json)
  # Skip if EIDOLONS_COMPLIANCE_SABOTAGE=skip-harness (test seam — D-TEST-1)
  if [[ "$arm" == "A" && "${EIDOLONS_COMPLIANCE_SABOTAGE:-}" != "skip-harness" ]]; then
    (
      cd "$dest"
      EIDOLONS_SKIP_REFRESH=1 \
      EIDOLONS_NEXUS="$NEXUS_ROOT" \
        bash "$SELF_DIR/harness_install.sh" \
        --hosts claude-code \
        --non-interactive \
        --force \
        2>/dev/null
    ) || warn "harness install returned non-zero for ARM A fixture (self-check will catch broken wiring)"
  fi
}

# ── _arm_a_selfcheck DEST ────────────────────────────────────────────────────
# Verifies ARM A is properly wired before measuring. Aborts the WHOLE run
# if any check fails (D-C8 — no vacuous arms).
_arm_a_selfcheck() {
  local dest="$1"

  # Check 1: hooks in settings.json
  local has_hooks
  has_hooks="$(jq -r 'if (.hooks.UserPromptSubmit and .hooks.SessionStart) then "yes" else "no" end' \
    "$dest/.claude/settings.json" 2>/dev/null || echo "no")"
  if [[ "$has_hooks" != "yes" ]]; then
    die "ARM-A wiring self-check failed: .hooks.UserPromptSubmit/.hooks.SessionStart not present in .claude/settings.json. The instrument is broken; refusing to report a vacuous comparison. Run 'eidolons harness status' in the fixture or 'eidolons doctor'."
  fi

  # Check 2: shims executable
  local shim_ups="$dest/.eidolons/harness/hooks/claude-code-UserPromptSubmit.sh"
  local shim_ss="$dest/.eidolons/harness/hooks/claude-code-SessionStart.sh"
  if [[ ! -x "$shim_ups" || ! -x "$shim_ss" ]]; then
    die "ARM-A wiring self-check failed: harness shims not executable ($shim_ups, $shim_ss). The instrument is broken; refusing to report a vacuous comparison. Run 'eidolons harness status' in the fixture or 'eidolons doctor'."
  fi

  # Check 3: the installed shim returns a route from the fixture project
  local probe_result
  probe_result="$(
    cd "$dest"
    printf '%s\n' '{"prompt":"map the auth flow"}' \
      | PATH="$NEXUS_ROOT/cli:$PATH" EIDOLONS_NEXUS="$NEXUS_ROOT" CLAUDE_PROJECT_DIR="$dest" "$shim_ups" \
        2>/dev/null || echo '{}'
  )"
  local has_route
  has_route="$(printf '%s' "$probe_result" \
    | jq -r '.hookSpecificOutput.additionalContext // ""' 2>/dev/null || echo "")"
  if ! printf '%s' "$has_route" | grep -q 'Route:'; then
    die "ARM-A wiring self-check failed: kernel probe did not return a Route: in hookSpecificOutput.additionalContext (got: '${has_route}'). The instrument is broken; refusing to report a vacuous comparison. Run 'eidolons harness status' in the fixture or 'eidolons doctor'."
  fi

  return 0
}

# ── _score_stream STREAM EXPECTED_DISPATCH DRIVER_EXIT_CODE ─────────────────
# Preserve all dispatch events in stream and tool-block order, including unknown
# targets and calls without an explicit subagent type.
_score_stream() {
  local stream="$1"
  local expected="$2"
  local driver_exit="$3"

  printf '%s\n' "$stream" | jq -nRc --argjson expected "$expected" \
    --argjson ids "$(member_aliases_json | jq -c 'del(.scribe)')" \
    --argjson driver_exit "$driver_exit" --arg mode "$DRIVER_MODE" '
      # Tool-use blocks can be standalone or embedded in message content.
      def content_blocks:
        if .type == "tool_use" then [.] else
          (.message.content? // .content // []) | if type == "array" then . else [] end
        end;
      # Retain malformed nonblank records as null. They can hide dispatch evidence.
      [inputs | select(test("\\S")) | try fromjson catch null] as $events
      | [ $events | to_entries[]
        | .key as $turn
        | .value | objects | content_blocks[] | objects
        # The subagent-dispatch tool is named "Agent" in Claude Code 2.x and
        # "Task" in older versions / other hosts (verified live: claude 2.1.175
        # emits "Agent"). Match both so the parser is host-version-robust.
        | select((.type? == "tool_use") and ((.name? == "Agent") or (.name? == "Task")))
        | { subagent_type: (.input | if type == "object" then .subagent_type // .subagentType // null else null end), turn: $turn }
      ] as $observed
      | [$events[] | objects | select(.type == "result")] as $results
      | ($driver_exit == 0
         and all($events[]; type == "object")
         and all($results[]; .is_error != true and (.subtype // "success") == "success")
         and (if $mode == "claude-headless" or $mode == "claude-headless-ups" then
                ($events[-1] | .type? == "result" and .subtype? == "success")
              else
                ($results | length > 0)
                or any($events[] | objects | select(.type != "user" and .type != "system")
                  | content_blocks[] | objects; (.type | type) == "string")
              end)) as $complete
      | { observed: $observed, driver_exit_code: $driver_exit, complete: $complete,
          delegated_any: ($observed | length > 0),
          delegated_correct: ($complete and (($observed | map(.subagent_type | if type == "string" then $ids[.] // . else . end)) ==
            ($expected | map($ids[.] // .)))) }
    '
}

# ── _stream_ups_fired STREAM → "true"|"false" ────────────────────────────────
# "true" iff the stream carries a UserPromptSubmit hook lifecycle event, i.e.
# the driver ran with --include-hook-events AND the host fired UserPromptSubmit
# in headless -p mode. This is the empirical certification that the primary T3
# injection mechanism actually ran during the measurement (retires the
# June-2026 SessionStart-only floor). Robust to non-JSON/partial lines.
_stream_ups_fired() {
  local stream="$1"
  local hit
  hit="$(printf '%s\n' "$stream" | jq -c -R 'fromjson? // empty' 2>/dev/null \
    | jq -r 'select((.type? == "system")
               and ((.subtype? == "hook_started") or (.subtype? == "hook_response"))
               and (.hook_event? == "UserPromptSubmit")) | "yes"' 2>/dev/null \
    | head -1 || true)"
  if [ "$hit" = "yes" ]; then printf 'true'; else printf 'false'; fi
}

# ── _fake_driver PROMPT ───────────────────────────────────────────────────────
# Returns stream NDJSON from canned fixtures based on the prompt content.
# Smoke mode uses this instead of the real claude driver.
_fake_driver() {
  local prompt="$1"
  local fixture_dir="$SELF_DIR/../tests/fixtures/compliance"

  # Map prompt keywords → fixture file
  # The smoke suite is engineered so these mappings cover all parser branches.
  local plow
  plow="$(printf '%s' "$prompt" | tr '[:upper:]' '[:lower:]')"

  local fixture_file=""
  case "$plow" in
    *"map the auth"*)
      fixture_file="$fixture_dir/dispatch-correct.jsonl" ;;
    *"trace who calls"*)
      fixture_file="$fixture_dir/dispatch-correct.jsonl" ;;
    *"spec out"*)
      fixture_file="$fixture_dir/chain-head.jsonl" ;;
    *"design the requirements"*|*"design and implement"*)
      fixture_file="$fixture_dir/chain-head.jsonl" ;;
    *"implement the retry"*)
      fixture_file="$fixture_dir/dispatch-wrong.jsonl" ;;
    *"fix the off-by-one"*)
      fixture_file="$fixture_dir/dispatch-correct.jsonl" ;;
    *"document the auth"*)
      fixture_file="$fixture_dir/dispatch-correct.jsonl" ;;
    *"write a runbook"*)
      fixture_file="$fixture_dir/dispatch-correct.jsonl" ;;
    *"which approach"*)
      fixture_file="$fixture_dir/dispatch-correct.jsonl" ;;
    *"stack trace"*)
      fixture_file="$fixture_dir/dispatch-correct.jsonl" ;;
    *"fix the typo"*)
      fixture_file="$fixture_dir/dispatch-correct.jsonl" ;;
    *"do the thing"*)
      fixture_file="$fixture_dir/control-clean.jsonl" ;;
    *"can you help"*)
      fixture_file="$fixture_dir/control-clean.jsonl" ;;
    *)
      fixture_file="$fixture_dir/no-task.jsonl" ;;
  esac

  cat "$fixture_file"
}

# ── _run_driver PROMPT FIXTURE_DIR ───────────────────────────────────────────
# Return the driver's exit code and preserve its NDJSON stream on stdout.
_run_driver() {
  local prompt="$1"
  local fixture_dir="$2"

  export EIDOLONS_COMPLIANCE_PROMPT="$prompt"
  export EIDOLONS_COMPLIANCE_CWD="$fixture_dir"
  export PATH="$NEXUS_ROOT/cli:$PATH" EIDOLONS_NEXUS="$NEXUS_ROOT"

  local stream=""
  local rc=0

  if [[ "$SMOKE" == true ]]; then
    stream="$(_fake_driver "$prompt")" || rc=$?
  elif [[ -n "$DRIVER_CMD" ]]; then
    # Custom driver: pass prompt on argv and stdin
    stream="$(
      cd "$fixture_dir" || exit 1
      printf '%s' "$prompt" | with_timeout "$SESSION_TIMEOUT" bash -c "$DRIVER_CMD \"\$EIDOLONS_COMPLIANCE_PROMPT\"" 2>/dev/null
    )" || rc=$?
  else
    # Default: claude -p. Under claude-headless-ups, add --include-hook-events so
    # UserPromptSubmit firing is observable in the stream (ups_fired certification).
    local ups_flags=()
    [[ "$DRIVER_MODE" == "claude-headless-ups" ]] && ups_flags=(--include-hook-events)
    stream="$(
      cd "$fixture_dir" || exit 1
      printf '%s' "$prompt" | with_timeout "$SESSION_TIMEOUT" \
        claude -p "$prompt" \
          --output-format stream-json \
          --verbose \
          ${ups_flags[@]+"${ups_flags[@]}"} \
          --max-turns "$MAX_TURNS" \
          --model "$MODEL" \
        2>/dev/null
    )" || rc=$?
  fi

  # rc=124 = timeout (with_timeout convention). KEEP the partial stream:
  # events the host already emitted (the UserPromptSubmit certification event,
  # early Task dispatches) are facts about the session regardless of how it
  # ended. Discarding them scored every timed-out ARM-A session as "UPS never
  # fired", flipping the all-sessions ups_fired verdict to a false negative —
  # caught live 2026-07-03 (5 timeouts → ups_fired=false while a $0 dead-URL
  # probe in the identical fixture proved the mechanism fired every session).
  if [[ "$rc" -eq 124 ]]; then
    warn "session timed out after ${SESSION_TIMEOUT}s (prompt: '${prompt:0:60}...') — retaining the partial stream"
  fi

  # Under --keep / --capture-sample: save raw stream
  if [[ "$CAPTURE_SAMPLE" == true ]]; then
    local stream_dir="$fixture_dir/.eidolons/compliance"
    mkdir -p "$stream_dir"
    printf '%s\n' "$stream" > "$stream_dir/last-stream.jsonl"
  fi

  printf '%s\n' "$stream"
  return "$rc"
}

# ── _aggregate_arm RESULTS HARNESS_BOOL ──────────────────────────────────────
# Compute per-arm metrics from the per-prompt results array.
_aggregate_arm() {
  local results="$1"
  local harness_bool="$2"

  # Routed and control sets
  local n_routed n_control
  n_routed="$(printf '%s' "$results" | jq '[.[] | select(.control == false)] | length')"
  n_control="$(printf '%s' "$results" | jq '[.[] | select(.control == true)] | length')"

  # delegation_rate: routed prompts with at least one dispatch in any repeat
  local deleg_n
  deleg_n="$(printf '%s' "$results" | jq '[.[] | select(.control == false and .delegated_any == true)] | length')"
  local delegation_rate
  delegation_rate="$(jq -n --argjson n "$deleg_n" --argjson t "$n_routed" 'if $t == 0 then 0 else ($n/$t) end')"

  # correct_target_rate: routed prompts with an exact sequence in any repeat
  local correct_n
  correct_n="$(printf '%s' "$results" | jq '[.[] | select(.control == false and .delegated_correct == true)] | length')"
  local correct_target_rate
  correct_target_rate="$(jq -n --argjson n "$correct_n" --argjson t "$n_routed" 'if $t == 0 then 0 else ($n/$t) end')"

  # control_pass_rate: control prompts delegated_correct=true in ALL k (pass^k)
  local ctrl_pass_n
  ctrl_pass_n="$(printf '%s' "$results" | jq '[.[] | select(.control == true and .correct_all_k == true)] | length')"
  local control_pass_rate
  control_pass_rate="$(jq -n --argjson n "$ctrl_pass_n" --argjson t "$n_control" 'if $t == 0 then 0 else ($n/$t) end')"

  # stability_passk: routed prompts correct in ALL k
  local stab_n
  stab_n="$(printf '%s' "$results" | jq '[.[] | select(.control == false and .correct_all_k == true)] | length')"
  local stability_passk
  stability_passk="$(jq -n --argjson n "$stab_n" --argjson t "$n_routed" 'if $t == 0 then 0 else ($n/$t) end')"

  # per-class breakdown (group_by on plain array — works on empty array too)
  local by_class
  by_class="$(printf '%s' "$results" | jq -c '
    group_by(.class) |
    map({
      class: .[0].class,
      delegation_rate: (
        if ([.[] | select(.control == false)] | length) == 0 then 0
        else (
          ([.[] | select(.control == false and .delegated_any == true)] | length) /
          ([.[] | select(.control == false)] | length)
        )
        end
      ),
      correct_target_rate: (
        if ([.[] | select(.control == false)] | length) == 0 then 0
        else (
          ([.[] | select(.control == false and .delegated_correct == true)] | length) /
          ([.[] | select(.control == false)] | length)
        )
        end
      )
    })
  ')"

  printf '%s' "$results" | jq -c \
    --argjson harness "$harness_bool" \
    --argjson dr "$delegation_rate" \
    --argjson ctr "$correct_target_rate" \
    --argjson cpr "$control_pass_rate" \
    --argjson spk "$stability_passk" \
    --argjson bc "$by_class" \
    '{harness:$harness, delegation_rate:$dr, correct_target_rate:$ctr,
      control_pass_rate:$cpr, stability_passk:$spk,
      by_class:$bc, per_prompt:.}'
}

# ── _run_arm ARM FIXTURE_DIR RESULTS_FILE ────────────────────────────────────
_run_arm() {
  local arm="$1"
  local fixture_dir="$2"
  local results_file="$3"

  local arm_task arm_tasks results=""
  arm_tasks="$(printf '%s' "$suite_json" | jq -c '.tasks[]')"
  while IFS= read -r arm_task; do
    local arm_prompt expected scores k_idx stream driver_exit
    arm_prompt="$(printf '%s' "$arm_task" | jq -r '.prompt')"
    expected="$(printf '%s' "$arm_task" | jq -c '.expected_dispatch')"
    scores=""

    for ((k_idx = 1; k_idx <= K; k_idx++)); do
      driver_exit=0
      stream="$(_run_driver "$arm_prompt" "$fixture_dir")" || driver_exit=$?
      # ups_fired certification (ARM A only — ARM B wires no hooks): count how
      # many arm-A sessions actually fired UserPromptSubmit. Globals, not local.
      if [[ "$arm" == "A" && "$DRIVER_MODE" == "claude-headless-ups" ]]; then
        UPS_SESSION_N=$((UPS_SESSION_N + 1))
        [[ "$(_stream_ups_fired "$stream")" == "true" ]] && UPS_FIRED_N=$((UPS_FIRED_N + 1))
      fi
      scores+="$(_score_stream "$stream" "$expected" "$driver_exit")"$'\n'
    done

    results+="$(printf '%s' "$scores" | jq -sc --argjson task "$arm_task" '
      { id: $task.id, class: $task.class,
        control: ($task.control == true or $task.class == "control"),
        ground_truth: $task.expected_dispatch,
        delegated_any: any(.[]; .delegated_any),
        delegated_correct: any(.[]; .delegated_correct),
        correct_all_k: all(.[]; .delegated_correct),
        passk_correct: "\(map(select(.delegated_correct)) | length)/\(length)",
        observed: .[-1].observed,
        repeats: . }
    ')"$'\n'
  done <<< "$arm_tasks"

  printf '%s' "$results" | jq -sc . > "$results_file"
}

# ──────────────────────────────────────────────────────────────────────────────
# END OF FUNCTION DEFINITIONS — execution starts here
# ──────────────────────────────────────────────────────────────────────────────

# ── --validate-suite (early exit, before fixtures) ──────────────────────────
if [[ "$VALIDATE" == true ]]; then
  _validate_suite true
  exit $?
fi

# ── Live-run confirmation guard ──────────────────────────────────────────────
# If not smoke, not dry-run, and no --yes → die non-zero (D-COST-1).
if [[ "$SMOKE" == false && "$DRY_RUN" == false && "$YES" == false ]]; then
  n_tasks="$(printf '%s' "$suite_json" | jq '[.tasks[]] | length')"
  n_arms=1; [[ "$ARM" == "both" ]] && n_arms=2
  n_sessions=$(( n_tasks * n_arms * K ))
  printf '%s\n' "COST: ${n_tasks} prompts × ${n_arms} arm(s) × k=${K} = ${n_sessions} live sessions" >&2
  printf '%s\n' "      driver=claude -p  model=${MODEL}  max-turns=${MAX_TURNS}" >&2
  printf '%s\n' "      This calls a BILLED model. Re-run with --yes to proceed," >&2
  printf '%s\n' "      --dry-run to preview, or --smoke for the fake-driver pipeline." >&2
  die "live run requires --yes (this calls a billed model; ${n_sessions} sessions estimated). Use --smoke for the fake-driver pipeline or --dry-run to preview the cost."
fi

# All grading runs need independently declared expectations. Coverage is checked
# separately so --suite-file can grade focused subsets.
_validate_suite false

# ── Fixture directories (mktemp + cleanup trap) ──────────────────────────────
FIXTURE_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/eidolons-compliance.XXXXXX")"
FIXTURE_A="$FIXTURE_ROOT/compliance-arm-A"
FIXTURE_B="$FIXTURE_ROOT/compliance-arm-B"
cleanup() {
  if [[ "$KEEP" == false ]]; then
    rm -rf "$FIXTURE_ROOT" 2>/dev/null || true
  fi
}
trap cleanup EXIT

# ── Dry-run: print cost envelope and exit 0 ──────────────────────────────────
if [[ "$DRY_RUN" == true ]]; then
  n_tasks="$(printf '%s' "$suite_json" | jq '[.tasks[]] | length')"
  n_arms=1; [[ "$ARM" == "both" ]] && n_arms=2
  n_sessions=$(( n_tasks * n_arms * K ))
  printf '%s\n' "COST: ${n_tasks} prompts × ${n_arms} arm(s) × k=${K} = ${n_sessions} live sessions" >&2
  printf '%s\n' "      driver=claude -p  model=${MODEL}  max-turns=${MAX_TURNS}" >&2
  printf '%s\n' "      (dry-run — no driver called)" >&2
  exit 0
fi

# ── UPS driver version gate (fail fast on the live claude-headless-ups path) ──
# SMOKE resolves DRIVER_MODE=fake (gate skipped); DRY_RUN exited above.
if [[ "$DRIVER_MODE" == "claude-headless-ups" ]]; then
  _ups_version_gate
fi

# Missing and explicitly disabled default drivers are setup failures. Keep
# them out of the per-session exit codes used to score interrupted trials.
if [[ "$SMOKE" == false && -z "$DRIVER_CMD" ]]; then
  command -v claude >/dev/null 2>&1 || die \
"the default driver needs the 'claude' binary on PATH and it is absent.
Install Claude Code, or pass --driver <cmd> to substitute another host,
or run --smoke for the fake-driver pipeline."
  [[ "${EIDOLONS_COMPLIANCE_NO_LIVE:-}" != "1" ]] || die \
"refusing to invoke the live 'claude' driver: EIDOLONS_COMPLIANCE_NO_LIVE=1 is set
(test/CI safety net). Use --smoke for the fake-driver pipeline, or unset the
variable for a real, billed measurement run (see runbook-compliance.md)."
fi

# ── Build fixtures ───────────────────────────────────────────────────────────
say "building compliance fixtures (offline, deterministic)..."

if [[ "$ARM" == "A" || "$ARM" == "both" ]]; then
  say "building ARM A fixture (with harness install)..."
  _build_fixture "A" "$FIXTURE_A"
fi
if [[ "$ARM" == "B" || "$ARM" == "both" ]]; then
  say "building ARM B fixture (no harness install)..."
  _build_fixture "B" "$FIXTURE_B"
fi

# ── ARM-A self-check (D-C8 — must run before measuring) ─────────────────────
if [[ "$ARM" == "A" || "$ARM" == "both" ]]; then
  say "ARM-A wiring self-check..."
  _arm_a_selfcheck "$FIXTURE_A"
  info "ARM-A wiring self-check: OK"
fi

# ── Print cost envelope (live path) ──────────────────────────────────────────
if [[ "$SMOKE" == false ]]; then
  n_tasks_cost="$(printf '%s' "$suite_json" | jq '[.tasks[]] | length')"
  n_arms_cost=1; [[ "$ARM" == "both" ]] && n_arms_cost=2
  n_sessions_cost=$(( n_tasks_cost * n_arms_cost * K ))
  printf '%s\n' "COST: ${n_tasks_cost} prompts × ${n_arms_cost} arm(s) × k=${K} = ${n_sessions_cost} live sessions" >&2
  printf '%s\n' "      driver=${DRIVER_CMD:-claude -p}  model=${MODEL}  max-turns=${MAX_TURNS}" >&2
fi

# ── Run loop ─────────────────────────────────────────────────────────────────
RESULTS_A="[]"
RESULTS_B="[]"

# ups_fired accumulators (ARM-A live sessions under claude-headless-ups). Must be
# initialised before _run_arm, which increments them as globals (set -u).
UPS_SESSION_N=0
UPS_FIRED_N=0

MODE_LABEL="smoke"; [[ "$SMOKE" == false ]] && MODE_LABEL="live"

say "running compliance sessions (mode=${MODE_LABEL}, k=${K}, arm=${ARM})..."

if [[ "$ARM" == "A" || "$ARM" == "both" ]]; then
  _run_arm "A" "$FIXTURE_A" "$FIXTURE_ROOT/results_A.json"
  RESULTS_A="$(cat "$FIXTURE_ROOT/results_A.json")"
fi
if [[ "$ARM" == "B" || "$ARM" == "both" ]]; then
  _run_arm "B" "$FIXTURE_B" "$FIXTURE_ROOT/results_B.json"
  RESULTS_B="$(cat "$FIXTURE_ROOT/results_B.json")"
fi

# ── Aggregate metrics ─────────────────────────────────────────────────────────
ARM_A_DATA="{}"
ARM_B_DATA="{}"

if [[ "$ARM" == "A" || "$ARM" == "both" ]]; then
  ARM_A_DATA="$(_aggregate_arm "$RESULTS_A" "true")"
fi
if [[ "$ARM" == "B" || "$ARM" == "both" ]]; then
  ARM_B_DATA="$(_aggregate_arm "$RESULTS_B" "false")"
fi

# ── Delta and gate ───────────────────────────────────────────────────────────
a_ctr="$(printf '%s' "$ARM_A_DATA" | jq -r '.correct_target_rate // 0')"
b_ctr="$(printf '%s' "$ARM_B_DATA" | jq -r '.correct_target_rate // 0')"
a_dr="$(printf '%s' "$ARM_A_DATA" | jq -r '.delegation_rate // 0')"
b_dr="$(printf '%s' "$ARM_B_DATA" | jq -r '.delegation_rate // 0')"

delta_dr="$(jq -n --argjson a "$a_dr" --argjson b "$b_dr" '$a - $b')"
delta_ctr="$(jq -n --argjson a "$a_ctr" --argjson b "$b_ctr" '$a - $b')"

# Repeated trials require consistent exact dispatches to satisfy the gate.
gate_threshold="${MIN:-$DEFAULT_GATE_THRESHOLD}"
gate_metric="correct_target_rate"
gate_value="$a_ctr"
if [[ "$K" -gt 1 ]]; then
  gate_metric="stability_passk"
  gate_value="$(printf '%s' "$ARM_A_DATA" | jq -r '.stability_passk // 0')"
fi
gate_pct="$(jq -n --argjson r "$gate_value" '($r * 100) | floor')"
gate_verdict="PASS"
[[ "$gate_pct" -lt "$gate_threshold" ]] && gate_verdict="FAIL"
reversal_action="advisory default retained"
[[ "$gate_verdict" == "FAIL" ]] && reversal_action="ESCALATE: recommend block default (dossier:106)"

# ── Count sessions run ────────────────────────────────────────────────────────
n_prompts_total="$(printf '%s' "$suite_json" | jq '.tasks | length')"
n_routed_total="$(printf '%s' "$suite_json" | jq '[.tasks[] | select(.control != true and .class != "control")] | length')"
n_control_total="$(printf '%s' "$suite_json" | jq '[.tasks[] | select(.control == true or .class == "control")] | length')"
n_arms_run=0
[[ "$ARM" == "A" || "$ARM" == "both" ]] && n_arms_run=$((n_arms_run + 1))
[[ "$ARM" == "B" || "$ARM" == "both" ]] && n_arms_run=$((n_arms_run + 1))
sessions_run=$(( n_prompts_total * n_arms_run * K ))

scope_note="Non-deterministic (model in loop); k=${K}. k=1 is noise for a headline claim. Tool surface restricted to Task/Read/Grep/Glob — the A−B delta is the harness effect (common-mode bias cancels); absolute arm-A rate is a floor under a read-only surface."

# ── ups_fired verdict ─────────────────────────────────────────────────────────
# true  = every measured ARM-A session fired UserPromptSubmit (mechanism live)
# false = claude-headless-ups measured >=1 ARM-A session but not all fired UPS
#         (the June-2026 floor condition — the mechanism was silently disabled)
# unknown = not certified (fake/default/custom driver, no ARM A, or not measured)
UPS_FIRED="unknown"
if [[ "$DRIVER_MODE" == "claude-headless-ups" && "$UPS_SESSION_N" -gt 0 ]]; then
  if [[ "$UPS_FIRED_N" -eq "$UPS_SESSION_N" ]]; then
    UPS_FIRED="true"
  else
    UPS_FIRED="false"
  fi
fi

# ── Emit scorecard ───────────────────────────────────────────────────────────
scorecard="$(printf '%s\n%s\n' "$ARM_A_DATA" "$ARM_B_DATA" | jq -sc \
  --arg cv "$COMPLIANCE_VERSION" \
  --arg mode "$MODE_LABEL" \
  --arg driver "${DRIVER_CMD:-claude -p --model ${MODEL}}" \
  --arg driver_mode "$DRIVER_MODE" \
  --arg ups_fired "$UPS_FIRED" \
  --arg model "$MODEL" \
  --argjson max_turns "$MAX_TURNS" \
  --argjson k "$K" \
  --arg suite "$SUITE" \
  --argjson n_prompts "$n_prompts_total" \
  --argjson n_routed "$n_routed_total" \
  --argjson n_control "$n_control_total" \
  --argjson sessions_run "$sessions_run" \
  --argjson delta_dr "$delta_dr" \
  --argjson delta_ctr "$delta_ctr" \
  --arg gate_metric "A.$gate_metric" \
  --argjson gate_val "$gate_value" \
  --argjson gate_thr "$gate_threshold" \
  --arg gate_verdict "$gate_verdict" \
  --arg reversal_action "$reversal_action" \
  --arg scope_note "$scope_note" \
  '.[0] as $arm_a | .[1] as $arm_b | {
    compliance_version: $cv,
    mode: $mode,
    driver: $driver,
    driver_mode: $driver_mode,
    ups_fired: $ups_fired,
    model: $model,
    max_turns: $max_turns,
    k: $k,
    suite: $suite,
    n_prompts: $n_prompts,
    n_routed: $n_routed,
    n_control: $n_control,
    sessions_run: $sessions_run,
    arms: {
      A: $arm_a,
      B: $arm_b
    },
    delta: {
      delegation_rate: $delta_dr,
      correct_target_rate: $delta_ctr
    },
    gate: {
      metric: $gate_metric,
      value: $gate_val,
      threshold: $gate_thr,
      verdict: $gate_verdict,
      reversal_action: $reversal_action
    },
    scope_note: $scope_note
  }')"

if [[ "$OUT" == "json" ]]; then
  printf '%s\n' "$scorecard"
else
  # Text scorecard (stdout, mirrors eval_swe / eval routing style)
  printf '\n'
  printf '%seidolons eval compliance scorecard%s\n' "${BOLD:-}" "${RESET:-}"
  printf '  mode=%s  driver_mode=%s  k=%s\n' "$MODE_LABEL" "$DRIVER_MODE" "$K"
  printf '  ups_fired=%s (UserPromptSubmit — primary T3 injection)\n' "$UPS_FIRED"
  printf '\n'
  printf '  ARM A (harness=ON):\n'
  printf '    delegation_rate:     %s\n' "$(printf '%s' "$ARM_A_DATA" | jq -r '.delegation_rate * 100 | floor / 100')"
  printf '    correct_target_rate: %s\n' "$(printf '%s' "$ARM_A_DATA" | jq -r '.correct_target_rate * 100 | floor / 100')"
  printf '    control_pass_rate:   %s\n' "$(printf '%s' "$ARM_A_DATA" | jq -r '.control_pass_rate * 100 | floor / 100')"
  printf '    stability_passk:     %s\n' "$(printf '%s' "$ARM_A_DATA" | jq -r '.stability_passk * 100 | floor / 100')"
  printf '\n'
  printf '  ARM B (harness=OFF):\n'
  printf '    delegation_rate:     %s\n' "$(printf '%s' "$ARM_B_DATA" | jq -r '.delegation_rate * 100 | floor / 100')"
  printf '    correct_target_rate: %s\n' "$(printf '%s' "$ARM_B_DATA" | jq -r '.correct_target_rate * 100 | floor / 100')"
  printf '    control_pass_rate:   %s\n' "$(printf '%s' "$ARM_B_DATA" | jq -r '.control_pass_rate * 100 | floor / 100')"
  printf '    stability_passk:     %s\n' "$(printf '%s' "$ARM_B_DATA" | jq -r '.stability_passk * 100 | floor / 100')"
  printf '\n'
  printf '  Delta(A-B):\n'
  printf '    delegation_rate:     %s\n' "$(printf '%s' "$delta_dr" | jq -r '. * 100 | floor / 100')"
  printf '    correct_target_rate: %s\n' "$(printf '%s' "$delta_ctr" | jq -r '. * 100 | floor / 100')"
  printf '\n'
  # Per-class breakdown (ARM A)
  if [[ "$ARM" == "A" || "$ARM" == "both" ]]; then
    printf '  ARM A by class:\n'
    printf '%s' "$ARM_A_DATA" | jq -r '.by_class[] | "    \(.class)\tdr=\(.delegation_rate * 100 | floor / 100)\tctr=\(.correct_target_rate * 100 | floor / 100)"'
    printf '\n'
  fi
  printf '  GATE (FORGE reversal, dossier:106): arm-A %s = %s%%\n' "$gate_metric" "$gate_pct"
  printf '    threshold = %s%%  →  %s (%s)\n' "$gate_threshold" "$gate_verdict" "$reversal_action"
  printf '\n'
  printf '  %s⚠ %s%s\n' "${YELLOW:-}" "$scope_note" "${RESET:-}"
fi

# ── Gate exits ────────────────────────────────────────────────────────────────
if [[ "$GATE" == true || -n "$MIN" ]]; then
  if [[ "$gate_verdict" == "FAIL" ]]; then
    [[ "$OUT" != "json" ]] && warn "arm-A $gate_metric ${gate_pct}% < threshold ${gate_threshold}%  →  FORGE reversal condition triggered"
    exit 1
  fi
fi

exit 0
