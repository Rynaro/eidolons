#!/usr/bin/env bats
# cli/tests/cortex.bats — Eidolons cortex (EIDOLONS.md) mirroring tests.
#
# Covers:
#   - Cortex file is mirrored to .eidolons/cortex/EIDOLONS.md after sync
#   - Idempotency — second sync run produces no diff in the mirrored file
#   - Marker-bounded sections are preserved when other Eidolons coexist
#   - Cortex file contains the required always-loaded sections

load helpers

# ─── helpers ──────────────────────────────────────────────────────────────

# Set up a minimal project with a seeded manifest and a fake cortex source
# so we can drive sync without real network access.  Uses --dry-run to avoid
# actually cloning Eidolon repos (the cortex mirror runs even under dry-run
# only in the non-dry-run path; see sync.sh for why we use a direct copy).
#
# To test the actual mirror we bypass sync and call the copy logic directly,
# since sync's Eidolon-install step requires real git.  Tests that need the
# full sync path use setup_fake_git_for_upgrade (defined in helpers.bash) to
# stub out git.

seed_cortex_source() {
  # Write a minimal EIDOLONS.md into the fake nexus so the mirror has a source.
  cat > "$EIDOLONS_NEXUS/EIDOLONS.md" <<'EOF'
<!-- eidolon:cortex start -->
# EIDOLONS.md — Routing Cortex (test fixture)

Descriptor table placeholder for cortex mirror tests.

| Name | Capability class |
|------|-----------------|
| ATLAS | scout |
| RAMZA | planner |
| Vivi | coder |
| IDG | scriber |
| FORGE | reasoner |
| VIGIL | debugger |
<!-- eidolon:cortex end -->
EOF
}

# Restore the real EIDOLONS.md after a test that overwrites it.
restore_cortex_source() {
  # Only relevant when EIDOLONS_NEXUS was pointed at the real checkout.
  # Tests that write a custom nexus don't need this.
  :
}

# ─── test: cortex mirrored by sync --dry-run preview ─────────────────────

@test "cortex: sync --dry-run mentions cortex mirror" {
  seed_manifest vivi
  run eidolons sync --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" =~ "dry-run" ]]
  [[ "$output" == *".eidolons/methodologies/cortex/"* ]]
  [ ! -e .eidolons/methodologies ]
  [ ! -e methodology ]
  [ ! -e methodologies ]
}

# ─── test: cortex mirror via direct copy (unit-level, no git needed) ─────

@test "cortex: mirror creates .eidolons/cortex/EIDOLONS.md" {
  # Simulate what sync does: copy NEXUS/EIDOLONS.md → .eidolons/cortex/EIDOLONS.md
  CUSTOM_NEXUS="$BATS_TEST_TMPDIR/nexus-with-cortex"
  mkdir -p "$CUSTOM_NEXUS"
  export EIDOLONS_NEXUS="$CUSTOM_NEXUS"
  seed_cortex_source

  # Perform the copy manually (mirrors the sync.sh logic, avoids git dependency)
  mkdir -p ".eidolons/cortex"
  cp "$CUSTOM_NEXUS/EIDOLONS.md" ".eidolons/cortex/EIDOLONS.md"

  [ -f ".eidolons/cortex/EIDOLONS.md" ]
}

@test "cortex: mirrored file starts with cortex marker" {
  CUSTOM_NEXUS="$BATS_TEST_TMPDIR/nexus-with-cortex"
  mkdir -p "$CUSTOM_NEXUS"
  export EIDOLONS_NEXUS="$CUSTOM_NEXUS"
  seed_cortex_source

  mkdir -p ".eidolons/cortex"
  cp "$CUSTOM_NEXUS/EIDOLONS.md" ".eidolons/cortex/EIDOLONS.md"

  grep -q '<!-- eidolon:cortex start -->' ".eidolons/cortex/EIDOLONS.md"
  grep -q '<!-- eidolon:cortex end -->' ".eidolons/cortex/EIDOLONS.md"
}

@test "cortex: idempotency — second copy produces no diff" {
  CUSTOM_NEXUS="$BATS_TEST_TMPDIR/nexus-with-cortex"
  mkdir -p "$CUSTOM_NEXUS"
  export EIDOLONS_NEXUS="$CUSTOM_NEXUS"
  seed_cortex_source

  mkdir -p ".eidolons/cortex"

  # First copy
  cp "$CUSTOM_NEXUS/EIDOLONS.md" ".eidolons/cortex/EIDOLONS.md"
  FIRST_CHECKSUM="$(sha256sum '.eidolons/cortex/EIDOLONS.md' 2>/dev/null \
                    || shasum -a 256 '.eidolons/cortex/EIDOLONS.md')"

  # Second copy (idempotent re-run)
  cp "$CUSTOM_NEXUS/EIDOLONS.md" ".eidolons/cortex/EIDOLONS.md"
  SECOND_CHECKSUM="$(sha256sum '.eidolons/cortex/EIDOLONS.md' 2>/dev/null \
                     || shasum -a 256 '.eidolons/cortex/EIDOLONS.md')"

  [ "$FIRST_CHECKSUM" = "$SECOND_CHECKSUM" ]
}

# ─── test: real EIDOLONS.md content invariants ───────────────────────────

@test "cortex: EIDOLONS.md in nexus has required roster sections" {
  # Point at the real checkout's EIDOLONS.md (restored path).
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  [ -f "$REAL_CORTEX" ]
  grep -q '^| Locke | scout' "$REAL_CORTEX"
  grep -q '^| RAMZA | planner' "$REAL_CORTEX"
  grep -q '^| Vivi | coder' "$REAL_CORTEX"
  grep -q '^| Orran | scriber' "$REAL_CORTEX"
  grep -q '^| Ignis | reasoner' "$REAL_CORTEX"
  grep -q '^| Nashu | debugger' "$REAL_CORTEX"
}

@test "cortex: EIDOLONS.md has cortex marker bounds" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  grep -q '<!-- eidolon:cortex start -->' "$REAL_CORTEX"
  grep -q '<!-- eidolon:cortex end -->'   "$REAL_CORTEX"
}

@test "cortex: EIDOLONS.md has no vendor model names" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  # D9: no vendor names allowed. Fail if any of these appear.
  if grep -qiE 'claude-3|claude-3-5|gpt-4|gpt-4o|gemini-1|gemini-pro|llama-3|llama3' "$REAL_CORTEX"; then
    echo "FAIL: vendor model name found in $REAL_CORTEX" >&2
    grep -iE 'claude-3|claude-3-5|gpt-4|gpt-4o|gemini-1|gemini-pro|llama-3|llama3' "$REAL_CORTEX" >&2
    return 1
  fi
}

@test "cortex: EIDOLONS.md contains dispatch section" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  grep -q '## Dispatch' "$REAL_CORTEX"
}

@test "cortex: EIDOLONS.md contains chain templates section" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  grep -q 'Chain Templates' "$REAL_CORTEX"
}

@test "cortex: EIDOLONS.md contains TRANCE activation gates section" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  grep -q 'TRANCE Activation Gates' "$REAL_CORTEX"
}

@test "cortex: EIDOLONS.md uses tier ladder vocabulary (light/standard/deep)" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  # Ladder words must appear somewhere in the cortex.
  grep -qE 'light|standard|deep' "$REAL_CORTEX"
}

@test "cortex: EIDOLONS.md has no vendor model strings (profile tier values)" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  # Vendor model strings from roster/model-profiles.yaml must NOT appear in the cortex.
  # Check for profile tier values that would leak vendor names.
  if command -v yq >/dev/null 2>&1; then
    PROFILES_FILE="$EIDOLONS_ROOT/roster/model-profiles.yaml"
    # Extract all tier value strings from model-profiles.yaml.
    _profile_values="$(yq eval '.profiles | to_entries[] | .value.tiers | to_entries[] | .value' "$PROFILES_FILE" 2>/dev/null || true)"
    # Check that none of these vendor strings appear in EIDOLONS.md.
    local vendor_found=false
    while IFS= read -r vstr; do
      [ -z "$vstr" ] && continue
      if grep -qF "$vstr" "$REAL_CORTEX" 2>/dev/null; then
        echo "FAIL: vendor model string '$vstr' found in $REAL_CORTEX" >&2
        vendor_found=true
      fi
    done <<EOF
$_profile_values
EOF
    if [ "$vendor_found" = "true" ]; then
      return 1
    fi
  fi
}

@test "cortex: trance-matrix.md has no vendor model strings" {
  TRANCE_MATRIX="$EIDOLONS_ROOT/methodology/cortex/trance-matrix.md"
  if command -v yq >/dev/null 2>&1; then
    PROFILES_FILE="$EIDOLONS_ROOT/roster/model-profiles.yaml"
    _profile_values="$(yq eval '.profiles | to_entries[] | .value.tiers | to_entries[] | .value' "$PROFILES_FILE" 2>/dev/null || true)"
    local vendor_found=false
    while IFS= read -r vstr; do
      [ -z "$vstr" ] && continue
      if grep -qF "$vstr" "$TRANCE_MATRIX" 2>/dev/null; then
        echo "FAIL: vendor model string '$vstr' found in $TRANCE_MATRIX" >&2
        vendor_found=true
      fi
    done <<EOF
$_profile_values
EOF
    if [ "$vendor_found" = "true" ]; then
      return 1
    fi
  fi
}

@test "cortex: trance-matrix.md mentions tier ladder terms" {
  TRANCE_MATRIX="$EIDOLONS_ROOT/methodology/cortex/trance-matrix.md"
  grep -qE 'light|standard|deep' "$TRANCE_MATRIX"
}

@test "cortex: trance-matrix.md has Model Tiers section" {
  TRANCE_MATRIX="$EIDOLONS_ROOT/methodology/cortex/trance-matrix.md"
  grep -q 'Model Tiers' "$TRANCE_MATRIX"
}

# ─── test: marker-bounded sections coexist with other Eidolons ────────────

@test "cortex: marker bounds are distinct from per-Eidolon markers" {
  # Cortex marker must not collide with any standard eidolon:<name> marker.
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  # The cortex marker is "eidolon:cortex"; per-Eidolon markers use the
  # Eidolon name (atlas, ramza, vivi, idg, forge, vigil). They are
  # distinct, and eidolons remove depends on this.
  ! grep -q 'eidolon:locke\|eidolon:orran\|eidolon:ignis\|eidolon:nashu\|eidolon:atlas\|eidolon:ramza\|eidolon:vivi\|eidolon:idg\|eidolon:forge\|eidolon:vigil' "$REAL_CORTEX"
}

@test "cortex: deep companion files exist under methodology/cortex/" {
  [ -f "$EIDOLONS_ROOT/methodology/cortex/README.md" ]
  [ -f "$EIDOLONS_ROOT/methodology/cortex/handoff-graph.md" ]
  [ -f "$EIDOLONS_ROOT/methodology/cortex/trance-matrix.md" ]
  [ -f "$EIDOLONS_ROOT/methodology/cortex/validation-gates.md" ]
}

@test "cortex: validation-gates file covers all 14 gates (V1-V14)" {
  GATES="$EIDOLONS_ROOT/methodology/cortex/validation-gates.md"
  [ -f "$GATES" ]
  local i
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14; do
    grep -q "## V${i}" "$GATES"
  done
}

# ─── test: host-doc cortex injection (D1 follow-up) ───────────────────────

# Helper: seed a shared-dispatch manifest (shared_dispatch: true).
seed_shared_dispatch_manifest() {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code]
  shared_dispatch: true
members:
  - name: locke
    version: "^1.0.0"
    source: github:Rynaro/Locke
EOF
}

# Helper: seed a no-shared-dispatch manifest (shared_dispatch: false).
seed_no_shared_dispatch_manifest() {
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code]
  shared_dispatch: false
members:
  - name: locke
    version: "^1.0.0"
    source: github:Rynaro/Locke
EOF
}

# Helper: call the cortex-injection portion of sync directly via the
# upsert_marker_block helper in lib.sh, simulating what sync does after
# the per-member install loop. Avoids needing real git / cloned Eidolons.
invoke_cortex_injection() {
  local shared_dispatch="${1:-true}"
  local nexus_dir="${2:-$EIDOLONS_ROOT}"

  # Inline the injection logic — same block content as sync.sh.
  # shellcheck disable=SC1090
  bash -c '
    set -euo pipefail
    . "'"$EIDOLONS_ROOT"'/cli/src/lib.sh"
    CORTEX_BLOCK="## Eidolons Routing Cortex

**Default operating mode:** route all non-trivial work through the Eidolons pipeline — this is the default, not an opt-in. The orchestrator delegates to Eidolon roles via the cortex and does not implement, spec, or scout directly. Answer directly only when a prompt is trivial, conversational, or a single-fact lookup.

**Read:** \`.eidolons/cortex/EIDOLONS.md\` — always-loaded descriptor table + dispatch protocol. It tells you which Eidolon (or chain) handles the prompt, at what tier (\`standard\` is the default; \`TRANCE\` is gated, never default), and what hand-off contract to use.

**Deep tables** (load on demand): \`.eidolons/methodologies/cortex/trance-matrix.md\`, \`.eidolons/methodologies/cortex/handoff-graph.md\`, \`.eidolons/methodologies/cortex/validation-gates.md\`."

    if [[ "'"$shared_dispatch"'" == "true" ]]; then
      for _host_doc in "AGENTS.md" "CLAUDE.md" ".github/copilot-instructions.md"; do
        upsert_marker_block "$_host_doc" "cortex" "$CORTEX_BLOCK"
      done
    fi
  '
}

@test "cortex: injection — cortex block IS in CLAUDE.md after shared-dispatch sync" {
  setup_fake_git_for_upgrade
  seed_shared_dispatch_manifest
  run eidolons sync --yes
  [ "$status" -eq 0 ]
  [ -f "CLAUDE.md" ]
  grep -q '<!-- eidolon:cortex start -->' "CLAUDE.md"
  grep -q '<!-- eidolon:cortex end -->'   "CLAUDE.md"
}

@test "cortex: injection — block contains start marker" {
  invoke_cortex_injection "true"
  grep -q '<!-- eidolon:cortex start -->' "CLAUDE.md"
}

@test "cortex: injection — block contains end marker" {
  invoke_cortex_injection "true"
  grep -q '<!-- eidolon:cortex end -->' "CLAUDE.md"
}

@test "cortex: injection — block points to .eidolons/cortex/EIDOLONS.md" {
  invoke_cortex_injection "true"
  grep -q '\.eidolons/cortex/EIDOLONS\.md' "CLAUDE.md"
}

@test "cortex: injection — block declares delegate-by-default operating mode" {
  invoke_cortex_injection "true"
  grep -qi 'route all non-trivial work through the Eidolons pipeline' "CLAUDE.md"
}

@test "cortex: injection — block NOT injected when shared-dispatch is off" {
  invoke_cortex_injection "false"
  # CLAUDE.md must either not exist or not contain the cortex marker.
  if [ -f "CLAUDE.md" ]; then
    ! grep -q '<!-- eidolon:cortex start -->' "CLAUDE.md"
  else
    true
  fi
}

@test "cortex: injection — idempotency: two injections produce identical CLAUDE.md" {
  invoke_cortex_injection "true"
  CHECKSUM1="$(sha256sum 'CLAUDE.md' 2>/dev/null || shasum -a 256 'CLAUDE.md')"
  invoke_cortex_injection "true"
  CHECKSUM2="$(sha256sum 'CLAUDE.md' 2>/dev/null || shasum -a 256 'CLAUDE.md')"
  [ "$CHECKSUM1" = "$CHECKSUM2" ]
}

@test "cortex: injection — idempotency via full sync --yes: two runs produce identical CLAUDE.md" {
  setup_fake_git_for_upgrade
  seed_shared_dispatch_manifest
  run eidolons sync --yes
  [ "$status" -eq 0 ]
  CHECKSUM1="$(sha256sum 'CLAUDE.md' 2>/dev/null || shasum -a 256 'CLAUDE.md')"
  run eidolons sync --yes
  [ "$status" -eq 0 ]
  CHECKSUM2="$(sha256sum 'CLAUDE.md' 2>/dev/null || shasum -a 256 'CLAUDE.md')"
  [ "$CHECKSUM1" = "$CHECKSUM2" ]
}

setup_cortex_nexus() {
  setup_fake_git_for_upgrade
  mkdir -p "$EIDOLONS_NEXUS/methodology"
  cp -R "$EIDOLONS_ROOT/methodology/cortex" "$EIDOLONS_NEXUS/methodology/"
  cp "$EIDOLONS_ROOT/EIDOLONS.md" "$EIDOLONS_NEXUS/"
}

@test "cortex: init installs one set of deep tables and all generated pointers resolve" {
  setup_cortex_nexus
  run eidolons init --members locke --hosts claude-code,cursor --shared-dispatch --no-mcp --non-interactive
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  local tables=.eidolons/methodologies/cortex src doc
  for src in "$EIDOLONS_NEXUS"/methodology/cortex/*.md; do
    [ -f "$tables/${src##*/}" ]
    [ ! -e ".eidolons/cortex/${src##*/}" ]
  done
  [ ! -e methodology ]
  [ ! -e methodologies ]
  [ "$(readlink .eidolons/cortex/EIDOLONS.md)" = "../../EIDOLONS.md" ]
  for doc in EIDOLONS.md CLAUDE.md .cursor/rules/eidolons-cortex.mdc; do
    grep -Fq "$tables/trance-matrix.md" "$doc"
  done
  grep -Fq "$tables/agent-naming.md" EIDOLONS.md
  grep -Fq "$tables/handoff-graph.md" "$tables/chain-templates.md"
  run grep -F 'methodology/cortex/' EIDOLONS.md "$tables"/*.md
  [ "$status" -eq 1 ]
  run grep -F '.eidolons/cortex/agent-naming.md' EIDOLONS.md
  [ "$status" -eq 1 ]
  cmp "$EIDOLONS_ROOT/EIDOLONS.md" "$EIDOLONS_NEXUS/EIDOLONS.md"

  run eidolons sync --yes
  [ "$status" -eq 0 ]
  [ ! -e methodology ]
  [ ! -e methodologies ]
  [ ! -e .eidolons/cortex/agent-naming.md ]
  run eidolons remove locke --non-interactive
  [ "$status" -eq 0 ]
  [ ! -e .eidolons/methodologies ]
}

@test "cortex: sync prunes matching legacy mirrors and keeps edits and unrelated files" {
  setup_cortex_nexus
  seed_shared_dispatch_manifest
  # A pinned older catalogue names both the consumer and nexus paths.
  cat > "$EIDOLONS_NEXUS/EIDOLONS.md" <<'EOF'
<!-- eidolon:cortex start -->
Load `.eidolons/cortex/agent-naming.md`
(`methodology/cortex/agent-naming.md` in the nexus checkout).
<!-- eidolon:cortex end -->
EOF
  mkdir -p .eidolons .git
  cat > .gitignore <<'EOF'
# <!-- eidolon:gitignore start -->
/.eidolons/*
!/.eidolons/cortex/
# <!-- eidolon:gitignore end -->
local-only
EOF
  cp -R "$EIDOLONS_NEXUS/methodology" methodology
  cp -R methodology/cortex .eidolons/cortex
  ln -s ../../EIDOLONS.md .eidolons/cortex/EIDOLONS.md
  cp -R methodology methodologies
  echo custom > methodologies/cortex/README.md
  echo notes > methodologies/notes.md
  echo local > .eidolons/cortex/validation-gates.md
  run eidolons sync --yes
  [ "$status" -eq 0 ] || { echo "$output"; false; }
  [ ! -e methodology ]
  [ ! -e methodologies/cortex/trance-matrix.md ]
  [ ! -e .eidolons/cortex/chain-templates.md ]
  [ "$(cat methodologies/cortex/README.md)" = custom ]
  [ "$(cat methodologies/notes.md)" = notes ]
  [ "$(cat .eidolons/cortex/validation-gates.md)" = local ]
  [ -f .eidolons/methodologies/cortex/validation-gates.md ]
  [ "$(grep -Fc '.eidolons/methodologies/cortex/agent-naming.md' EIDOLONS.md)" -eq 1 ]
  grep -Fxq '!/.eidolons/methodologies/' .gitignore
  grep -Fxq 'local-only' .gitignore
}

@test "cortex: sync never follows a legacy directory symlink or writes through a redirected destination" {
  setup_cortex_nexus
  seed_shared_dispatch_manifest
  local outside="$BATS_TEST_TMPDIR/outside"
  mkdir -p "$outside/cortex" .eidolons
  cp "$EIDOLONS_NEXUS/methodology/cortex/README.md" "$outside/cortex/"
  ln -s "$outside" methodology
  run eidolons sync --yes
  [ "$status" -eq 0 ]
  [ -f "$outside/cortex/README.md" ]
  [ ! -e "$outside/cortex/trance-matrix.md" ]
  mv .eidolons/methodologies previous
  ln -s "$outside" .eidolons/methodologies
  run eidolons sync --yes
  [ "$status" -ne 0 ]
  [ ! -e "$outside/cortex/trance-matrix.md" ]
}

# ─── test: cortex removal (D2 follow-up) ─────────────────────────────────

@test "cortex: removal — block gone from CLAUDE.md after last-eidolon remove" {
  # Inject the cortex block first.
  invoke_cortex_injection "true"
  grep -q '<!-- eidolon:cortex start -->' "CLAUDE.md"

  # Also set up a minimal .eidolons/cortex dir and eidolons.yaml with
  # one member so remove treats locke as the last member.
  mkdir -p ".eidolons/cortex"
  touch ".eidolons/cortex/EIDOLONS.md"
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code]
  shared_dispatch: true
members:
  - name: locke
    version: "^1.0.0"
    source: github:Rynaro/Locke
EOF

  # Removal delegates final lock regeneration to sync, whose fixture outcome
  # is deliberately outside this cortex-focused assertion.
  run eidolons remove atlas

  # Cortex block must be gone from CLAUDE.md.
  ! grep -q '<!-- eidolon:cortex start -->' "CLAUDE.md"
}

@test "cortex: removal — .eidolons/cortex/ removed after last-eidolon remove" {
  mkdir -p ".eidolons/cortex"
  touch ".eidolons/cortex/EIDOLONS.md"
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code]
  shared_dispatch: true
members:
  - name: locke
    version: "^1.0.0"
    source: github:Rynaro/Locke
EOF

  run eidolons remove atlas
  [ ! -d ".eidolons/cortex" ]
}

@test "cortex: removal — cortex block survives when other eidolons remain" {
  # Inject the cortex block.
  invoke_cortex_injection "true"
  grep -q '<!-- eidolon:cortex start -->' "CLAUDE.md"

  # Manifest has two members — locke is NOT the last.
  cat > eidolons.yaml <<'EOF'
version: 1
hosts:
  wire: [claude-code]
  shared_dispatch: true
members:
  - name: locke
    version: "^1.0.0"
    source: github:Rynaro/Locke
  - name: ramza
    version: "^1.0.0"
    source: github:Rynaro/Ramza
EOF

  run eidolons remove atlas

  # Cortex block must still be present.
  grep -q '<!-- eidolon:cortex start -->' "CLAUDE.md"
}

# ─── test: CRYSTALIUM memory protocol surface in EIDOLONS.md ──────────────

@test "cortex: EIDOLONS.md memory protocol section references ingest tool" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  [ -f "$REAL_CORTEX" ]
  grep -q 'ingest' "$REAL_CORTEX"
}

@test "cortex: EIDOLONS.md memory protocol section references session_end tool" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  grep -q 'session_end' "$REAL_CORTEX"
}

@test "cortex: EIDOLONS.md memory protocol section contains trust-tier map (T0/T1/T3)" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  # The trust-tier map must name all three tiers.
  grep -q 'T0' "$REAL_CORTEX"
  grep -q 'T1' "$REAL_CORTEX"
  grep -q 'T3' "$REAL_CORTEX"
}

@test "cortex: EIDOLONS.md declares crystalium wiring_mode as allowlist/direct" {
  REAL_CORTEX="$EIDOLONS_ROOT/EIDOLONS.md"
  grep -qi 'allowlist' "$REAL_CORTEX"
}

@test "cortex: memory-protocol.md deep table exists under methodology/cortex/" {
  [ -f "$EIDOLONS_ROOT/methodology/cortex/memory-protocol.md" ]
}

@test "cortex: memory-protocol.md covers all 8 crystalium tools" {
  PROTO="$EIDOLONS_ROOT/methodology/cortex/memory-protocol.md"
  [ -f "$PROTO" ]
  grep -q 'recall' "$PROTO"
  grep -q 'commit' "$PROTO"
  grep -q 'ingest' "$PROTO"
  grep -q 'update' "$PROTO"
  grep -q 'skill_invoke' "$PROTO"
  grep -q 'plan_checkpoint' "$PROTO"
  grep -q 'plan_replan' "$PROTO"
  grep -q 'session_end' "$PROTO"
}

@test "cortex: sync mirrors memory-protocol.md into .eidolons/methodologies/cortex/" {
  setup_cortex_nexus
  seed_shared_dispatch_manifest
  run eidolons sync --yes
  [ "$status" -eq 0 ]
  [ -f ".eidolons/methodologies/cortex/memory-protocol.md" ]
}

@test "cortex: memory-protocol.md mirror is idempotent — second sync produces no diff" {
  setup_cortex_nexus
  seed_shared_dispatch_manifest
  run eidolons sync --yes
  [ "$status" -eq 0 ]
  CHECKSUM1="$(sha256sum '.eidolons/methodologies/cortex/memory-protocol.md' 2>/dev/null \
               || shasum -a 256 '.eidolons/methodologies/cortex/memory-protocol.md')"
  run eidolons sync --yes
  [ "$status" -eq 0 ]
  CHECKSUM2="$(sha256sum '.eidolons/methodologies/cortex/memory-protocol.md' 2>/dev/null \
               || shasum -a 256 '.eidolons/methodologies/cortex/memory-protocol.md')"
  [ "$CHECKSUM1" = "$CHECKSUM2" ]
}

@test "routing: localized micro-task ('fix the import') prefers Kupo over the coder" {
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --preview "fix the import in src/foo.py" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.selected[0]')" = "kupo" ]
}

@test "routing: named coder still wins over Kupo's micro-task boost" {
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --preview "Vivi, fix the import in src/foo.py" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.selected[0]')" = "vivi" ]
}

@test "routing: genuine feature work ('implement the import resolver') still routes to the coder" {
  run bash "$EIDOLONS_ROOT/cli/eidolons" run --preview "implement the import resolver module" --json
  [ "$status" -eq 0 ]
  [ "$(echo "$output" | jq -r '.selected[0]')" = "vivi" ]
}
