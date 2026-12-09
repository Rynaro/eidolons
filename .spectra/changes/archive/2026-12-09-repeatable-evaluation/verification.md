# Verification of the evaluation and search changes

## Repair evidence and cost

| Check | Observation |
|---|---|
| Broken base and verifier | The reference repair passes on a genuinely broken fixture. A green base, failed setup or unexpected verifier exit makes the run invalid. An independently exercised marker hook stayed untouched for an unexpected base exit in direct, fanout and cascade modes. The ledger recorded zero attempts. |
| Bounded handoff | A failed base verifier gives VIGIL the observed exit and the red-gate log. Failed edit hooks and invalid holdouts cannot receive task acceptance credit. |
| Repeated measurements | Concurrent matrix writers given one UTC timestamp reserved separate run directories. Baseline accepted the matched smoke pair. Regression tests covered tampered scorecards, partial runs, incompatible fingerprints, and a decline in all-repeat reliability. A 700-repeat fixture produced a valid report larger than 128 KiB. |
| Arm isolation and compatibility | Tests checked that the editor alone receives arm overrides. Four generated and four historical scorecards passed the Draft 2020-12 schema. Legacy comparisons require explicit opt-in. |
| Gauge | The offline Go suite, focused race tests and CLI build passed. Separate review confirmed that cancelled and failed attempts retain their cost, one check cannot establish task acceptance, and caller-supplied metrics keep their provenance. Replaying intact historical summaries preserves their bytes. Tampered metric digests are rejected. |

## Atlas search

The candidate source passed 71 Python tests and two subtests. A real MCP client started the cached Atlas 3.1.0 runtime with the candidate source mounted read-only and networking disabled. The client observed one match plus the overflow flag at a limit of one, an empty list for no matches, a typed failure for an invalid expression and an explicit oversize response. The process lifecycle tests also exercised timeout and cancellation.

On a synthetic tree of 2,000 files, the median peak of Python-traced allocations fell from 4,039,405 to 362,910 bytes. Repeating the experiment with the saved harness gave 4,039,267 and 362,941 bytes. Each pair used the same tree, the same container and the same search arguments. Every run returned one match and indicated overflow. The measurement covers Python allocations for this workload. It excludes ripgrep's process memory, host RSS, model tokens and API cost.

To reproduce, export the original module with `git show 338da0b:mcp-server/src/atlas_aci/tools/search_text.py` in the Atlas repository. Use the candidate's `mcp-server/src/atlas_aci/tools/search_text.py` as the other input. In the pinned Atlas runtime, run `python measure_atlas_search.py BEFORE.py AFTER.py` with both modules available read-only, networking disabled, one CPU and 512 MiB memory. The [measurements](atlas-search-measurement.json) include both module hashes, the image digest and the individual results. The [harness](measure_atlas_search.py) creates the synthetic corpus and alternates which implementation runs first.

## MCP discovery

The updated CLI completed strict live discovery for the checkout's five configured servers. Atlas advertised seven tools, Atomos four, Crystalium ten, Junction four and Tonberry eleven. The [discovery report](discovery.json) contains zero blocking, warning or indeterminate findings. This test used the published pins. The candidate Atlas tool calls above used a separate process.

A two-step Junction fixture then called the published tools through stdio. Atlas found a known definition, Atomos composed a handoff and verified the received bytes, Tonberry reported the active change, and Crystalium injected zero tokens with the memory gate closed. Altering the handoff caused verification to fail. Junction preserved the thread through both steps. The [observed result](handoff-result.json) came from the second step. No model was invoked.

A full-suite run encountered an intermittent transport diagnostic in the inherited-stdout timeout fixture. Fault injection reproduced an error-priority defect in which process cleanup hid a primary timeout. Both primary-timeout and cleanup-only paths now have regression coverage. The nine probe tests and 72 repeated focused cases passed. The original intermittent event's cause is unconfirmed.

## Repository checks

The final CLI run reported 2,079 passed, 12 skipped and zero failed across 2,091 Bats cases. The skips cover optional network and live-image tests, superseded diagnostics, Linux-only workflow tests and a host timing check. Shell lint, schema checks and the routing budget all passed. The always-loaded routing instructions measured 825 tokens with the repository's character proxy and its 850-token ceiling.

## Limits

No hosted workflow or paid model experiment ran. The tests establish local pipeline behavior and a reduction in Atlas search memory on the specified fixture. They do not establish a coding-quality advantage, a token saving, or independently verified acceptance for production tasks. Neither repository's published version or runtime pin changed.
