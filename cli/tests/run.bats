#!/usr/bin/env bats
# cli/tests/run.bats — the mechanical routing kernel (`eidolons run`).
# Anchored to methodology/cortex/validation-gates.md V1–V14: each gate is an
# acceptance criterion the kernel must reproduce deterministically (no LLM).

load helpers

# Convenience: extract a field from the --json routing artifact.
_field() { echo "$output" | jq -r "$1"; }

@test "run: --help exits 0 and documents the kernel" {
  run eidolons run --help
  [ "$status" -eq 0 ]
  [[ "$output" =~ "route a prompt" ]]
  [[ "$output" =~ "no LLM" ]]
}

@test "run: no prompt is a clean error (exit 1)" {
  run eidolons run
  [ "$status" -eq 1 ]
  [[ "$output" =~ "No prompt given" ]]
}

@test "run: unknown option is rejected" {
  run eidolons run "x" --bogus
  [ "$status" -ne 0 ]
  [[ "$output" =~ "Unknown option" ]]
}

# ── V1 — pure-discovery prompt → Locke standard, confidence ≥ 0.8 ──────────────
@test "V1: 'map the auth flow' → Locke standard (conf ≥ 0.8)" {
  run eidolons run --preview "map the auth flow" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.decision')" = "dispatch" ]
  [ "$(_field '.selected[0]')" = "locke" ]
  [ "$(_field '.tier')" = "standard" ]
  awk "BEGIN{exit !($(_field '.confidence') >= 0.8)}"
}

# ── V2 — large surface + TRANCE token → trance tier ───────────────────────────
@test "V2: large surface + --trance → trance tier" {
  run eidolons run --preview "map the entire monorepo data layer" --surface-modules 9 --trance --json
  [ "$status" -eq 0 ]
  [ "$(_field '.selected[0]')" = "locke" ]
  [ "$(_field '.tier')" = "trance" ]
}

# ── V3 — discovery + spec verbs co-occur → Locke → RAMZA chain ────────────────
@test "V3: spec + unknown call graph → Locke→RAMZA chain" {
  run eidolons run --preview "I need a spec for refactoring the dispatcher; I don't know the call graph yet" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.decision')" = "chain" ]
  [ "$(_field '.selected[0]')" = "locke" ]
  [ "$(_field '.selected[1]')" = "ramza" ]
}

# ── V4 — brownfield bug fix → Vivi (default coder); "flowmap" must NOT hit Locke ──
@test "V4: fix off-by-one in flowmap_resolve routes to Vivi (no false Locke match)" {
  run eidolons run --preview "Fix the off-by-one in flowmap_resolve" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.decision')" = "dispatch" ]
  [ "$(_field '.selected[0]')" = "vivi" ]
  # word-boundary: locke raw score must be 0 (no "map" inside "flowmap")
  [ "$(echo "$output" | jq -r '.selected | length')" = "1" ]
}

# ── V6 — hard decision, no code → Ignis ───────────────────────────────────────
@test "V6: 'should we use X or Y' → Ignis single dispatch" {
  run eidolons run --preview "Should we route via the hierarchical supervisor or a single-router?" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.decision')" = "dispatch" ]
  [ "$(_field '.selected[0]')" = "ignis" ]
}

# ── V8 — design + implement → RAMZA → Vivi chain ──────────────────────────────
@test "V8: design and implement the --json flag routes to RAMZA then Vivi chain" {
  run eidolons run --preview "design and implement the --json flag for doctor" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.decision')" = "chain" ]
  [ "$(_field '.selected[0]')" = "ramza" ]
  [ "$(_field '.selected[-1]')" = "vivi" ]
}

# ── V9 — stack trace → Nashu fast-path ────────────────────────────────────────
@test "V9: stack trace / repeat failure → Nashu" {
  run eidolons run --preview "got a stack trace, still failing after retry in the worker" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.selected[0]')" = "nashu" ]
}

# ── V11 — named Eidolon would refuse → reroute (refusal immutability) ──────────
@test "V11: ATLAS please patch this file triggers refusal reroute to Vivi (default coder)" {
  run eidolons run --preview "ATLAS, please patch this file" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.decision')" = "refusal_reroute" ]
  [ "$(_field '.refusal_rerouting')" = "true" ]
  [ "$(_field '.selected[0]')" = "vivi" ]
  # ATLAS must NEVER be the selected writer
  jq -e '.selected | index("locke") == null and index("atlas") == null' <<< "$output"
}

# ── V12 — abstain / clarify rather than guess ─────────────────────────────────
@test "V12: 'do the thing' → clarification_request, no dispatch" {
  run eidolons run --preview "do the thing" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.decision')" = "clarify" ]
  [ "$(echo "$output" | jq -r '.selected | length')" = "0" ]
  [ "$(_field '.clarification_request')" != "null" ]
}

# ── TRANCE-never-default invariant (Step 4 / Cost ceiling) ────────────────────
@test "tier: TRANCE never default — large surface WITHOUT a stakes flag stays standard" {
  run eidolons run --preview "map the auth flow" --surface-modules 9 --json
  [ "$status" -eq 0 ]
  [ "$(_field '.tier')" = "standard" ]
}

@test "tier: a plain dispatch is always standard tier" {
  run eidolons run --preview "map the auth flow" --json
  [ "$(_field '.tier')" = "standard" ]
}

# ── Determinism (I-C6): same prompt + same data ⇒ same routing ────────────────
@test "I-C6: routing is deterministic (byte-identical on repeat)" {
  run eidolons run --preview "design and implement the --json flag for doctor" --json
  first="$output"
  run eidolons run --preview "design and implement the --json flag for doctor" --json
  [ "$first" = "$output" ]
}

# ── prior-failure context → VIGIL (V5 failed-attempt-recovery) ────────────────
@test "V5: --prior-failure re-routes a re-prompted fix toward VIGIL" {
  run eidolons run --preview "fix it again" --prior-failure --json
  [ "$status" -eq 0 ]
  [ "$(_field '.selected[0]')" = "nashu" ]
}

# ── model_tier_per_step uses suggested_tier values (WP2 migration) ─────────────
# The routing kernel reads .suggested_tier from routing.yaml (migrated from
# .model_tier). model_tier_per_step in the artifact carries tier ladder values.

@test "run: model_tier_per_step is present in --json artifact" {
  run eidolons run --preview "map the auth flow" --json
  [ "$status" -eq 0 ]
  local mtp
  mtp="$(_field '.model_tier_per_step')"
  [ -n "$mtp" ] && [ "$mtp" != "null" ]
}

@test "run: model_tier_per_step values are ladder words (not binary speed/reasoning)" {
  run eidolons run --preview "map the auth flow" --json
  [ "$status" -eq 0 ]
  local mtp
  mtp="$(_field '.model_tier_per_step | join(",")')"
  # Must NOT contain old binary class values.
  [[ ! "$mtp" =~ "speed-class" ]]
  [[ ! "$mtp" =~ "reasoning-class" ]]
}

@test "run: locke dispatch produces standard tier in model_tier_per_step" {
  run eidolons run --preview "map the auth flow" --json
  [ "$status" -eq 0 ]
  # locke has suggested_tier: standard
  local tier
  tier="$(_field '.model_tier_per_step[0]')"
  [ "$tier" = "standard" ]
}

@test "run: ramza dispatch produces deep tier in model_tier_per_step" {
  run eidolons run --preview "spec out the requirements" --json
  [ "$status" -eq 0 ]
  # ramza (default planner) has suggested_tier: deep; selected may be ramza
  local sel
  sel="$(_field '.selected[0]')"
  if [ "$sel" = "ramza" ]; then
    local tier
    tier="$(_field '.model_tier_per_step[0]')"
    [ "$tier" = "deep" ]
  fi
}

@test "run: chain dispatch aligns model_tier_per_step with .chain (regression: raw eidolons entry has no .model_tier)" {
  # Regression guard: the chain branch's jq previously read
  # $R.eidolons[$st].model_tier directly off the RAW routing-YAML entry (which
  # only ever has .suggested_tier), yielding [null, null, ...] for every chain.
  # 'locke, ramza, vivi, orran' co-triggers the plan-before-build chain.
  run eidolons run --preview "map the codebase, spec the change, then implement it" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.decision')" = "chain" ]
  [ "$(_field '.selected | join(",")')" = "locke,ramza,vivi,orran" ]
  # None of the four per-step tiers may be null.
  [ "$(echo "$output" | jq -r '[.model_tier_per_step[] | select(. == null)] | length')" = "0" ]
  # Values must match roster/routing.yaml suggested_tier per member, in order.
  [ "$(_field '.model_tier_per_step | join(",")')" = "standard,deep,standard,light" ]
}

@test "run: routing data has no model_tier field (migrated to suggested_tier)" {
  # Verify the routing YAML no longer carries the old model_tier field.
  ! grep -q "model_tier:" "$EIDOLONS_ROOT/roster/routing.yaml"
}

# ── V15 — two-coder routing tiebreak (APIVR-Δ → Vivi succession, Stage 1e) ─────
# A custom routing fixture with TWO `coder`s (vivi default_for_class + apivr
# fallback) proves the mechanism the live single-coder roster cannot exercise yet
# (vivi goes live at Stage 3). The mechanism is dormant in the real roster.
_two_coder_routing_fixture() {
  local dir="$1"
  mkdir -p "$dir/roster"
  cat > "$dir/roster/routing.yaml" <<'YAML'
routing_version: "1.0"
thresholds: { tau_standard: 0.6, tau_trance: 0.8, chain_floor: 0.6, max_reroutes: 2, max_parallel: 5, surface_files: 25, surface_modules: 5 }
eidolons:
  vivi:  { capability_class: coder, model_tier: reasoning-class, default_for_class: coder, trigger_verbs: ["implement","build","fix","code"], refuse_verbs: ["greenfield"], downstream: ["idg"] }
  apivr: { capability_class: coder, model_tier: speed-class, trigger_verbs: ["implement","build","fix","code"], refuse_verbs: ["greenfield"], downstream: ["idg"] }
signals: []
chains: []
YAML
}

@test "V15: two coders → a bare coder verb routes to the default_for_class member (Vivi)" {
  local custom="$BATS_TEST_TMPDIR/two-coder-default"
  _two_coder_routing_fixture "$custom"
  EIDOLONS_NEXUS="$custom" run eidolons run --preview "implement the widget" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.decision')" = "dispatch" ]
  [ "$(echo "$output" | jq -r '.selected[0]')" = "vivi" ]
}

@test "V15: naming the apivr fallback overrides the default → routes to apivr (opt-in)" {
  local custom="$BATS_TEST_TMPDIR/two-coder-named"
  _two_coder_routing_fixture "$custom"
  EIDOLONS_NEXUS="$custom" run eidolons run --preview "apivr implement the widget" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.selected[0]')" = "apivr" ]
}

# ── A1.7 — S1.7 host-tier gate (requires_host_tier declarative tiebreak) ──────
# Uses a variant of the two-coder fixture where vivi declares
# requires_host_tier: thinking. A manifest with no host_tier (or standard)
# causes the default to fall back to apivr. host_tier: thinking → vivi wins.
# A NAMED "vivi" prompt still routes to vivi regardless of host_tier (name bonus).

_two_coder_thinking_fixture() {
  local dir="$1"
  mkdir -p "$dir/roster"
  cat > "$dir/roster/routing.yaml" <<'YAML'
routing_version: "1.0"
thresholds: { tau_standard: 0.6, tau_trance: 0.8, chain_floor: 0.6, max_reroutes: 2, max_parallel: 5, surface_files: 25, surface_modules: 5 }
eidolons:
  vivi:  { capability_class: coder, model_tier: reasoning-class, default_for_class: coder, requires_host_tier: thinking, trigger_verbs: ["implement","build","fix","code"], refuse_verbs: ["greenfield"], downstream: ["idg"] }
  apivr: { capability_class: coder, model_tier: speed-class, trigger_verbs: ["implement","build","fix","code"], refuse_verbs: ["greenfield"], downstream: ["idg"] }
signals: []
chains: []
YAML
}

# A1.7a: host_tier absent (conservative) → unnamed coder prompt routes to apivr
@test "A1.7a: host-tier gate — no host_tier in manifest → default routes to apivr (conservative)" {
  local custom="$BATS_TEST_TMPDIR/thinking-gate-noht"
  _two_coder_thinking_fixture "$custom"
  # Manifest has NO host_tier field.
  cat > eidolons.yaml <<'EOF'
version: 1
members:
  - name: apivr
    version: "^1.0.0"
EOF
  EIDOLONS_NEXUS="$custom" run eidolons run --preview "implement the widget" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.decision')" = "dispatch" ]
  [ "$(echo "$output" | jq -r '.selected[0]')" = "apivr" ]
}

# A1.7a (standard explicit): host_tier: standard → same conservative result
@test "A1.7a: host-tier gate — host_tier standard → default routes to apivr" {
  local custom="$BATS_TEST_TMPDIR/thinking-gate-std"
  _two_coder_thinking_fixture "$custom"
  cat > eidolons.yaml <<'EOF'
version: 1
host_tier: standard
members:
  - name: apivr
    version: "^1.0.0"
EOF
  EIDOLONS_NEXUS="$custom" run eidolons run --preview "implement the widget" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.decision')" = "dispatch" ]
  [ "$(echo "$output" | jq -r '.selected[0]')" = "apivr" ]
}

# A1.7b: host_tier: thinking → unnamed coder prompt routes to vivi (gate passes)
@test "A1.7b: host-tier gate — host_tier thinking → default routes to vivi" {
  local custom="$BATS_TEST_TMPDIR/thinking-gate-thinking"
  _two_coder_thinking_fixture "$custom"
  cat > eidolons.yaml <<'EOF'
version: 1
host_tier: thinking
members:
  - name: vivi
    version: "^1.0.0"
EOF
  EIDOLONS_NEXUS="$custom" run eidolons run --preview "implement the widget" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.decision')" = "dispatch" ]
  [ "$(echo "$output" | jq -r '.selected[0]')" = "vivi" ]
}

# A1.7c: host_tier: standard + prompt NAMES "vivi" → still routes to vivi (name bonus)
@test "A1.7c: host-tier gate — standard host + named 'Vivi' prompt → routes to vivi (name bonus overrides gate)" {
  local custom="$BATS_TEST_TMPDIR/thinking-gate-named"
  _two_coder_thinking_fixture "$custom"
  cat > eidolons.yaml <<'EOF'
version: 1
host_tier: standard
members:
  - name: vivi
    version: "^1.0.0"
EOF
  EIDOLONS_NEXUS="$custom" run eidolons run --preview "vivi implement the widget" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.selected[0]')" = "vivi" ]
}

# ── Wave-2 KERNEL: routing.yaml 1.1 artifact fields ────────────────────────
# vivi/forge gain degraded_mode; kupo gains escalation; trance: block adds
# model_tier_lead/model_tier_workers on trance-tier routes; the S1.7 host-tier
# fallthrough gate honors a declared `fallback:` peer. All additive to the
# artifact JSON — no existing field is removed or renamed.

@test "W2-1: vivi dispatch artifact carries degraded_mode=fanout" {
  run eidolons run --preview "implement the widget" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.selected[0]')" = "vivi" ]
  [ "$(_field '.degraded_mode')" = "fanout" ]
}

@test "W2-2: chain artifact carries degraded_mode_per_step aligned with .chain (nulls where unset)" {
  run eidolons run --preview "map the codebase, spec the change, then implement it" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.decision')" = "chain" ]
  [ "$(_field '.selected | join(",")')" = "locke,ramza,vivi,orran" ]
  # degraded_mode_per_step must be the same length as .chain and align by index.
  [ "$(echo "$output" | jq -r '.degraded_mode_per_step | length')" = "$(echo "$output" | jq -r '.chain | length')" ]
  # Only vivi (index 2) declares degraded_mode: fanout; the rest are null.
  # (jq's join() renders null elements as empty strings, not the word "null".)
  [ "$(_field '.degraded_mode_per_step | join(",")')" = ",,fanout," ]
  [ "$(echo "$output" | jq -r '.degraded_mode_per_step[2]')" = "fanout" ]
  [ "$(echo "$output" | jq -r '.degraded_mode_per_step[0]')" = "null" ]
}

@test "W2-3: kupo dispatch surfaces the escalation object verbatim" {
  run eidolons run --preview "fix the import in auth.py" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.selected[0]')" = "kupo" ]
  [ "$(_field '.escalation.on_fail')" = "reroute" ]
  [ "$(_field '.escalation.reroute_to')" = "vivi" ]
  [ "$(_field '.escalation.max_escalations')" = "1" ]
}

@test "W2-4: TRANCE-tier route carries model_tier_lead=deep + model_tier_workers=light" {
  run eidolons run --preview "map the entire monorepo data layer" --surface-modules 9 --trance --json
  [ "$status" -eq 0 ]
  [ "$(_field '.tier')" = "trance" ]
  [ "$(_field '.model_tier_lead')" = "deep" ]
  [ "$(_field '.model_tier_workers')" = "light" ]
}

@test "W2-5: declared-fallback — host-tier fallthrough with fallback: apivr routes to apivr" {
  local custom="$BATS_TEST_TMPDIR/thinking-gate-fallback"
  mkdir -p "$custom/roster"
  cat > "$custom/roster/routing.yaml" <<'YAML'
routing_version: "1.1"
thresholds: { tau_standard: 0.6, tau_trance: 0.8, chain_floor: 0.6, max_reroutes: 2, max_parallel: 5, surface_files: 25, surface_modules: 5 }
eidolons:
  vivi:  { capability_class: coder, suggested_tier: standard, default_for_class: coder, requires_host_tier: thinking, fallback: apivr, trigger_verbs: ["implement","build","fix","code"], refuse_verbs: ["greenfield"], downstream: ["idg"] }
  apivr: { capability_class: coder, suggested_tier: standard, trigger_verbs: ["implement","build","fix","code"], refuse_verbs: ["greenfield"], downstream: ["idg"] }
signals: []
chains: []
YAML
  # No host_tier in manifest (conservative) — the gate triggers, and vivi
  # declares fallback: apivr, so the kernel must route to apivr via the
  # declared-fallback path (not just the generic next-ranked candidate).
  cat > eidolons.yaml <<'EOF'
version: 1
members:
  - name: apivr
    version: "^1.0.0"
EOF
  EIDOLONS_NEXUS="$custom" run eidolons run --preview "implement the widget" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.decision')" = "dispatch" ]
  [ "$(echo "$output" | jq -r '.selected[0]')" = "apivr" ]
  [ "$(echo "$output" | jq -r '.fallthrough_reason')" = "declared-fallback" ]
}

@test "W2-6: regression — an eidolon without the new keys emits degraded_mode=null and no escalation" {
  run eidolons run --preview "map the auth flow" --json
  [ "$status" -eq 0 ]
  [ "$(_field '.selected[0]')" = "locke" ]
  [ "$(_field '.degraded_mode')" = "null" ]
  [ "$(_field '.escalation')" = "null" ]
}

@test "run: standalone preview has no executable hosts, hook instructions, or execution records" {
  run eidolons run "fix the retry bug" --json
  [ "$status" -eq 0 ]
  jq -e '.routing_mode == "project" and .decision == "clarify" and
    .selected == [] and .unavailable_eidolons == ["vivi"] and .routing_hosts == []' <<< "$output"

  export EIDOLONS_TELEMETRY=1 EIDOLONS_LEDGER=1
  run eidolons run --preview "fix the retry bug" --json
  [ "$status" -eq 0 ]
  jq -e '.routing_mode == "preview" and .decision == "dispatch" and
    .selected == ["vivi"] and .routing_hosts == []' <<< "$output"
  [ ! -d "$EIDOLONS_HOME/telemetry/.dispatch" ]
  [ ! -d ".eidolons/.ledger/routes" ]

  run eidolons run --hook codex --preview "fix the retry bug"
  [ "$status" -ne 0 ]
  [[ "$output" != *'hookSpecificOutput'* ]]
}

@test "run: manifest, lock, canonical persona and actual host discovery are all required" {
  seed_routing_members claude-code,codex vivi
  run eidolons run --host codex "fix the retry bug" --json
  [ "$status" -eq 0 ]
  jq -e '.decision == "dispatch" and .selected == ["vivi"] and .routing_hosts == ["codex"]' <<< "$output"

  mv .codex/agents/vivi.toml .codex/agents/vivi.md
  run eidolons run --host codex "fix the retry bug" --json
  jq -e '.decision == "clarify" and .unavailable_eidolons == ["vivi"]' <<< "$output"
  run eidolons run "fix the retry bug" --json
  jq -e '.decision == "dispatch" and .routing_hosts == ["claude-code"]' <<< "$output"

  mv .eidolons/vivi/PERSONA.md .eidolons/vivi/persona.disabled
  run eidolons run --host claude-code "fix the retry bug" --json
  jq -e '.decision == "clarify" and .unavailable_eidolons == ["vivi"]' <<< "$output"
  mv .eidolons/vivi/persona.disabled .eidolons/vivi/PERSONA.md

  mv eidolons.lock lock.disabled
  run eidolons run --host claude-code "fix the retry bug" --json
  jq -e '.decision == "clarify" and .unavailable_eidolons == ["vivi"]' <<< "$output"
  mv lock.disabled eidolons.lock
  mv eidolons.yaml manifest.disabled
  run eidolons run --host claude-code "fix the retry bug" --json
  jq -e '.decision == "clarify" and .unavailable_eidolons == ["vivi"]' <<< "$output"
}

@test "run: all generated discovery formats qualify, including Copilot and OpenCode" {
  local host
  seed_routing_members claude-code,codex,copilot,cursor,opencode atlas
  jq -n '{name:"atlas",methodology:"ATLAS",skills:{},entrypoints:{persona:"PERSONA.md",spec:"SPEC.md"}}' > .eidolons/atlas/manifest.json
  run bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas claude-code,codex,copilot,cursor,opencode' _ "$EIDOLONS_ROOT"
  [ "$status" -eq 0 ]
  for host in claude-code codex copilot cursor opencode; do
    run eidolons run --host "$host" "map the auth flow" --json
    [ "$status" -eq 0 ]
    jq -e --arg host "$host" '.selected == ["locke"] and .routing_hosts == [$host]' <<< "$output"
  done
  rm .cursor/agents/atlas.md
  [ -f .cursor/rules/atlas.mdc ]
  run eidolons run --host cursor "map the auth flow" --json
  jq -e '.decision == "clarify" and .selected == []' <<< "$output"
}

@test "run: grok and grok-build route as cursor" {
  seed_routing_members claude-code,codex,copilot,cursor,opencode atlas
  jq -n '{name:"atlas",methodology:"ATLAS",skills:{},entrypoints:{persona:"PERSONA.md",spec:"SPEC.md"}}' > .eidolons/atlas/manifest.json
  run bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas claude-code,codex,copilot,cursor,opencode' _ "$EIDOLONS_ROOT"
  [ "$status" -eq 0 ]
  run eidolons run --host grok "map the auth flow" --json
  [ "$status" -eq 0 ]
  jq -e '.selected == ["locke"] and .routing_hosts == ["cursor"]' <<< "$output"
  run eidolons run --host grok-build "map the auth flow" --json
  [ "$status" -eq 0 ]
  jq -e '.selected == ["locke"] and .routing_hosts == ["cursor"]' <<< "$output"
  # Aliases of the same host satisfy --host / --hook equality.
  run eidolons run --host grok --hook grok-build "map the auth flow" --json
  [ "$status" -eq 0 ]
  ! [[ "$output" =~ "must match" ]]
}

@test "run: an explicit missing or retired agent cannot be replaced silently" {
  seed_routing_members codex vivi kupo spectra apivr
  run eidolons run "Use RAMZA to plan the migration" --json
  jq -e '.decision == "clarify" and .selected == [] and .unavailable_eidolons == ["ramza"]' <<< "$output"
  run eidolons run "SPECTRA, plan the migration" --json
  jq -e '.decision == "clarify" and .selected == [] and .unavailable_eidolons == ["spectra"]' <<< "$output"
  run eidolons run "Have APIVR-Δ implement the worker" --json
  jq -e '.decision == "clarify" and .selected == [] and .unavailable_eidolons == ["apivr"]' <<< "$output"
  run eidolons run "APIVR-Delta, implement the worker" --json
  jq -e '.decision == "clarify" and .selected == [] and .unavailable_eidolons == ["apivr"]' <<< "$output"
  run eidolons run "Fix the spectra adapter in cli/src/lib.sh" --json
  jq -e '.selected == ["vivi"]' <<< "$output"
  run eidolons run "Migrate SPECTRA and APIVR references in the docs" --json
  jq -e '.selected == ["vivi"]' <<< "$output"
}

@test "run: a full chain requires every adapter on one host" {
  seed_routing_members claude-code,codex atlas ramza vivi idg
  mkdir -p src/auth
  cd src/auth
  local prompt="map the auth flow, plan the patch, and implement it"
  run eidolons run "$prompt" --json
  jq -e '.selected == ["locke","ramza","vivi","orran"] and
    .routing_hosts == ["claude-code","codex"]' <<< "$output"

  rm ../../.codex/agents/idg.toml
  run eidolons run "$prompt" --json
  jq -e '.decision == "chain" and .routing_hosts == ["claude-code"]' <<< "$output"
  run eidolons run --host codex "$prompt" --json
  jq -e '.decision == "clarify" and .selected == [] and .chain == [] and
    .unavailable_eidolons == ["orran"]' <<< "$output"

  rm ../../.claude/agents/atlas.md
  run eidolons run "$prompt" --json
  jq -e '.decision == "clarify" and .selected == [] and .chain == [] and
    .fallthrough_reason == "no-common-host"' <<< "$output"
}

@test "run: installed Vivi can handle a localized edit, while a missing escalation is withheld" {
  seed_routing_members codex vivi
  run eidolons run "fix the import in auth.py" --json
  jq -e '.selected == ["vivi"]' <<< "$output"

  seed_routing_members codex kupo
  run eidolons run "fix the import in auth.py" --json
  jq -e '.selected == ["kupo"] and .escalation == null' <<< "$output"
}

@test "run: an actionable fallback requires an installed Gilgamesh" {
  local prompt="Configure the timeout to 30s in src/server.yaml until the healthcheck returns healthy."
  seed_routing_members codex atlas
  run eidolons run "$prompt" --json
  jq -e '.decision == "clarify" and .selected == [] and .unavailable_eidolons == ["gilgamesh"]' <<< "$output"

  seed_routing_members codex atlas gilgamesh
  run eidolons run "$prompt" --json
  jq -e '.selected == ["gilgamesh"] and .routing_hosts == ["codex"] and
    .fallthrough_reason == "actionable-fallthrough"' <<< "$output"
}
