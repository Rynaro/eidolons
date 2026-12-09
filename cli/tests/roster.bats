#!/usr/bin/env bats

load helpers

@test "roster: team view lists every Eidolon" {
  run eidolons roster
  [ "$status" -eq 0 ]
  [[ "$output" =~ ATLAS ]]
  [[ "$output" =~ RAMZA ]]
  [[ "$output" =~ cycle: ]]
  [[ "$output" =~ methodology: ]]
}

@test "roster atlas: single-member summary" {
  run eidolons roster atlas
  [ "$status" -eq 0 ]
  [[ "$output" =~ ATLAS ]]
  [[ "$output" =~ Methodology: ]]
  [[ "$output" =~ Handoffs: ]]
  [[ "$output" =~ Security: ]]
}

@test "roster atlas --methodology: methodology view only" {
  run eidolons roster atlas --methodology
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.name == "ATLAS"' >/dev/null
  echo "$output" | jq -e '.cycle' >/dev/null
}

@test "roster atlas --handoffs: handoff view only" {
  run eidolons roster atlas --handoffs
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.downstream | length > 0' >/dev/null
}

@test "roster atlas --references: references list" {
  run eidolons roster atlas --references
  [ "$status" -eq 0 ]
  [[ "$output" =~ research/ ]]
}

@test "roster atlas --json: full entry as JSON" {
  run eidolons roster atlas --json
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.name == "atlas"' >/dev/null
  echo "$output" | jq -e '.source.repo' >/dev/null
}

@test "roster: unknown name exits 1 with actionable message" {
  run eidolons roster not-a-real-eidolon
  [ "$status" -eq 1 ]
  [[ "$output" =~ not\ found ]]
}

@test "roster: presets, handoffs and MCP grants reference the active catalog" {
  yq -o=json '.' "$EIDOLONS_ROOT/roster/index.yaml" | jq -e '
    . as $roster | [.eidolons[].name] as $names |
    ([.eidolons[] | select(.capability_class == "planner") | .name] == ["ramza"]) and
    ([.eidolons[] | select(.capability_class == "coder") | .name] == ["vivi"]) and
    ($roster.presets | [.[] | .members[]] | all(. as $id | $names | index($id))) and
    ($roster.eidolons | [.[].handoffs | (.upstream[], .downstream[], .lateral[]?)] |
      all(. as $id | $id == "orchestrator" or ($names | index($id))))
  ' >/dev/null
  yq -o=json '.' "$EIDOLONS_ROOT/roster/mcps.yaml" | jq -e '
    [.mcps[] | .grants_to_eidolons | arrays | .[]] as $granted |
    ($granted | all(. != "spectra" and . != "apivr")) and
    (.mcps[] | select(.name == "tonberry") | .grants_to_eidolons | index("ramza") | not)
  ' >/dev/null
}

@test "roster -h: help prints" {
  run eidolons roster -h
  [ "$status" -eq 0 ]
  [[ "$output" =~ Usage:\ eidolons\ roster ]]
}

# ─── G15: source.repo casing audit ────────────────────────────────────────
# Static check: assert that roster/index.yaml source.repo values match the
# GitHub canonical casing confirmed by the audit in spec §2.
# Canonical values (verified 2026-05-04 via GitHub API / curl redirect):
#   atlas  → Rynaro/ATLAS
#   ramza → Rynaro/Ramza
#   vivi  → Rynaro/Vivi
#   idg    → Rynaro/IDG
#   forge  → Rynaro/FORGE
#   vigil  → Rynaro/VIGIL
@test "roster source.repo casing matches GitHub canonical casing for all shipped Eidolons" {
  run eidolons roster atlas --json
  [ "$status" -eq 0 ]
  actual_atlas="$(echo "$output" | jq -r '.source.repo')"
  [ "$actual_atlas" = "Rynaro/ATLAS" ]

  run eidolons roster ramza --json
  [ "$status" -eq 0 ]
  actual_ramza="$(echo "$output" | jq -r '.source.repo')"
  [ "$actual_ramza" = "Rynaro/Ramza" ]

  run eidolons roster vivi --json
  [ "$status" -eq 0 ]
  actual_vivi="$(echo "$output" | jq -r '.source.repo')"
  [ "$actual_vivi" = "Rynaro/Vivi" ]

  run eidolons roster idg --json
  [ "$status" -eq 0 ]
  actual_idg="$(echo "$output" | jq -r '.source.repo')"
  [ "$actual_idg" = "Rynaro/IDG" ]

  run eidolons roster forge --json
  [ "$status" -eq 0 ]
  actual_forge="$(echo "$output" | jq -r '.source.repo')"
  [ "$actual_forge" = "Rynaro/FORGE" ]

  run eidolons roster vigil --json
  [ "$status" -eq 0 ]
  actual_vigil="$(echo "$output" | jq -r '.source.repo')"
  [ "$actual_vigil" = "Rynaro/VIGIL" ]
}
