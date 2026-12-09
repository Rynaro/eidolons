#!/usr/bin/env bats

load helpers

@test "eval chain: public help identifies billed workers and patch-only replay" {
  run eidolons eval chain --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Codex sessions"* ]]
  [[ "$output" == *"--expect-sha256"* ]]
}

@test "eval chain: refuse to reuse a run directory" {
  mkdir existing
  echo "original" > existing/receipt.json
  run eidolons eval chain --out existing
  [ "$status" -ne 0 ]
  [[ "$output" == *"File exists"* ]]
  [ "$(cat existing/receipt.json)" = original ]
}

@test "eval chain: Docker preflight failure records a failed phase before any model call" {
  mkdir bin
  printf '#!/bin/sh\nexit 1\n' > bin/docker
  printf '#!/bin/sh\ntouch "%s"\n' "$TEST_PROJECT/billed" > bin/codex
  chmod +x bin/docker bin/codex
  export PATH="$TEST_PROJECT/bin:$PATH"
  run eidolons eval chain --out run
  [ "$status" -ne 0 ]
  jq -e '.status == "failed" and .phase == "prepare_checker"' run/receipt.json
  [ ! -e billed ]
  [[ "$output" != *"Traceback"* ]]
}

@test "eval chain: reject incomplete receipt and independently supplied digest mismatch" {
  mkdir evidence
  printf '%s\n' '{"fixture":"slug-id-allocation-v1","schema_version":1,"phase":"run_workers","status":"incomplete"}' > evidence/receipt.json
  run eidolons eval chain --verify evidence
  [ "$status" -ne 0 ]
  [[ "$output" == *"completed qualification receipt"* ]]

  local recorded retained
  recorded=$(printf 'a%.0s' {1..64})
  retained=$(printf 'b%.0s' {1..64})
  jq -n --arg digest "$recorded" '{schema_version:1, fixture:"slug-id-allocation-v1", phase:"complete", status:"passed",patch_sha256:$digest}' > evidence/receipt.json
  run eidolons eval chain --verify evidence --expect-sha256 "$retained"
  [ "$status" -ne 0 ]
  [[ "$output" == *"differs from the run receipt"* ]]
}

@test "eval chain: reject live flags during replay" {
  run eidolons eval chain --verify evidence --timeout 3
  [ "$status" -eq 2 ]
  [[ "$output" == *"apply only to live qualification"* ]]
}
