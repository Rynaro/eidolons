# Live MCP validation on 8 December 2026

Docker Desktop started successfully on Apple Silicon. The engine reported
29.8.0. The five checkout registrations and the disposable ten-member
consumer both produced the same [tool inventory](discovery.json). Strict
verification returned zero blocks, warnings or indeterminate checks.
The final offline repair preview produced no drift.

## Tool calls

| Server | Locked release | Advertised | Live results |
|---|---|---:|---|
| Atlas-ACI | 3.1.0 | 7 | Read files and directories, searched text, resolved `toml_key` through symbol and graph queries and retrieved a byte-exact Memex excerpt. The server correctly refused repository test execution with its default settings. |
| Atomos | 0.2.0 | 4 | Composed a handoff and an externalization manifest, verified a pin and accepted the original handoff. The modified payload failed blocking verification. |
| Crystalium | 2.5.0 | 10 | Wrote and recalled a temporary record, updated it and checked both context gates. Replanned an execution checkpoint and retrieved the current revision in recall and graph export. Ingest accepted a valid payload and rejected a bad hash. A missing skill returned exit 127. Session end queued a Dream run. |
| Junction | 0.4.0 | 4 | Verified an integrity-checked fixture, rejected altered bytes and a mismatched thread, accepted a matching injection, and ran a two-step shell plan in a disposable project. The fourth advertised tool is a permanent planning stub. |
| Tonberry | 0.5.2 | 11 | Assessed project scope, listed changes, checked status, verified an earlier archive in blocking mode and managed this change through its lifecycle. |

The initial Atlas image produced an empty index while returning success.
The 3.1.0 OCI label and digest match the catalogue. Its MCP handshake reports
1.30.0. A full offline run indexed 764 files and 13,454 symbols. A later
incremental run under the 1 GiB limit and read-only root filesystem left
768 indexed files and 13,520 symbols. The index is partial. Eleven files
reported parser errors and the release skipped 108 Go files. File and text
tools remain available for those paths.

The original Crystalium 2.1.0 registration lacked `assemble_context` and
closed stdout on the first cold model load. Under the standard profile,
the replacement used lexical retrieval without downloading weights. The
closed gate returned zero tokens. Write tests used disposable stores. The
checkout's one-shot memory preflight exited successfully with zero matches.
No model turn, real skill command or completed Dream run was required.

## Host and workflow evidence

Codex CLI 0.166.0 loaded all five project registrations. Fresh local app-server
sessions in both projects reported five connected servers. A native tool
call on each returned the expected result. These calls used an offline
provider and no model turns. Codex descriptors inherit project tools. The
host test did not dispatch ten named model sessions.

The consumer installed ten agent descriptors for each host. All 50 Claude
agent and server combinations matched the catalogue before and after repair.
Crystalium was available to all ten. ATLAS, Kupo and Vivi received Atlas-ACI.
IDG, Kupo, SPECTRA, VIGIL and Vivi received Tonberry. Atomos and Junction
remained orchestration transports. Claude Code detected five registrations
in an inert discovery fixture and requested approval. No approval was changed.

The Junction shell test used deterministic ATLAS and SPECTRA entry points.
The first located a definition and asked Atomos to compose the handoff.
The second received the envelope path from Junction, verified the original,
rejected a modified copy, checked the active Tonberry change and confirmed
the closed Crystalium gate. The trace recorded two completed steps.

## Regression evidence

- The full Nexus run completed with 2,057 passes and 10 skips. After the
  release-specific adapter landed, 594 affected tests passed with one
  opt-in skip. The skipped Docker round trip passed separately. A further
  version-switch run passed 180 tests with the same opt-in skip.
- The protocol fixtures checked pagination, malformed input, process
  deadlines, child cleanup and redacted failures. Unsafe commands and
  environment overrides failed before launch. Empty discovery failed.
- Removing Junction arguments first produced a false clean report.
  The new test received a blocking finding, repaired the generated arguments
  and then passed strict verification. Switching Junction in a lock-only
  project reproduced an obsolete Codex path before the fix and updated both
  host files and the receipt afterward.
- The sibling Crystalium source fixes cover stdio startup and execution
  expiry. The recall and graph group passed 82 tests with one expected
  failure. The entry-point, HTTP and CLI group passed 87 tests. The
  compatibility patch recreated the two corrected TTL modules byte for
  byte from the pinned image sources. Incorrect source or result hashes
  failed closed.
- Lint, schemas, the 825-token routing budget check and whitespace checks
  passed. VIGIL independently reviewed the implementation and the artifacts.

## Repeat the checks from this checkout

```sh
export EIDOLONS_NEXUS="$PWD"
./cli/eidolons mcp verify --strict --probe --json
./cli/eidolons mcp sync --dry-run
codex mcp list
EIDOLONS_TEST_LIVE_MCP=1 bats --filter 'live round trip' cli/tests/mcp_resources.bats
```

Discovery starts the servers without invoking tools. The optional Docker test
uses the locally cached image with networking disabled and a temporary home.
The generated Codex configuration and Atlas index are machine-local. Global
host settings and the installed CLI were left unchanged.
