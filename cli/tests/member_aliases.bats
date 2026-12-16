#!/usr/bin/env bats
load helpers

@test "legacy and new addresses keep identical route, policy and refusal" {
  for pair in "atlas locke map the code" "idg orran document this" "forge ignis compare the options" "vigil nashu diagnose this" "atlas locke please patch this file" "idg orran investigate this" "forge ignis implement this" "vigil nashu plan from scratch"; do
    read -r old new prompt <<<"$pair"
    before="$(eidolons run --preview --json "$old, $prompt")"
    after="$(eidolons run --preview --json "$new, $prompt")"
    [ "$before" = "$after" ]
  done
  eidolons run --preview --json "Locke, please patch this file" | jq -e '.refusal_rerouting and .selected == ["vivi"]'
}

@test "an alias is a lookup, not an extra candidate or a free-text rewrite" {
  for pair in "atlas locke" "idg orran" "forge ignis" "vigil nashu"; do
    read -r old new <<<"$pair"
    [ "$(eidolons roster "$old" --json)" = "$(eidolons roster "$new" --json)" ]
  done
  [ "$(eidolons roster scribe --json)" = "$(eidolons roster orran --json)" ]
  old="$(eidolons run --preview --json 'Ask ATLAS to map, then ask IDG to document this')"
  mixed="$(eidolons run --preview --json 'Ask Locke to map, then ask IDG to document this')"
  [ "$old" = "$mixed" ]
  [ "$(eidolons run --preview --json 'review the file Locke.md')" = "$(eidolons run --preview --json 'review the file Test.md')" ]
}

@test "legacy project is addressable by both names only on the verified host" {
  seed_manifest
  seed_lock
  mkdir -p .eidolons/atlas .claude/agents
  echo scout > .eidolons/atlas/PERSONA.md
  echo spec > .eidolons/atlas/SPEC.md
  printf 'name: atlas\n.eidolons/atlas/PERSONA.md\n' > .claude/agents/atlas.md
  for address in Locke ATLAS; do
    eidolons run --host claude-code --json "$address, map this" | jq -e '.decision=="dispatch" and .confidence==1'
    eidolons run --host cursor --json "$address, map this" | jq -e '.decision=="clarify"'
  done
}

@test "historical archive name and native package are independent of current repository" {
  . "$EIDOLONS_ROOT/cli/src/lib.sh"
  ROSTER_FILE="$BATS_TEST_TMPDIR/candidate.yaml"
  cat > "$ROSTER_FILE" <<'YAML'
eidolons:
  - name: locke
    aliases: [atlas]
    source: {repo: Rynaro/Locke}
    versions:
      releases:
        1.14.0: {provenance: {source_repo: Rynaro/ATLAS}}
        1.15.0: {provenance: {source_repo: Rynaro/Locke}}
YAML
  [ "$(canonical_member atlas)" = locke ]
  [ "$(release_member_name locke 1.14.0)" = atlas ]
  [ "$(release_member_name atlas 1.15.0)" = locke ]
  seed_manifest
  seed_lock
  [ "$(installed_member_name locke)" = atlas ]
  echo '  - name: locke' >> eidolons.lock
  run installed_member_name atlas
  [ "$status" -ne 0 ]
}

@test "pinned original catalogue still accepts the corresponding new member names" {
  . "$EIDOLONS_ROOT/cli/src/lib.sh"
  ROSTER_FILE="$BATS_TEST_TMPDIR/pre-transition.yaml"
  cat > "$ROSTER_FILE" <<'YAML'
eidolons:
  - {name: atlas, source: {repo: Rynaro/ATLAS}}
  - {name: idg, aliases: [scribe], source: {repo: Rynaro/IDG}}
  - {name: forge, source: {repo: Rynaro/FORGE}}
  - {name: vigil, source: {repo: Rynaro/VIGIL}}
YAML
  for pair in "atlas locke" "idg orran" "forge ignis" "vigil nashu"; do
    read -r old new <<<"$pair"
    [ "$(canonical_member "$new")" = "$old" ]
    [ "$(roster_get "$new" | jq -r .name)" = "$old" ]
  done
  [ "$(canonical_member scribe)" = idg ]
}
