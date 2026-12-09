#!/usr/bin/env bats

@test "Codex release workers enforce ordered native receipts and preserve exact handoff bytes" {
  python3 -B "$BATS_TEST_DIRNAME/chain_workers_test.py"
}
