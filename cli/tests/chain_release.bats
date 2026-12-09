#!/usr/bin/env bats

@test "Chain release pins reject wrong tags, same-version impostors, and installation drift" {
  python3 -B "$BATS_TEST_DIRNAME/chain_release_test.py"
}
