#!/usr/bin/env bats

load helpers

setup_effective_package() {
  mkdir -p .eidolons/atlas/skills/locate
  cat > .eidolons/atlas/PERSONA.md <<'EOF'
# ATLAS persona
REFUSAL: never modify repository files.
HANDOFF: send implementation work to Vivi.
EOF
  printf '%s\n' '# ATLAS methodology' > .eidolons/atlas/SPEC.md
  printf '%s\n' '# Locate skill' 'Return evidence-anchored paths.' > .eidolons/atlas/skills/locate/SKILL.md
  cat > .eidolons/atlas/manifest.json <<'JSON'
{"schema_version":"3.0","eiis_version":"3.0.0","name":"atlas","version":"3.0.0","methodology":"ATLAS","entrypoints":{"persona":"PERSONA.md","spec":"SPEC.md"},"skills":{"locate":{"entrypoint":"skills/locate/SKILL.md","resources":[]}}}
JSON
  cat > .eidolons/atlas/install.receipt.json <<'JSON'
{"schema_version":"1.0","eiis_version":"3.0.0","package":{"name":"atlas","version":"3.0.0","manifest_sha256":"0000000000000000000000000000000000000000000000000000000000000000"},"installed_at":"2026-08-17T00:00:00Z","target":".eidolons/atlas","tree_sha256":"0000000000000000000000000000000000000000000000000000000000000000","adapters":[]}
JSON
}

@test "v3 effectiveness: all five hosts discover the same persona and spec" {
  setup_effective_package
  run bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas claude-code,codex,copilot,cursor,opencode' _ "$EIDOLONS_ROOT"
  [ "$status" -eq 0 ]
  for file in .claude/agents/atlas.md .codex/agents/atlas.toml .github/agents/atlas.agent.md .cursor/rules/atlas.mdc .cursor/agents/atlas.md .opencode/agents/atlas.md; do
    grep -q '.eidolons/atlas/PERSONA.md' "$file"
    grep -q '.eidolons/atlas/SPEC.md' "$file"
  done
}

@test "v3 effectiveness: Cursor agents + skills surfaces are emitted with EIIS 1.5 paths" {
  setup_effective_package
  run bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas cursor' _ "$EIDOLONS_ROOT"
  [ "$status" -eq 0 ]
  [ -f .cursor/rules/atlas.mdc ]
  [ -f .cursor/agents/atlas.md ]
  [ -e .cursor/skills/atlas-locate/SKILL.md ]
  grep -qE '^name:[[:space:]]*atlas-locate$' .cursor/skills/atlas-locate/SKILL.md
  grep -q '.eidolons/atlas/PERSONA.md' .cursor/agents/atlas.md
  # Receipt lists all three Cursor surfaces.
  run jq -e '[.adapters[] | select(.host=="cursor") | .path] | index(".cursor/rules/atlas.mdc") and index(".cursor/agents/atlas.md") and (map(test(".cursor/skills/atlas-locate")) | any)' .eidolons/atlas/install.receipt.json
  [ "$status" -eq 0 ]
}

@test "v3 effectiveness: Cursor skill pointer fallback when symlinks disabled" {
  setup_effective_package
  EIDOLONS_NO_SYMLINKS=1 bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas cursor' _ "$EIDOLONS_ROOT"
  [ -f .cursor/skills/atlas-locate/SKILL.md ]
  [ ! -L .cursor/skills/atlas-locate/SKILL.md ]
  grep -qF 'generated_by: eidolons' .cursor/skills/atlas-locate/SKILL.md
  grep -qF '.eidolons/atlas/skills/locate/SKILL.md' .cursor/skills/atlas-locate/SKILL.md
}

@test "v3 effectiveness: Cursor scout class projects readonly on agents file" {
  setup_effective_package
  # atlas is scout in the roster — readonly: true on Cursor agent frontmatter.
  bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas cursor' _ "$EIDOLONS_ROOT"
  grep -qE '^readonly:[[:space:]]*true$' .cursor/agents/atlas.md
}

@test "v3 effectiveness: stale Cursor skills are pruned when undeclared" {
  setup_effective_package
  mkdir -p .cursor/skills/atlas-stale
  printf '%s\n' '---' 'name: atlas-stale' 'description: stale' '---' > .cursor/skills/atlas-stale/SKILL.md
  bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas cursor' _ "$EIDOLONS_ROOT"
  [ ! -e .cursor/skills/atlas-stale/SKILL.md ]
  [ -e .cursor/skills/atlas-locate/SKILL.md ]
}

@test "v3 effectiveness: Claude adapter projects ATLAS's read-only capability class" {
  setup_effective_package
  run bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas claude-code' _ "$EIDOLONS_ROOT"
  [ "$status" -eq 0 ]
  grep -q '^tools: \[Read, Glob, Grep\]$' .claude/agents/atlas.md
  ! grep -q 'Bash\|Edit\|Write' .claude/agents/atlas.md
}

@test "v3 effectiveness: empty Claude allowlists survive a managed grant and revoke" {
  setup_effective_package
  for name in forge idg unregistered; do
    cp -R .eidolons/atlas ".eidolons/$name"
    run env EIDOLONS_NO_SYMLINKS=1 bash -c '
      . "$1/cli/src/lib.sh"
      . "$1/cli/src/lib_eiis_v3.sh"
      . "$1/cli/src/lib_mcp_wiring.sh"
      eiis_v3_render_adapters "$2" claude-code,copilot
      file=".claude/agents/$2.md"
      grep -Fxq "tools: []" "$file"
      cp "$file" before.md
      mcp_wiring_patch_agent_file claude-code "$file" crystalium "mcp__crystalium__*"
      grep -Fxq "tools: [mcp__crystalium__*]" "$file"
      mcp_wiring_unpatch_agent_file claude-code "$file" crystalium "mcp__crystalium__*"
      cmp before.md "$file"
    ' _ "$EIDOLONS_ROOT" "$name"
    [ "$status" -eq 0 ]
    ! grep -q '^tools:' ".claude/skills/$name-locate/SKILL.md"
    ! grep -q '^tools:' ".github/agents/$name.agent.md"
  done
}

@test "v3 effectiveness: skill content loads identically through symlink and pointer fallback" {
  setup_effective_package
  bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas claude-code' _ "$EIDOLONS_ROOT"
  cmp -s .claude/skills/atlas-locate/SKILL.md .eidolons/atlas/skills/locate/SKILL.md
  rm -f .claude/skills/atlas-locate/SKILL.md
  EIDOLONS_NO_SYMLINKS=1 bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas claude-code' _ "$EIDOLONS_ROOT"
  canonical="$(sed -n 's/.*Load `\([^`]*\)`.*/\1/p' .claude/skills/atlas-locate/SKILL.md | head -1)"
  [ "$canonical" = ".eidolons/atlas/skills/locate/SKILL.md" ]
  grep -q 'Return evidence-anchored paths' "$canonical"
}

@test "v3 effectiveness: adapters preserve refusal and handoff authority by reference without duplication" {
  setup_effective_package
  bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas claude-code,codex' _ "$EIDOLONS_ROOT"
  grep -q 'REFUSAL:' .eidolons/atlas/PERSONA.md
  grep -q 'HANDOFF:' .eidolons/atlas/PERSONA.md
  ! grep -q 'never modify' .claude/agents/atlas.md
  ! grep -q 'send implementation' .codex/agents/atlas.toml
}

@test "v3 effectiveness: an installed adapter activates the same route on repeated rendering" {
  seed_manifest
  seed_lock
  setup_effective_package
  before="$(eidolons run --json 'map the authentication flow')"
  bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas claude-code,codex,copilot,cursor,opencode' _ "$EIDOLONS_ROOT"
  after="$(eidolons run --json 'map the authentication flow')"
  [ "$(jq -r '.selected | length' <<< "$before")" -eq 0 ]
  bash -c '. "$1/cli/src/lib_eiis_v3.sh"; eiis_v3_render_adapters atlas claude-code,codex,copilot,cursor,opencode' _ "$EIDOLONS_ROOT"
  [ "$after" = "$(eidolons run --json 'map the authentication flow')" ]
  [ "$(printf '%s' "$after" | jq -r '.selected[0]')" = "atlas" ]
}

@test "v3 effectiveness: Claude compaction reinjection remains registered" {
  seed_manifest
  seed_lock
  setup_effective_package
  run eidolons harness install --hosts claude-code --non-interactive
  [ "$status" -eq 0 ]
  matcher="$(jq -r '.hooks.SessionStart[] | select(.hooks[].command | contains("claude-code-SessionStart")) | .matcher' .claude/settings.json)"
  [ "$matcher" = 'startup|resume|clear|compact' ]
  run eidolons harness check
  [ "$status" -eq 0 ]
}
