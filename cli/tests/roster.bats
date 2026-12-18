#!/usr/bin/env bats

load helpers

@test "roster: team view lists every Eidolon" {
  run eidolons roster
  [ "$status" -eq 0 ]
  [[ "$output" =~ Locke ]]
  [[ "$output" =~ ATLAS ]]
  [[ "$output" =~ RAMZA ]]
  [[ "$output" =~ cycle: ]]
  [[ "$output" =~ methodology: ]]
}

@test "roster atlas: captured output keeps the single-member summary" {
  run eidolons roster atlas
  [ "$status" -eq 0 ]
  [[ "$output" =~ Locke ]]
  [[ "$output" =~ ATLAS ]]
  [[ "$output" =~ Methodology: ]]
  [[ "$output" =~ Handoffs: ]]
  [[ "$output" =~ Security: ]]
}

@test "roster NAME: color defaults to the full portrait, including aliases" {
  for pair in ramza:ramza atlas:locke scribe:orran; do
    run env FORCE_COLOR=1 "$EIDOLONS_BIN" roster "${pair%:*}"
    [ "$status" -eq 0 ]
    [ "$output" = "$(cat "$EIDOLONS_ROOT/art/portraits/${pair#*:}-block.ans")" ]
  done
}

@test "roster: team, --compact and members without portraits still show cards" {
  run env FORCE_COLOR=1 "$EIDOLONS_BIN" roster
  [ "$status" -eq 0 ]
  [[ "$output" == *"Locke"* && "$output" == *"Gilgamesh"* ]]
  [[ "$output" == *"╔"* && "$output" != *$'\033[48;2;'* ]]

  run env FORCE_COLOR=1 "$EIDOLONS_BIN" roster atlas --compact
  [ "$status" -eq 0 ]
  [[ "$output" == *"Locke"* && "$output" == *"Handoffs"* ]]
  [[ "$output" == *"╔"* && "$output" != *$'\033[48;2;'* ]]

  run env FORCE_COLOR=1 "$EIDOLONS_BIN" roster crystalium
  [ "$status" -eq 0 ]
  [[ "$output" == *"CRYSTALIUM"* && "$output" == *"╔"* ]]
}

@test "roster NAME: plain mode, monochrome cards and JSON bypass the default portrait" {
  run env FORCE_COLOR=1 EIDOLONS_PLAIN=1 "$EIDOLONS_BIN" roster vivi
  [ "$status" -eq 0 ]
  [[ "$output" == *"Methodology:"* && "$output" != *$'\033'* ]]
  run env FORCE_COLOR=1 EIDOLONS_THEME=plain "$EIDOLONS_BIN" roster vivi
  [ "$status" -eq 0 ]
  [[ "$output" == *"╔"* && "$output" != *$'\033[48;2;'* ]]
  run env FORCE_COLOR=1 "$EIDOLONS_BIN" roster vivi --json
  [ "$status" -eq 0 ]
  jq -e '.name == "vivi"' <<<"$output" >/dev/null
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
  echo "$output" | jq -e '.name == "locke" and (.aliases | index("atlas") != null)' >/dev/null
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

@test "roster --portrait: aliases select the canonical block and line art" {
  run env FORCE_COLOR=1 "$EIDOLONS_BIN" roster atlas --portrait
  [ "$status" -eq 0 ]
  [ "$output" = "$(cat "$EIDOLONS_ROOT/art/portraits/locke-block.ans")" ]
  run env FORCE_COLOR=1 "$EIDOLONS_BIN" roster vigil --portrait=line
  [ "$status" -eq 0 ]
  [ "$output" = "$(cat "$EIDOLONS_ROOT/art/portraits/nashu-line.ans")" ]
}

@test "roster --portrait: explicit ASCII, plain output and pipes emit the line drawing without escapes" {
  expected="$(cat "$EIDOLONS_ROOT/art/portraits/vivi.txt")"
  run env FORCE_COLOR=1 "$EIDOLONS_BIN" roster vivi --portrait=ascii
  [ "$status" -eq 0 ]
  [ "$output" = "$expected" ]
  run env FORCE_COLOR=1 EIDOLONS_PLAIN=1 "$EIDOLONS_BIN" roster vivi --portrait
  [ "$status" -eq 0 ]
  [ "$output" = "$expected" ]
  run env FORCE_COLOR=1 EIDOLONS_THEME=plain "$EIDOLONS_BIN" roster vivi --portrait=line
  [ "$status" -eq 0 ]
  [ "$output" = "$expected" ]
  run env FORCE_COLOR=0 "$EIDOLONS_BIN" roster vivi --portrait=block
  [ "$status" -eq 0 ]
  [ "$output" = "$expected" ]
}

@test "roster --portrait: reject missing member, invalid style, conflicting views and services" {
  run eidolons roster --portrait
  [ "$status" -ne 0 ]
  [[ "$output" == *"Choose a member"* ]]
  run eidolons roster ramza --portrait=unknown
  [ "$status" -ne 0 ]
  [[ "$output" == *"--portrait=block"* ]]
  run eidolons roster gilgamesh --portrait --json
  [ "$status" -ne 0 ]
  [[ "$output" == *"separately"* ]]
  run eidolons roster gilgamesh --compact --portrait
  [ "$status" -ne 0 ]
  [[ "$output" == *"separately"* ]]
  run eidolons roster crystalium --portrait
  [ "$status" -ne 0 ]
  [[ "$output" == *"No portrait"* ]]
}

# ─── G15: source.repo casing audit ────────────────────────────────────────
# Requests through old IDs must resolve to the canonical GitHub source.
@test "roster source.repo casing matches GitHub canonical casing for all shipped Eidolons" {
  run eidolons roster atlas --json
  [ "$status" -eq 0 ]
  actual_atlas="$(echo "$output" | jq -r '.source.repo')"
  [ "$actual_atlas" = "Rynaro/Locke" ]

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
  [ "$actual_idg" = "Rynaro/Orran" ]

  run eidolons roster forge --json
  [ "$status" -eq 0 ]
  actual_forge="$(echo "$output" | jq -r '.source.repo')"
  [ "$actual_forge" = "Rynaro/Ignis" ]

  run eidolons roster vigil --json
  [ "$status" -eq 0 ]
  actual_vigil="$(echo "$output" | jq -r '.source.repo')"
  [ "$actual_vigil" = "Rynaro/Nashu" ]
}
