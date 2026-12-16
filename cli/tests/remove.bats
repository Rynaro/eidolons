#!/usr/bin/env bats

load helpers

@test "remove: requires a manifest before mutating project state" {
  run eidolons remove atlas
  [ "$status" -ne 0 ]
  [[ "$output" =~ No\ eidolons\.yaml ]]
}

@test "remove: rm alias dispatches to the implemented command" {
  run eidolons rm atlas
  [ "$status" -ne 0 ]
  [[ "$output" =~ No\ eidolons\.yaml ]]
}

@test "retirement: project mutations identify both old members and preserve pins, locks and installed files" {
  seed_manifest_with atlas=^1.0.0 spectra==4.2.0 apivr==3.0.0
  seed_lock_with_versions atlas=1.0.0 spectra=4.2.0 apivr=3.0.0
  mkdir -p .eidolons/spectra .eidolons/apivr
  printf 'project data\n' > .eidolons/apivr/memory.md
  cp eidolons.yaml before.yaml
  cp eidolons.lock before.lock
  for args in 'sync --yes' 'add ramza --version stable' 'upgrade --project --yes' 'init --preset full --force --hosts raw'; do
    # These are constant test arguments, intentionally split into words.
    read -r -a command <<<"$args"
    run eidolons "${command[@]}"
    [ "$status" -ne 0 ]
    [[ "$output" == *'eidolons remove spectra'* && "$output" == *'eidolons remove apivr'* ]]
    cmp -s eidolons.yaml before.yaml
    cmp -s eidolons.lock before.lock
    [ "$(cat .eidolons/apivr/memory.md)" = "project data" ]
  done
}

@test "retirement: explicit removal archives signed lock and model pins before a fresh stable install" {
  setup_fake_git_for_upgrade
  seed_manifest_with atlas=^1.0.0 spectra==4.2.0 apivr==3.0.0
  seed_lock_with_versions atlas=1.0.0 spectra=4.2.0 apivr=3.0.0
  yq -i '.models.members.spectra.model = "legacy-model" |
    .models.hosts.codex.members.apivr.model = "legacy-coder-model" |
    .models.hosts.codex.members.atlas.model = "unrelated-model" |
    .composition.pipeline = ["atlas", "spectra", "apivr"]' eidolons.yaml
  yq -i '(.members[] | select(.name == "spectra")) |=
    (.archive_sha256 = "legacy-signed-sha" | .verification = "verified")' eidolons.lock
  cp eidolons.yaml before.yaml
  cp eidolons.lock before.lock
  mkdir -p .eidolons/spectra .codex/agents .spectra/changes
  printf 'live state\n' > .eidolons/spectra/state.md
  printf 'name = "spectra"\ndeveloper_instructions = "Load .eidolons/spectra/PERSONA.md."\n' > .codex/agents/spectra.toml
  cp .codex/agents/spectra.toml before-adapter.toml
  printf 'history\n' > .spectra/changes/history.md
  printf 'personal\n<!-- eidolon:spectra start -->\nlegacy\n<!-- eidolon:spectra end -->\n' > AGENTS.md
  chmod 0600 AGENTS.md
  mkdir -p .claude/skills/spectra-copied
  printf 'legacy copied skill\n' > .claude/skills/spectra-copied/SKILL.md
  printf '{"name":"spectra","skills":[{"vendor_path":"./.claude/skills/spectra-copied/SKILL.md"}]}\n' > .eidolons/spectra/install.manifest.json

  run eidolons remove spectra
  [ "$status" -eq 0 ]
  archives=(.eidolons/retired-spectra.*)
  [ "${#archives[@]}" -eq 1 ]
  archive="${archives[0]}"
  cmp -s "$archive/eidolons.yaml" before.yaml
  cmp -s "$archive/eidolons.lock" before.lock
  [ ! -e .eidolons/spectra ]
  [ ! -e .codex/agents/spectra.toml ]
  [ "$(cat "$archive/.eidolons/spectra/state.md")" = "live state" ]
  cmp -s before-adapter.toml "$archive/.codex/agents/spectra.toml"
  [ "$(cat "$archive/.claude/skills/spectra-copied/SKILL.md")" = 'legacy copied skill' ]
  [ ! -f .claude/skills/spectra-copied/SKILL.md ]
  [ "$(cat AGENTS.md)" = personal ]
  [ "$(stat -c '%a' AGENTS.md 2>/dev/null || stat -f '%Lp' AGENTS.md)" = 600 ]
  [ "$(cat .spectra/changes/history.md)" = history ]
  [ "$(yq '.models.members.spectra' eidolons.yaml)" = null ]
  [ "$(yq -r '.members[] | select(.name == "apivr") | .version' eidolons.yaml)" = "=3.0.0" ]
  [ ! -f "$FAKE_INSTALL_LOG" ]

  run eidolons remove apivr
  [ "$status" -eq 0 ]
  [ "$(yq '.models.hosts.codex.members.apivr' eidolons.yaml)" = null ]
  [ "$(yq '.models.hosts.codex.members.atlas.model' eidolons.yaml)" = unrelated-model ]
  [ "$(yq -o=json -I=0 '.composition.pipeline' eidolons.yaml)" = '["atlas"]' ]
  run eidolons add ramza vivi --version stable --non-interactive
  [ "$status" -eq 0 ]
  for name in ramza vivi; do
    stable="$(NAME="$name" yq -r '.eidolons[] | select(.name == strenv(NAME)) | .versions.pins.stable' "$EIDOLONS_ROOT/roster/index.yaml")"
    [ "$(NAME="$name" yq -r '.members[] | select(.name == strenv(NAME)) | .version' eidolons.yaml)" = "=$stable" ]
    [ "$(NAME="$name" yq -r '.members[] | select(.name == strenv(NAME)) | .version' eidolons.lock)" = "$stable" ]
  done
  ! grep -q 'legacy-signed-sha\|name: spectra\|name: apivr' eidolons.lock
  [ ! -e .codex/agents/spectra.toml ]
}

@test "retirement: lock-only and model-only entries can be archived" {
  seed_manifest
  seed_lock_with_versions atlas=1.0.0 spectra=4.2.0
  yq -i '.models.hosts.codex.members.apivr.model = "legacy-coder"' eidolons.yaml
  run eidolons remove spectra
  [ "$status" -eq 0 ]
  [ "$(yq '.members | length' eidolons.lock)" -eq 1 ]
  run eidolons sync --dry-run
  [ "$status" -ne 0 ]
  [[ "$output" == *'eidolons remove apivr'* ]]
  run eidolons remove apivr
  [ "$status" -eq 0 ]
  [ "$(yq '.models.hosts.codex.members.apivr' eidolons.yaml)" = null ]
  [ "$(yq '.members | length' eidolons.yaml)" -eq 1 ]
}

@test "retirement: preserves a handwritten adapter with the retired name for manual review" {
  seed_manifest_with apivr==3.0.0
  mkdir -p .codex/agents .claude/agents .github/instructions
  printf 'name = "apivr"\ndeveloper_instructions = "Use this project-specific workflow."\n' > .codex/agents/apivr.toml
  printf -- '---\nname: apivr\n---\nThe old installation lived in .eidolons/apivr/.\n' > .claude/agents/apivr.md
  printf '<!-- eidolon:apivr start -->\nLegacy generated instructions\n<!-- eidolon:apivr end -->\n' > .github/instructions/apivr.instructions.md
  cp .codex/agents/apivr.toml personal.toml
  cp .claude/agents/apivr.md personal.md

  run eidolons remove apivr
  [ "$status" -eq 0 ]
  [[ "$output" == *"Review '.codex/agents/apivr.toml' and disable it manually"* ]]
  [[ "$output" == *"Review '.claude/agents/apivr.md' and disable it manually"* ]]
  cmp -s personal.toml .codex/agents/apivr.toml
  cmp -s personal.md .claude/agents/apivr.md
  [ ! -f .github/instructions/apivr.instructions.md ]
  archives=(.eidolons/retired-apivr.*)
  [ -f "${archives[0]}/.github/instructions/apivr.instructions.md" ]
  [ "$(yq '.members | length' eidolons.yaml)" -eq 0 ]
}

@test "retirement: archives generated EIIS v3 discovery, preserving unrelated same-prefix skills" {
  seed_manifest_with spectra==4.2.0
  mkdir -p .eidolons/spectra/skills/plan
  touch .eidolons/spectra/{PERSONA.md,SPEC.md}
  printf '{"name":"spectra","skills":{"plan":{"entrypoint":"skills/plan/SKILL.md"}}}\n' > .eidolons/spectra/manifest.json
  printf '{"package":{"name":"spectra"}}\n' > .eidolons/spectra/install.receipt.json
  printf -- '---\nname: spectra-plan\ndescription: An installed skill\n---\n' > .eidolons/spectra/skills/plan/SKILL.md
  run bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters spectra claude-code,codex,copilot,cursor,opencode' _ "$EIDOLONS_ROOT"
  [ "$status" -eq 0 ]
  [ -L .claude/skills/spectra-plan/SKILL.md ]
  [ -L .cursor/skills/spectra-plan/SKILL.md ]
  mkdir -p .claude/skills/spectra-personal
  printf 'personal skill\n' > personal.md
  ln -s ../../../personal.md .claude/skills/spectra-personal/SKILL.md
  printf 'separate notes\n' > .cursor/skills/spectra-plan/notes.md
  printf '{"agent":{"spectra":{"permission":{"task":{"*":"deny","kupo":"allow"}}},"atlas":{"permission":{"task":{"*":"deny","spectra":"allow","kupo":"allow"}}},"external":{"mode":"subagent"}}}\n' > opencode.json
  cp opencode.json before-opencode.json
  printf 'mcps:\n  - name: crystalium\n    integrity: {value: preserved}\n    hosts_wired: [.claude/agents/spectra.md, .claude/agents/atlas.md]\n' > eidolons.mcp.lock
  cp eidolons.mcp.lock before-mcp.lock

  run eidolons remove spectra
  [ "$status" -eq 0 ]
  archives=(.eidolons/retired-spectra.*)
  archive="${archives[0]}"
  [ "$(wc -l < <(jq -r '.adapters[].path' "$archive/.eidolons/spectra/install.receipt.json") | tr -d ' ')" -eq 8 ]
  while IFS= read -r adapter; do
    [ -e "$archive/$adapter" ]
    [ ! -e "$adapter" ]
    [ ! -L "$adapter" ]
  done < <(jq -r '.adapters[].path' "$archive/.eidolons/spectra/install.receipt.json")
  [ -L .claude/skills/spectra-personal/SKILL.md ]
  [ "$(cat .claude/skills/spectra-personal/SKILL.md)" = "personal skill" ]
  [ "$(cat .cursor/skills/spectra-plan/notes.md)" = "separate notes" ]
  cmp -s before-opencode.json "$archive/opencode.json"
  cmp -s before-mcp.lock "$archive/eidolons.mcp.lock"
  [ "$(yq -o=json -I=0 '.mcps[0].hosts_wired' eidolons.mcp.lock)" = '[".claude/agents/atlas.md"]' ]
  [ "$(yq -r '.mcps[0].integrity.value' eidolons.mcp.lock)" = preserved ]
  jq -e '.agent.spectra == null and .agent.atlas.permission.task.spectra == null and .agent.external.mode == "subagent"' opencode.json
}

@test "retirement: custom receipt identifies adapters without moving the custom package or trusting arbitrary receipt paths" {
  seed_manifest
  seed_lock_with_versions atlas=1.0.0 apivr=3.0.0
  yq -i '(.members[] | select(.name == "apivr") | .target) = "./custom package"' eidolons.lock
  mkdir -p 'custom package' .cursor/rules .claude/skills/apivr-loop
  printf 'custom plan\n' > 'custom package/SKILL.md'
  printf 'registered vendor rule\n' > .cursor/rules/apivr.mdc
  ln -s '../../../custom package/SKILL.md' .claude/skills/apivr-loop/SKILL.md
  printf 'personal instructions\n' > unrelated.md
  printf '{"package":{"name":"apivr"},"adapters":[{"path":".cursor/rules/apivr.mdc"},{"path":"unrelated.md"}]}\n' > 'custom package/install.receipt.json'

  run eidolons remove apivr
  [ "$status" -eq 0 ]
  [[ "$output" == *'custom package'* ]]
  [ -f 'custom package/install.receipt.json' ]
  [ "$(cat 'custom package/SKILL.md')" = 'custom plan' ]
  [ "$(cat unrelated.md)" = 'personal instructions' ]
  [ ! -e .cursor/rules/apivr.mdc ]
  [ ! -L .claude/skills/apivr-loop/SKILL.md ]
  archives=(.eidolons/retired-apivr.*)
  archive="${archives[0]}"
  [ -f "$archive/.cursor/rules/apivr.mdc" ]
  [ -L "$archive/.claude/skills/apivr-loop/SKILL.md" ]
}

# ─── G-A1.3: dispatch-pointer removed on last-Eidolon removal (PR-A1) ────

@test "dispatch pointer removed: last-Eidolon remove cleans CLAUDE/GEMINI/copilot blocks; user content preserved" {
  # Seed a single-member manifest so atlas IS the last Eidolon.
  seed_manifest

  # Seed user-authored content surrounding the dispatch-pointer block.
  cat > CLAUDE.md <<'USER_CLAUDE'
# Personal Claude notes

Some pre-existing user content above.

USER_CLAUDE

  # Apply the dispatch-pointer block (and a cortex block in CLAUDE.md for G-A1.2 round-trip).
  bash -c "
    set -e
    . '$EIDOLONS_ROOT/cli/src/lib.sh' >/dev/null 2>&1
    upsert_marker_block CLAUDE.md cortex 'cortex body for removal test'
    apply_dispatch_pointers 'CLAUDE.md,GEMINI.md,.github/copilot-instructions.md'
  " 2>/dev/null

  # Confirm both blocks landed in CLAUDE.md before the remove.
  grep -qF "<!-- eidolon:dispatch-pointer start -->" CLAUDE.md
  grep -qF "<!-- eidolon:cortex start -->"           CLAUDE.md
  [ -f GEMINI.md ]
  [ -f .github/copilot-instructions.md ]

  # Run eidolons remove atlas (the only member → last-Eidolon path).
  # Removal must finish without a sync re-creating the project pointers.
  seed_lock
  run eidolons remove atlas
  [ "$status" -eq 0 ]
  [ "$(yq '.members | length' eidolons.lock)" -eq 0 ]

  # Both blocks gone from CLAUDE.md.
  ! grep -qF "<!-- eidolon:dispatch-pointer start -->" CLAUDE.md
  ! grep -qF "<!-- eidolon:cortex start -->"           CLAUDE.md

  # User content above the block survives byte-for-byte.
  grep -qF "# Personal Claude notes"              CLAUDE.md
  grep -qF "Some pre-existing user content above" CLAUDE.md

  # GEMINI.md and copilot file have their blocks stripped too. (When the
  # file held nothing but the block, what remains is an empty/whitespace
  # file — assert via absence-of-marker, not non-existence-of-file.)
  ! grep -qF "<!-- eidolon:dispatch-pointer start -->" GEMINI.md
  ! grep -qF "<!-- eidolon:dispatch-pointer start -->" .github/copilot-instructions.md
}
