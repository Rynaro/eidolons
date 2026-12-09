# evals/results/ — the scorecard store

This directory is written by `eidolons eval swe --matrix <arms.json>` and is
**committed** — it is the persistent, diffable measurement log the H-WIN
campaign (and any future eval matrix) reads from.

## One directory per matrix run

`eidolons eval swe --matrix` writes to `runs/<run-id>/` under this directory. Each arm gets `<label>.scorecard.json`. The final `matrix.json` marks a completed run and records the SHA-256 of each arm scorecard. Baseline checks this digest before using a stored card. Concurrent invocations reserve separate directories. An interrupted invocation can leave a partial directory, which baseline discovery skips. Use `--no-store` for a dry measurement or `EIDOLONS_EVAL_RESULTS_DIR` to keep the results elsewhere.

A version 1.1 scorecard includes the parsed suite's SHA-256, the arm configuration fingerprint, a digest of the evaluator, sandbox loop and shared CLI library, the effective limits, and one record per requested repeat. The fingerprint covers the declared hook, arm environment, test wrapper, judge and limits. File-backed commands are hashed by content. The scorecard omits the raw commands, environment and test output. Ambient host settings, transitive hook dependencies and the actual provider model still need independent pinning for a production comparison.

The editor alone receives arm-specific environment variables. The suite setup, tests and judge use the common caller environment. Fixture setup commands and edit hooks are trusted host programs. A test wrapper covers only the commands delegated to it. An in-checkout holdout is useful for regression testing and does not establish independent protected grading.

## Outcomes and comparisons

| Outcome | Meaning |
|---|---|
| `accepted` | The broken fixture reached a passing verdict with valid verifier evidence. |
| `unresolved` | The repair did not reach a passing verdict within the configured attempts. |
| `rejected` | A protection, holdout or judge rejected the candidate. |
| `invalid` | The setup, base test, verifier or ledger could not support a measurement. |

Suites declare the expected base-test failure with `red_exit_code` (default 1). A mismatched base status ends the repeat before an edit hook runs. A failed edit hook invalidates the repeat even when a later command succeeds.

Invalid repeats remain in the denominator and set `valid: false`. The command emits evidence and exits 2. Invalid arms do not enter the paired comparison. Smoke runs use the suite's supplied reference fix, so their scores measure the harness itself. An arbitrary edit hook does not prove that a particular model ran.

`eidolons eval baseline <suite> [--label <arm>] [--against <older-scorecard>] --json` compares distinct, completed measurements with matching suite, arm, task set, repeat count, mode and declared configuration. A drop in resolution or all-repeat reliability, or any newly unresolved task, exits 5. Invalid, incompatible or missing evidence exits 1. An unchanged or improved measurement exits 0. These descriptive differences do not establish statistical significance.

The historical daily files stay readable. `--allow-legacy` explicitly enables comparisons between two compatible version 1.0 cards, labeled `legacy_unpinned`. They lack the fingerprints needed to compare them with new runs.

Optional `token_usage`, `estimated_cost_usd` and `pricing_source` fields are described in [the scorecard schema](../../schemas/eval-scorecard.schema.json). Missing usage or cost means unknown. No frontier pricing or savings are inferred from fixture runs.

## Compliance scorecards land here too

`eidolons eval compliance --json` output may be committed alongside the matrix
scorecards as `<UTC-date>-compliance-<qualifier>.scorecard.json` (a different
instrument, a different schema — see `cli/src/eval_compliance.sh`'s emitted
shape). Same store rationale: measurements are diffable history, not ephemera.
