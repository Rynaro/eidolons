#!/usr/bin/env bash
# cli/src/harness_hook.sh — hook-mode adapter for 'eidolons run --hook <host>'
# ═══════════════════════════════════════════════════════════════════════════
#
# Called by run.sh when --hook <host> is present. Wraps the routing artifact
# in the host-dialect hook JSON and writes it to stdout.
#
# Stdout contract:
#   - Non-trivial routing: valid JSON with hookSpecificOutput.hookEventName
#     and hookSpecificOutput.additionalContext (≤1000 tokens).
#   - Trivial / no-route / session-start absent: EMPTY stdout.
#   - Any error: EMPTY stdout, exit 0. (fail-open invariant)
#
# Called with env vars set by run.sh:
#   HOOK_HOST         — claude-code | codex
#   HOOK_MODE         — run | session_start
#   ARTIFACT_JSON     — routing artifact JSON (from run.sh kernel); empty for session_start
#   HOOK_EVENT_NAME   — UserPromptSubmit | SessionStart
#   PROMPT            — original prompt (for annotation in additionalContext)
#   HOOK_STDIN_INPUT  — projected telemetry only, never the MCP response
#
# Bash 3.2 safe: no declare -A, no ${var,,}, no readarray, no &>>.

set -euo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$SELF_DIR/lib.sh"
# shellcheck disable=SC1091
. "$SELF_DIR/lib_context.sh"

# ── ESL forcing-function helpers (M1 + M2) ────────────────────────────────────
# Pure file reads (jq / grep / glob / awk) — NO docker, NO network. Each is
# fail-open: any error degrades to "absent"/"advisory"/empty so the caller's
# existing fail-open wrapper (`_main 2>/dev/null || true`) never breaks a
# session. Opt-in is enforced by _esl_tonberry_present (modeled on the
# crystalium tonberry-in-BOTH gate at cli/src/memory.sh:117-129).

# _esl_tonberry_present [ROOT] — 0 iff tonberry is in BOTH .mcp.json AND the lock.
_esl_tonberry_present() {
  local root="${1:-$(pwd)}"
  [ -f "$root/.mcp.json" ] || return 1
  jq -e '.mcpServers.tonberry' "$root/.mcp.json" >/dev/null 2>&1 || return 1
  [ -f "$root/eidolons.mcp.lock" ] || return 1
  grep -q "name: tonberry" "$root/eidolons.mcp.lock" 2>/dev/null || return 1
  return 0
}

# _esl_enforcement_mode [ROOT] — echo "block" or "advisory" (default advisory).
# Reads the `enforcement:` field from the tonberry lock entry via a small awk
# state machine (no yq dependency; the `enforcement_*` siblings do not match the
# anchored `^    enforcement:` line). Absent / unrecognized ⇒ advisory.
_esl_enforcement_mode() {
  local root="${1:-$(pwd)}"
  local lock="$root/eidolons.mcp.lock"
  local mode=""
  if [ -f "$lock" ]; then
    mode="$(awk '
      /^  - name: tonberry$/ { in_t=1; next }
      /^  - name: / { in_t=0 }
      in_t && /^    enforcement:/ {
        v=$2; gsub(/"/, "", v); print v; exit
      }
    ' "$lock" 2>/dev/null || true)"
  fi
  case "$mode" in
    block)    printf 'block' ;;
    *)        printf 'advisory' ;;
  esac
}

# _esl_inflight_change [ROOT] — echo "CHANGE_ID STATUS" for the first
# .spectra/changes/*/change.json whose status != archived; empty if none.
# Filters on status (not folder location) to be robust to both the MOVE and the
# tombstone archive layouts (spec OQ-4).
_esl_inflight_change() {
  local root="${1:-$(pwd)}"
  local f st cid
  for f in "$root"/.spectra/changes/*/change.json; do
    [ -f "$f" ] || continue
    st="$(jq -r '.status // ""' "$f" 2>/dev/null || echo "")"
    [ -n "$st" ] || continue
    [ "$st" = "archived" ] && continue
    cid="$(jq -r '.change_id // ""' "$f" 2>/dev/null || echo "")"
    [ -n "$cid" ] || continue
    printf '%s %s' "$cid" "$st"
    return 0
  done
  return 0
}

# _esl_render_block MODE RESUME — render the SessionStart ESL block (<=500 chars).
# MODE: "block" ⇒ "MUST"; anything else ⇒ "SHOULD". RESUME: "id status" or empty.
# Always names the trivial escape. The heading is the spec-fixed literal.
_esl_render_block() {
  local mode="$1"
  local resume="${2:-}"
  local imperative="SHOULD"
  [ "$mode" = "block" ] && imperative="MUST"
  printf '## ESL — spec lifecycle in effect\n'
  printf 'This project runs ESL (tonberry). You %s open a change before editing: mcp__tonberry__propose -> right_size. Trivial fixes -> Kupo / no-spec.' "$imperative"
  if [ -n "$resume" ]; then
    local rid rst
    rid="${resume%% *}"
    rst="${resume#* }"
    printf '\nRESUME: in-flight change %s (%s) — finish it before opening a new one.' "$rid" "$rst"
  fi
}

# ── ECM P1 (context-lifecycle kernel) helpers (T-F) ───────────────────────
# Pure reads + a bounded 'eidolons memory preflight' reuse. Fail-open: any
# absence/error degrades to an empty string, never breaks the caller.

# context_load_project and context_pins_reminder are shared with the installer
# via lib_context.sh. A missing or disabled context block is byte-silent.

# _ecm_handoff_digest — lifted to lib.sh (shared with harness_install.sh's
# copilot install-time snapshot, ecm-p2-host-adapters drift fix). Both files
# source lib.sh at the top; the function is used here unchanged.

# ── atlas-aci auto-sync (harness step) ─────────────────────────────────────
# File reads, an index-directory preparation, and one bounded `docker run -d` spawn (plus an occasional bounded
# `docker rm` reconcile — see Strategy D below). Fires on BOTH SessionStart
# and UserPromptSubmit (spec §"Behaviour") so the code-graph converges on the
# working tree within ~one turn of any edit. On by default; opt-out only.
# Never touches stdout (the caller redirects this call to /dev/null) and
# never raises — every gate failure is a silent `return 0`, on top of the
# outer `_main 2>/dev/null || true` fail-open wrapper.

# _atlas_autosync [ROOT] — silent no-op unless ALL hold:
#   1. atlas-aci is wired: .mcpServers["atlas-aci"] in ROOT/.mcp.json (AC-1).
#   2. Not disabled: ROOT/eidolons.yaml .harness.atlas_sync.enabled != false.
#      Absent block/key/file => enabled (opt-out, the inverse of ECM's
#      opt-in context_load_project above) (AC-2).
#   3. docker is on PATH (AC-5).
# When all hold, reuses the EXACT pinned image digest AND the EXACT
# eidolons.project slug from atlas-aci's OWN `serve` args in .mcp.json —
# never resolves/recomputes either independently (AC-3). A different digest
# can produce a different SCHEMA_EPOCH DB that `serve` then rejects with
# INDEX_UNAVAILABLE; a different slug would diverge the sync container's
# eidolons.project label from the serve container's, breaking
# `docker ps --filter label=...` grouping. Absent label (older wiring) is a
# fail-open no-op rather than guessing a slug from a different helper
# (memory_probe_project_slug / project_slug are for OTHER surfaces and can
# disagree with the mcp-install slug baked into .mcp.json).
# Spawns `docker run --rm -d --pull=never` (detached, returns immediately —
# AC-5) with /repo read-only, only its real .atlas directory writable, and
# networking disabled. Atlas-ACI 3.1.0 bundles its parsers and works offline;
# older images that fetch parsers dynamically may fail to index offline and
# should be upgraded, rather than granting this background process network access.
# `--user "$(id -u):$(id -g)"` (R3) is also necessary: the
# image runs as user `atlas`, and a host `.atlas/` created 1000:1000 mode 755
# makes an unmatched-UID container die on `.atlas/.index.lock` with EACCES —
# the index then never builds and every atlas-aci query returns
# INDEX_UNAVAILABLE. --user makes the container's write UID match the host
# directory's owner, mirroring the tonberry/atomos MCP entries in .mcp.json
# which already carry the same flag for the same reason.
# --pull=never is load-bearing for AC-5, not cosmetic: `-d` only defers the
# CONTAINER's lifetime, not image ACQUISITION — a plain `docker run -d` on a
# not-yet-local image pulls synchronously in the foreground before ever
# detaching, blocking the prompt path on a multi-hundred-MB pull. With
# --pull=never, an absent-locally image makes `docker run` fail FAST instead
# (`|| true` -> silent no-op) rather than pulling. In normal operation the
# image IS already local, because `serve` runs from the same digest the user
# is already using — so --pull=never never removes real functionality, it
# only removes the possibility of a foreground pull blocking a turn.
#
# Dedup — Strategy D: spawn-first, reconcile-on-collision, `docker rm`
# (never `-f`) (FORGE decision, confidence 0.86; see
# .spectra/changes/fix-ecm-meter-race-atlas-sync/spec.md). The PRIOR
# implementation probed with `docker ps -a` first — but `-a` matches
# non-running containers too, and `with_timeout`'s `kill -9` landing on
# `docker run -d` mid-create leaves exactly that: a `Created` orphan that
# `--rm` never reaps (it only cleans up containers that actually STARTED).
# Two such orphans made the `-a` probe match unconditionally, permanently
# skipping the reindex. `docker run --name` IS the dedup gate now — the only
# *atomic* test-and-set Docker exposes (the daemon serialises name
# allocation at container-create time) — so we act first and read the
# failure instead of check-then-act. `_atlas_sync_spawn` (below) issues that
# `docker run`; it is defined ONCE and called from both the first attempt and
# the post-reap retry so they stay byte-identical (a retry that silently
# drifted from the first attempt could spawn a differently-configured
# indexer). On success (rc=0) or a with_timeout kill (rc=124, daemon
# wedged) we return immediately — rc=124 must NOT retry this turn, because a
# retry against a still-wedged daemon just re-times-out and mints a SECOND
# orphan; any orphan actually minted is reaped next turn by the branch below.
# Any OTHER failure is read as a name collision and disambiguated with a
# single `docker rm "$cname"` — deliberately NOT `rm -f`: the daemon REFUSES
# to remove a container that is currently `running`, so that one exit code
# separates "a legitimate in-flight reindex — leave it alone" (rm fails,
# R5/C5) from "a wedged `Created`/`Exited` orphan — reap it" (rm succeeds,
# R4/C4) with no state parsing (`{{.State}}`) and no staleness clock. `-f`
# would re-arm a check-then-act race (it can SIGKILL a healthy in-flight
# indexer between a stale read and the removal) and was rejected for exactly
# that reason. If `rm` succeeds, whoever reaped the name is OBLIGATED to
# respawn (R4) — skipping the respawn after a successful reap can leave ZERO
# indexers running when two hooks raced on the same wedged orphan.
#
# Timeout split (R9 fail-open, unchanged budget): reconcile (`docker rm`)
# keeps the 1.5s hot-path bound (EIDOLONS_ATLAS_SYNC_TIMEOUT_S, mirrors
# lib_context.sh's ECM_MEMORY_TIMEOUT_S) because it is cheap and rare — it
# only runs on an actual name collision. The SPAWN gets a separate 3s bound
# (EIDOLONS_ATLAS_SYNC_SPAWN_TIMEOUT_S) because 1.5s sits *inside* the normal
# container-create latency distribution on a cold daemon; bounding the
# common-case spawn at the old 1.5s made IT the orphan factory the dedup
# logic then had to work around. Deleting the `ps` probe buys back that
# budget: worst case is unchanged (rm 1.5s + spawn 3s bound the SAME 4.5s the
# old ps-then-run pair could already reach), while the common case HALVES
# from 2 docker calls (ps + run) to 1 (run only).
#
# Both docker calls are wrapped in `with_timeout` (lib.sh:616, already in
# scope — this file sources lib.sh at the top) rather than a hand-rolled
# timeout(1)-or-background-watcher idiom: with_timeout is the ONE
# bash-3.2-safe timeout idiom this repo already uses repo-wide (lib_context
# .sh's per-turn meter refresh, memory.sh's preflight, canary, doctor,
# release) and its FD-hygiene fix (lib.sh:607-615) is exactly what keeps a
# `$(with_timeout ...)` capture from blocking on an orphaned timer.
#
# cwd bound (documented, not fixed here): the mount root is the hook's cwd,
# which every wired host (claude-code/codex/copilot) sets to the project
# root before invoking the shim — see the SPEC/README note on the one known
# nested-workspace edge (a different, also-atlas-aci-wired project root as
# cwd would reindex THAT tree instead; not solved by this change).

# _atlas_sync_spawn CNAME SLUG ROOT IMAGE_REF SECS — one bounded, detached
# `docker run` of the reindex container. Defined ONCE: the first attempt and
# the post-reap retry MUST stay byte-identical or the retry can spawn a
# differently-configured indexer.
#
# Remaining args are the resource flags lifted verbatim from atlas-aci's own
# `serve` argv (--cpus/--memory/--memory-swap/--pids-limit), so the indexer
# runs under the same per-container ceiling as the server it feeds.
_atlas_sync_spawn() {
  local cname="$1" slug="$2" root="$3" image_ref="$4" secs="$5"
  shift 5
  with_timeout "$secs" docker run --rm -d --pull=never --network none --read-only \
    --name "$cname" \
    --label "eidolons.project=${slug}" \
    --label "eidolons.mcp=atlas-aci" \
    --label "eidolons.scope=sync" \
    --user "$(id -u):$(id -g)" \
    "$@" \
    -v "${root}:/repo:ro" \
    -v "${root}/.atlas:/repo/.atlas" \
    --cap-drop ALL --security-opt no-new-privileges \
    "$image_ref" \
    index --repo /repo --since auto >/dev/null 2>&1
}

# _atlas_sync_limits MCP_JSON — print atlas-aci's resource flag/value pairs,
# one token per line, from its .mcp.json argv (empty when unlimited).
_atlas_sync_limits() {
  jq -r '(.mcpServers["atlas-aci"].args // []) as $a
    | range(0; ($a | length) - 1) as $i
    | select($a[$i] == "--cpus" or $a[$i] == "--memory"
             or $a[$i] == "--memory-swap" or $a[$i] == "--pids-limit")
    | $a[$i], $a[$i + 1]' "$1" 2>/dev/null
}

_atlas_autosync() {
  local root="${1:-$(pwd)}"
  local mcp="$root/.mcp.json"

  # Gate 1 (AC-1): atlas-aci must be wired.
  [ -f "$mcp" ] || return 0
  jq -e '.mcpServers["atlas-aci"]' "$mcp" >/dev/null 2>&1 || return 0

  # Gate 2 (AC-2): opt-out. Absent block/key/file => enabled. Mirrors the
  # has("enabled") idiom (not `// true`, which would also fire on an
  # explicit `false` — jq's `//` treats `false` as substitutable).
  if [ -f "$root/eidolons.yaml" ]; then
    local _atlas_sync_enabled
    _atlas_sync_enabled="$(yaml_to_json "$root/eidolons.yaml" 2>/dev/null \
      | jq -r '(.harness.atlas_sync // {}) | if has("enabled") then (.enabled | tostring) else "true" end' 2>/dev/null || echo true)"
    [ "$_atlas_sync_enabled" = "false" ] && return 0
  fi

  # Gate 3 (AC-5): docker must be on PATH — fail open otherwise.
  command -v docker >/dev/null 2>&1 || return 0

  # Reuse the exact pinned digest + eidolons.project slug (see header note).
  local image_ref slug
  image_ref="$(jq -r '(.mcpServers["atlas-aci"].args // [])[]
    | select(startswith("ghcr.io/") and contains("@sha256:"))' "$mcp" 2>/dev/null | head -1)"
  [ -n "$image_ref" ] || return 0
  slug="$(jq -r '(.mcpServers["atlas-aci"].args // [])[]
    | select(startswith("eidolons.project="))' "$mcp" 2>/dev/null | head -1)"
  slug="${slug#eidolons.project=}"
  [ -n "$slug" ] || return 0

  # Do not follow a symlink outside the project when granting write access.
  [ ! -L "$root/.atlas" ] || return 0
  mkdir -p "$root/.atlas" 2>/dev/null || return 0
  [ -d "$root/.atlas" ] && [ ! -L "$root/.atlas" ] || return 0

  # Same naming convention as the session containers (cli/src/mcp_launch.sh):
  # eidolons-<project>-<mcp>-<role>. One indexer per project (AC-4 dedup key).
  local cname="eidolons-${slug}-atlas-aci-sync"

  local _atlas_limits=() _tok
  while IFS= read -r _tok; do
    [ -n "$_tok" ] && _atlas_limits+=("$_tok")
  done < <(_atlas_sync_limits "$mcp")

  # Per-call budgets (s) — see header note (Strategy D's timeout split).
  # Overridable for tests / unusually slow hosts.
  local _atlas_sync_timeout="${EIDOLONS_ATLAS_SYNC_TIMEOUT_S:-1.5}"
  local _atlas_spawn_timeout="${EIDOLONS_ATLAS_SYNC_SPAWN_TIMEOUT_S:-3}"

  local _atlas_rc=0
  _atlas_sync_spawn "$cname" "$slug" "$root" "$image_ref" "$_atlas_spawn_timeout" \
    ${_atlas_limits[@]+"${_atlas_limits[@]}"} || _atlas_rc=$?

  # rc=0 -> spawned (COMMON CASE: exactly ONE docker call).
  # rc=124 -> with_timeout fired; daemon is wedged. Do NOT reconcile or retry
  #           this turn (a retry re-times-out and mints a SECOND orphan). Any
  #           orphan minted is reaped next turn by the branch below.
  if [ "$_atlas_rc" -eq 0 ] || [ "$_atlas_rc" -eq 124 ]; then
    return 0
  fi

  # Fast failure on a responsive daemon — dominant cause is a name collision.
  # `docker rm` (deliberately NOT `rm -f`) disambiguates daemon-side in one call:
  #   running namesake -> daemon REFUSES -> rc!=0 -> return, touch nothing (C5).
  #   Created/Exited orphan -> removed -> name freed -> respawn (C4 self-heal).
  #   no such container (image absent / daemon down) -> rc!=0 -> no-op. Correct.
  with_timeout "$_atlas_sync_timeout" docker rm "$cname" >/dev/null 2>&1 || return 0

  # INVARIANT: rm-success => respawn. Whoever reaps the name is OBLIGATED to
  # take it, or concurrent hooks can leave zero indexers running.
  _atlas_sync_spawn "$cname" "$slug" "$root" "$image_ref" "$_atlas_spawn_timeout" \
    ${_atlas_limits[@]+"${_atlas_limits[@]}"} || true

  return 0
}

# ── Fail-open wrapper: any unhandled error → empty stdout, exit 0 ──────────
# We use a subshell pattern so errors inside _main don't reach the caller.
_main() {

  local hook_host="${HOOK_HOST:-}"
  local hook_mode="${HOOK_MODE:-run}"
  local event_name="${HOOK_EVENT_NAME:-UserPromptSubmit}"
  local artifact_json="${ARTIFACT_JSON:-}"

  if [[ -z "$hook_host" ]]; then
    return 0  # misconfigured — fail-open
  fi

  # ── atlas-aci auto-sync (AC-6): fires on BOTH SessionStart and
  # UserPromptSubmit, independent of routing decision/mode — the whole point
  # is a per-turn background reindex regardless of whether a route occurs.
  # Output-silent (redirected) and error-silent (`|| true`) on top of its own
  # internal fail-open gates.
  if [[ "$event_name" == "SessionStart" || "$event_name" == "UserPromptSubmit" ]]; then
    _atlas_autosync >/dev/null 2>&1 || true
  fi

  # ── SessionStart mode: emit cortex digest ────────────────────────────────
  if [[ "$hook_mode" == "session_start" ]]; then
    local cortex_file=".eidolons/cortex/EIDOLONS.md"
    if [[ ! -f "$cortex_file" ]]; then
      return 0  # absent → empty stdout per AC-R1-3
    fi

    # Share the marker-safe, bounded routing digest with Cursor sync.
    local cortex_digest
    cortex_digest="$(cortex_digest "$cortex_file")"

    if [[ -z "$cortex_digest" ]]; then
      return 0
    fi

    # ── Memory pre-flight (GAP-2): append crystalium recall digest ──────────
    # Runtime-gated: 'memory preflight' self-skips (empty stdout) when
    # crystalium is absent from .mcp.json / eidolons.mcp.lock, or docker is
    # unavailable, or on any error/timeout. NEVER blocks: failure = empty.
    local mem_digest=""
    local _mem_bin=""
    if _mem_bin="$(command -v eidolons 2>/dev/null)"; then
      mem_digest="$("$_mem_bin" memory preflight 2>/dev/null || true)"
    else
      _mem_bin="${EIDOLONS_HOME:-$HOME/.eidolons}/nexus/cli/eidolons"
      if [[ -x "$_mem_bin" ]]; then
        mem_digest="$("$_mem_bin" memory preflight 2>/dev/null || true)"
      fi
    fi
    local mem_heading="" esl_block="" ecm_block=""
    if [[ -n "$mem_digest" ]]; then
      mem_heading=$'\n\n## Prior project memory (CRYSTALIUM recall)\n'
      mem_heading+="Lines tagged [skill/...] are verified procedural skills — prefer invoking them over re-deriving the procedure."
      mem_heading+=$'\n'
    fi

    # ── ESL forcing-function arm (M1): inject the "open a change" preflight ───
    # Opt-in: only when tonberry is in BOTH .mcp.json AND the lock. Reads only
    # (no .mcp.json write → G-NOCHURN; no docker). Appended into the SAME payload
    # AFTER the memory block; the jq emit below is unchanged. Fail-open: any
    # error in a helper degrades to no ESL block, so the cortex+memory still emit.
    if _esl_tonberry_present; then
      local esl_mode esl_resume
      esl_mode="$(_esl_enforcement_mode)"
      esl_resume="$(_esl_inflight_change)"
      esl_block="$(_esl_render_block "$esl_mode" "$esl_resume")"
      if [[ -n "$esl_block" ]]; then
        esl_block=$'\n\n'"$esl_block"
      fi
    fi

    # ── ECM P1 (T-F): context-policy block — pin re-inject + handoff digest ──
    # Opt-in (P0-1/AC-15): only when THIS project's eidolons.yaml declares a
    # 'context:' block — the nexus-shipped roster/pins.yaml is config, not a
    # per-project signal. The SessionStart matcher already covers every
    # source (startup|resume|clear|compact, FINDING-008) — pin naming and
    # handoff recall are idempotent and harmless on any cold start, so this
    # fires on all four sources rather than gating narrowly on
    # source=="compact" (a superset of the literal "post-compact only"
    # reading, never a narrower one; no stdin payload is read in
    # session_start mode today to discriminate source).
    if context_load_project; then
      local ecm_pins ecm_handoff
      ecm_pins="$(context_pins_reminder)"
      ecm_handoff="$(_ecm_handoff_digest)"
      if [[ -n "$ecm_pins" || -n "$ecm_handoff" ]]; then
        ecm_block="## Context policy"
        [[ -n "$ecm_pins" ]] && ecm_block="${ecm_block}
Pins (must survive compaction/handoff): ${ecm_pins}."
        [[ -n "$ecm_handoff" ]] && ecm_block="${ecm_block}
Prior session handoff (session_handoff): ${ecm_handoff}"
        ecm_block=$'\n\n'"$ecm_block"
      fi
    fi

    # One 4,000-character envelope across all blocks. Reserve space for
    # lifecycle rules and pins before spending the remainder on recall.
    # Slice Unicode strings once, never line-by-line or mid-codepoint.
    jq -n --arg host "$hook_host" --arg core "$cortex_digest" \
      --arg esl "$esl_block" --arg ecm "$ecm_block" \
      --arg heading "$mem_heading" --arg memory "$mem_digest" '
      # The cortex CI budget is 850 tokens at three characters per token.
      # Reserve this much first, then fit policy and any remaining cortex.
      ($core[:2550] | length) as $reserved
      | (($esl + $ecm)[:4000 - $reserved]) as $policy
      | $core[:4000 - ($policy | length)] as $routing
      | (4000 - (($routing + $policy + $heading) | length)) as $room
      | (if $room > 0 then $heading + $memory[:$room] else "" end) as $recall
      | ($routing + $recall + $policy) as $ctx
      | if $host == "cursor" then {additional_context: $ctx}
        else {hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $ctx}} end'
    return 0
  fi

  # ── PostToolUse mode (ECM P1, T-F): meter refresh; inject ONLY on a zone
  # transition (evidence C6). Most firings are silent, cheap sidecar
  # refreshes — no injection, no cost to the cache-discipline C-1/C-4 rules.
  if [[ "$hook_mode" == "post_tool_use" ]]; then
    context_load_project || return 0  # opt-in gate (P0-1/AC-15)
    local ptu_stdin="${HOOK_STDIN_INPUT:-}"
    [[ -n "$ptu_stdin" ]] || return 0

    local ecm_bin=""
    if ecm_bin="$(command -v eidolons 2>/dev/null)"; then
      :
    else
      ecm_bin="${EIDOLONS_HOME:-$HOME/.eidolons}/nexus/cli/eidolons"
      [[ -x "$ecm_bin" ]] || return 0
    fi

    # Compare the session IDs on both sides of the refresh. Use the returned
    # sample directly, since another session can replace meter.json at any time.
    local meter_path=".eidolons/.context/meter.json" previous=null
    if [[ -f "$meter_path" ]]; then
      previous="$(jq -cse 'select(length == 1) | .[0] | objects | {session_id, zone}' \
        "$meter_path" 2>/dev/null)" || previous=null
    fi
    printf '%s' "$ptu_stdin" | "$ecm_bin" context status --stdin --json 2>/dev/null \
      | jq --argjson prev "$previous" '
        def zone: if . == "green" or . == "amber" or . == "red" or . == "critical"
                  then . else "unknown" end;
        (if $prev.session_id == .session_id then ($prev.zone | zone) else "unknown" end) as $old
        | (.zone | zone) as $new | select($new != $old)
        | {hookSpecificOutput: {hookEventName: "PostToolUse",
            additionalContext: "Context zone changed: \($old) -> \($new)."}}' || true
    return 0
  fi

  # ── UserPromptSubmit mode: wrap routing artifact ──────────────────────────
  if [[ -z "$artifact_json" ]]; then
    return 0  # no artifact — fail-open
  fi
  if jq -e '.routing_mode == "preview"' <<< "$artifact_json" >/dev/null 2>&1; then
    return 0
  fi

  local decision
  decision="$(printf '%s' "$artifact_json" | jq -r '.decision // "clarify"' 2>/dev/null || echo "clarify")"

  # ── No-route: surface the clarification instead of dead-ending silently ────
  # Historically this branch returned 0 and injected NOTHING. That made a
  # below-tau prompt indistinguishable from a healthy one: the host received no
  # routing context, worked the prompt inline, and no Eidolon was ever invoked
  # — while the kernel's own `clarification_request` was computed and discarded.
  # A dead router looked exactly like a quiet one (cf. the fail-open-hides-dead-
  # kernels failure mode). Emitting the clarification makes the miss OBSERVABLE.
  # Fail-open preserved: absent/empty clarification_request → empty stdout,
  # exactly the previous behaviour.
  if [[ "$decision" == "clarify" ]]; then
    local clarify_text approval_text
    clarify_text="$(printf '%s' "$artifact_json" \
      | jq -r '.clarification_request // ""' 2>/dev/null || echo "")"
    [[ -n "$clarify_text" ]] || return 0

    # Conversational turns ("thanks, that looks good") are ALSO decision=clarify
    # and must stay silent — surfacing a clarification there would nag on every
    # acknowledgement (R1-AC2). Discriminate on work-intent: a prompt carrying a
    # build/investigate marker that STILL failed to route is a genuine recall
    # hole worth showing; a prompt carrying none is just chat. This is a
    # visibility heuristic, deliberately NOT a routing lexicon — it never picks
    # an Eidolon, and on no match the historical silent path is taken verbatim.
    # Matching is WHOLE-WORD. The first implementation used unanchored substring
    # globs and was wrong in both directions: `*test*` fired on "la(test)",
    # `*spec*` on "e(spec)ially", `*plan*` on "ex(plan)ation", `*where*` on
    # "some(where)" — 12/20 on ordinary chat, including "how are you today?" —
    # while 12/12 genuine work requests ("bump the timeout to 30 seconds",
    # "revert the last commit") stayed silent, which is the exact dead-end this
    # branch exists to close.
    # bash 3.2: tr for case-folding (no ${var,,}); punctuation → spaces so every
    # comparison below is bounded by whitespace on both sides.
    local prompt_lc prompt_norm
    prompt_lc="$(printf '%s' "${PROMPT:-}" | tr '[:upper:]' '[:lower:]')"
    prompt_norm=" $(printf '%s' "$prompt_lc" | tr -c 'a-z0-9' ' ') "

    # WORK INTENT DECIDES, and it is checked FIRST.
    #
    # A previous revision put a conversational deny-list ahead of this and let
    # it win outright. That silenced the most common turn shape in an agent
    # session — acknowledge, then instruct:
    #     "thanks! now bump the timeout to 30 seconds"          -> SILENT
    #     "cool, next: teach the loader to accept YAML anchors" -> SILENT
    # re-opening the exact dead-end this branch exists to close, reachable by
    # prefixing "thanks". The defect was structural: no work-verb list can
    # rescue a prompt when the deny-list returns before it is consulted.
    #
    # Inverting the order makes the deny-list redundant — none of the
    # acknowledgements it held contain a work verb — so it is deleted rather
    # than kept as decoration. `wrong` and `error` are deliberately absent
    # below: both are common in ordinary chat ("nothing wrong with that",
    # "human error, no biggie"), and a genuine failure report reaches VIGIL
    # through the kernel rather than arriving on this branch at all.
    #
    # Bare interrogatives (how/what/where/why) are absent for the same reason:
    # alone they are as likely to be conversation as work, and a real
    # "how does X work" now routes to ATLAS.
    local _work_intent_re
    _work_intent_re=' (add|added|adding|adds|build|building|builds|built|bump|change|changes|changing|check|clean|cleanup|code|configure|create|crash|crashes|debug|delete|deploy|diagnose|disable|document|drop|enable|expose|extend|extract|fail|failed|failing|fails|fix|fixed|fixes|fixing|give|handle|harden|implement|implementing|improve|install|investigate|make|merge|migrate|move|need|optimise|optimize|patch|profile|refactor|remove|rename|revert|review|rewrite|rid|silence|spec|split|stub|support|swap|teach|test|testing|tests|trace|update|updating|upgrade|validate|want|wire|write|broke|broken|hangs) '
    approval_text="$(jq -r '[(.route_contract.operation_preconditions // [])[]
      | select(.operation == "write") | .condition] | join(". ")' <<< "$artifact_json")" || return 0
    if [[ -n "$approval_text" ]]; then
      clarify_text="Read-only. No dispatch. Wait for approval before editing. User condition: $approval_text."
    elif jq -e '.fallthrough_reason | IN("unavailable-eidolons", "no-common-host")' <<< "$artifact_json" >/dev/null; then
      clarify_text="No dispatch. $clarify_text"
    elif printf '%s' "$artifact_json" | jq -e '(.route_contract.forbidden_operations // []) | index("write") != null' >/dev/null; then
      clarify_text="Read-only. No edits or mutating tools. No dispatch. Clarify the inspection scope if needed."
    elif jq -e '(.route_contract // {}) |
      ((.authorized_operations // []) | index("write") == null) and
      ((.write_constraints // []) | length > 0)' <<< "$artifact_json" >/dev/null; then
      clarify_text="Read-only. No dispatch. Clarify the requested work or choose a read-only inspection."
    elif [[ ! "$prompt_norm" =~ $_work_intent_re ]]; then
      return 0   # conversational / trivial → historical silent path
    else
      clarify_text="No Eidolon matched this prompt (below tau; no dispatch). ${clarify_text}  Ask the user these questions before proceeding, or state the assumption you are routing under."
    fi
    clarify_text="${clarify_text:0:4000}"
    jq -n \
      --arg en "UserPromptSubmit" \
      --arg ctx "$clarify_text" \
      '{"hookSpecificOutput": {"hookEventName": $en, "additionalContext": $ctx}}'
    return 0
  fi

  # Keep scores, rationale and fallback diagnostics in run --json. Inject
  # the actionable route once, including the permission boundary. Older
  # artifacts without a contract still receive the legacy ESL reminder.
  local ctx_text delegation read_only
  delegation="using the host's agent tools"
  [[ "$hook_host" == "claude-code" ]] && delegation="via the Task tool"
  read_only="$(printf '%s' "$artifact_json" | jq -r '
    (.route_contract // {}) as $c
    | ((($c.forbidden_operations // []) | index("write")) != null or
       (($c | has("authorized_operations")) and
        (($c.authorized_operations // []) | index("write") == null)))')" || return 0
  ctx_text="$(printf '%s' "$artifact_json" | jq -r \
    --arg via "$delegation" --argjson ro "$read_only" '
    (.chain // [] | map(.eidolon)) as $steps
    | (.model_tier_per_step // []) as $tiers
    | (.selected // []) as $selected
    | select(($selected | length) > 0)
    | (if ($steps | length) > 1 then "Chain: " + ($steps | join(" → "))
       else "Route: " + ($selected | join(", ")) end)
      + ". Tier: " + (.tier // "standard") + ". "
      + (if $ro then "Read-only. No edits or mutating tools. " else "" end)
      + (if ((.route_contract.forbidden_operations // []) | index("commit")) then "Do not commit. " else "" end)
      + (if ((.route_contract.forbidden_operations // []) | index("deploy")) then "Do not deploy. " else "" end)
      + (if ((.route_contract.write_constraints // []) | length) > 0
         then "Honor these write constraints: " + (.route_contract.write_constraints | join("; ")) + ". "
         else "" end)
      + (if ((.route_contract.operation_preconditions // []) | length) > 0
         then "Honor these approval conditions: " + ([.route_contract.operation_preconditions[].condition] | join(". ")) + ". "
         else "" end)
      + "Delegate in order " + $via + ". Do NOT implement in the main loop."
      + (if ($steps | length) > 0 and ($tiers | length) == ($steps | length)
            and ($tiers | all(type == "string" and length > 0))
         then " " + (if ($steps | length) == 1 then "model tier: " + $tiers[0]
              else "model tiers: " + ([range(0; $steps | length) |
                 $steps[.] + "=" + $tiers[.]] | join(" → ")) end)
              + ". Follow roster/routing.yaml and honor each step\u0027s model tier."
         else "" end)
      + (if .refusal_rerouting then " [DECISION] Refusal reroute." else "" end)
      + (if .incoming_verify then " ECL: " + .incoming_verify.verdict + "." else "" end)
    ')" || return 0
  [[ -n "$ctx_text" ]] || return 0
  ctx_text="$ctx_text Load .eidolons/methodologies/cortex/agent-naming.md. Label tasks <Eidolon Name> [<Model> | <Effort>] - <Task> (Unknown when unavailable). Keep machine identifiers unchanged."

  # ── ESL rider (M2): append the "open a change first" clause on a real route ──
  # Only the non-trivial path reaches here (the clarify/trivial early-return at
  # the top already yields empty stdout = the inherited trivial escape, untouched
  # by M2). Opt-in: tonberry in BOTH .mcp.json AND lock. Strength tracks the
  # recorded enforcement mode. Fail-open: a helper error simply skips the clause.
  if [[ "$read_only" == false ]] && _esl_tonberry_present; then
    local esl_mode_ups esl_clause
    esl_mode_ups="$(_esl_enforcement_mode)"
    if [[ "$esl_mode_ups" == "block" ]]; then
      esl_clause="ESL project: MUST open a change first — mcp__tonberry__propose -> right_size; trivial routes need no spec."
    else
      esl_clause="ESL project: open a change first (SHOULD) — mcp__tonberry__propose -> right_size; trivial routes need no spec."
    fi
    ctx_text="$ctx_text  $esl_clause"
  fi

  # ── ECM P1 (T-F, AC-12): meter-zone + policy-verdict line ─────────────────
  # Opt-in (P0-1/AC-15): only when THIS project's eidolons.yaml declares a
  # 'context:' block. Hard-bounded to <=200 tokens (injected_artifact_max_tokens,
  # C-4) via its OWN cut -c1-800, independent of the overall 4000-char
  # ctx_text trim below. Reuses the SAME stdin payload run.sh already
  # captured for this firing (HOOK_STDIN_INPUT) so 'context status' can read
  # transcript_path (C7) without a second stdin read. Fail-open: absent
  # binary/meter/policy -> no line.
  local ecm_bin=""
  if context_load_project; then
    if ! ecm_bin="$(command -v eidolons 2>/dev/null)"; then
      ecm_bin="${EIDOLONS_HOME:-$HOME/.eidolons}/nexus/cli/eidolons"
      [[ -x "$ecm_bin" ]] || ecm_bin=""
    fi
  fi
  if [[ -n "$ecm_bin" ]]; then
    local ecm_status_json
    ecm_status_json="$(printf '%s' "${HOOK_STDIN_INPUT:-}" | "$ecm_bin" context status --stdin --json 2>/dev/null || true)"
    if [[ -n "$ecm_status_json" ]]; then
      local ecm_zone ecm_util ecm_verdict_json ecm_session
      ecm_zone="$(printf '%s' "$ecm_status_json" | jq -r '.zone // "unknown"' 2>/dev/null || echo unknown)"
      ecm_util="$(printf '%s' "$ecm_status_json" | jq -r '.utilization // "null"' 2>/dev/null || echo null)"
      ecm_session="$(printf '%s' "$ecm_status_json" | jq -r '.session_id // empty' 2>/dev/null || true)"
      ecm_verdict_json="$("$ecm_bin" context policy --session-id "$ecm_session" --json 2>/dev/null || true)"
      if [[ -n "$ecm_verdict_json" ]]; then
        local ecm_op ecm_rule ecm_line
        ecm_op="$(printf '%s' "$ecm_verdict_json" | jq -r '.operation // "continue"' 2>/dev/null || echo continue)"
        ecm_rule="$(printf '%s' "$ecm_verdict_json" | jq -r '.rule // "?"' 2>/dev/null || echo "?")"
        ecm_line="Context: zone=${ecm_zone} util=${ecm_util} policy=${ecm_op}(${ecm_rule})."
        ecm_line="$(printf '%s' "$ecm_line" | cut -c1-800)"
        ctx_text="$ctx_text  $ecm_line"
      fi
    fi
  fi

  # Bound the whole message, including embedded newlines.
  ctx_text="${ctx_text:0:4000}"

  jq -n \
    --arg en "UserPromptSubmit" \
    --arg ctx "$ctx_text" \
    '{"hookSpecificOutput": {"hookEventName": $en, "additionalContext": $ctx}}'
  return 0
}

# Run _main; on any error, emit nothing to stdout and exit 0 (fail-open).
_main 2>/dev/null || true
