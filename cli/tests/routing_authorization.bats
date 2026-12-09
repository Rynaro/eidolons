#!/usr/bin/env bats
# PL-02: routing exposes authority separately from selection.  Consumers must
# be able to refuse a write even when a host adapter cannot enforce it yet.

load helpers

@test "routing: negative write intent is an explicit authorization boundary" {
  run eidolons run --preview "audit the loader and do not implement any changes" --json
  [ "$status" -eq 0 ]
  [ "$(jq -r '.route_contract.version' <<< "$output")" = "1.0" ]
  [ "$(jq -r '.route_contract.forbidden_operations | join(",")' <<< "$output")" = "write" ]
  [ "$(jq -r '.route_contract.authorized_operations | join(",")' <<< "$output")" = "read" ]
  [ "$(jq -r '.route_contract.enforcement' <<< "$output")" = "advisory-until-host-enforced" ]
}

@test "routing: a semantic decision digest is stable for identical input" {
  run eidolons run --preview "fix the retry bug" --json
  [ "$status" -eq 0 ]
  first="$(jq -r '.semantic_decision_digest' <<< "$output")"
  [[ "$first" =~ ^[a-f0-9]{64}$ ]]

  run eidolons run --preview "fix the retry bug" --json
  [ "$status" -eq 0 ]
  [ "$(jq -r '.semantic_decision_digest' <<< "$output")" = "$first" ]
}

@test "routing: capability receipt evidence does not grant authority" {
  run eidolons run --preview "audit the loader" --json
  [ "$status" -eq 0 ]
  [ "$(jq -r '.route_contract.capability_evidence.receipt' <<< "$output")" = ".eidolons/.readiness/receipt.json" ]
  [ "$(jq -r '.route_contract.authorized_operations | join(",")' <<< "$output")" = "read" ]
}

@test "routing: scoped restrictions preserve requested code edits and original paths" {
  seed_routing_members codex vivi
  local prompt
  for prompt in \
    "Implement the approved plan without changing the public API." \
    "Implement the existing design while keeping the schema unchanged." \
    "Implement the requirements, but don't edit docs/examples/QuickStart.md." \
    "Fix the retry bug. No API changes." \
    "No changes to the public API. Fix the retry bug." \
    "Fix the bug but only edit src/Retry.py." \
    "Fix the bug and keep everything else unchanged." \
    "Fix the bug without changing the database." \
    "Fix the bug without modifying authentication."; do
    run eidolons run "$prompt" --json
    [ "$status" -eq 0 ]
    jq -e '.selected == ["vivi"] and .route_contract.authorized_operations == ["read","write"]
      and .route_contract.forbidden_operations == [] and
      (.route_contract.write_constraints | length) == 1' <<< "$output"
  done

  run eidolons run --hook codex "Fix the retry bug but do not edit docs/examples/QuickStart.md or commit"
  jq -e '.hookSpecificOutput.additionalContext | contains("Route: vivi") and
    contains("do not edit docs/examples/QuickStart.md") and contains("Do not commit.") and
    (contains("Read-only") | not)' <<< "$output"
}

@test "routing: reference nouns do not add a planner, while real planning does" {
  seed_routing_members codex atlas ramza vivi
  run eidolons run "Implement the design and follow the requirements in docs/plan.md." --json
  jq -e '.selected == ["vivi"] and .model_tier_per_step == ["standard"]' <<< "$output"

  run eidolons run "Review the existing plan, design and requirements in docs/plan.md." --json
  jq -e '.selected == ["atlas"] and .route_contract.authorized_operations == ["read"]' <<< "$output"

  run eidolons run "Plan and implement the retry logic." --json
  jq -e '.selected == ["ramza","vivi"] and .model_tier_per_step == ["deep","standard"]' <<< "$output"
}

@test "routing: an explicit all-files boundary still overrides a requested edit" {
  seed_routing_members codex atlas vivi
  run eidolons run "Audit the loader and fix it, but do not modify any files." --json
  jq -e '.selected == ["atlas"] and .route_contract.authorized_operations == ["read"] and
    .route_contract.forbidden_operations == ["write"] and .route_contract.write_constraints == []' <<< "$output"
}

@test "routing: a read-only target can be fixed, while a read-only audit forbids writes" {
  seed_routing_members codex atlas vivi
  run eidolons run "Fix the bug in the read-only view." --json
  jq -e '.selected == ["vivi"] and .route_contract.authorized_operations == ["read","write"]' <<< "$output"
  run eidolons run "Run a read-only audit of the loader and suggest a fix." --json
  jq -e '.selected == ["atlas"] and .route_contract.authorized_operations == ["read"] and
    .route_contract.forbidden_operations == ["write"]' <<< "$output"
}

@test "routing: explicit approval conditions withhold edits and survive in the hook" {
  seed_routing_members codex vivi
  local prompt
  for prompt in \
    "Implement the fix only after approval" \
    "Wait for my approval before editing" \
    "Do not edit until I approve" \
    "Implement the fix after approval was granted" \
    "Fix the bug after I approve it" \
    "Fix the bug, but ask me before changing files"; do
    run eidolons run "$prompt" --json
    [ "$status" -eq 0 ]
    jq -e '.decision == "clarify" and .selected == [] and
      .route_contract.authorized_operations == ["read"] and
      .route_contract.forbidden_operations == ["write"] and
      (.route_contract.operation_preconditions | length == 1 and .[0].operation == "write")' <<< "$output"
  done
  run eidolons run --hook codex "Fix the bug after I approve it"
  jq -e '.hookSpecificOutput.additionalContext | contains("Wait for approval before editing")
    and contains("after I approve it") and (contains("Delegate in order") | not)' <<< "$output"
}

@test "routing: a commit approval condition still permits local edits" {
  seed_routing_members codex vivi
  run eidolons run "Fix the commit hook, but don't commit without approval" --json
  jq -e '.selected == ["vivi"] and .route_contract.authorized_operations == ["read","write"] and
    .route_contract.forbidden_operations == ["commit"] and
    .route_contract.operation_preconditions == [
      {operation:"commit",condition:"don\u0027t commit without approval"}]' <<< "$output"

  run eidolons run --hook codex "Fix the commit hook, but don't commit without approval"
  jq -e '.hookSpecificOutput.additionalContext | contains("Route: vivi") and
    contains("Do not commit.") and contains("don\u0027t commit without approval")' <<< "$output"

  run eidolons run "Fix the bug only after approval, and commit only after approval" --json
  jq -e '.selected == [] and .route_contract.forbidden_operations == ["commit","write"] and
    ([.route_contract.operation_preconditions[].operation] == ["write","commit"])' <<< "$output"

  run eidolons run "Fix the approval banner and keep its wording unchanged" --json
  jq -e '.selected == ["vivi"] and .route_contract.operation_preconditions == []' <<< "$output"
}
