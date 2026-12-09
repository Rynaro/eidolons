#!/usr/bin/env bats

@test "frozen chain checker qualifies only the exact bounded patch" {
  run python3 -B "$BATS_TEST_DIRNAME/chain_verify_test.py"
  [ "$status" -eq 0 ] || { printf '%s\n' "$output"; return 1; }
}
