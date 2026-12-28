# Changelog

All notable changes to the **Eidolons nexus** are documented here. The nexus versions independently from individual Eidolons and from EIIS.

Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versioning follows [Semantic Versioning](https://semver.org/).

---

## [Unreleased]

## [5.7.0] — 2026-12-28 — Grok Build model profiles

### Changed

- [Grok Build](https://github.com/Rynaro/eidolons/blob/v5.7.0/docs/model.md#grok-build-profiles) now defaults to included models. The `grok-build` profile uses standard-speed Composer 2.5 and Grok 4.7 at medium or high effort. Opt into `grok-build-multi-vendor` for Haiku 5.5, Composer 2.5 and Fable 5.2.
- The next `eidolons sync` applies the new default where no profile was selected. Existing `cursor-native` and `cursor` profile choices still select included and multi-vendor models respectively. The saved host ID stays `cursor`. Pins and calibration overrides still take precedence.
- `eidolons model list --host grok-build` marks the active profile for Grok Build. Text output shows one tier per line. JSON includes the legacy profile aliases.

## [5.6.1] — 2026-12-18 — Shared methodology installation

### Fixed

- `eidolons init` and `eidolons sync` install shared routing tables only in `.eidolons/methodologies/cortex/`. Running `sync` removes matching legacy copies and leaves edited or unrelated files in place.

## [5.6.0] — 2026-12-18 — Terminal portraits

### Changed

- `eidolons roster NAME` now shows a [full-color portrait](https://github.com/Rynaro/eidolons/blob/v5.6.0/docs/terminal-art/gallery/README.md) for each of the eight agents in a color terminal. Use `--compact` for stats and handoffs, or `--portrait=line` and `--portrait=ascii` for the two line drawings. Plain and redirected lookups keep their text summaries.
- `eidolons roster` keeps the compact team cards, with new artwork and a distinct accent for each agent in the default 256-color theme.

## [5.5.0] — 2026-12-16 — Four new member names

### Changed

- New installations use Locke (`locke`), Orran (`orran`), Ignis (`ignis`) and Nashu (`nashu`). ATLAS, IDG, FORGE and VIGIL remain valid ways to address the same members and remain the names of their methodologies.
- Existing exact pins keep their original packages and release evidence. The [migration guide](MIGRATION.md#four-member-names) explains how to keep an older catalogue or move an installation with its model settings, tools and permissions intact.
- The catalogue includes Junction 0.4.1, Crystalium 2.5.2 and Tonberry 0.5.4 for compatibility with both sets of names.

## [5.4.0] — 2026-12-16 — Member name compatibility

### Added

- The CLI accepts Locke (ATLAS), Orran (IDG), Ignis (FORGE) and Nashu (VIGIL) as names for the same four members. This release keeps the existing defaults. Each installed release retains its own package identity and archive prefix.
- Before following the renamed catalogue, upgrade the CLI or [pin the previous roster](MIGRATION.md#four-member-names). The methodologies, handoff rules, models and tool permissions stay the same.

## [5.3.1] — 2026-12-15 — Astra 6.3 for Codex deep tasks

### Changed

- RAMZA, FORGE, and VIGIL now use Astra 6.3 (`gpt-6.3-astra`) by default on Codex. RAMZA keeps high reasoning effort, and FORGE and VIGIL keep medium effort. Explicit model pins and tier overrides still take precedence.
- To refresh existing projects, run `eidolons upgrade --system` once, then run `eidolons sync` in each project.

## [5.3.0] — 2026-12-15 — Optional Esuna output filtering

### Added

- `eidolons esuna` installs a pinned [Esuna](https://github.com/Rynaro/esuna) CLI, runs filtered commands and manages opt-in project hooks for Claude Code, Codex, Cursor and OpenCode.
- `eidolons esuna enable --host codex --workspace-storage` lets sandboxed Codex sessions archive and recall output when home storage is read-only. New projects ignore Esuna’s host settings backups.

### Fixed

- `eidolons harness remove` preserves other tools’ Codex hooks and settings, including Esuna, and keeps unrelated handlers in shared Claude Code matcher groups.

## [5.2.1] — 2026-12-11 — Cursor session shim reinstall

### Fixed

- `eidolons harness install` rewrites a 5.1.0 Cursor/Grok Build `cursor-SessionStart.sh` when the lock already records `harness.schema_version`, without `--force`. The next session receives `{additional_context}`. Claude Code, Codex, and Copilot stay on `hookSpecificOutput`. ([#667](https://github.com/Rynaro/eidolons/issues/667), [#685](https://github.com/Rynaro/eidolons/pull/685))

## [5.2.0] — 2026-12-11 — Grok Build host aliases

### Added

- CLI host flags accept `grok` and `grok-build` as aliases for `cursor` (Grok Build). The saved host id and on-disk layout stay `cursor` / `.cursor/`. Applies to `init --hosts`, `harness install --hosts`, `run --host` / `--hook`, `model --host`, `canary --host`, and `telemetry capture --hook`.

## [5.1.1] — 2026-12-10 — Cursor sessionStart routing context

### Fixed

- Cursor and Grok Build `sessionStart` hooks accept `{additional_context}` and pass the routing digest through. Claude Code, Codex, and Copilot still require `hookSpecificOutput`. ([#667](https://github.com/Rynaro/eidolons/issues/667))

## [5.1.0] — 2026-12-09 — Reproducible RAMZA → Vivi qualification

### Added

- Run `eidolons eval chain --out ./chain-run` to qualify RAMZA and Vivi on a Python coding task in two live Codex sessions. The v5.1.0 command installs and verifies the v5.0.0 worker CLI, RAMZA 1.1.0 and Vivi 1.4.0. Each worker checks its CLI path and version before starting. Vivi receives RAMZA’s complete plan.
- Replay the frozen patch without a model call using `eidolons eval chain --verify ./chain-run --expect-sha256 "$PATCH_SHA256"`. The checker rebuilds a clean baseline and grades the patch in a digest-pinned Docker image. Replay needs only the saved patch, receipt and independently retained digest. [Usage and prerequisites](https://github.com/Rynaro/eidolons/blob/v5.1.0/docs/cli-reference.md#eidolons-eval-chain)

## [5.0.0] — 2026-12-09 — Installed-agent routing and canonical planning and coding seats

### Breaking changes

- RAMZA is the canonical planner and Vivi is the canonical coder. SPECTRA and APIVR-Δ have been retired from the catalogue, presets and tool grants. Existing projects can use `eidolons remove spectra` or `eidolons remove apivr` to archive the retired installation and its pins before installing the successor at its own stable release. See the [migration guide](https://github.com/Rynaro/eidolons/blob/v5.0.0/MIGRATION.md).
- `eidolons run` requires declared and locked members, installed persona and spec files, and an agent adapter for every step on a common host. An unavailable step withholds the entire chain. Use `--host HOST` to select a host and `--preview` to simulate routes from the catalogue.
- Custom compliance suites must declare `expected_dispatch` as an ordered array for every prompt. Controls use an empty array. Incomplete sessions and missing, extra or reversed dispatches fail. At multiple repeats, `--gate` uses the share of routed prompts that passed every repeat.

### Fixed

- Routing distinguishes a requested planning step from mentions of a plan in a file or task description. Host instructions retain scoped edit restrictions and withhold operations that require approval.
- Scoped release verification recognizes a valid early match in large lockfiles, including on Ubuntu.

## [4.11.0] — 2026-12-09 — Repeatable repair evaluation and bounded Atlas search

### Changed
- Pin [Atlas-ACI 3.1.1](https://github.com/Rynaro/atlas-aci/releases/tag/v3.1.1) at `sha256:23eb2c4b4d59d409179766f86ed0e814c459711e3565f65ac50e2c8913fb72a8`. Its text search stops after detecting overflow and reports oversized input and backend errors explicitly. The release workflow signs the image and publishes its build provenance and software bill of materials.
- SWE evaluation requires a failing base test and records per-repeat outcomes. Invalid fixtures and verifier failures now produce evidence and exit 2.
- Matrix evaluations preserve same-day repeats and keep raw arm commands and environment values out of scorecards. Baseline checks compare matching runs and report declines in repeat reliability.
- Gauge withholds task acceptance credit from interrupted runs and individual local checks while retaining their costs. Externally reported acceptance is identified as unverified. Gauge also checks digests of caller-supplied metrics on write, read and replay and no longer labels those metrics independently recomputed.

### Fixed
- A cleanup failure during MCP discovery no longer hides an earlier protocol timeout.

## [4.10.0] — 2026-12-08 — Portable dispatch and live MCP validation

### Added
- `eidolons mcp verify --probe` checks live MCP tool discovery against published registrations. The default check stays offline.

### Changed
- Routing preserves explicit phases and named peers. Hooks send a shorter delegation instruction with the operation limits. SessionStart shares a 4,000-character budget across routing, policy and recall.
- Offline MCP preview and repair can relocate projects with only a published lockfile. Managed Codex TOML edits now require Python 3.11+ for validation.
- The nexus now tracks a portable Junction path and ignores generated launchers. After cloning the nexus, run `EIDOLONS_NEXUS="$PWD" ./cli/eidolons mcp sync --repair-wiring` to generate them from the lock.
- Upgrade the default Crystalium pin to [2.5.1](https://github.com/Rynaro/crystalium/releases/tag/v2.5.1) (`sha256:bf0fe1b80b86d7499db3c49a05f36daacfb1eaae27aab90bbbf5d7f2a0a6feeb`) with a fix that keeps unexpired execution plans visible to recall and graph export.

### Fixed
- Offline repair restores missing Junction launch arguments. Atlas indexing runs offline with writes limited to its cache. Crystalium keeps logs off the MCP stream and avoids downloading embedding weights on smaller profiles. A compatibility adapter applies the execution-plan fix for existing Crystalium 2.5.0 locks.
- Read-only instructions suppress edit routes and ESL proposals. TRANCE requires both stakes and complexity. Blocking ECL verification requires a successful check.
- ECM respects project opt-out, updates managed host thresholds on reinstall and isolates meter state by session. Large tool results stay out of hook environment variables.
- MCP operations honor the target project, preserve unrelated host settings and encode paths safely. Claude agent descriptors explicitly declare empty built-in tool lists when applicable.

## [4.9.0] — 2026-11-23 — OpenAI model refresh and atlas-aci graph query deadlines

This minor release updates the standard and deep Codex defaults. With atlas-aci 3.1.0, graph queries and symbol searches have a configurable 20-second deadline.

### Changed
- The OpenAI profile now uses Sol 6.2 for standard tasks and Astra 6.2 for deep tasks. Luna 6 remains the light default. Terra 6.1 is available through a Codex member pin.
- **atlas-aci MCP pinned to v3.1.0** (`roster/mcps.yaml`).
  - **Pin:** the catalogue pin rolls `3.0.2 → 3.1.0`. The image is `ghcr.io/rynaro/atlas-aci@sha256:736153cd…`, an OCI image index for linux/amd64 and linux/arm64 plus two attestation manifests. Tag `v3.1.0` is on merge commit `338da0b`, and the image tags `3.1.0`, `3.1`, `3` and `latest` all resolve to that digest.
  - **Why the digest can be trusted:** the release workflow passed its Trivy HIGH/CRITICAL gate, attested an SBOM and build provenance, and signed the image with cosign (keyless). The digest was resolved from ghcr at bump time, and every recorded atlas-aci digest was read back out of `roster/mcps.yaml` and checked against the registry.
  - **Test fixture:** `cli/tests/mcp_images.bats`'s `ATLAS_ACI_PINNED` is bumped alongside. `S8-guard` still derives the expected digest from `versions.pins.stable`, and it fails when the fixture is reverted to the 3.0.2 digest.
  - **The fix ([Rynaro/atlas-aci#123](https://github.com/Rynaro/atlas-aci/issues/123)):** every `graph_query` and `search_symbol` call re-authenticated the whole published graph generation, so a call cost time proportional to the corpus whatever the size of the answer (42 s for a 387-byte result on the reporter's 11,803-file corpus). 3.1.0 authenticates a generation once per server process, in the background when `serve` starts, and verifies in full again when the database file is replaced or edited. `op=status` is built bounded and the byte ceiling applies to every response shape. Graph reads run on a worker pool, so a client disconnect stops the running query and one slow query no longer blocks other requests.
  - **Consumer impact:** `graph_query` and `search_symbol` now have a server-side deadline, 20 s by default (`serve --graph-query-deadline SECONDS`, `0` disables), and a call past it returns the structured error `GRAPH_DEADLINE_EXCEEDED`. A call that arrives while the one-time authentication is still running after startup can get that error with a "still being authenticated" message; retry. The schema epoch, the portable export epoch and the seven MCP tools are unchanged, so no epoch-driven re-index or re-export is needed. Extraction-cache entries written by 3.0.2 are not reused, because the producer fingerprint covers the changed modules, so the first index after the upgrade re-parses every file.
  - Release notes: [v3.1.0](https://github.com/Rynaro/atlas-aci/releases/tag/v3.1.0).
- **atlas-aci MCP pinned to v3.0.2** (`roster/mcps.yaml`).
  - **Pin:** the catalogue pin rolls `3.0.0 → 3.0.2`. The image is `ghcr.io/rynaro/atlas-aci@sha256:37130b34…`, an OCI image index for linux/amd64 and linux/arm64 plus two attestation manifests. Tag `v3.0.2` is on merge commit `488e2ef`, and the image tags `3.0.2`, `3.0`, `3` and `latest` all resolve to that digest.
  - **Why the digest can be trusted:** the release workflow passed its Trivy HIGH/CRITICAL gate, attested an SBOM and build provenance, and signed the image with cosign (keyless). The digest was resolved from ghcr at bump time, and every recorded atlas-aci digest was read back out of `roster/mcps.yaml` and checked against the registry.
  - **Test fixture:** `cli/tests/mcp_images.bats`'s `ATLAS_ACI_PINNED` is bumped alongside. `S8-guard` still derives the expected digest from `versions.pins.stable`, and it fails when the fixture is reverted to the 3.0.0 digest.
  - **3.0.1 is deliberately not recorded.** Upstream's `v3.0.1` release run pushed an image, then failed the Trivy gate on two fixable HIGH `zlib1g` CVEs from the base image. Signing, attestation and the GitHub Release never ran, so that image is unsigned, and leaving it out keeps `eidolons mcp use atlas-aci@3.0.1` unreachable. 3.0.2 carries the same fix and runs `apt-get upgrade` in the runtime stage.
  - **The fix ([Rynaro/atlas-aci#118](https://github.com/Rynaro/atlas-aci/issues/118)):** `atlas-aci index` discarded completed builds on btrfs and overlayfs, and overlayfs is the docker rootfs the pinned image runs on. `Builder.close()` listed the source staging directory through a descriptor opened while the directory was empty, and on those filesystems the listing came back empty. `rmdir` then raised `ENOTEMPTY` after the graph was published, and the run was recorded as `index_failed`. Now a stage-cleanup error after publication is logged as `source_stage_cleanup_failed` and the run succeeds.
  - **Consumer impact:** the schema epoch, the portable export epoch and the seven MCP tools are unchanged, so no epoch-driven re-index or re-export is needed. Extraction-cache entries written by 3.0.0 are not reused, because the producer fingerprint covers the changed module, so the first index after the upgrade re-parses every file.
  - Release notes: [v3.0.2](https://github.com/Rynaro/atlas-aci/releases/tag/v3.0.2).

### Fixed

- Concurrent ledger writers on Ubuntu 26.04 use GNU `mkdir` to acquire the append lock. This prevents two writers from claiming the same event sequence.

## [4.8.0] — 2026-11-08 — one MCP container per session

Minor: adds `eidolons mcp ps` and changes what consumers see. OCI MCPs now share one bounded container per host session, and existing projects must run `eidolons mcp sync --repair-wiring` once. The nexus's own surface is not broken: `catalogue_version` 1.4 and the schema changes only add optional fields.

### Changed
- **OCI MCP servers run in one container per host session, shared by its sub-agents.** Host configs (`.mcp.json`, `.cursor/mcp.json`, `.codex/config.toml`, `opencode.json`) now launch every OCI MCP through `cli/src/mcp_launch.sh` instead of running `docker run --rm -i` directly. Before this, every MCP client connection (each session, each Codex sub-agent thread, each nested `claude -p`, each reconnect) got its own anonymous, randomly named container with its own resource ceiling. The launcher resolves the owning session by walking the process tree to the topmost host agent of the nearest kind (`claude`, `codex`, `cursor`, `opencode`, `copilot`, …). It starts one container per session per MCP, named `eidolons-<project>-<mcp>-<host>-<pid>` and labelled `eidolons.scope=session`/`eidolons.session.*`, and attaches each client with `docker exec -i`. A detached per-session watcher removes the containers when the session exits, and new sessions sweep containers whose owner died. The docker argv is kept verbatim after a `--` separator, so digest, label and flag readers are unchanged. Any launcher failure falls back to the per-client `docker run`. Opt out with `mcp_runtime.container_scope: client` (or `EIDOLONS_MCP_CONTAINER_SCOPE=client` at runtime).
- **OCI MCP resource profiles default to `standard`** (was `unlimited`). Limits now apply per session instead of per connection; `unlimited` remains an explicit opt-out. Lock receipts without `runtime`/`container_scope` read as `unlimited`/`client`. **Migration:** in existing projects, plain `eidolons mcp sync` reports runtime drift and stops until `eidolons mcp sync --repair-wiring` is run once. That re-renders all host configs through the launcher, preserving user additions, and records the new receipt. Restart open host sessions afterwards.
- **The `atlas-aci` reindex container is renamed** `atlas-aci-sync-<slug>` → `eidolons-<slug>-atlas-aci-sync` and inherits `atlas-aci`'s resource flags.
- `roster/mcps.yaml` `catalogue_version` 1.3 → 1.4: adds `runtime.keepalive` (`shell` for `atlas-aci`/`crystalium`, `server` for distroless `tonberry`/`atomos`). `eidolons.yaml` gains `mcp_runtime.container_scope`, and lock receipts record `runtime.container_scope`.
- `eidolons mcp reap` decides session-scoped containers exactly: protected while their owning session (any live session, not only the current one) is alive, reaped once it is gone, never touched when labelled by another host. Legacy unlabelled containers keep the rank-bijection guard.

### Added
- `eidolons mcp ps [--all|--project <slug>] [--json]`: lists MCP containers grouped by owning host session, with session liveness, memory/CPU/PID usage and a count of legacy per-client containers still running.

### Fixed
- `mcp health`'s UID/bind-mount probe recognises launcher-wrapped entries. Previously it skipped any entry whose `command` was not literally `docker`.

## [4.7.0] — 2026-11-07 — atlas-aci MCP pin moves to v3.0.0

Minor: the atlas-aci MCP pin goes major (2.0.0 → 3.0.0), which is breaking for consumers who run `eidolons mcp upgrade atlas-aci`, as described below; the nexus's own surface (CLI flags, `schemas/`, sibling contracts, `catalogue_version`) is unchanged.

### Changed
- **atlas-aci MCP pinned to v3.0.0** (`roster/mcps.yaml`). Rolls the catalogue pin `2.0.0 → 3.0.0` (`ghcr.io/rynaro/atlas-aci@sha256:257095b4…`, OCI image index, linux/amd64 + linux/arm64 plus two attestation manifests; tag `v3.0.0` on merge commit `b4b9681`, image tag `3.0.0`, which `3.0`, `3` and `latest` also resolve to). The release workflow signs the image with cosign (keyless) and attests an SBOM and build provenance, which is why the digest can be trusted; the digest was re-resolved from ghcr at bump time and every recorded atlas-aci digest was read back out of `roster/mcps.yaml` and verified against the registry. No releases were skipped this time: upstream's tags run `v2.0.0` then `v3.0.0`, so there is nothing to backfill. `cli/tests/mcp_images.bats`'s `ATLAS_ACI_PINNED` fixture is bumped alongside, and `S8-guard` still derives the expected digest from `versions.pins.stable`.

  **Breaking for consumers:** the on-disk index schema moves `SCHEMA_EPOCH 5 → 9` and the portable export epoch is `7`, so an existing `.atlas/` index is derived data with no in-place migration and rebuilds on the first `atlas-aci index` after the upgrade, and a v3.0.0 server cannot import a portable export written by v2.0.0 (re-export from a v3.0.0 index instead). Until the index is rebuilt, a tool call returns the structured `INDEX_UNAVAILABLE` error naming the command to run. `test_dry_run` now refuses to execute repository tests unless the operator starts the server with `ATLAS_ACI_ENABLE_TEST_EXECUTION=1`; the nexus install template does not set it, so under the pinned wiring `test_dry_run` reports execution as disabled. The MCP tool surface is **unchanged at seven tools** (`view_file`, `list_dir`, `search_text`, `search_symbol`, `graph_query`, `test_dry_run`, `memex_read`). Upstream also closes a ripgrep option-injection path in `search_text` and raises dependency floors against known fixable CVEs. Release notes: [v3.0.0](https://github.com/Rynaro/atlas-aci/releases/tag/v3.0.0).

## [4.6.3] — 2026-10-29 — Refresh installed agent models during upgrades

Patch: apply current model profiles to installed agents when member package versions are already current.

### Fixed
- Refresh managed model and reasoning-effort settings and lock provenance during project upgrades, including unchanged members alongside upgraded packages. Existing OpenAI agents now adopt the shipped GPT-6 Luna / GPT-6.1 Sol / GPT-6 Astra defaults without requiring a package reinstall. Explicit pins and calibration overrides retain precedence; targeted upgrades preserve unrelated descriptors and model provenance.

### Changed
- Upgrade CRYSTALIUM from v2.2.1 to v2.5.0 in both the source roster and MCP catalogue, with verified source release metadata and the immutable amd64/arm64 image digest. Expose `assemble_context` in the MCP tool allowlist for conditional memory context; the release also includes structured repair records and coding memory calibration tooling.

## [4.6.2] — 2026-10-18 — Reliable pointer-target re-derivation

Patch: fixes [#648](https://github.com/Rynaro/eidolons/issues/648), where pointer-target re-derivation reported success without updating default manifests.

### Fixed
- Persist `init --re-derive` pointer targets when `hosts.strict` is absent. Scope changes to the hosts field, replace block-list targets safely, preserve unrelated configuration, and verify the candidate manifest before reporting success ([#648](https://github.com/Rynaro/eidolons/issues/648)).

## [4.6.1] — 2026-10-17 — Marker-safe cortex digests

Patch: fixes [#647](https://github.com/Rynaro/eidolons/issues/647), where repeated Cursor syncs nested routing markers and SessionStart hooks loaded the cortex preamble.

### Fixed
- Extract current and legacy cortex routing digests safely for Cursor and SessionStart hooks. Repeated syncs remain byte-identical, managed markers cannot nest inside the digest, and sync repairs Cursor cortex blocks damaged by earlier versions ([#647](https://github.com/Rynaro/eidolons/issues/647)).

## [4.6.0] — 2026-10-08 — Consistent agent task names across harnesses

Minor: add a shared naming policy for supported human-facing agent titles and task descriptions.

### Added
- Label Eidolon tasks as `<Eidolon Name> [<Model> | <Effort>] - <Task>`, for example `Vivi [Sol 6.1 | Medium] - Implementing Pokéball Experience`. Use roster display names and actual resolved runtime model and effort, with `Unknown` for unavailable values.
- Load the canonical naming policy from Codex, Claude Code, Copilot, OpenCode, and Cursor agent adapters, root dispatch instructions, and routing hook context. Standalone adapter rendering installs the policy; `eidolons sync` refreshes it in consuming projects.

### Notes
- Apply the pattern through title, display, or visible task-description controls exposed by the active harness. Fixed native labels cannot be overridden by this policy. Stable agent names, filenames, routing keys, and restricted spawn identifiers remain unchanged; execution settings are never changed to match a label.

## [4.5.0] — 2026-10-05 — Refreshed model profiles and member effort defaults

Minor: refresh OpenAI models, add explicit Claude Pro/Max profiles, and support member-specific reasoning effort defaults without changing routing tiers.

### Changed
- Refresh the OpenAI Codex profile: light → `gpt-6-luna`, standard → `gpt-6.1-sol`, deep → `gpt-6-astra`. Shared tier efforts remain low / medium / medium, and member tiers are unchanged. RAMZA alone defaults to high effort in the OpenAI profile for planning. Run `eidolons sync` in consuming projects to refresh managed descriptors and lock provenance; explicit model pins and calibration overrides retain precedence.

### Added
- Add opt-in Claude plan profiles: `anthropic-pro` uses Haiku / Sonnet / Opus; `anthropic-max` uses Haiku / Sonnet / Fable. The existing `anthropic` default and automatic selection stay unchanged. Document host-scoped selection, manual Max-to-Pro downgrade, and native availability fallback limits; no plan detection or fallback settings are added.
- Profiles can set `members.<id>.reasoning_effort` defaults. Consumer host-member, member, and host-wide effort overrides retain precedence over profile member and tier defaults.

## [4.4.1] — 2026-10-05 — Host-scoped model and routing policy

Patch: fixes [#640](https://github.com/Rynaro/eidolons/issues/640), where an explicit Cursor-only profile in a mixed-host project could leave Codex agents inheriting the parent model while the lock reported one global model.

### Fixed
- Resolve and record models per wired host. An explicit profile that does not apply to a managed host now fails with a host-specific migration hint before sync installs agents; an absent profile still selects a compatible host default.
- Write both the model and reasoning effort into managed Codex agent descriptors. The lock and `eidolons model show` expose host-specific configuration, and doctor checks Codex model and effort drift. Host runtime qualification and observed model use remain unknown until independently verified.
- Validate model policy before add, sync, and member upgrade mutations; reapply model and effort pins after upgraded descriptors are installed and refresh their lock provenance. Opting a host out removes Eidolons-owned pins on Claude, Cursor, and Codex.
- Make Codex routing-hook failures visible under the configured `fail-open`, `warn`, or `fail-closed` policy, without treating a local hook check as proof that Codex invoked the hook.

### Added
- Managed Codex projects pin unnamed children to the selected profile's light model and effort by default. `models.codex.unnamed_subagents` can override both, set an optional concurrency limit, or explicitly select `inherit: true` to retain parent inheritance.
- `eidolons harness check --smoke --host codex` checks installed hook registration and runs the local SessionStart and UserPromptSubmit routing shims on a fixed prompt without a model call. It reports Codex runtime qualification as unknown.

## [4.4.0] — 2026-09-29 — Cursor first-party model profile

Minor: adds an opt-in Cursor model profile that keeps subagents on the Cursor Models usage pool. Existing profiles, `default_profile`, and Cursor auto-selection are unchanged.

### Added
- `cursor-native` model profile (`eidolons model profile cursor-native`): Cursor first-party models only, so subagents stay on the Cursor Models usage pool (Composer + Grok). Tiers: `light` → `composer-2.5[]` (empty brackets keep standard Composer 2.5; a bare `composer-2.5` resolves to Fast), `standard` → `grok-4.5`, `deep` → `grok-4.6`. The mixed `cursor` profile is unchanged and remains the auto-select when `models` is absent. `grok-4.7` is omitted because that ID falls back to Auto in subagent frontmatter.

## [4.3.0] — 2026-09-28 — Cursor model-tier wiring

Minor: model-tier wiring now applies to Cursor. When the CLI writes/updates `.cursor/agents/<member>.md` files, it emits the `model:` field resolved from the member's tier and the active profile, the same way it already does for Claude Code and Codex.

### Added
- `roster/model-profiles.yaml`: new `cursor` profile selecting the best model for each tier across all vendors Cursor offers. IDs checked against Cursor's model catalog on 2026-09-28:

  | Tier | Model | Why chosen | Runner-up |
  |------|-------|------------|-----------|
  | light | `gemini-3.8-flash` | Flash model optimized for speed; full Agent/Thinking/Images capabilities | `gpt-5.6-luna` |
  | standard | `composer-2.5` | Cursor's own model; no special plan requirements; full capabilities; best integration | `gpt-5.6-terra` |
  | deep | `claude-fable-5-1` | Premium reasoning model (~2.5x Opus cost); strongest for high-stakes work | `claude-opus-5-5` |

- `cli/tests/model_wiring.bats`: comprehensive test coverage for Cursor model wiring (tier→model, fallback profile selection, idempotency, profile change, drift handling).

### Changed
- `cli/src/lib_model_wiring.sh`: Cursor host now wires `.cursor/agents/<id>.md` with sentinel-guarded `model:` field using the same YAML frontmatter patching as Claude Code. Copilot and OpenCode remain explicit no-ops with updated comments explaining the skip (slug format/syntax differences are untested).
- `schemas/model-profiles.schema.json`: `applies_to_hosts` enum now includes `cursor`.
- `docs/model.md`: updated host behavior documentation; Cursor is now a first-class wired host with tier selection rationale.

### Notes
- **Cursor model field**: accepts `inherit` (default), specific model IDs, or IDs with parameters (e.g. `claude-fable-5-1[effort=high]`). See [Cursor subagent docs](https://cursor.com/docs/subagents) for syntax.
- **Agent file precedence**: when multiple directories exist (`.cursor/`, `.claude/`, `.codex/`), `.cursor/` takes precedence for name conflicts.
- **Copilot**: supports a `model` property in `.agent.md` files but the slug format varies between VS Code and CLI surfaces. Left as no-op.
- **OpenCode**: uses `provider/model-id#variant` format that differs from other hosts. Left as no-op.

## [4.2.0] — 2026-09-25 — correct cost and token accounting

Minor: token-budget script gains `--ratio` flag and changes default from 4 to 3 chars/token (reflecting Anthropic's newer tokenizer producing ~30% more tokens); eval scorecard schema gains optional token/cost fields; pricing table corrected and expanded.

### Added
- `scripts/token-budget-check.sh`: new `--ratio` flag for configurable chars-per-token divisor. Default changed from 4 to 3 to reflect Anthropic's newer tokenizer (Claude 4.7+) which produces ~30% more tokens for the same text.
- `schemas/eval-scorecard.schema.json`: optional `token_usage` (input, output, cache_creation, cache_read), `estimated_cost_usd`, and `pricing_source` fields at top-level and per-task.
- `methodology/cortex/routing-artifact.md`: new deep table documenting the routing artifact schema (Step 5 output format, field details, examples).
- `roster/pricing.yaml`: 10 new models added (claude-fable-5-1, claude-opus-5-5, claude-sonnet-5, claude-haiku-4-5, claude-opus-5/4-7/4-6/4-5, claude-sonnet-4-5, claude-fable-5) with verified prices.
- `cli/tests/token_budget.bats`: AC-D07 tests for `--ratio` flag.

### Changed
- `scripts/token-budget-check.sh`: default `--ratio` changed from 4 to 3 (newer tokenizer baseline).
- `.github/workflows/ci.yml`: cortex-token-budget step comments updated to reference `chars/3`.
- `EIDOLONS.md`: always-loaded region compacted from 3342 to 2491 chars (1114 to 831 tokens at ratio 3) — format-only compaction, all routing semantics preserved. Step 5 artifact now references `routing-artifact.md` deep table.
- `methodology/cortex/README.md`: added `routing-artifact.md` to deep table index.
- `cli/tests/cortex.bats`: test updated to match shortened "Dispatch" section heading.
- `cli/tests/fixtures/token-budget/bpe-reference.md`: updated note to reflect new default ratio.
- `cli/tests/telemetry_report.bats`, `cli/tests/telemetry_budget.bats`, `cli/tests/telemetry_export.bats`: test fixtures updated for corrected pricing.

### Fixed
- `roster/pricing.yaml`: corrected `claude-opus-4-8` prices from retired $15/$75 to official $5/$25 (input/output per 1M tokens). Cache prices corrected proportionally.

## [4.1.0] — 2026-09-22 — Cursor sessionStart harness + first-class Agents/Skills

Minor: Cursor host gains fail-open `sessionStart` route injection via project hooks, plus first-class `.cursor/agents/` and `.cursor/skills/` adapter surfaces (EIIS 3.1 §4.1). Ordinary install and static `.mdc` remain; `--strict cursor` stays refused.

### Added
- Cursor harness `sessionStart` wiring: `eidolons harness install` writes `.cursor/hooks.json` (schema v1) and `.eidolons/harness/hooks/cursor-SessionStart.sh`, injecting cortex digest as `{additional_context}` (fail-open). Static `.mdc` from sync remains the always-on baseline; `--strict cursor` stays refused.
- Cursor EIIS-v3 multi-surface adapters: when `cursor` is wired, `eiis_v3_render_adapters` emits `.cursor/rules/<name>.mdc` (rules), `.cursor/agents/<name>.md` (Task/subagent discovery; `readonly: true` for scout capability class), and `.cursor/skills/<name>-<skill>/SKILL.md` (Skills; frontmatter `name` matches folder; symlink preferred, constrained pointer fallback). Aligns with EIIS 3.1 §4.1.

### Changed
- `harness status` / doctor D12 report Cursor hooks surfaces; ECM lock `per_host.cursor` channel is `session_start` with features `static_floor` + `session_start`.
- Doctor D5/D6-v3 also inspect `.cursor/agents/` and `.cursor/skills/` vendor adapters.
## [4.0.0] — 2026-09-22 — verified-delivery Gauge era

Major: ships the opt-in Gauge controller and the completed V4 verified-delivery campaign (23 packages). Ordinary CLI install, roster sync, and host wiring stay compatible; Gauge is not required for day-to-day use. Behavioral routing defaults are unchanged until separately authorized live promotion. Live host qualification and paid probes remain fail-closed / operator-gated.

### Added
- Opt-in Go Gauge controller (`eidolons gauge`, `make gauge-build` / `gauge-package`) with schema-2 local store, typed namespaces, and fixture-first execution — native harnesses still own reasoning and editing ([docs/gauge.md](docs/gauge.md)).
- Full V4 campaign surface (receipts under `docs/campaigns/gauge/receipts/`): integrity/upgrade/validation floor (V4-01–03); ordered journal and typed controller seam (V4-04–06); preferences, root lineage, host-qualification instrument (V4-07–09); reservations, native dispatch, assignment compiler, protected acceptance, runnable delivery + recovery (V4-11–15); evaluation expansion and truthful status projections (V4-21, V4-20); consolidation inventory (V4-10 inventory); lean RAMZA / Vivi modes / core context / roster adoption (V4-16–19); calibration and release/migration gates (V4-22–23).
- Gauge CI workflow and packaging path for Linux/macOS native tests.
- Shared registry validator (`scripts/validate-registry.py`) wired into PR, roster-health, nexus-release, and intake workflows (V4-03).

### Changed
- Fail-closed integrity on invalid policy; clean legacy upgrade preservation; publication records gated and MCP wiring repaired (V4-01–03).
- Upgrade/self and migration paths gain staged verify-before-switch fixtures and recovery that preserve prior installation state (V4-02, V4-23 gates) — production install defaults are not flipped by incomplete promotion evidence.
- README reframed for the v4 operating model: one continuing maker with embedded specialist methods by default; separate workers when a real boundary or explicit request requires them; status separates delivery, verification, managed-live qualification, and performance promotion.

### Notes / non-goals in this cut
- Live provider dispatch and live-host managed qualification remain blocked without operator-supplied allowance and recheck after host version drift.
- Optional V4-10 import/compiler consolidation beyond inventory, optional memory adapters, and GAMBIT remain deferred or out of scope as recorded in campaign receipts.
- Null/inconclusive calibration does not authorize default flips, tags beyond this release cut, or repository archival.

## [3.3.1] — 2026-09-15 — Crystalium recall contract

### Added
- crystalium v2.2.1 published in the roster with release integrity metadata.

## [3.3.0] — 2026-09-14 — observable delegation and portable continuity

### Added
- Capability readiness receipts that separately report configuration, discovery, startup-test, and enforcement evidence.
- Versioned routing authorization contracts and semantic decision digests; receipt evidence does not grant authority.
- Opt-in local execution ledger, complete atomic context checkpoints, and bounded local capsule/recall primitives.
- Replay-evidence validation, shadow-only policy candidate checks, and an explicitly disabled-by-default ACP compatibility receipt.

### Changed
- `eidolons run` can record a route as planned-but-unobserved when `EIDOLONS_LEDGER=1`; it never promotes a route intent to completed work.

## [3.2.3] — 2026-09-13 — MCP reconciliation hardening

### Fixed
- MCP sync now compares full rendered OCI and binary registrations, repairing stale Atomos user/mount settings and Junction executable paths instead of treating a server-name match as healthy.
- Claude MCP allowances now parse and validate structured tool metadata before mutation. Managed receipts are written only after verified access, and stale managed grants are repaired or revoked when policy changes.
- Junction now resolves its executable and project harness marker exclusively from the project lock receipt, preventing cache-order selection of a different version.

### Changed
- EIIS v3 Claude adapters receive an explicit, versioned capability-class tool projection before MCP grants are reconciled. Unsupported host enforcement remains advisory.
- Junction v0.4.0 registry metadata distinguishes executable operations from the permanent planning stub; parent planning remains outside the transport worker surface.

## [3.2.2] — 2026-09-12 — MCP and host wiring stability

### Fixed
- Codex MCP configuration now emits valid, marker-bounded TOML: independently rendered MCP tables stay on separate lines, environment values use TOML inline-table syntax, and rewrites preserve user content following the managed block. Incomplete or duplicate managed markers now refuse mutation rather than risking configuration loss.
- MCP install, uninstall, and grant wiring consistently honor `--project-root`; same-version `mcp sync` repairs missing project registrations and honors declared exact, caret, and tilde version constraints without silently upgrading compatible installations.
- Codex persona descriptors use the required `developer_instructions` field. When no project model profile is selected, Codex resolves a compatible OpenAI profile instead of inheriting the default Anthropic profile; explicit model pins retain precedence.
- MCP health reports invalid OCI bind sources even when the Docker daemon is unavailable, and harness validation now detects a missing Copilot hook registration.
- The Nexus release workflow now extracts the selected changelog section correctly for GitHub Release notes.

### Changed
- Pointer-only vendor instruction files may now resolve as symlinks to canonical `AGENTS.md`; substantive vendor guidance remains preserved for a deliberate migration.
- Codex per-agent MCP grants are reported as advisory rather than claiming enforcement through obsolete YAML descriptors.
- Cortex deep-reference resources are mirrored to the paths referenced by composed project instructions.

## [3.2.1] — 2026-08-31 — Gilgamesh joins the roster gallery

### Added
- Add Gilgamesh's original six-blade ASCII sigil to roster cards, completing the ten-member Eidolon art set.

## [3.2.0] — 2026-08-24 — capability-tier model wiring

### Added
- Complete ten-member tier designations: RAMZA, SPECTRA, FORGE, and VIGIL use `deep`; ATLAS, Vivi, APIVR-Δ, and Gilgamesh use `standard`; IDG and Kupo use `light`.
- Codex model profile mapping: `light` → `gpt-5.6-luna`, `standard` → `gpt-5.6-terra`, and `deep` → `gpt-5.6-sol`.
- D9 coverage for managed, drifted, and user-owned Codex TOML model assignments.
- gilgamesh v1.1.0 published in the roster with release integrity metadata.
- kupo v1.4.0 published in the roster with release integrity metadata.
- crystalium v2.2.0 published in the roster with release integrity metadata.
- idg v1.11.0 published in the roster with release integrity metadata.
- vigil v1.9.0 published in the roster with release integrity metadata.
- forge v1.11.0 published in the roster with release integrity metadata.
- vivi v1.4.0 published in the roster with release integrity metadata.
- apivr v3.9.0 published in the roster with release integrity metadata.
- ramza v1.1.0 published in the roster with release integrity metadata.
- spectra v4.12.0 published in the roster with release integrity metadata.
- atlas v1.14.0 published in the roster with release integrity metadata.

### Changed
- Codex model wiring now targets the canonical `.codex/agents/<id>.toml` descriptor and owns exactly one quoted top-level `model = "..."` assignment. Passive sync preserves and warns on hand-authored or duplicate values; explicit model commands adopt and normalize them; repeat writes are byte-idempotent. Legacy Codex `.md` descriptors are migration-only and never count as active wiring. Claude Markdown frontmatter behavior is unchanged.
- Sync now resolves every final installed member into `eidolons.lock` after atomic lock replacement, preserving `0644` mode; profile/reset commands refresh all affected lock provenance and surface descriptor or lock-write failures as exit `4`.

## [3.1.0] — 2026-08-19 — bounded MCP sessions

### Added
- Opt-in `minimal`, `standard`, `full`, and `unlimited` resource profiles for OCI MCP containers, with project defaults and per-MCP overrides.
- Docker CPU, memory/swap, and PID ceilings propagated consistently to `.mcp.json`, Codex, Cursor, and OpenCode wiring.

### Changed
- `eidolons mcp sync` now reconciles resource-profile and catalogue-limit changes even when the installed image version is unchanged.
- MCP documentation now explains Codex's per-session stdio container lifecycle and the persistent HTTP transport required for cross-session reuse.

## [3.0.0] — 2026-08-17 — one Eidolon, one source

### Changed
- Bump the nexus and required EIIS contract to 3.0.0. Installed members now have one canonical persona (`.eidolons/<agent>/PERSONA.md`), one normative `SPEC.md`, and directory skills at `.eidolons/<agent>/skills/<methodology>/SKILL.md` with colocated resources.
- Vendor agent and skill files are discovery adapters only. Skill adapters that require a vendor-native `SKILL.md` are symlinks to the canonical entrypoint; copied methodology bodies are rejected by the deep doctor gate.
- Root `EIDOLONS.md` is mandatory. `AGENTS.md` and `CLAUDE.md` point to it rather than carrying independently maintained Eidolon instructions.

### Added
- `eidolons harness check` validates that every lock-recorded hook exists, is executable, has valid shell syntax, and is actually registered in its host configuration.
- EIIS v3 layout checks in `doctor --deep`, while retaining read compatibility for legacy EIIS installations.
- The local EIIS 3.0 integration contract in `docs/eiis-3.0.md`.
- EIIS 3.0 is defined and mechanically checked upstream in `Rynaro/eidolons-eiis#5`; that release must land before this nexus requirement is merged.

## [2.21.0] — 2026-08-17 — the gate that read the wrong source

### Fixed
- **`eidolons upgrade self` now actually verifies the release it installs.** `nexus_verify_release` read expected metadata from the *installed* nexus's roster (`$NEXUS/roster/index.yaml`) — but a release's `commit`/`tree`/`archive_sha256` are recorded by a PR that merges **after** its tag, so no tag's own tree (and no prior install's roster) can ever contain the target's own metadata. Every forward upgrade therefore took the fail-open `return 0` at the metadata-absent branch and installed an unverified payload at exit 0 (observed live on 2.14.1 → 2.20.0). Fixed by reading the upstream **default branch** (`git -C "$NEXUS_NEW" fetch --depth 1 origin HEAD` then `git show FETCH_HEAD:roster/index.yaml`) through the remote a fresh clone already has — the only source that can structurally hold a release's own hashes — and **joining** it with the installed roster (never replacing it: adding a source can only make verification stricter, and the installed roster is the only witness that predates the current fetch). When sources disagree about which kind of evidence they hold, the most severe wins: `mismatch > corrupt > absent > network > placeholder`. `origin HEAD`, never `origin main` — GitHub's default branch is a symref; the bats fixture remote's is `master`, and a `main` hardcode would have been correct in production and silently dead in the harness. No environment override for the ref: `EIDOLONS_REPO` already covers fork/test redirection.
- **The non-tag `--ref <branch>` path stopped claiming a verification it never performed.** `upgrade self --ref master` printed `"commit SHA verified, tree/archive checks skipped"` and completed at exit 0 — a false claim on a path where nothing was checked (the second live instance of the same defect class). It now completes with `(integrity: UNVERIFIED - non-tag ref)` on the terminal summary and a warning that states plainly that no release record exists for a non-tag ref.
- **New `--allow-unverified` flag** relaxes only the no-evidence rows (`absent`/`network`) under `strict` enforcement. A detected mismatch or a corrupt clone refuses unconditionally regardless of this flag or `EIDOLONS_INTEGRITY_ENFORCEMENT=warn` — an escape hatch wide enough to swallow a mismatch would be an off switch, not an escape hatch.
- **Every upgrade-completing path now prints its integrity outcome on the terminal summary** — `(integrity: verified)`, `(integrity: verified:local-only)`, or `(integrity: UNVERIFIED - <reason>)` — closing the "unverified upgrade that reads like a verified one" half of the defect. One grep now distinguishes them.
- `docs/cli-reference.md` step 4 corrected to name the upstream default branch as the metadata source (it previously named `roster/index.yaml` on the installed nexus — the exact wrong source this fixes) and now documents the severity rule and `--allow-unverified`.
- **A release record that exists but carries no comparable field is now classified `absent`, not `verified`.** A record of `{tag, released_at}` only — schema-legal, but with no hashes to check — previously fell through to an unconditional `echo verified` at the end of `_nexus_release_source_status`. The classifier now tracks whether any field was actually compared; a record with no comparable fields fails the count and classifies `absent`. The `<`-placeholder sentinel scope widened from `commit` alone to all three fields (`commit`, `tree`, `archive_sha256`), so records with only sentinels classify `placeholder` instead of passing. Non-object records (scalars where an object should be) are now classified `absent` — which refuses under `strict` — instead of silently yielding empty strings that landed on the same fall-through, and they no longer leak raw `jq` errors to stderr while returning a positive verdict — measured: `{tag, released_at}` only, all three fields present but empty, a raw string, and sentinel-only records all previously returned `verified` at exit 0; with one file write (no hash knowledge required) into the installed roster, a `strict` refusal became a completed upgrade reporting `(integrity: verified:local-only)`.
- **The enforcement mode read is now fail-closed on the upgrade path.** `EIDOLONS_INTEGRITY_ENFORCEMENT` (set to `STRICT`, `Strict`, whitespace-padded, or any unrecognized value) previously resolved to non-strict, so a user hardening their configuration silently disabled the gate. The upgrade path's call site now normalizes the environment value (trim whitespace, lowercase), accepts only `strict` or `warn`, and defaults to `strict` for anything else — including empty or unset. When the variable is unset, the call site independently confirms `$ROSTER_FILE` parses using `yaml_to_json`; if it does not parse or does not exist, `strict` is used regardless of what the shared `integrity_enforcement_mode()` helper would return (the helper itself is unchanged, per anti-scope; the divergence is tracked in #562).
- **A reachable upstream with no `roster/index.yaml` at its default branch is reported `absent`, not `network` ("upstream unreachable").** The scenario where `git fetch --depth 1 origin HEAD` succeeds but `roster/index.yaml` does not exist at `FETCH_HEAD` previously returned rc 1 (indistinguishable at the call site from a genuine fetch failure), collapsing both causes into the `network` token and a false claim about the upstream being unreachable. Both sub-cases ("repo reached but no roster file" and "repo unreachable") now use the same rc and classification: rc 0 with empty metadata for the former (classified `absent`), rc 1 for the latter (classified `network`). The distinction surfaces in the refusal message: a reachable but recordless upstream is described as `absent`; a genuinely unreachable one is described as `absent, upstream unreachable` (AC-25 suppressed-witness disclosure).
- **An out-of-contract return code from `nexus_verify_release` now refuses instead of defaulting to `verified`.** The policy switch in `upgrade_self.sh` (rc 0/2/3/4) had a catch-all `*)` arm that set `INTEGRITY_TOKEN="verified"` unconditionally for any unanticipated code — a fail-open default inside a fail-closed change. Measured: forcing the function's documented rc 4 to rc 9 produced exit 0 with `(integrity: verified)` and a completed swap. The catch-all now refuses explicitly (exit 5, naming the unexpected code), and an explicit rc 0 arm handles the documented verified cases.
- Exit code 5 now covers both detected integrity violations (`mismatch`, `corrupt`) **and** unverified upgrades under `strict` enforcement (`absent`, `network` evidence). The descriptions in `docs/cli-reference.md` (step 4 and the exit-code table) distinguish the two: the former is "Integrity verification failed"; the latter is "or no evidence and refused under strict".
- **Three adjacent defects remain unfixed and filed:** #562 (the shared `integrity_enforcement_mode` helper fails open on unset/unparseable/non-recognized values — unchanged to avoid reaching the frozen member-integrity path, but the asymmetry vs. the upgrade path's fail-closed read is now explicit), #563 (the roster schema accepts release records with no integrity fields, and nothing validates the installed roster against the schema at read time), and #564 (duplicate YAML keys silently use the last value while `make schema`, `yq eval`, and `jq empty` all pass).

Closes [#561](https://github.com/Rynaro/eidolons/issues/561).

## [2.20.0] — 2026-08-10 — a fix request answered read-only, and the fix that reached nobody

Closes the last recorded chain-template residual. A scout + debugger + coder prompt — *"map the auth flow, diagnose why login fails, and fix it"* — fell back to the two-class `forensic-then-fix` and dropped the **scout** step.

Measuring the baseline before touching anything turned up something worse that was **not** on the record. Add a scriber to that combination and it becomes one of the order-dependent ties, which `audit-without-touching` wins by declaration order:

```
audit the module, diagnose the failure, fix it and document it
  →  [atlas, idg]
```

**Both the diagnosis and the fix are dropped**, and a prompt explicitly asking for a repair comes back with a read-only scout and a scribe. Nobody chose that behaviour; a line number did.

### Added
- **`scout-diagnose-fix`** (`ATLAS → VIGIL → Vivi → IDG`, `requires_classes: [scout, debugger, coder]`). Ends in `idg` for the same reason `plan-before-build` and `scout-diagnose-plan-fix` do — it supersedes entries carrying a trailing scriber step, and losing it would trade one silent step-drop for another.
- **`scout-diagnose-decide-fix`** (`ATLAS → VIGIL → FORGE → Vivi → IDG`) and **`scout-diagnose-decide-plan-fix`** (the full five-class pipeline). Added after a checker showed `scout-diagnose-fix` alone took `{scout, debugger, reasoner, coder}` over from `decide-then-implement` and dropped the FORGE step — the same defect relocated onto another class. Detailed below.
- Recall coverage `N-C07`–`N-C12`, and four `routing_chains.bats` route pins.
- **A containment gate for the cortex deep table** — every template in `roster/routing.yaml` must be documented in `methodology/cortex/chain-templates.md`. The two templates above had reached the roster, the evals, the tests and this file, and never reached the table a host LLM loads to compose a chain by hand; a host routing that combination would have found no entry carrying FORGE after a scout and reproduced the defect. Four checker rounds missed it because the row count and the template count both read 11 — the table also documents three dispatch patterns that are not kernel templates, exactly masking the three that were absent. `scout-then-spec`, missing since before this release, is now documented too.
- **Every live ESL change record is now parsed by `make schema` *and* by CI** (`cli/src/check_change_specs.sh`). Both call sites are required: no workflow invokes `make`, so `.github/workflows/ci.yml` re-implements that target inline — a gate added to the Makefile alone does not run at the merge gate, which is how the unparseable specs below shipped through green PRs. Found because this change's own `spec.yaml` was not valid YAML — and had shipped that way through four checker rounds. Nothing in the repo read the file, so its acceptance criteria were mechanically invisible while `change.json` carried `acceptance_checks: []`. Archived records are excluded by a depth-1 glob: the two predecessors in this lineage have the identical defect and are recorded, not rewritten.

### Changed
- **The unresolved order-dependent tie set moves 5 → 4.** `scout-diagnose-fix` resolves `audit-without-touching` vs `forensic-then-fix` outright, since `{scout,debugger,coder} ⊆ {coder,debugger,scout,scriber}` at strictly greater specificity. It adds none: both its unions with the other spec-3 templates are `{scout,debugger,planner,coder}`, already covered at spec 4. Verified with the corrected subset audit rather than asserted.
- `roster/routing.yaml` and `methodology/cortex/chain-templates.md` re-synced to **four**.

### Fixed
- **`eidolons sync` erased the harness install record, then could never restore it.** Two independent defects in `cli/src/sync.sh`, compounding into a trap that made the v2.14.1 `$CLAUDE_PROJECT_DIR` hook-command anchor **undeliverable to every already-installed project** — the exact failure that fix was published to end (`SessionStart hook error … .eidolons/harness/hooks/claude-code-SessionStart.sh: No such file or directory`, raised from any session whose shell cwd is not the project root).
  - sync rebuilds `eidolons.lock` from scratch each run and never carried over `harness:` or `context:`, the blocks owned by `harness_install.sh`. The first sync after `eidolons harness install` **deleted the harness record**, while the hook entries it had written into `.claude/settings.json` stayed behind — pointing at shims sync no longer believed were installed.
  - sync's own guard for that refresh read the **YAML** lock with bare `jq` (`jq -r '.harness.schema_version' eidolons.lock`). `jq` parse-errors on line 1 of every lockfile, so the guard evaluated to the constant `"absent"` and the refresh/heal block was **unreachable for every project, harness record or not**. Every sibling call site — `harness_status.sh`, `harness_remove.sh`, `canary.sh`, `lib.sh` D12 — already piped through `yaml_to_json`; this was the one that did not.
  - Net effect: the shim-content refresh and the settings-command migration, whose *only* delivery path to an existing project is `eidolons sync`, had never run anywhere. Anchoring shipped correctly in `harness_install.sh` and reached nobody who had already installed.
  - **`--dry-run` was destructive.** It writes the rebuilt lock like any other run, so `eidolons sync --dry-run` erased the `harness:` block too — a flag documented as *"show what would be done without touching disk"* silently un-installed the harness.
- Installer-owned lock blocks are now carried across the rebuild via `lock_extract_block` (`cli/src/lib.sh`, single source of truth, bash 3.2 awk), driven by the `LOCK_INSTALLER_BLOCKS` list. Carry-over is verbatim and order-stable, so repeat syncs stay byte-identical.

### Why five releases of green tests never saw it

Every harness assertion in the suite invoked `cli/src/harness_install.sh` **directly** — including the one named *"sync refresh path: heal migrates the old-form command to the anchored form"*, which never calls `eidolons sync`. The tests exercised the migration and the gate that was supposed to trigger it as two unconnected halves, so the broken wire between them was untested surface. New coverage in `cli/tests/sync.bats` drives `eidolons sync` end-to-end and is mutation-verified: reverting either fix turns the corresponding test red.

The state was also invisible to the diagnostics. `eidolons harness status` prints `harness: not installed` and doctor's D12 consistency check returns `pass "D12 harness: not installed (skip)"` whenever the lock block is absent — so a project with live hook entries in `.claude/settings.json` and shims on disk reported a **clean opt-out** rather than a broken install. Not changed here; recorded as the reason the erasure went unnoticed.

Note: losing the lock's `context:` block cost ECM its install record (host tier, resolved thresholds, per-host managed flags), not its runtime. The kernel's opt-in gate reads `context:` from the consumer project's `eidolons.yaml`, so ECM stayed enabled throughout.

### Known, and deliberately not fixed
- **`[scout, coder]` has no template** — `"explore the module and implement the change"` dispatches to `vivi` alone, dropping the scout step. A distinct combination this change does not measure; closing one gap by opening an unmeasured one is the pattern four checker rounds removed.
- The four remaining ties are unchanged, still decided by declaration order, still pinned rather than endorsed.
- A three-class scout+debugger+coder prompt now receives a docs step it did not explicitly ask for — the same trade `plan-before-build` has always made, stated rather than hidden.

### The checker rejected the first cut, and the reason generalises

`scout-diagnose-fix` alone took `{scout,debugger,reasoner,coder}` over from `decide-then-implement` and **dropped the FORGE step** — on a prompt asking to *"decide between rollback or patch"*, `forge` scored **0.8** while the hardcoded `idg` scored **0.0**. The template hardcoded the class that scored zero and excluded the one that scored 0.8. Same defect as the one being fixed, relocated onto another class. Now covered by **`scout-diagnose-decide-fix`** (`ATLAS → VIGIL → FORGE → Vivi → IDG`) and **`scout-diagnose-decide-plan-fix`** for the full five-class pipeline.

More importantly: **the ambiguity pin could not have caught it.** It counts *pairs*, and the pair survived at a smaller witness while the route flipped. Pair-counting structurally cannot see a route change. Added a **route-level coverage guard** that enumerates all 57 class subsets and pins the **set** of those whose selected chain omits a triggered class.

Its first form pinned a **count with a ceiling**, and the checker paid it off: a plausible gap-fill template (−1 violation) traded against a dropped `idg` on `plan-before-build` (+1) held the total at 24, kept every test and eval green, and shipped a live step-drop — `"explore the module, spec the change, implement it and document it"` lost its docs step with the whole repo green. Widening the metric to (subset,class) pairs did not help either (33 → 31 under the same attack). **Any aggregate scalar with a ceiling can be settled by trading; a set has no exchange rate.**

### The systemic finding

Run that check against shipped **v2.19.1** and it reports **30 violations out of 57 subsets**. Step-drops are not an edge case in this design — they are the majority behaviour. Chain selection matches one template per class combination; with 57 subsets and 11 templates, most subsets fall back to an entry that omits a triggered class.

This release takes it **30 → 24** and pins the resulting set, subset by subset. It does **not** solve the shape, and nothing here claims to. A durable fix means synthesising the chain from the triggered classes in a canonical order instead of matching a template — a kernel redesign, deliberately out of scope.

Every mutation red, baseline green — including one that removes only the trailing `idg`, one that reintroduces the FORGE drop, the checker's own count-neutral gaming attack (verified to hold the violation count at exactly 24), and a reversal of a template's step order. **One** of them — dropping `idg` from `audit-without-touching` — is caught by exactly one test in the whole 1720-test suite, the coverage set pin, and that single row is what establishes the pin as necessary. **Three** of the four chain assertions this release adds pin the full ordered step list, so `vigil`-before-`forge` is enforced rather than argued (the fourth asserts membership, with eval `N-C08` pinning that prompt's exact chain). Of the templates this release does not touch, `plan-before-build` is order-pinned elsewhere in the suite; `decide-then-implement` and `audit-without-touching` are not, and stay green under reversal. Suites: recall 83/83 (now gated — it previously could not fail), public 15/15, bats **1720/1720**.

## [2.19.1] — 2026-08-08 — what the checker found, three times

> **Round 3.** The form predicate below was itself rejected on first landing. It keyed on `ends with '?' OR opens with a modal` and so suppressed the most common way work is requested: `"can you implement the retry logic in the worker?"` → `clarify` (vivi 0.30). **Six of the eight measured failures were the recall suite's own tasks** (`N-019`, `N-020`, `N-023`–`N-026`) with nothing changed but a courtesy prefix and a question mark — while the suite reported 69/69. It now models **request vs question**: first sentence only (a trailing tag cannot veto the imperative before it), modal-request frames (`can you`, `please`) and imperative heads are not questions, and `do`/`have` need a pronoun subject to count as openers. Guards `N-G21`–`N-G29` pin that axis. Both closed phrase lists were widened after the checker measured their tails (8/10 unbounded mutations escaping via `across the codebase` / `globally`; `"what is our current code coverage?"` matching none of the function words), and both invariants reworded from "never" to what is measured — absolute wording on a closed list is what earned the first two rejections.


Two independent checkers were dispatched to close the ESL records for `routing-recall-gap` (v2.18.0) and `chain-three-class` (v2.19.0). **Both rejected. Then both rejected the remediation.** maker ≠ checker is mechanically enforced here and it earned its keep twice over: every finding was produced by *running* the shipped code, and none of it was visible to the gates that shipped with it.

Round 1's root cause: **both changes asserted precision over guard sets that were structurally incapable of failing** — the same defect `routing-recall-gap` was written to remove, committed twice more by the change that removed it.

Round 2's is sharper, and worth stating because it is easy to repeat: **fixing a checker's counterexamples is not fixing the defect.** Every round-1 fix passed the exact prompts it had been handed and broke a class those prompts did not contain — a phrase-matching signal was made to approximate "is this a question", and turned 18/18 ordinary work requests into `clarify` behind a green suite. Two of the three defects could not be fixed in data at all; they needed the kernel to understand prompt *form*.

### Added — kernel form predicates (`cli/src/run.sh`)

Signals can now declare two conditions. Absent keys mean unchanged behaviour, so every other signal is untouched.

- **`requires_question_form`** — apply only when the prompt IS a question (ends in `?`, or opens with an interrogative). Head position is what makes a question a question; a mid-sentence "is the" is not. This also dissolves the "new class" problem: `did` / `have we` / `were` / `am I` / `isn't` / `how do I` are covered by form, whereas a closed opener list can always be walked around by inventing another opener.
- **`skip_if_path`** — suppress a signal when a path/file token is present. This implements the **S5 limiter/path rescue** that v2.19.1's first draft declared impossible and documented as a permanent limitation. It isn't; the honest-limit paragraph is gone because the rescue exists.

### Fixed — routing precision

- **Read-only questions no longer route to writers, and imperatives are no longer suppressed.** `"which port does the server listen on?"` → clarify; `"fix the bug where the retry count is the wrong type"` → `vivi`. Both directions are now pinned (`N-G11`–`N-G20`), which is what the earlier guard set could not do: 44 of its 49 tasks were imperative work requests and exactly one was read-only, making it sensitive to lexicon *removal* and blind to lexicon *addition*.
- **Repo-wide scope split from path-bounded scope.** A single tier could not be right for both `"refactor across the entire codebase"` and `"rename the symbol at all call sites in cli/src/run.sh"`. At −0.4 the second was suppressed; at −0.25 `localized_micro_task` (+0.15) cancelled most of it and repo-wide renames went **back** to the ≤2-file executor at 0.70. Two tiers fix the class: repo-wide is never rescued, a generic quantifier is rescued by a path.
- **The hook's conversational deny-list is deleted.** It ran *first* and won outright, so `"thanks! now bump the timeout to 30 seconds"` was **silent** — the dead-end this whole change exists to close, reachable by prefixing "thanks". Work intent now decides and is checked first, which makes the deny-list redundant rather than merely reordered.

### Fixed — chain ambiguity ledger

- **The ambiguity pin tested set-equality where the kernel uses subset**, and its expected list was generated with that same expression, so both sides were wrong identically and the gate passed while proving nothing. True count **5**, not 7; the parent had **6**, not 9. Independently confirmed by a checker's own all-subsets model and a 250-roster fuzz (0 disagreements).
- **v2.19.0 also resolved a pre-existing tie and never said so** (`ship-fast` vs `forensic-then-fix`), moving the set 6 → 5.
- **The pin was blind to duplicate class sets**; the subset form closes it automatically. The regression test now calls the real helper against a doctored roster instead of re-implementing the predicate inline — the first version asserted a property of its own frozen copy and gave the helper zero protection.
- **`scout-diagnose-plan-fix` dropped the scriber step** (it supersedes `plan-before-build`, which ends in `idg`). Now ends `… → Vivi → IDG`.
- v2.19.0's entry below is annotated in place where it carried the false count.

### Fixed — routing precision (`routing-recall-gap` findings)

- **Read-only questions no longer route to writers.** Widened lexicons made bare words match inside interrogatives: `"which port does the server listen on?"` scored `vivi` 0.8, and the hook then told the host *"Delegate to vivi now. Do NOT implement…"* — a question answered by an edit. Measured over 24 read-only interrogatives, writer-routing was **3/24 → 15/24**. New `read_only_question` signal (−0.5 to coder/executor/scriber only, so ATLAS/FORGE/VIGIL/RAMZA still receive questions), and `port` → `port the`. Now **0/12** on the checker's own counterexamples.
- **`unbounded_scope` was an unconditional veto, not the "bare verb match" its own note claimed.** At −0.4 it killed even a raw=3 score (0.97 → 0.57), suppressing legitimately bounded work (`"rename the symbol at all call sites in cli/src/run.sh"` → clarify) while `"swap the deprecated flag name everywhere"` routed straight to Kupo. Now −0.25: a lone verb match (0.8 → 0.55) still clarifies, a 2+ phrase match (0.9 → 0.65) routes. `everywhere` added to the match list.
- **The "mirrors predicate S5" claim was false and is now stated honestly.** S5 has a LIMITER rescue (a generic scope is forgiven when a limiter *and* a path co-occur); the presence-matched signal table cannot express that conjunction, so Step 1 implements only the punitive half. A bounded ask carrying a generic-scope phrase may still clarify — a conservative failure, and now a *visible* one.
- **The work-intent discriminator used unanchored substring globs.** `*test*` fired on "la**test**", `*spec*` on "e**spec**ially", `*plan*` on "ex**plan**ation" — 12/20 on ordinary chat, including `"how are you today?"` — while **12/12** genuine work requests stayed silent, the exact dead-end it exists to close. Rewritten as whole-word matching over a punctuation-normalised prompt, with an explicit conversational deny-list.

### Fixed — chain ambiguity ledger (`chain-three-class` findings)

- **The ambiguity pin was a tautology, and its number was wrong.** It tested set *equality* with the union where the kernel uses *subset*, and the expected list had been generated with that same expression — so both sides were wrong identically and the test passed while proving nothing. The true count is **5**, not 7; the parent had **6**, not 9. Two pinned "ties" are provably resolved by `plan-before-build`. Corrected in `roster/routing.yaml`, `cli/tests/routing_chains.bats`, `methodology/cortex/chain-templates.md` and the v2.19.0 entry below.
- **v2.19.0 also resolved a pre-existing tie and never said so** — `ship-fast` vs `forensic-then-fix` at coder+debugger+planner. Set moved 6 → 5.
- **The pin was blind to duplicate class sets.** A rival template with identical `requires_classes` kept all six assertions green while the live route flipped to `idg>kupo`. The subset form closes this automatically; a regression test now pins it.
- **`scout-diagnose-plan-fix` dropped the scriber step.** It supersedes `plan-before-build`, which ends in `idg` — so a prompt explicitly asking for documentation lost the docs step. Same silent step-drop the change existed to remove, transplanted onto another class. Now ends `… → Vivi → IDG`.
- Disclosed, not fixed: a reasoner+debugger+planner+coder prompt now selects `diagnose-then-plan-then-fix` over `decide-then-implement`, dropping FORGE. Root-causing before deliberating is defensible when a live failure is present; recorded rather than hidden.

### Fixed — the instruments themselves

- **`verify-recall-mutation.sh` scored the wrong population.** Guards are precision tasks that pass against old *and* new lexicons by design, so they floor the mutated score; growing the guard set 5 → 10 pushed it 16.6 % → 22 % and tripped the gate. It now scores the **recall arm only** (non-`guard-*` categories): **8.2 %** against `v2.17.0`. Raising the ceiling would have been the gate-that-cannot-fail defect committed by the script written to prevent it. Default ref pinned to `v2.17.0` (`HEAD~1` produced a false alarm from any later checkout).
- **The recall suite now measures precision.** It had 44 imperative work requests and one read-only guard, making it sensitive to lexicon *removal* and blind to lexicon *addition*. Adds `N-G06`–`N-G10` (read-only interrogatives, bounded vs unbounded scope). `N-042` reworded: it had *expected* a repo-wide rename to reach Kupo, blessing the exact case `unbounded_scope` exists to catch.
- **The AC-6 negative test pinned one string** — `"thanks, that looks good"`, one of the few acknowledgements that happened not to trip the old globs. Both directions are now corpora (10 conversational, 8 real work requests).

Suites: recall **69/69**, public **15/15**, bats **1712/1712**.

## [2.19.0] — 2026-08-08 — the chain that dropped the diagnosis

v2.18.0 left a residual on the record: no chain template covered three capability classes including `debugger`. Measured on `main` @ `13013ae`, **every** "diagnose it, spec it, fix it" prompt fell back to the two-class `ship-fast` — which meant the router handed **a planner a failure nobody had root-caused**, and the diagnosis step vanished without a trace.

The kernel picks the matching template with the most `requires_classes`. There simply was no three-class debugger entry to pick.

### Added
- **`diagnose-then-plan-then-fix`** (`VIGIL → RAMZA → Vivi`, `requires_classes: [debugger, planner, coder]`) — a live failure that needs a spec before the patch.
- **`scout-diagnose-plan-fix`** (`ATLAS → VIGIL → RAMZA → Vivi`, four classes). This exists for a specific reason: jq's `sort_by` is **stable**, so two equal-specificity templates that both match are resolved by *declaration order in the file* — an artifact, not a decision. Adding the three-class template alone would have collided with `plan-before-build` on a scout+debugger+planner+coder prompt and created ~~an eighth~~ **a sixth** such tie. This entry covers that union so **specificity stays decisive**. **[CORRECTED in 2.19.1 — "eighth" followed from the same set-equality miscount; and the shipped steps are `ATLAS → VIGIL → RAMZA → Vivi → IDG`, the trailing scriber step having been restored in 2.19.1.]**
- **`cli/tests/routing_chains.bats`** — pins the multi-class routes and, more importantly, **pins the ambiguity set**: a template added later that introduces a new equal-specificity collision fails the suite instead of letting line order quietly pick a winner in production. Falsified by mutation before being trusted — delete the template → red; add a colliding template → red; bogus step member → red; delete the tie cover → red; add a duplicate class set → red. **[CORRECTED in 2.19.1: this sentence originally read "all six assertions" while listing four mutations. Five mutations are on record; the "pre-existing routes unchanged" assertion has none.]**.
- Recall-suite coverage `N-C01`–`N-C04`, `N-C06` (`chain-multiclass`).

### Changed
- `methodology/cortex/chain-templates.md` re-synced, with a new section on where specificity stops deciding.

### Known, and deliberately not fixed
- **[CORRECTED in 2.19.1 — the true count is FIVE, not seven; this entry's number was computed by a test that used set-equality where the kernel uses subset.]** ~~Seven~~ equal-specificity pairs among the pre-existing two-class templates remain resolved by declaration order (e.g. `decide-then-implement` vs `ship-fast` on a reasoner+planner+coder prompt). They predate this change; resolving them means choosing semantics for each pair, not adding a mechanism. They are now *pinned by test* — recorded, not endorsed. An earlier draft of the `chains:` comment claimed the list was closed under intersection; auditing that claim before shipping showed it was false, and the comment now states the narrower guarantee that is actually true.
- `scout+debugger+coder` ("map the auth flow, diagnose why login fails, and fix it") still drops the scout step to the two-class `forensic-then-fix`.

## [2.18.0] — 2026-08-08 — the roster was silent, not selective

Gilgamesh looked like it was never being invoked. It was — 51 of 21 975 recorded dispatches, 0.23 %. Chasing that number found something larger underneath it: **the router was scoring zero on most ordinary prompts, and failing silently when it did.**

Measured over a 44-prompt corpus phrased the way engineers actually type — written intent-first, deliberately without consulting the trigger lists — the kernel selected the right Eidolon **6.8 %** of the time and selected *nothing at all* **91 %** of the time. `diagnose`, `debug`, `investigate`, `analyze`, `review`, `refactor`, `optimize`, `compare`, `evaluate`, `summarize` matched no Eidolon in the roster.

A prompt that matches nothing scores 0, falls below `tau_standard`, and becomes `decision: clarify`. The harness hook then returned early and injected **nothing** — so the host received no routing context, worked the prompt inline, and no Eidolon was invoked at all. The kernel's own `clarification_request` was computed and thrown away. A router with a lexicon hole was byte-indistinguishable from a healthy one.

And the reason none of this showed up in a gate: `evals/routing-suite.yaml` was authored *from* the trigger lexicons, so it could only ever confirm them. Fifteen tasks, 100 % green, permanently, over a router blind to nine prompts in ten.

Gilgamesh's rarity was a symptom of the roster's silence, not a defect in Gilgamesh. Its Step-2(a) predicate is deliberately **unchanged** here — with honest specialist recall, a rarely-used fallthrough generalist is the correct steady state.

### Added
- **`--suite recall`** — an adversarial routing suite (49 tasks: 44 natural-language + 5 precision guards) in `evals/routing-suite.yaml`. Its prompts are written from user intent, never reworded to match the lexicon; that is the whole point of it. Carries an explicit maintenance contract: **when it regresses, widen the lexicon — never reword the prompt.**
- **`scripts/verify-recall-mutation.sh`** — runs the current recall suite against a prior `roster/routing.yaml` and fails if the score does *not* collapse. A benchmark shipped with the data it measures passes trivially; this is what stops the replacement becoming the tautology it replaced. Current result: **16.3 %** against `HEAD`'s lexicons (ceiling 20 %).
- **`unbounded_scope` routing signal** — `"refactor across the entire codebase"` no longer reaches a coder on a bare verb match. Unbounded mutation scope drops the coder/executor below `tau` (mirroring the Step-2 predicate's existing S5 bounded-scope judgement) so it clarifies instead. A *bounded* ask is never penalised, and named dispatch still wins.

### Fixed
- **Trigger lexicons widened across all seven routed classes** (`roster/routing.yaml`). Recall on the adversarial suite: **6.8 % → 100 %**, MISS rate 91 % → 0 %, with the existing `public` suite unchanged at 15/15 — no precision regression. This is a DATA change; invariant I-C2 holds (the kernel interprets, there is no eval).
- **The no-route path is now observable** (`cli/src/harness_hook.sh`). A below-`tau` prompt carrying work intent surfaces the kernel's `clarification_request` instead of injecting nothing. Conversational turns ("thanks, that looks good") stay silent as before — R1-AC2 is preserved by a work-intent discriminator that is explicitly *not* a routing lexicon: it never selects an Eidolon, and fails open in both directions.

### Changed
- `EIDOLONS.md` cortex trigger table re-synced with `roster/routing.yaml` for the five classes whose vocabulary moved (ATLAS, Vivi, IDG, FORGE, VIGIL). Always-loaded region stays inside budget at 836/850 tokens.

## [2.17.0] — 2026-08-06 — a gate that cannot fail is not a gate

The residual-eight campaign closed all eight remaining open issues on `Rynaro/crystalium` across two releases. Four of the eight did **not** close the way the plan assumed, and each says so with the measurement attached — two WONTFIX-with-rationale, two split closures where one half is retired and the other discharged.

### Changed
- **CRYSTALIUM pinned to 2.1.0** (`roster/mcps.yaml` + `roster/index.yaml`, one commit — crystalium is dual-rostered and skew-guarded). Two releases land together:
  - **2.0.2** — falsifiability batch, zero production-behaviour change. First test that exercises the stdio entrypoint (a server that crashed on `serve` previously passed 972/976 green); replaces the `cross_layer` axis that could not fail because it measured `bm25_search` directly and pinned both values at 0; adds falsifiable gates for `candidate_k` truncation, weight discrimination and floor sensitivity.
  - **2.1.0** — recall result **order and membership change by design**. Score-space merge replaces layer-major append (a record that was the best BM25 match globally could only reach rank `n_layers`); status-aware sparse top-up for deprecated-starved fetches, live at default deployment; seed exclusion becomes explicit policy with an opt-in relaxation that **defaults off**.
  - Index digests resolved from the **ghcr registry**, not from release notes: `2.1.0` `sha256:b6e0da3f…`, `2.0.2` `sha256:ce21b9b5…` (both OCI indexes, amd64+arm64).
  - `archive_sha256` for both computed as the sha256 of the **uncompressed tar with the `<name>-<version>/` prefix**, with the method validated first by reproducing the already-recorded 2.0.1 value (`307d2d22…`) via two independent routes that agree.
- ESL bookkeeping: the #35/#39 campaign change records were archived (`.spectra/changes/archive/`). Internal lifecycle records; no consumer-visible surface.


## [2.16.1] — 2026-08-05 — the checker catches what the maker cannot see

### Changed

- **Roster: CRYSTALIUM v2.0.1** (ESL change `mcp-crystalium-2-0-1`, tier lite; upstream Rynaro/crystalium#60). Patch fix-forward for a defect that shipped in 2.0.0 and was caught by an independent post-release check rather than by the release gates: the #35 tool rename updated telemetry's READ side but missed its WRITE sites, so every recall double-wrote to `tool_calls` under both the stale `crystalium.recall` key and the canonical `recall`, and Dream's `_orient()` counted the orphaned duplicate stream — the two staleness bugs cancelled out, which is why nothing went red. The fix swept all eight inner `record_call` sites and deliberately did **not** blanket-delete them: three were pure duplicates and removed, five were repointed and KEPT because they record outcomes the outer dispatcher structurally cannot observe (a verifier failure that returns without raising, the semantic promotion gate returning `pending`, and `update`'s target layer, which that tool's schema does not carry). Also lands the first pytest coverage of the hand-rolled `jsonschema` input validation introduced in 1.12.0 — parametrized over all nine tools derived from `build_tool_manifest()`, asserting `isError`, the message prefix, and zero side effects. Dual-roster bump with image index digest `sha256:a493af20…`.

## [2.16.0] — 2026-08-05 — the intuitive tool name finally resolves

### Changed

- **Roster: CRYSTALIUM v2.0.0 — BREAKING tool rename** (ESL change `mcp-crystalium-2-0-0`, tier full; fixes crystalium#35 and crystalium#33). The server now advertises single-segment tool names, so the host finally exposes `mcp__crystalium__recall` rather than the double-prefixed `mcp__crystalium__crystalium_recall` every prior server build actually advertised. **Consumer impact is near-zero**: all eight nexus agent grants reference the glob `mcp__crystalium__*`, which is rename-transparent, so no agent file changes anywhere in the roster; the roughly two dozen skill files that already referenced the short form (written against the *intended* surface rather than the server's actual one) were silently broken before this release and now work. Dispatch additionally accepts the legacy `crystalium.<tool>` / `crystalium_<tool>` forms for one deprecation window, emitting a `WARN` on each use rather than failing outright. `roster/mcps.yaml`'s `exposes_tools.list` is corrected in the same change: it carried 8 short names that had never actually resolved against a live server, and it omitted `graph_export` entirely — the list is now the true 9-tool surface (`recall`, `commit`, `ingest`, `update`, `skill_invoke`, `plan_checkpoint`, `plan_replan`, `session_end`, `graph_export`). v2.0.0 also sets `isError: true` on the server's own error path (payload text unchanged) and resyncs a telemetry SLO key that would otherwise have silently read an empty bucket after the rename. Dual-roster bump (`roster/mcps.yaml` + `roster/index.yaml`) with OCI index digest `sha256:64cf7aec…` (linux/amd64 + linux/arm64), released 2026-08-05T18:14:21Z, archive integrity and provenance recorded.
- **Roster: CRYSTALIUM v1.12.0 also recorded** — the mcp SDK 2.x migration (crystalium#39) taken as a deliberate stepping stone *without* the breaking tool rename above: verified wire-identical to v1.11.0 against a golden capture, so v1.12.0 is the pin for anyone who wants the SDK migration without the v2.0.0 surface change. Image index digest `sha256:f4ef80c7…`, released 2026-08-05T18:17:43Z.

## [2.15.0] — 2026-08-05 — the graph arm was mostly dead, and the measurements said otherwise

### Changed

- **Roster: CRYSTALIUM v1.11.0** (ESL change `mcp-crystalium-1-11-0`, tier lite; upstream open-issues sweep Rynaro/crystalium#56, closing #41/#43/#46/#47/#50/#51/#53/#54). The headline fix is `neighbor_expand`'s cursor-exhaustion repair (crystalium#41): multi-seed graph expansion was aborting at the *first* seed, so for any query with more than one seed record the graph arm was effectively ~90% dead and whatever membership it did contribute was hash-random rather than query-derived — silently degrading every fusion computation that has voted on it since v1.10.0 made it a first-class derived voter. The retrieval-gate probe used to score these releases is deconfounded as part of this fix: rather than emitting numbers over an empty dense arm, it now declares itself `inconclusive`. That deconfounding forced a correction of two previously-shipped *measured* claims: the DP-2 `fusion_weight_derived` "cliff" recorded against v1.10.0 was an artifact of the graph-arm bug, not a genuine sensitivity — re-run against the fixed build, a 3-weight × 7-seed sweep is fully degenerate (no cliff); and `recall_completion`'s earned-ON figures were confounded by the same bug and re-measure from multihop_f1 0.3077 to 0.4615. Dual-roster bump (`roster/mcps.yaml` + `roster/index.yaml`) with image index digest `sha256:b92ed6b3…`, released 2026-08-05T13:14:36Z, archive integrity and provenance recorded. Also backfills `1.5.0` into `roster/mcps.yaml`'s release catalogue: the image was published and pullable at `ghcr.io/rynaro/crystalium:1.5.0`, but the catalogue entry was skipped by oversight (not policy), leaving it unreachable via `eidolons mcp use crystalium 1.5.0` until now.

- **Roster: CRYSTALIUM v1.10.0** (ESL change `mcp-crystalium-1-10-0`, tier lite; upstream fixes crystalium#38 via the full-tier campaign `crystalium-rrf-fusion-38`). RRF fusion was rank-blind: the graph and completion arms are both derived from the dense arm's neighbourhood, so a record touched by three correlated weak arms outvoted a two-arm exact lexical match (measured live: a zero-lexical-match record at fused 0.0450 over the BM25+dense rank-1 hub at 0.0328), and small-`k` quality rested on v1.9.0's fetch-width floor — a guard, not a cure. v1.10.0 collapses the derived arms into one voter (min-rank family merge, weight 1.0 — measured bitwise-identical fusion when inactive), adds a query-conditional sparse boost with active-only populations on both ends and censoring on the raw count, and makes arm order hash-seed deterministic; all behind `recall_weighted_fusion` (default on, subsumed by `recall_relevance_primary`, one-line revert). **Consumer-visible semantics change:** `CrystalSummary.score` is now the *weighted* fused value, with an `explain.fusion` block surfacing `w_sparse`/`n_sparse`/`n_scoped`/`fetch_width`/`candidate_k`. Verified maker≠checker against 42 frozen criteria (40 green / 2 criteria-legal indeterminate, full suite 950/0); guard-vs-cure demonstrated at floor=1 with the reverted build failing the same probe. Dual-roster bump (`roster/mcps.yaml` + `roster/index.yaml`) with image index digest `sha256:27b61cb5…`, archive integrity (SHA256SUMS and an independent `sha256sum` of `source.tar` agree), and provenance recorded; per DP-R5 the published image was probed at its digest and asserted to report `__version__ == 1.10.0` **before** the digest entered the roster. Upstream follow-ups filed pre-tag: crystalium#41–#48 (notably #41, `neighbor_expand` expands only the first seed — pre-existing, high).

- **Roster: CRYSTALIUM v1.9.0** (ESL change `crystalium-recall-starvation-36`, tier full; fixes crystalium#36). Recall was silently write-only for fresh crystals: composition ranked slot survival by `(importance, last_access, id)` with query relevance never participating, commits hardcoded `importance: 0.0`, and `k` never capped the response. v1.9.0 makes relevance decisive (`recall_relevance_primary`, default on, off = pre-1.9.0 behavior), makes `k` a real cap with fetch width floored at 10, starts fresh commits at a clamped non-zero importance (ceiling 0.30), populates `CrystalSummary.score`, and surfaces a `budget` diagnostics object. Dual-roster bump (`roster/mcps.yaml` + `roster/index.yaml`) with image index digest, archive integrity, and provenance recorded; per deliberation DP-R5 the shipped image was probed at its digest and asserted to carry mcp SDK 1.29.0 (<2) **before** the digest entered the roster (mcp pinned `>=1.2.0,<2` upstream in crystalium#40; 2.x migration tracked in crystalium#39).

## [2.14.1] — 2026-07-29 — a hook must find its project from wherever the session stands

### Fixed

- **`harness install`'s claude-code hook commands were project-relative, so any session parked in a subdirectory got exit-127 ENOENT on every hook firing** (ESL change `harness-hook-project-dir-anchor`, tier lite). Claude Code execs a hook `command` via `/bin/sh -c` from the session's shell cwd, not the project root; `.claude/settings.json` carried `.eidolons/harness/hooks/claude-code-<event>.sh`, which only resolved when the session cwd happened to be the project root. Claude Code exports `$CLAUDE_PROJECT_DIR` into every hook's environment for exactly this case — the command is now the literal, unexpanded `"$CLAUDE_PROJECT_DIR"/.eidolons/harness/hooks/claude-code-<event>.sh` for UserPromptSubmit, SessionStart, the `--strict` PreToolUse entry, the ECM PostToolUse entry, and the `--with-telemetry` / `telemetry enable` Stop entry. A second-order defect found during scoping: anchoring the command alone fixes the ENOENT but not the outcome — the shim still ran with the drifted cwd, and the kernel resolves `eidolons.yaml` purely cwd-relatively, so `run --hook` silently fail-opened to empty stdout instead of loudly failing. Every claude-code shim now `cd`s into `$CLAUDE_PROJECT_DIR` (fail-open on an invalid/unset value) before invoking the kernel. `harness install --force` migrates an existing old-form entry in place (zero duplicates, byte-identical on a repeat run); `harness remove`, `telemetry disable`, `eidolons doctor`'s D12 check, and `eidolons canary` all recognise both the old relative form and the new anchored form, so an unmigrated project is never silently orphaned. `eidolons.lock`'s `harness.shim_paths[]` and the on-disk shim write path are unchanged (still project-relative); non-claude-code hosts (codex, copilot, cursor, opencode) are unaffected — no equivalent project-root variable is confirmed for them, and their surfaces stay byte-identical.

## [2.14.0] — 2026-07-20 — the container must run as the user who owns the workspace

### Fixed

- **`tonberry` and `atomos` had no `--user` pin, so every ESL write failed on any host whose UID is not the distroless image default (65532) — `eidolons esl` was dead on arrival everywhere except that one UID.** All three workspace-binding OCI MCP servers (`tonberry`, `atomos`, `atlas-aci`) bind-mount the project root read-write, but only `atlas-aci`'s template carried a `--user` pin; `tonberry.mcp.json.tmpl` and `atomos.mcp.json.tmpl` did not, so their containers ran as UID 65532 against a workspace owned by the host user (typically 1000) and every write — `mcp__tonberry__propose`, `right_size`, `transition`, `archive`, `compose_manifest` — failed with a bare `mkdir: Permission denied`, no diagnostic. Verified by replaying patched args against the live images: adding `--user "$(id -u):$(id -g)"` makes both handshake and write files owned by the host user. All three templates now render a `--user __UID_GID__` pair, substituted to the invoking host's `id -u:id -g` (never hardcoded) by both OCI render paths (`_mcp_oci_render_and_merge` in `lib_mcp.sh`, used by `tonberry`/`atomos`/`crystalium`; the dedicated sed pass in `mcp_atlas_aci.sh`).
- **`eidolons doctor`'s UID/GID pin probe silently ignored its own `NAME` argument and always inspected `.mcpServers["atlas-aci"]`, so `doctor` and `mcp health` reported `tonberry`/`atomos` fully green while they had no `--user` pin at all** — this is precisely how the defect above went undetected: the probe existed, but only ever looked at one hardcoded key. `_mcp_driver_oci_uid_bind_probes()` (`lib_mcp.sh`) now keys every jq query off its `$name` parameter, and `doctor`'s Check 7b (`cli/src/doctor.sh`) now iterates all three workspace-binding OCI servers instead of calling the probe once with a literal `"atlas-aci"`. The stale re-wire hint in the resulting warning (`re-run 'eidolons atlas aci wire'` — not a real command) is now `eidolons mcp install <name> --force`, parameterised on whichever server tripped the probe.
- New coverage: `cli/tests/mcp_uid_pin.bats` (templates render `--user <uid>:<gid>` for all three servers, both merge paths), `cli/tests/doctor.bats` D-T3.9, and `cli/tests/mcp_health.bats`'s "NON-atlas-aci server (tonberry)" cases assert the probe fires on a server other than `atlas-aci` — the exact regression that hid this defect.

## [2.13.0] — 2026-07-17 — the reaper never stops the session that runs it

### Added

- **`eidolons mcp reap [--dry-run] [-y|--yes] [--all] [--project <slug>] [--older-than <dur>] [--json]`** (ESL change `mcp-reap-command`, tier full) — a reaper for stale MCP `docker run --rm -i` containers. `.mcp.json` runs `crystalium`/`tonberry`/`atlas-aci`/`atomos` as stdio containers that live exactly as long as their `docker run` client keeps stdin open; an abandoned Claude Code session (or a daemon-prewarmed spare) never closes it, so its containers never exit and accumulate indefinitely. There was no reaper before this — `eidolons mcp uninstall` only unwires `.mcp.json`, and the nexus had no `docker stop` anywhere. Container identity is label-only (`eidolons.project=<slug>`, bare `eidolons.project` under `--all`); an unlabeled container (e.g. a legacy `atlas-aci` install predating the label) is never a candidate — safe, but invisible to reap, and cleaned up manually. Preview is the default: with neither `--yes` nor `--dry-run`, `reap` lists what it would stop and stops nothing; `--dry-run` is an explicit forced-preview that always wins over a stray `--yes`. Exit 0 on every non-usage outcome (reaped, nothing-to-reap, docker absent, guard indeterminate, or any preview); exit 2 on a usage error (unknown flag, malformed `--older-than`, `--all` combined with `--project`).
  **The load-bearing invariant: the current session's containers are never passed to `docker stop`.** The guard resolves `CURRENT_CLAUDE_PID` by walking the process-parent chain from the reaper's own PID to the nearest ancestor `claude`; the current session's MCP `docker run` clients are its direct children; a per-signature rank-bijection (client start-order == container creation-order, both compared as plain strings — no date math, so the guard never depends on date-parsing succeeding) marks the current session's containers PROTECTED. Any ambiguity — a client/container count mismatch, a start-order or creation-time tie, an unresolved guard, or no `ps` at all — fails safe: protect every candidate, stop nothing, exit 0. The signature match itself had to be built on `docker inspect -f '{{.Config.Image}}'`, not `docker ps`'s own `{{.Image}}` column — verified live, the latter prints a short form (`b3f67b4ef642`) for a digest-run container that never matches the full reference (`ghcr.io/rynaro/atomos@sha256:b3f67b4ef642...`) a client's process args actually carry, which would have silently defeated the whole bijection and left the current session's own containers reapable.
  Ships with an inline `fake-docker` + `fake-ps` bats harness (`cli/tests/mcp_reap.bats`, no real daemon, no real containers) covering all 20 acceptance checks, including the core safety assertion (a fixtured multi-session table where `docker stop` must never name a protected container) and the ambiguity-safe over-protect path (a mid-respawn client/container count mismatch).

## [2.12.0] — 2026-07-17 — the host path a caller supplies is the path the container sees

### Changed

- **Two catalogue pins moved: `crystalium` 1.8.0 → 1.8.1 (`ghcr.io/rynaro/crystalium@sha256:90105b21…`) and `tonberry` 0.5.2 → 0.5.3 (`ghcr.io/rynaro/tonberry@sha256:df6ec882…`)** — `crystalium` 1.8.1 fixes a `recall` crash on cl100k special-token strings inside a stored summary (`crystalium#32`); `tonberry` 0.5.3 adds a C2a failure-detail diagnostic for a non-canonical `stage` field (`tonberry#9`), diagnostic-only with no tool/parity change. Both digests were resolved from the ghcr registry index and re-verified by reading them back out of `roster/mcps.yaml` rather than trusting the value just written. Consumers reach the new images via `eidolons mcp use <name>@<ver>` or `eidolons mcp upgrade`; under the default `integrity.enforcement: strict` posture, `versions.pins.stable` in this file is what `eidolons verify` checks an installed image against, so a stale pin here means every consumer stays on the old image and cannot resolve a bare `mcp use <name>` to the new one.

### Fixed

- **The `bump-mcp` and `release-nexus` maintainer skill docs taught the same `/workspace` mount anti-pattern in their manual `tb()` docker alias** — aligned to the identity mount (`-v "$PWD:$PWD:z" -w "$PWD"`, `--project_root "$PWD"`) so the docs match the shipped wiring (#509). Internal maintainer tooling only; no consumer-facing behaviour change.
- **`tonberry` and `atomos` resolved a caller-supplied `project_root` to `count: 0` / `ENOENT` because their install templates hard-coded the container mount to `/workspace` while both servers accept `project_root` as a per-call tool argument** (ESL change `mcp-identity-mount-host-path`, tier full; fixes #507; resolves the root cause behind `Rynaro/tonberry#8` and, by identical template shape, `Rynaro/atomos#4`). A host-side caller only knows its own host-absolute path and naturally passes that, but the server resolved the argument inside the container's mount namespace, where the project actually lived at `/workspace` — the host path did not exist there. `cli/templates/mcp/tonberry.mcp.json.tmpl` and `cli/templates/mcp/atomos.mcp.json.tmpl` now identity-mount the host root (`-v __PROJECT_ROOT__:__PROJECT_ROOT__:z -w __PROJECT_ROOT__` instead of `-v __PROJECT_ROOT__:/workspace:z -w /workspace`), so the container exposes the project at the same absolute path the caller supplies and the omitted-argument fallback (container `WorkingDir`) also resolves correctly. No server-side or `cli/src/*.sh` change was required — `_mcp_oci_render_and_merge`'s existing global `__PROJECT_ROOT__` substitution already handles both occurrences. The self-consistent, nexus-controlled `atlas-aci` template (`__PROJECT_ROOT__:/repo:ro` + `serve --repo /repo`) and the `mcp_driver_oci_image_assess` read-only assess path (`${project_root}:/workspace:ro` / `assess /workspace`) are unaffected — neither takes an external `project_root` argument, so the `/workspace` alias there is not the bug.

## [2.11.0] — 2026-07-13 — the installer may not witness its own success

**Behaviour change, and it is the reason this is a minor.** `eidolons mcp install` will now **fail** in situations where it previously exited 0. That is not a regression — it is the fix. An install that did not reach `.mcp.json` was, until this release, still recorded in `eidolons.mcp.lock` as though it had, and the command reported success. If you have a CI job or script that runs `mcp install` and trusts its exit code, it may start going red; when it does, it is telling you the truth for the first time. The remedy is always printed.

v2.10.0 filed this as a Known issue — *"nothing reconciles `eidolons.mcp.lock` against `.mcp.json`"* — and promised an `eidolons mcp verify` follow-up. On investigation that framing was far too generous, and shipping only the verb would have been a smoke detector with the gas left on. The lock-lie was **still manufacturable in one command**; once made it was **self-sealing** (`install` / `sync` / `upgrade` all gate on the lock, believe it, and decline to act — only `--force` escaped, so the drift was *unfixable by the documented commands*); and the one column that claimed to watch for it, `mcp images`' `DRIFT`, was a **tautology that could never report drift**. So this release ships the structural cure — *a lock entry is a RECEIPT, not an ORDER; nothing may assert "installed" except the artifact itself* — and the detector on top of it.

### Added

- **`eidolons mcp verify [<name>] [--json] [--strict] [--probe] [--project-root PATH]`** (ESL change `mcp-verify-lock-vs-artifact`, tier full) — the follow-up promised in v2.10.0's "known issues" note. Compares, per lock entry, the digest/command actually wired in `.mcp.json` against `eidolons.mcp.lock`'s claim (`V-OCI-WIRED-MISMATCH` / `V-BIN-WIRED-MISMATCH`), validates the lock *on its own terms* against the roster catalogue (`V-LOCK-INCOHERENT`, `V-LOCK-UNPUBLISHED-DIGEST`, `V-LOCK-PLACEHOLDER` — a lock can carry a self-consistent-looking digest that still belongs to the wrong published version), and reports asymmetric orphans (`V-NOT-WIRED` is INDETERMINATE, never BLOCK, on the normal fresh-clone shape of "locked, `.mcp.json` absent"; `V-UNLOCKED-SERVER` warns only for catalogue-known servers — a hand-added MCP is never mentioned). `verify` NEVER repairs (F1): on a finding it prints the wired/locked values and the exact remedy command (`eidolons mcp install <name>@<ver> --force`) and stops. Exit 0 (verified, warnings allowed) / 1 (≥1 BLOCK) / 2 (usage) / 3 (INDETERMINATE — literal word printed, never collapsed to 0 or 1; `--strict` promotes it to 1). Executes nothing by default — no docker, no network (`--probe`, a live `tools/list` check, is accepted but not yet implemented in this release).
- **`eidolons doctor`'s fast path gained a "MCP wiring integrity" section** — surfaces `mcp verify --json`'s BLOCK findings and exits non-zero on them, without needing `--deep`. A diagnostic a human explicitly invokes and waits on should be able to say NO; burying this behind `--deep` is how a check like this never runs. INDETERMINATE never reddens doctor (a fresh clone with no `.mcp.json` yet is not a failure). This is deliberately a different question from the existing "MCP catalogue drift" check (lock vs `pins.stable` — "you could upgrade"); both stay in the fast path, and neither subsumes the other.
- **`eidolons mcp images` gained a `WIRED` column** (`--json`: `wired_digest`) — the digest actually baked into `.mcp.json`, read with no docker involved.

### Test gates

- **Three gates that could not fail on the defect they named — two of them in this release's own new code.** The `DRIFT` tautology above is the third, and the same species v2.10.0 found twice (a fake-docker shim whose `docker run` always exited 0; a one-shot wall-clock perf assertion). Recorded because the pattern, not the instances, is the lesson: **a check nobody has ever seen go red is not a check.**
  - **`mcp verify --probe` was an accepted no-op.** It announced "not implemented" on **stderr** — which CI routinely discards — and exited normally, so `mcp verify --probe` would exit 0 on a clean project and read as *"the served tool surface was verified"* when nothing had been probed. It is now a hard usage error (exit 2) at argument-parse time, failing *before* any verdict is emitted. A check that cannot run must never be scored as a pass — least of all by the verb whose entire job is enforcing that rule.
  - **The acceptance check for the install invariant did not actually pin it.** `AC-11`'s fixture is an invalid `.mcp.json`, which trips the *merge* guard and short-circuits **before** the read-back is ever reached. Neutering the read-back — the core of the whole invariant — left the **entire suite green**. `AC-14` now pins it: a template hardcoding the wrong digest writes *valid* JSON (so the merge guard cannot fire) wiring the *wrong* image, and only the read-back can convict it. It is provably the only test that goes red on that mutation.
  - **`AC-5`/`AC-6` asserted `doctor`'s *global* exit code**, which macOS CI drives non-zero for reasons unrelated to this change (no docker on the runner). The clean-fixture halves failed for something we did not cause — and, worse, the drift half would have **passed vacuously** there, since doctor was already red whether or not the wiring section did anything. They now assert the section's own `✗` marker (`err()` prints `✗` *and* increments the error count, so the marker **is** the redness), which discriminates even on a host where doctor is red anyway.

### Fixed

- **The lock could record an MCP install that never reached `.mcp.json`, and the command exited 0 while doing it (the "AC-11" bug — reproduced live, still manufacturable in one command before this fix).** `printf '{ "mcpServers": ' > .mcp.json; eidolons mcp install crystalium` warned and exited 0 — `.mcp.json` was untouched, but `eidolons.mcp.lock` gained a `crystalium` entry claiming the install happened. The root cause: `_mcp_merge_into_json_file` (`lib_mcp.sh`) `warn`ed and `return 0`d on all three of its failure paths (template missing / target not valid JSON / jq merge failed), and both install drivers then upserted the lock **unconditionally**, built from the *catalogue* rather than the artifact they had just (not) written. Worse, the resulting state was **self-sealing**: with the lock wrong, `mcp install`, `mcp sync`, and `mcp upgrade` all gate on the lock, believe it, and decline to act — measured 0 servers wired in `.mcp.json` after all three; only `--force` escaped. Fixed per the structural invariant this change ships alongside verify: **a lock entry is a RECEIPT, not an ORDER.** `_mcp_merge_into_json_file` now returns non-zero on every failure path (the target is still never clobbered — the fix is to refuse to *lie* about it, not to force-write); both the oci-image and binary install drivers now read `.mcp.json` back after the merge and require the observed wired digest/command to equal what they intended **before** calling `mcp_lock_upsert` — on any mismatch, no lock write, non-zero exit. This is the identical wired-vs-locked comparison `eidolons mcp verify` makes (`V-OCI-WIRED-MISMATCH` / `V-BIN-WIRED-MISMATCH`), so the install-time gate and the detector share one code path. `mcp upgrade`, `mcp use`, and `mcp sync` all route through `mcp install` and inherit the fix without separate changes; `mcp refresh`'s lock touches were checked end-to-end and found to already gate on a real, verified artifact (a re-pulled Docker image confirmed present, not merely claimed).
- **`mcp images`' `DRIFT` column was a tautology, not a wrong axis — confirmed live printing `DRIFT: no` while wired to a stale digest.** It built `${image}@${pinned}`, `docker image inspect`ed *that exact ref*, and compared the result back to `pinned` — `LOCAL` **is** `PINNED` by construction, so `drift="yes"` was unreachable; the only escapes were `unknown`. `DRIFT` is now wired-vs-locked (the new `WIRED` column vs `eidolons.mcp.lock`'s `integrity.value`) and needs no docker at all — mechanically a different axis, not just a re-tuned comparison (provable by removing `docker` from `PATH` entirely and confirming `DRIFT: yes` still fires). `PRESENT`/`LOCAL`/`PINNED` are unchanged and stay docker-derived; that is a genuinely separate question ("is the pinned image on this host") from the one `DRIFT` now answers ("does the wired lock actually match what is served").

## [2.10.0] — 2026-07-13 — the context kernel comes back from the dead

**Consumer-visible behaviour change, and that is the point.** Before this release the ECM context kernel was silently inert on any project where the meter sidecar had been torn by a concurrent write — `zone` pinned to `unknown`, the decision table pinned to `P7 → continue`, and *no context operation ever fired*. After it, the zone ladder actually runs: `externalize` at amber, `compact` at red, `handoff_fresh` at critical. Likewise, atlas-aci's per-turn auto-reindex went from *never building an index at all* to spawning a background container each turn. Both are the designed behaviour finally arriving — but if you have been running with a dead kernel, upgrading will make your sessions start *doing things* they did not do yesterday. Minor, not patch, for exactly that reason.

### Added

- **`EIDOLONS_ATLAS_SYNC_SPAWN_TIMEOUT_S`** (default `3`) — the bound on the atlas-aci auto-sync `docker run` spawn, split out from `EIDOLONS_ATLAS_SYNC_TIMEOUT_S` (default `1.5`, which now bounds only the reconcile). The old shared 1.5 s bound sat *inside* the cold container-create latency distribution, so `with_timeout`'s `kill -9` routinely landed mid-create — it was the orphan factory (see below). Raising only the spawn costs nothing in the common case (a bound caps the tail; it does not add latency) and leaves the worst-case hot-path stall unchanged at 3.0 s, because the probe it replaces is gone.

### Changed

- **The ECM prompt path got *cheaper*, not more expensive — atomicity is not paid for in latency.** A meter write that is atomic and corrupt-tolerant sounds like it must cost more forks than one that is neither, and the first cut of the fix did exactly that: 4 spawns → 7 (`jq empty` + 3 × `jq -r` + `jq -n` + `mktemp` + `dirname`). Since the meter is fed on *every* statusline render (`refreshInterval: 2`) and *every* UserPromptSubmit, those forks are paid constantly — and fork/exec is dear on macOS, which is where the CC3 budget (`prompt_path_ms ≤ 300`) actually binds. So the read was collapsed into **one** `jq` invocation that both validates the prior meter (it exits non-zero on trailing garbage) and extracts all three inherited fields, and the temp name is built with `${var%/*}` + `$$` instead of `dirname` + `mktemp`. Net, on the prior-meter-present path: **33 ms → 30 ms** versus v2.9.1, `jq` forks 4 → 2. The regression never shipped; it is recorded here only because the gate that caught it — a deterministic **spawn-count** assertion, wall-clock having proved too flaky to gate on — is the one worth keeping.

### Fixed

- **The ECM context kernel was silently dead — the meter could never recompose itself (ESL change `fix-ecm-meter-race-atlas-sync`, tier full).** `.eidolons/.context/meter.json` is written by two concurrent producers — `cli/src/statusline.sh` (fired every 2s by Claude Code's `refreshInterval`) and `cli/src/harness_hook.sh` (SessionStart + every UserPromptSubmit) — but `context_status.sh` wrote it with a plain `> "$METER_PATH"` truncating redirect: no temp-and-rename, no lock. The two producers emit *different-length* JSON (the statusline passes `--session-id`; a hook write leaves `session_id: null`), so a short write landing over a long one left the long one's tail behind, yielding a valid object followed by garbage. Measured: **9 of 40** concurrent write-pairs corrupted the file. The corruption was then **self-perpetuating**: the inherit-prior-meter reads (`$(jq … || echo 0)`) captured *both* jq's partial stdout *and* the `||` fallback on a parse error — `compaction_count` became `$'0\n0'`, two JSON documents where `--argjson` demands one — so the compose failed *before* the write and the kernel could never overwrite the file that was breaking it. Observable effect: `zone` pinned to `unknown` → the decision table pinned to `P7 → continue` → **every context operation (externalize / prune / compact / handoff-fresh / wrap-up) unreachable**, silently, because ECM is fail-open (`exit 0`, warn→stderr, hooks discard stderr). The meter is now written atomically (`mktemp` in the same directory + `mv -f`) and an unparseable prior meter is treated as absent, so a meter already corrupt on disk self-heals on the next write. The zone ladder and decision table were never at fault and are unchanged.

- **atlas-aci auto-sync never built an index, and permanently disabled itself (same change).** Two stacked defects in `_atlas_autosync` (`cli/src/harness_hook.sh`): (1) the reindex container was spawned with **no `--user`**, but the image runs as user `atlas` while the host `.atlas/` is owned by the invoking uid — the container died on `PermissionError: [Errno 13] … '/repo/.atlas/.index.lock'`, so the graph was never built and every `search_symbol`/`graph_query` returned `INDEX_UNAVAILABLE`; (2) the dedup gate probed with **`docker ps -a`**, which matches *non-running* containers. Containers orphaned in state `Created` (minted when `with_timeout`'s `kill -9` lands on `docker run -d` mid-create — `--rm` only reaps containers that actually *started*) therefore matched the gate forever, so the reindex was **permanently skipped**. The archived spec always said "if one is already **running**, skip"; the `-a` was drift from intent. Replaced with FORGE's spawn-first design: `docker run --name` *is* the dedup gate (the only atomic test-and-set Docker exposes), and a bare `docker rm` — **never `rm -f`**, so the daemon itself refuses to reap a running container — disambiguates "wedged orphan" from "legitimate in-flight reindex" with no state parsing and no staleness clock. The common case drops from two docker calls to one; the spawn bound moves to 3s (1.5s sat *inside* the cold-create latency distribution: it was the orphan factory) while reconcile keeps the 1.5s hot-path bound.

- **The fake-docker test shim could not fail on the defect it named (same change).** `setup_fake_docker_autosync` (`cli/tests/harness.bats`) echoed `FAKE_DOCKER_RUNNING_NAME` regardless of `-a`, filters, or container state, and its `docker run` **always exited 0** — so `docker ps` and `docker ps -a` were indistinguishable to the suite, a name collision could not be simulated, and there was no `rm` case at all. That is why the `-a` bug shipped green. Replaced with a state-aware shim modelling the daemon's name registry and container state (`run` returns a conflict rc on a taken name; `rm` refuses a `running` container; every invocation is logged, including unrecognized subcommands). Each new acceptance check was mutation-tested — the production fix was reverted one defect at a time and the corresponding test confirmed to go red.

- **`AC-SL-6` was a one-shot wall-clock gate and reddened releases at random (ESL change `fix-ac-sl-6-flaky-perf-gate`, tier trivial).** The 300 ms ECM prompt-path budget (CC3) was asserted from a *single* `date`-render-`date` sample. On a shared CI runner any one sample can be preempted or cold-cached into the hundreds of milliseconds — PRs #496 and #497 carried **byte-identical `cli/src`** and `macos-latest` passed one and failed the other. It is now best-of-5 after a warmup (**minimum** is the correct statistic for a latency *floor*: a real regression raises every sample, scheduler noise raises only some), and a machine probe (`eidolons version` — the same binary paying the same bootstrap while doing no ECM work) decides whether the host can be *measured* at all. Below the probe threshold the full 300 ms budget is enforced **unchanged and with teeth** (a 400 ms injection into the render takes best-of-5 to 487 ms and the gate goes red); above it the test **skips with the measured number**, rather than inventing a scaled budget that would manufacture false confidence — a gate whose sensitivity depends on which runner you drew is not a gate. Regressions on skipped hosts stay covered by the *deterministic* spawn-count gate above, which is hardware-independent and is what actually caught the fork regression.

### Known issues

- **The statusline render is ~350 ms on slow hardware — the CC3 300 ms prompt-path budget is genuinely marginal there.** Surfaced while fixing `AC-SL-6`, and *not* a regression: measured **85 ms** best-of-5 on a Linux dev box (bootstrap probe 12 ms) versus **273–455 ms** across `macos-latest` runs, on code strictly *faster* than the v2.9.1 baseline. The runner is 4–5× dearer at fork/exec and this render is fork-heavy, so process cost — not ECM logic — dominates. Real dev hardware is comfortably inside the budget, which is why this is recorded rather than treated as release-blocking; but the render deserves a fork-reduction pass of its own, the way `context status` just got one (5 jq forks → 2). Filed as a follow-up rather than smuggled into this release.

- **`eidolons.mcp.lock` can record an MCP install that never landed, and nothing detects it.** Found while diagnosing the above: a consumer project's `.mcp.json` pinned atomos `sha256:ff2449e9…` (v0.1.0, 3 tools) while its `eidolons.mcp.lock` recorded version `0.2.0`, digest `sha256:b3f67b4e…`, `target: ".mcp.json"`, with an `installed_at` timestamp — a lock entry describing an install that never reached the artifact it names as its own target. Because every downstream check reads the lock, the drift is invisible, and the host silently serves the *older tool set* (`compose_externalize_manifest`, the fourth tool shipped in atomos 0.2.0, was simply absent from the surface). The roster is correct (`pins.stable: 0.2.0`) and `eidolons mcp sync` re-pins the project correctly, so **no nexus code change ships here** — but there is still no verb that reconciles lock ↔ artifact, so the gap can recur for any MCP. Verify the *served tool surface*, not the lock. Tracked for a follow-up (`eidolons mcp verify`).

## [2.9.1] — 2026-07-13 — the suite goes fully green

Test-harness only: **no runtime behaviour changes for consumers.** `cli/src/` is byte-unchanged from v2.9.0. The fix ships in the release tarball because `cli/tests/` is part of it, and it restores a green suite for anyone running the tests on a host without `shasum`.

### Fixed

- **DD-7 (`cli/tests/doctor_deep.bats`) fixed on hosts without `shasum` (ESL change `fix-dd7-shasum-fallback`, tier trivial).** DD-7 computed its expected `manifest_sha256` with `shasum -a 256 FILE 2>/dev/null | awk '{print $1}' || sha256sum FILE | awk '{print $1}'` — the `||` binds to the whole pipeline, whose exit status is `awk`'s (always 0, even on empty stdin), so on a host with no `shasum` the `sha256sum` fallback never ran and `manifest_sha` silently resolved to the empty string, making DD-7 red on any Linux box lacking the `shasum` perl binary. This was a test-harness portability bug only — `cli/src/lib.sh`'s `sha256_file()` already picks `shasum`/`sha256sum` correctly via `command -v`. DD-7 now reuses the file's existing correct helper (previously misleadingly named `_dd18_sha` despite being shared by DD-18 too; renamed to `_dd_sha`).

## [2.9.0] — 2026-07-12 — the statusline lands: ECM's telemetry feed, finally plugged in

### Added

- **`eidolons harness install` now wires the `statusLine` key for claude-code (ESL change `ecm-statusline-rollout`, tier lite).** `eidolons statusline render` shipped in v2.7.0 as ECM's rung-1 telemetry feed, but its own spec explicitly deferred auto-wiring — "this change wires this repo's `.claude/settings.json` by hand" — and nothing ever closed that gap: `grep -rn 'statusLine' cli/src/harness_install.sh` returned zero matches, so every consumer project's meter sat at `estimate_source: "unknown"`, `zone: "unknown"`, with every ECM decision-policy rule resolving to the fail-open `continue` floor. `harness install` now writes `{"type":"command","command":"eidolons statusline render","padding":0,"refreshInterval":2}` into `.claude/settings.json` — gated on the same ECM opt-in (`context:` block) and claude-code being wired, mirroring `_write_compact_threshold`'s don't-clobber design exactly (`_write_status_line`, `cli/src/harness_install.sh`). The command is always the installed CLI on PATH, never an absolute path. A pre-existing foreign `statusLine` is left byte-unchanged and recorded as `eidolons.lock` `context.statusline_managed: false`; ours is `true`. `harness remove` strips the key only when `statusline_managed` is `true` (same discipline as the existing `compactThreshold` strip), leaving a foreign value untouched. `schemas/eidolons.lock.schema.json` gains `context.statusline_managed`. `cli/tests/harness.bats` gains AC-SL-1..6, including a don't-clobber/idempotency pair asserted by **sha256 content hash** (not a substring grep) and an end-to-end proof that the wired command actually promotes the ECM meter to `estimate_source: "host"` — closing the loop the v2.7.0 spec opened.

### Fixed

- **The copilot ECM block now renders the handoff digest it always promised (ESL change `ecm-p2-host-adapters`, closed at last).** ECM P2's frozen `AC-CP-2` required the copilot block to carry *"the pin digest **plus** the handoff digest"*. It shipped in **v2.3.0** carrying only the pins: `cli/src/harness_install.sh` called `_ecm_handoff_digest` **zero** times (`harness_hook.sh` called it three — the capability existed and worked, it was simply never wired). Copilot has no runtime hook channel, so install time is its only chance to render this; it therefore shipped roughly **half** of its declared ECM surface for five releases. Worse, the artifact **lied**: it told the reader to *"refresh via `eidolons harness install`"* — a command that never read a handoff record, so following the instruction could not possibly produce a digest. `_ecm_handoff_digest` is lifted from `harness_hook.sh` to `lib.sh` (shared) and wired into the copilot Track C writer; a present record renders real content, an absent one degrades to an honest line, and the fallback text is now *true* (record a handoff, re-run install, and it refreshes — because install finally reads it). Fail-open (ECM P0) preserved.

  **Why it survived five releases, and the lesson:** `AC-CP-2`'s check was `grep -q 'Prior session handoff'` — **a string the implementation itself hardcoded**. The gate grepped for the placeholder that *was* the defect, so it could not fail. Green tests prove the code does what its *tests* say, never what its *spec* says; only the drift check (which had never run on this change) caught it. Three such gates were hardened in the same pass — `AC-CP-2` now asserts digest **content**; `AC-CR-2` asserts **inside** the cursor marker block rather than matching the front-matter it was accidentally satisfied by; `AC-CDX-4` drops an `if [[ -n "$output" ]]` guard that made an empty payload — its primary failure mode — a vacuous pass. Each was mutation-proven: revert the fix, and the hardened tests go red against the exact code the old ones passed. Two remaining weaknesses are **recorded rather than papered over** in the change's `spec.yaml` (`known_spec_defects`): the drift fence's own "byte-identical claude-code install" guard is unsatisfiable alongside `AC-LK-1`/`AC-LK-2`, which mandate the very lock fields it forbids (an authoring defect in the frozen spec, not implementation drift); and `AC-LK-3` overclaims schema *validation* this repo has no JSON-Schema validator to perform.

## [2.8.0] — 2026-07-12 — atomos closes its tool set: the ECM compose/verify executor is feature-complete

### Changed

- **atomos pinned to `0.2.0` — the MCP is now feature-complete (ESL change `mcp-atomos-0-2-0`, tier lite).** `compose_externalize_manifest` is the **fourth and final** tool of the closed set the atomos ADR §2 declared and §2.4 deferred to v0.2; the catalogue's `exposes_tools.list` gains it alongside `compose_handoff`, `verify_envelope`, and `verify_pins`. The new tool mirrors only the **manifest-build** half of `cli/src/context_externalize.sh` (the `MANIFEST_JSON` object, lines 116–138) at byte/SHA parity — it emits the file-floor identifier manifest and **never** reaches durable memory: the kernel's persist chain (`context_externalize.sh:154-196`), the budget-ledger append, and the meter read all stay permanently outside the fence. atomos writes one file and stops. That subset is deliberate and documented, not an omission: a caller needing ledger continuity uses the kernel verb, which remains the canonical, always-available path — atomos is an alternate surface, never the sole one. Digest `sha256:b3f67b4e…` is the multi-arch **index** (linux/amd64 + linux/arm64), resolved from the registry and cross-checked against the release's own attested `release-manifest.json`; `exposes_tools.list` was verified against `tools/list` served by that exact digest rather than assumed. Under the default `integrity.enforcement: strict` posture this pin is what `eidolons verify` checks an installed image against, so consumers on `0.1.0` were unable to reach the new tool at all. `0.1.0` is retained in `releases:` and stays reachable via `eidolons mcp use atomos@0.1.0`. `catalogue_version` is unchanged at `1.2` — this adds contents, not shape.

  The upstream release ([Rynaro/atomos#2](https://github.com/Rynaro/atomos/pull/2)) also closed two **live defects in shipped v0.1.0**, both surfaced by an independent critic under maker≠checker: (1) `scripts/regen-goldens.sh` expanded `"${FLAGS[@]}"` on a possibly-empty array under `set -u`, which aborts on **bash 3.2** — macOS's system bash, the platform the script's own header claims to support — while surviving the bash 5 used by CI, so it had never once surfaced; the acceptance criterion written to *guarantee* bash-3.2 safety grepped for `declare -A`/`readarray`/`mapfile`, none of which is the bug, and the drift-guard now **executes** on a macOS runner instead of statically linting for it. (2) roughly twenty acceptance criteria were **vacuously green**, because `go test -run <NameThatDoesNotExist>` exits 0 — one was passing against a test that did not exist. Every test-citing criterion now carries a `grep -rq 'func TestX('` existence guard.

## [2.7.0] — 2026-07-12 — the statusline: an FF battle-window HUD that closes ECM's rung-1 telemetry gap

### Added

- **`eidolons statusline render` — a Claude Code statusline that closes ECM's rung-1 telemetry gap, and renders a Final-Fantasy HUD while it does (ESL change `ecm-claude-statusline`, tier lite).** The ECM spec has promised this surface since P1 — `docs/specs/ecm/spec.md` §5 lists Claude Code at tier **T3** with "statusline JSON `context_window.used_percentage` → exact telemetry, no estimation", and `cli/src/context_status.sh` was built with a `--stdin` reader for precisely that payload (evidence C4, `evidence-host-facts.md`, CONFIRMED against the official docs). But nothing ever wrote the `statusLine` key: `harness install` wires only `UserPromptSubmit` + `SessionStart`. The consequence was silent and total — the meter sat at `estimate_source: "unknown", zone: "unknown"`, so every rule in the decision policy resolved to the fail-open `continue` floor. **The context kernel was running blind on its own flagship host.** The new subcommand pipes its stdin payload straight into `context status --stdin`, promoting the meter to `estimate_source: "host"` — exact utilization, no `bytes/4` estimation — in ~85 ms end-to-end, inside the ECM **CC3 ≤ 300 ms** prompt-path budget.

  The HUD itself is two rows: an ECM context gauge coloured by **zone** (green `<50` / amber `<75` / red `<90` / critical, the spec §3.1 ladder), the active **ESL quest** (first `in_progress` change in `.spectra/changes/`, else `proposed`, else `verified`), the dispatched Eidolon (`agent.name`) or the party size from `eidolons.lock`, gil (`cost.total_cost_usd`), EXP (`+lines/-lines`), branch + dirty count, and a `✦` TRANCE marker when `thinking.enabled` or a high `effort.level` is engaged. It is **width-responsive** via `$COLUMNS` (`tput cols` cannot see the terminal from inside a statusline — stdout is a pipe), degrading by priority rather than wrapping: EXP drops first, then party, then gil, then the branch, then the quest ellipsizes — the job header and the context gauge always survive, because they are the point.

  Hardened where a status line actually breaks: **fail-open always** (a non-zero exit or empty stdout blanks the bar in Claude Code, so empty stdin / malformed JSON / absent `jq` / no git repo all still emit two rows and exit 0); **colour is forced** (`ui/theme.sh` gates ANSI on `[[ -t 2 ]]`, but Claude Code *captures* stdout — a TTY probe would render the HUD permanently colourless), honouring `NO_COLOR`; **`LC_NUMERIC=C`** pinned, because under a comma-decimal locale `printf '%.2f'` renders a $1.24 session as **`$1,000.00`**; git/ESL/roster reads cached for 5 s keyed on `session_id` (never `$$`, which changes every invocation and defeats the cache); and **no dynamic evaluation anywhere** — payload fields and branch names are read positionally, never `eval`'d and never sourced, since a git branch may legally be named `$(rm -rf ~)`. Glyphs are restricted to East-Asian-narrow box-drawing and geometric characters; emoji and Miscellaneous-Symbols chars (⚔ ⛁ ▶) render double-width in many terminals and would break the frame alignment. Bash 3.2 safe. `cli/tests/statusline.bats` (22 tests) pins AC-SL-1..8 — including the rung-1 promotion, the zone ladder at every boundary, the ≤ 300 ms budget, and a regression on a dirty-marker bug where `grep -c .` printed `0` *and* exited 1, so the `|| printf 0` fallback fired too and concatenated into `"00"` — painting a dirty marker on a clean tree.

  **v2 (same change, maker re-entry): effects, MP, identity, DX.** Every effect is *self-decaying* — the statusline re-renders after each assistant message, so an effect fires on the render where its trigger holds and decays on the next; cross-render memory lives in a session-keyed state sidecar (plain positional lines, same never-`source` rule as the cache). The **MP gauge**: `rate_limits.five_hour.used_percentage` (parsed since v1, never rendered) becomes a draining MP bar — context is the limit gauge, the rate limit is your casting pool, shown as *remaining*. The **delta popup**: `↑n`/`↓n` beside the context % when it moved since the previous render — damage numbers off the gauge. The **zone flash**: reverse-video zone label on exactly the transition render, decayed by the very state-write that recorded it; at `critical` the label pulses by second-parity, and `"refreshInterval": 2` makes that a real idle blink (FF low-HP alarm). The **quest fanfare**: one render of `✓ <quest> COMPLETE!` when the tracked ESL quest leaves `in_progress`. Identity: `model.id` → dim FF job title in the brackets (fable→**Sage**, opus→**Summoner**, sonnet→**Bard**, haiku→**Ninja**); `agent.name` → capability-class colour (kupo = moogle pink, vivi = black-mage blue, vigil = red, forge = furnace gold…); `exceeds_200k_tokens` → reverse-red `OVERFLOW`. DX: `eidolons statusline demo` (a canned five-frame session arc that exercises the real effect machinery — delta, flash, MP drain — chained through one session id, then prints the wiring snippet) and `eidolons statusline doctor` (**read-only** diagnostics: jq/git, wiring + refreshInterval, meter freshness/`estimate_source`, one timed render vs the CC3 budget). Two hardening finds from the v2 test round: redirect order on the sidecar writes was load-bearing (`> "$f" 2>/dev/null` leaks the failure message into captured stdout when the *first* redirect fails — `2>/dev/null` must come first), and the degradation floor could still overrun at `COLUMNS=40` with OVERFLOW + delta live (OVERFLOW now sheds below level 1, and the emergency hard-trim is back in `_emit_row`). `cli/tests/statusline.bats` grows to 36 tests (AC-SL-9..15).

  Opt-in and local for now: wire it in `.claude/settings.json` under `statusLine`. Auto-wiring it from `eidolons harness install` (plus `harness remove` parity and a `doctor` report) is deliberately deferred to a follow-up **full**-tier change.

## [2.6.0] — 2026-07-11 — ship Gilgamesh, the generalist Eidolon

### Added

- **Gilgamesh — the `generalist` capability class ships at `v1.0.0` (ESL change `generalist-eidolon`, P1–P5 complete).** After landing `in_construction` (P1+P2), the member repo `Rynaro/Gilgamesh` was authored (P3, EIIS-1.0, the G→I→L→G→A methodology + ECL edge contracts, `eidolons-ecl` v2.2.0) and put through the frozen **two-arm measurement gate** (P4): Arm-1 (capability) cleared **pass³ at 93.3/93.3/100.0** vs an 80%-per-run floor on `v0.3.0` after an anchor-precision remediation, and Arm-2 (no-over-capture) held at **0 fires across 76 prompts** including a near-threshold band — both **independently attested** (`.spectra/research/gilgamesh-gate/gate-attestation.md`, maker≠checker). Flipped `in_construction → shipped` at `v1.0.0`. A bounded-authority, specialist-preferring **fallthrough** worker — dispatched **only** via a new Dispatch Protocol Step-2(a)/(b) split, and only when *no* specialist scores ≥ τ (0.6) AND a deterministic, presence-based predicate over closed lexicons resolves the prompt as actionable/bounded/acceptance-carrying; otherwise the prompt still emits `clarification_request` (Step-2(b)), same as before. `capability_class.enum` gains a 9th value (`schemas/roster-entry.schema.json`, backward-compatible — all 8 originals preserved). New `roster/index.yaml` row: `status: in_construction`, **zero positive `trigger_verbs`** (`roster/routing.yaml`), `refuse_verbs` tiling every routed specialist class plus deploy/migrate/route/spawn/underspecified, `handoffs.upstream: [orchestrator]` / `downstream: []` (worker, never router — HC8) / `lateral: [forge]`, `security.writes_repo: false`, standard tier. Added to the `full` preset and the `roster-health.yml` conformance matrix (the existing `in_construction` skip already gates clone/EIIS conformance on `status == shipped`, so a not-yet-existing `Rynaro/Gilgamesh` is a no-op there). `.claude/agents/gilgamesh.md` ships for local dogfooding — scoped sandbox/verifier tool allowlist, no generic `Bash(*)`.

  The deterministic reference extractor (S1 act_verb / S2 deliverable / S3 named_target / S4 acceptance / S5 bounded-scope, each a closed-lexicon presence rule — imperative-position + determiner-noun guard on S1, a tightened `PATH_OR_ID` that excludes bare versions/decimals/abbreviations on S3, and a LIMITER-gated generic-scope guard on S5) is implemented as executable bash 3.2 tooling: `scripts/dispatch-predicate-extractor.sh` (prompt → S1..S5 vector, no LLM call) + `scripts/dispatch-predicate-selfcheck.sh` (re-derives all seventeen frozen normative fixtures — eleven adversarial `P*` + six counter `C*` — and diffs against the frozen table; zero mismatches). `cli/tests/dispatch_predicate.bats` (17 tests) and the fixture table itself (`cli/tests/fixtures/dispatch-predicate/fixtures.tsv`) pin this exactly.

- **Cortex always-loaded region marker-bounded + re-fit, plus a new token-budget CI gate (P2, the BLOCKING precondition for Gilgamesh's roster row — HC9).** `EIDOLONS.md` gains a machine-readable `<!-- always-loaded:start/end -->` pair around exactly the Roster Index + Dispatch Protocol sections (the two CLAUDE.md already describes as "always-loaded"); Chain Templates and TRANCE Activation Gates — previously mislabeled `(always-loaded)` while never actually needed for single-Eidolon dispatch — are relocated to `methodology/cortex/chain-templates.md` and a new "Activation Gates" section in `methodology/cortex/trance-matrix.md`, with short pointers left in place. Net effect: the always-loaded region drops from ~1094 to 693 chars/4-proxy tokens before the Gilgamesh row lands, and 831 after — both comfortably under the new CI ceiling. New `scripts/token-budget-check.sh` (bash 3.2, shellcheck `-x -S error` clean) counts `ceil(chars/4)` of the marker-bounded bytes and fails above 850 (a conservative margin under the I-C4 900-token invariant); wired as a new `cortex-token-budget` job in `.github/workflows/ci.yml`, alongside `cli/tests/token_budget.bats` (13 tests: an over-budget fixture, the real file staying under budget, the relocated deep tables sitting outside the markers, and a recorded `cl100k_base` BPE-tolerance fixture within ±15% of the chars/4 proxy).

- **ECL edge contracts + composition regen for the generalist seat (P3).** `Rynaro/eidolons-ecl` **v2.2.0** adds eight directed-edge contracts for Gilgamesh (inbound `human→`/`orchestrator→gilgamesh` carrying a `mission-contract`; the five PROPOSE-upward `gilgamesh→{atlas,kupo,vigil,idg,forge}` hand-off-request edges; lateral `forge→gilgamesh`) plus two new per-eidolon schemas (`mission-contract.v1`, `handoff-request.v1`), and extends the `edge_origin` vocabulary additively with `emitted-request` — a typed request PROPOSEd upward for the orchestrator to route, which reconciles a worker's `downstream: []` with its outbound contracts (backward-compatible; the three original values are unchanged). `methodology/composition.md` is regenerated from the v2.2.0 contracts and the `composition-drift.yml` pin bumps to `v2.2.0`; `roster/aci.yaml` + `roster/ecl.yaml` gain `generalist` coverage entries so the `doctor` full-coverage gates stay green.

## [2.5.0] — 2026-07-10 — atlas-aci auto-sync + the `release-nexus` skill

### Added

- **atlas-aci auto-sync — the code-graph stays fresh on its own** (`cli/src/harness_hook.sh`). atlas-aci's `serve` reads a pre-built, epoch-namespaced index over a read-only mount and never re-indexes; until now the graph sat stale until a human remembered to run `atlas-aci index`, silently answering mid-session `callers_of`/`search_symbol` against a tree that had moved on. The harness now fires a **detached, deduplicated, incremental `atlas-aci index --since`** on SessionStart and every UserPromptSubmit, so the graph converges on the working tree within ~one turn of any edit. **On by default** for any project with atlas-aci wired; opt-out with `harness.atlas_sync.enabled: false` in `eidolons.yaml`.

  It never disrupts a turn — that was the design bar. The reindex reuses the **exact pinned digest and project slug from `.mcp.json`** (so the index epoch always matches the `serve` container reading it — a different digest would write a different-`SCHEMA_EPOCH` DB that `serve` then rejects). It runs `docker run -d --pull=never` so an absent-locally image fails fast instead of blocking the prompt path on a foreground pull, and both synchronous docker calls (the `docker ps` dedup and the spawn) are wrapped in the repo's `with_timeout` helper at a 1.5 s bound (`EIDOLONS_ATLAS_SYNC_TIMEOUT_S`), so a wedged-but-alive docker daemon can't hang a session either. Concurrent reindex-while-serving is safe: atlas-aci's `index` writes a temp file and atomically renames under a single-writer lock, and `serve` opens the DB `mode=ro`. Only the three hosts that execute the bash hook path — claude-code, codex, copilot — are affected; cursor/opencode wire differently and are untouched. Documented bound: the hook mounts its cwd (which every wired host sets to the project root); a nested workspace whose *different* root is cwd and also has atlas-aci wired would reindex that one. Planned and verified under [ESL](https://github.com/Rynaro/eidolons-esl) as change `atlas-aci-autosync` (tier `full`), maker≠checker — the checker reproduced the "never block" invariant as a wall-clock test (8.0 s → 2.0 s against the fix).

- **`release-nexus` skill** (`.claude/skills/release-nexus/`) — completes the release-skill trio (`add-eidolon` for Eidolons, `bump-mcp` for MCP servers, `release-nexus` for the nexus itself). Every claim in it was verified while cutting v2.4.0. Two would otherwise cost an afternoon: the release workflow's integrity-metadata PR **gets no CI** (workflows don't run on `GITHUB_TOKEN`-authored PRs — the run sits at `action_required`, `gh pr checks` returns empty, and `gh api …/approve` 403s as "not a fork PR"), so it must be verified by hand; and the recorded `archive_sha256` is the sha256 of the **raw uncompressed tar**, not the published `.tar.gz` asset — hashing the asset gives a false mismatch that looks exactly like a broken release.

## [2.4.0] — 2026-07-10 — atlas-aci v2.0.0 pin + the `bump-mcp` skill

### Added

- **`bump-mcp` skill** (`.claude/skills/bump-mcp/`) — the MCP counterpart to `add-eidolon`, which only ever covered Eidolons in `roster/index.yaml`. Nothing covered MCP servers in `roster/mcps.yaml`, and the consequence was measurable: the atlas-aci pin sat on `0.2.3` for **four upstream releases** while every consumer installed a stale image. The skill codifies digest capture and verification against the registry (never copied from a release note), backfilling skipped releases, the `cli/tests/mcp_images.bats` fixture coupling, the CHANGELOG and ESL steps, and the verification gates — plus the traps that cost real time: `imagetools inspect ghcr.io/x:v2.0.0` silently returns nothing because the git tag is `v`-prefixed and the image tag is not, and `blob/main` links into an upstream `.spectra/changes/<id>/` rot the moment the ESL lifecycle archives that folder.

### Changed

- **atlas-aci MCP pinned to v2.0.0 — the harden-first major lands, and three skipped releases are backfilled** (`roster/mcps.yaml`). Rolls the catalogue pin `0.2.3 → 2.0.0` (`ghcr.io/rynaro/atlas-aci@sha256:e2542ef8…`, OCI image index, 4 platforms, cosign-signed with SBOM + build-provenance attestations; commit `91e060f`, tag `v2.0.0`). **The catalogue had sat on `0.2.3` since 2026-06-02 while upstream shipped `0.3.0`, `0.3.1` and `0.4.0`** — all three are now recorded with digests resolved from ghcr, so `eidolons mcp use atlas-aci@<ver>` can reach them and `verify` has signed metadata for each.

  Upstream v2.0.0 is a *harden-first* major, not a feature drop. Its own research found that `README.md` promised "Tools can only narrow bounds, never widen them" while **three of seven tools returned unbounded responses**, and **no CI job ran the test suite** — only a tag-triggered release workflow. Both are fixed: bounds are enforced at a central `_call_tool` chokepoint (truncate-and-flag, never silent), and CI now runs pytest/ruff/mypy on every PR. Also fixed: `serve` crashed at startup under the `--read-only` `:ro` mount its own README documented (`OSError: Errno 30`); `import_jsonl` accepted `../../etc/passwd` behind a valid content hash; and the released `v0.4.0` tag shipped a `uv.lock` pinning `0.3.1`.

  New capabilities, all zero-LLM and fully local: a materialized edge table with a deterministic confidence enum (`EXTRACTED` / `INFERRED` / `AMBIGUOUS`, the last emitted *with* its `candidates[]` rather than dropped); a real `subclasses_of` (Ruby `include`/`extend`/`prepend`, `superclass`); `god_nodes:` degree centrality computed over the confident subgraph only, so ambiguity is never ranked as importance; `communities:` via zero-dependency label propagation, measured against networkx Louvain on two SHA-pinned public Rails repos under a bar frozen before it was written (`solidusio/solidus@4026945`: `LPA_Q 0.6691476` vs Louvain median `0.7449783`, clearing the `0.85 × median` bar by `+0.035916`; `spree/spree@6699cde`: `0.7165340` vs `0.7846477`, margin `+0.049583`); `rationale:` promoting `NOTE`/`WHY`/`HACK` comments and ADR refs to first-class nodes; and a byte-deterministic portable export verified green on both `ubuntu-latest` and `macos-latest`.

  **Breaking for consumers:** `callers_of`'s response shape changed, `refs.enclosing` is gone, and the on-disk DB is epoch-namespaced (`SCHEMA_EPOCH 5`) derived data with no in-place migration — **re-index once** with `atlas-aci index --repo <path>`. `serve` itself starts normally; any tool call against a stale or absent index returns a structured `INDEX_UNAVAILABLE` error naming that exact command, and writes nothing under `.atlas`. The MCP tool surface is **unchanged at seven tools** — `export`/`import` ship as CLI verbs only, deliberately: `import` is a mutating primitive and the agent is the untrusted party.

  `cli/tests/mcp_images.bats`'s `ATLAS_ACI_PINNED` fixture is bumped alongside, and a new `S8-guard` derives the expected digest from `roster/mcps.yaml`'s `versions.pins.stable` instead of trusting a constant — a stale fixture would otherwise let `S8` ("present at the stable digest ⇒ no drift") pass vacuously. Every recorded digest was verified against ghcr at bump time. Upstream retrospective and the decision record it produced, pinned to the **immutable tag** because the ESL lifecycle archives that folder to `.spectra/changes/archive/<date>-<id>/` and a `blob/main` link would 404: [`RETRO.md`](https://github.com/Rynaro/atlas-aci/blob/v2.0.0/.spectra/changes/aci-v2-harden-and-augment/RETRO.md), [`ADR-001-checks-vs-proxies.md`](https://github.com/Rynaro/atlas-aci/blob/v2.0.0/.spectra/changes/aci-v2-harden-and-augment/ADR-001-checks-vs-proxies.md).

## [2.3.1] — 2026-07-07 — MCP fixes (reconnect + tonberry SELinux/UID diagnostics) + README v2 revamp

### Changed

- **tonberry MCP pinned to v0.5.2 — the upstream SELinux/UID write-failure diagnostics land** (`roster/mcps.yaml`). Rolls the catalogue pin `0.5.0 → 0.5.2` (`ghcr.io/rynaro/tonberry@sha256:55dd2fed…`, multi-arch index, github-attested; commit `c109d45`), through the intermediate `0.5.1`. Both releases add an `internal/fsdiag` diagnostic seam that turns tonberry's diagnostically nasty read-ok / write-`EACCES` asymmetry into an actionable hint at the write choke points (`manifest.Write`, `archive.Archive`): **0.5.1** (Rynaro/tonberry#3) detects the SELinux/MAC cause — an unlabeled `user_home_t` bind mount a `container_t` process can read but never write — and tells the operator to add `:z` to the `-v` flag (or `--security-opt label=disable`); **0.5.2** (Rynaro/tonberry#4) detects the distinct DAC/UID cause — the distroless-nonroot image runs as UID 65532 against a host-owned (e.g. UID 1000, `0755`) mount — and suggests `--user "$(id -u):$(id -g)"`. These are the upstream counterpart to the nexus template's `:z` default shipped in 2.3.0: the template *fixes* the SELinux case for every consumer; the diagnostics now *explain* both causes when a write still fails. Diagnostic-only — 11 tools, verify byte-parity and `ESL_VERSION 1.1` unchanged. Both digests verified against ghcr; this repo's local wiring received the bump via `eidolons mcp upgrade tonberry`.

- **README revamped for the v2 line — research-grounded recomposition, not a polish pass.** Grounded in a 16-repo study of celebrated OSS READMEs plus peer-reviewed attention/reading research (F-pattern scanning, curiosity-gap theory, serial-position effects, processing fluency, the blemishing effect), produced with deliberate model tiering (haiku fact audit / sonnet research / opus cold-read checker / Fable composition). New: a **"See it route"** demo showing real, reproducible `eidolons run --json` kernel output; a **"When Eidolons is the wrong tool"** honest-scoping section; the ESL + **ECM** "lifecycle and the context economy" section (four sibling-contract table, 5-MCP catalogue incl. atomos); a linked MANIFESTO (previously orphaned) closing in the recency slot; and one deadpan acknowledgment of the Final Fantasy naming. Restructured: benefit-first intro (the ~90-word 11-concept sentence is gone), team-before-proof ordering, the free zero-token routing benchmark now *leads* "Does it actually work?" with the four billed measurements compressed to one summary table + `<details>`. Verified maker≠checker under ESL change `.spectra/changes/readme-v2-revamp/` (30/30 links, every number traced to committed scorecards, dynamic badges intact, dual-audience cold-read PASS).

### Fixed

- **Docker MCP servers no longer fail to reconnect after a dropped stdio pipe** (`cli/templates/mcp/{crystalium,tonberry,atomos,atlas-aci}.mcp.json.tmpl`). All four Docker-based MCP templates hardcoded a static `docker run --name <mcp>-<slug>`. When a host (e.g. Claude Code) lost the stdio connection and re-spawned the server, the original `--rm` container was still `Up`, so the reconnect's `docker run --name …` collided — `docker: Error response from daemon: Conflict. The container name "…" is already in use` — the subprocess exited immediately and the host surfaced it as an opaque MCP `-32000` (JSON-RPC server error). The static `--name` is removed from every template; per-project identity/filtering now rides the already-present `--label eidolons.project=<slug>`, and parallel-project isolation is preserved by the distinct per-project bind mounts (every `docker run` is its own container regardless of name — the name only added a singleton guard that broke reconnect). `cli/src/memory.sh` already stripped `--name` from its out-of-band recall path for this exact reason (*"avoid colliding with running serve container"*). atlas-aci's summary log line (`cli/src/mcp_atlas_aci.sh`) and its render tests (`cli/tests/mcp_atlas_aci.bats`) now assert the `--label` slug in place of the retired `--name`. Consumers already parse `.mcp.json` args by value, so existing generated files with `--name` remain readable; regenerate cleanly via `eidolons mcp sync`.

## [2.3.0] — 2026-07-07 — ECM P2/P3: host adapters + the atomos MCP

### Added

- **ECM P2 — context-management host adapters** (`cli/src/harness_install.sh`, `cli/src/harness_remove.sh`, `cli/templates/harness/opencode-eidolons.js`, `schemas/eidolons.lock.schema.json`). Extends the ECM context recipes from Claude Code to the other detected hosts, each wired **only to the injection channel it actually exposes**: **codex** full ladder (`.codex/hooks.json` `additionalContext` + `model_auto_compact_token_limit`), **opencode** system-prompt meter + `experimental.session.compacting` externalize, **copilot** start-only static `.github/copilot-instructions.md` block, **cursor** static `.mdc` documentary floor. Fail-open everywhere; the Claude-Code recipe stays byte-identical; removal parity fixes the P1 `compactThreshold` + `context:` lock-block gaps; `eidolons.lock` gains additive `context.per_host` + `codex_autocompact_managed`. Frozen criteria `629b0f10…`, 145/0 bats. See `.spectra/changes/ecm-p2-host-adapters/`.
- **atomos rostered as the 5th MCP** (`roster/mcps.yaml` + new `cli/templates/mcp/atomos.mcp.json.tmpl`). atomos v0.1.0 (`ghcr.io/rynaro/atomos@sha256:ff2449e92cae030e8cb25796c2b9e06ad4814e59ac6db8fc19beffc5606d8a73`, multi-arch INDEX, github-attested; commit `5c10193`) is the **ECM compose/verify executor MCP** — the tonberry-analog for the context lifecycle. It exposes the closed 3-tool set `mcp__atomos__{compose_handoff,verify_envelope,verify_pins}` at **byte-parity with the `eidolons context` kernel** (an alternate surface, never the sole path; T1 brief + T2 envelope byte-exact, CI drift-guarded against the kernel oracle). Rostered `wiring_mode: transport` (orchestrator/host-facing, like junction — the kernel verbs remain what Eidolons use). The template mirrors tonberry's workspace-mounting executor shape (`:/workspace:z` SELinux default, `--cap-drop ALL`, `--security-opt no-new-privileges` — matching atomos's capability-starvation fence); `eidolons mcp install atomos` wires it via the generic oci-image driver. Build spec + repo: [`Rynaro/atomos`](https://github.com/Rynaro/atomos); GO decision: `docs/specs/ecm/decisions/atomos-go-no-go.md`.
- **ECM cortex documentation + the atomos GO decision record** — a new `methodology/cortex/context-protocol.md` deep table (meter/zone ladder, the P1–P7 decision table, the operation set, pins, per-host coverage), the always-loaded ECM sibling-spec paragraph in `EIDOLONS.md` + section in `CLAUDE.md`, and `docs/specs/ecm/decisions/atomos-go-no-go.md` (FORGE's NO-GO feasibility analysis + the maintainer's §0 GO override). Companion to the published sibling spec repo [`Rynaro/eidolons-ecm`](https://github.com/Rynaro/eidolons-ecm).

### Changed

- **tonberry MCP template defaults to a `:z` SELinux relabel** (`cli/templates/mcp/tonberry.mcp.json.tmpl`). The workspace bind mount is now `__PROJECT_ROOT__:/workspace:z` so tonberry's container *writes* — the `.spectra/changes/` ESL lifecycle — succeed on SELinux-enforcing hosts, where an unlabeled bind mount of a `user_home_t` tree lets a `container_t` process *read* the tree but silently fails every *write* with `EACCES` (a diagnostically nasty asymmetry that reads as a tonberry bug). `:z` (shared relabel) is deliberate over `:Z` (private): the same tree is bind-mounted read-only by atlas-aci, so a private MCS label would lock that peer out. Inert on non-SELinux Docker daemons — safe as a default for every consumer. Reported upstream as Rynaro/tonberry#3. The crystalium template is untouched — its dedicated `$HOME/.crystalium/` data-dir mount is a different label class and is proven working.

### Fixed

- **`sha256sum`-only hosts no longer fail the ECL trace/envelope tests** (`cli/tests/trace_reader.bats`, `cli/tests/verify_envelope.bats`). The `_mkhop`/`_mkenv` helpers called bare `shasum -a 256`; on a host that ships `sha256sum` but not `shasum` (the CI/dev sandbox) that produced an empty SHA and cascaded into spurious ECL integrity-mismatch failures across both suites. Both helpers now use the portable `{ shasum -a 256 … 2>/dev/null || sha256sum …; }` fallback already used throughout `cli/src/`. Verified 22/22 with `shasum` absent.

## [2.2.0] — 2026-07-07 — ECM P1: the context economy ships

### Changed

- **crystalium pinned to v1.8.0** (`roster/mcps.yaml` `latest` + `pins.stable` + release digest). 1.8.0 ships the one-shot `ingest` CLI verb — the third verb of the out-of-session pairing (recall 1.4.0 → commit 1.7.0 → ingest 1.8.0), MCP-parity via the shared `_handle_ingest` core — unblocking the ECM session-handoff canary end-to-end (`eidolons canary --context-handoff`, AC-4 + AC-9). ESL change `ecm-context-kernel` reached `archived` (verified + drift-clean, zero mismatches) and moved to `.spectra/changes/archive/2026-07-07-ecm-context-kernel/`.

### Added

- **ECM P1 — context-lifecycle kernel** (`eidolons context status|policy|externalize|handoff`, opt-in via `eidolons.yaml`'s `context:` block). Deterministic, table-driven context economy: `context status` writes a `.eidolons/.context/meter.json` sidecar via a D1 3-rung estimation ladder (host telemetry → transcript bytes/4 heuristic → fail-open `unknown`); `context policy` evaluates the new `roster/context-policy.yaml` (promoted from `docs/specs/ecm/policy.yaml`) first-match-wins over rules P1–P7, with subagent-session remap (`handoff_fresh`/`wrap_up` → `finish_and_return`) and the budget-ceiling row evaluated orchestrator-only; `context externalize` drives the crystalium checkpoint chain with a file-floor fallback (`.eidolons/.context/externalized-<ts>.json`) whenever crystalium is absent or unreachable, and an append-only `budget-ledger.jsonl`; `context handoff` composes a session handoff brief (`.eidolons/.context/handoff-<ts>.md` + ECL `.envelope.json` sidecar, performative `INFORM`, artifact type `ecm/handoff-brief@0.1`) with a 1500-token advisory target that is logged when exceeded but never truncated, persisted via `crystalium_ingest` as the sole canonical path (no commit-fallback branch). `eidolons harness install` gains matching recipes when ECM is enabled: a `PostToolUse` meter-refresh shim (injects only on a zone transition), a `## Context policy` SessionStart block (pin reminder + handoff digest, reusing `eidolons memory preflight` verbatim), a bounded meter/policy line on `UserPromptSubmit` (≤200 tokens), and a don't-clobber `compactThreshold: 75` write into `.claude/settings.json` recorded in a new `eidolons.lock` `context:` block. New `roster/pins.yaml` default pin set; `schemas/eidolons.lock.schema.json` / `eidolons.yaml.schema.json` gain optional `context` coverage. `eidolons canary --context-handoff` (CI-wired, smoke-gated) verifies the session-handoff round trip and the D5 quarantine-vs-recall regression (a `contains_tool_origin=true` brief must still surface on default recall). See `.spectra/changes/ecm-context-kernel/spec.md`.

- **RAMZA sigil** (`art/eidolons/ramza.txt`) — the tactician takes the planner seat: 12×6 frameless tile (isometric tactics board: unit standing on the back tile, move-range shading on the destination tile), `art-lint` G1–G8 clean, rendered via `ui_load_sigil` in the `init`/`add` cards. Completes the roster tile set after the Stage-3 default-planner flip (every member again has a portrait).

## [2.1.0] — 2026-07-06 — RAMZA takes the default planner seat

### Changed

- **RAMZA takes the default planner seat (Stage 3 of the SPECTRA succession).** Promoted from `in_construction` to `shipped` at v1.0.0 (attested release) after the Stage-2 measurement closed green: AC-001 (scorer calibration), AC-002 (7/7 canary missions, 0 MUST-fail), and AC-003 — a pre-registered, budget-matched, holdout-gated planner A/B vs `spectra@4.11.0`. **24/24 cells, both arms 6/6 tasks pass², 0 MUST failures; RAMZA non-inferior (6 ≥ spectra 6 − 1) with holdout consistency intact.** Descriptive (not gated): RAMZA produced contract-conformant plans at ~51% of SPECTRA's verbosity with machine-verifiable gate audit trails; one run's maker≠checker critic caught and closed a real criteria-desync (an audit-enumeration gap) at cycle-2, independent cycle-3 PASS. Adjudication + full matrix: `.spectra/research/ramza-stage2/AC-003-ADJUDICATION.md`.
  - **Seat flip (routing is DATA):** `roster/routing.yaml` now carries a `ramza` planner block with `default_for_class: planner` + `fallback: spectra`; the four planner chains (plan-before-build, ship-fast, decide-then-implement, scout-then-spec) and the no-spec confidence signal reseat to RAMZA. `EIDOLONS.md` cortex, the `pipeline`/`plan-and-build`/`full`/`errands` presets, and the README reseat to RAMZA-default.
  - **SPECTRA retained as the conservative opt-in fallback** (`eidolons add spectra`) — still shipped, still reachable by named dispatch (the +0.5 name bonus). Mirrors the Vivi/APIVR-Δ coder precedent.

- **Composition + manifesto reseat to the current default pipeline (`ATLAS → RAMZA → Vivi → IDG`).** Added nine RAMZA planner-seat ECL contracts to `Rynaro/eidolons-ecl` (`atlas→ramza`, `ramza→vivi`, `ramza→apivr`, `ramza→forge`, `ramza→kupo`, `forge→ramza`, `human→ramza`, `kupo→ramza`, `vigil→ramza`; all validate against `schemas/handoff-contract.v1.json`) and reseated the `composition.md.j2` template — cut as **ECL v2.1.1**. Bumped the nexus `composition-drift.yml` pin `v2.0.1 → v2.1.1` and regenerated `methodology/composition.md`; the same pin bump also lands the Vivi coder edges deferred since ECL v2.0.2. `MANIFESTO.md` team table + pipeline prose reseated (RAMZA/Vivi default, SPECTRA/APIVR-Δ fallback; Kupo + CRYSTALIUM added).

### Added

- **RAMZA intaken as `in_construction`** (Stage 1 of the SPECTRA succession, Vivi-pattern). Planner-class successor whose differentiator is mechanized gates: `bin/` tools for right-sizing tiers, phase state-machine transitions, rubric arithmetic with calibration logging, EARS criteria linting, SHA-256 criteria freeze/amend chains, plan-vs-diff drift detection, and mechanical maker≠checker on plan critique (Rynaro/Ramza v0.1.0 scaffold). SPECTRA remains the shipped planner and conservative fallback; presets/routing/cortex are untouched until the Stage 2 measurement gates the seat flip. Campaign record: `.spectra/plans/spectra-v2/` (research dossiers, CURATION verdicts, GAP-MAP, succession brief, repo plan).

## [2.0.0] — 2026-07-04 — v2.0: push the difficulty into the system so cheaper models win — measured, not asserted

> The v2.0 campaign's product major. Every cut criterion green (REPO-PLAN.md §Cut
> criteria): Waves 0–3 merged across the ecosystem (ECL 2.1 Published, ESL 1.1,
> EIIS 1.5, all 8 members with typed ISE trust grades + mechanical maker≠checker);
> `doctor --deep` green on all five hosts' effective-tier reports; **H-WIN measured**
> (haiku+system 12/12 pass³ 1.00 vs sonnet+bare 12/12 pass³ 1.00 — non-inferiority
> at ~⅓ price at ceiling; the number is shipped, not the superiority claim);
> **memory round-trip canary green live** (commit → recall → forget on crystalium
> 1.7.0 by GHCR digest); MIGRATION.md for both contract bumps. The consumer
> contract is unchanged — existing `eidolons.yaml` projects drive v2.0 without
> modification; the major marks the measured-system milestone, not a breaking API.

### Added
- crystalium v1.7.0 published in the roster with release integrity metadata (one-shot `commit` CLI verb — the write half of the out-of-session pairing, unblocking the round-trip memory canary; install.sh version stamp single-sourced; `consolidate` deferred to 1.8). MCP catalogue bumped in the same PR (latest/stable → 1.7.0, GHCR digest recorded) to keep index⇄catalogue skew-parity atomic.
- **`MIGRATION.md`** — operational guide for the two v2.0 contract bumps (ECL 2.0 → 2.1, EIIS 1.4 → 1.5): who has to act (consumer projects: nobody — both bumps are opt-in and version-scoped; shipped members: already migrated in Wave 3), emitter/installer migration steps, and the compatibility matrix. Closes a v2.0 ship-gate item.
- **v2.0 ship-gate evidence: `doctor --deep` green on all five hosts.** A minimal-preset project wired for claude-code + codex + copilot + cursor + opencode passes `doctor --deep` with exit 0: D12 effective tiers claude-code T3, codex T3, copilot T2, cursor T2, opencode T1 (all inject-only, lock⇄files consistent), D14 routing shape green. Recorded in the OPERATOR-HANDOFF addendum.
- **`eidolons canary --memory` is a true round trip (commit → recall → forget), not just a liveness check** — behind a `commit --help` commit-capability probe: crystalium >= 1.7 commits a uniquely-tokened canary record, recalls it back by that token, and best-effort forgets it (cleanup failures WARN to stderr only, never change the verdict); crystalium < 1.7 falls back to the original recall-only liveness check and says so explicitly. Closes the last open v2.0 ship-gate item once crystalium 1.7 is installed.
- **H-WIN measured (n=12, k=3): haiku+system 12/12 (pass³ 1.00) vs sonnet+bare 12/12 (pass³ 1.00) — exact tie at ceiling.** Non-inferiority of the light tier inside the system at roughly ⅓ the per-token price is demonstrated; superiority is not claimable on this cohort (ceiling effect). Scorecards + matrix summaries committed under `evals/results/2026-07-03-*` (kupo-keep suite on `alpine:3.20`; the 2 jq-verifier tasks re-run on a `+jq` image as a separately-labelled top-up). Four instrument artifacts were caught adversarially before any number was accepted — fake-green `--via` re-parsing (fixed in #425), missing `--permission-mode acceptEdits`, relative fix-hook paths (fixed in #425), argv-poisoned prompts (below).
- **Compliance A/B rerun scorecard committed** (`evals/results/2026-07-03-compliance-ups-k2.scorecard.json`; claude-headless-ups driver, sonnet, k=2, 56 sessions): ARM A 41.7% correct-target vs ARM B 0.0% — the harness effect is unambiguous (bare sonnet never delegated), but the 80% gate FAILs → the FORGE dossier:106 reversal recommendation (advisory → block default) stands for v2.1. The scorecard's `ups_fired=false` is an instrument artifact (next bullet), not a mechanism failure: a $0 dead-URL probe in the byte-identical fixture proved UserPromptSubmit fired and injected the route.

### Changed
- **README overhauled to publish the measured v2.0 numbers** — the "instrumented, not yet measured" framing is retired: H-WIN (haiku+system 12/12 pass³ 1.00 vs sonnet+bare 12/12 pass³ 1.00 — tie at ceiling, non-inferiority at ~⅓ price) and the UPS-certified compliance A/B (41.7% vs 0.0%, floor caveats, 80%-gate FAIL feeding the v2.1 advisory→block decision) now headline "Does it actually work?", with the June SessionStart-floor table retired to its research digest.

### Fixed
- **Three eval-instrument bugs caught by adversarial pre-measurement probing** (#425, landed post-1.49.0): sandbox `--via` single-argument re-parsing (a broken repo could score fake-green: `sh -c sh .swe-test.sh` ran bare `sh` → exit 0), headless `claude -p` calls lacking `--permission-mode acceptEdits` (the model ran but could not edit), and relative `--fix-hook` paths resolving against the ephemeral per-attempt workdir (exit 127).
- **Reference eval hooks send the prompt via stdin, never positional argv** (`evals/hooks/keep-{bare,system}.sh`): a prompt whose first character is `-` (e.g. a cached Kupo SPEC.md starting with `---` YAML frontmatter) was parsed by `claude -p` as an option and rejected — observed live as the system arm scoring 0/12 while echoing its own prompt.
- **`eval compliance` keeps and scores a timed-out session's partial stream** instead of discarding it: events the host already emitted (the `ups_fired` certification event, early Task dispatches) are facts about the session. The discard made the all-sessions `ups_fired` verdict a guaranteed false negative whenever any ARM-A session timed out, and scored killed-after-dispatch sessions as non-delegating (under-measuring compliance). Caught live 2026-07-03; regression-tested via a custom driver that dispatches then exits 124.

## [1.49.0] — 2026-07-03 — feat: v2.0 Wave 5 — eval matrix (H-WIN instrument), scorecard store, baseline diff, per-host tier canary

### Added
- **Compliance driver `claude-headless-ups` — the SessionStart-only floor is now closable.** Investigation (verified at **$0** via a dead-endpoint probe: `ANTHROPIC_BASE_URL` → connection-refused after both hooks fired, zero tokens) established that current `claude -p` (v2.1.200) DOES fire `UserPromptSubmit` — the June measurement's floor was a 2.1.175 artifact. The new driver adds `--include-hook-events`, a version-floor gate (default 2.1.200, env-overridable), and per-run certification: the scorecard gains additive `driver_mode` + `ups_fired` (true = every ARM-A session fired UPS). ARM semantics unchanged; runbook §4b documents the rerun guidance. The A/B rerun with the primary mechanism ON is now one operator command away.
- crystalium v1.6.0 published in the roster with release integrity metadata (memory diagnosability + guards; MCP catalogue simultaneously bumped to crystalium 1.6.0 / junction 0.4.0 / tonberry 0.5.0).
- **Eval matrix runner — the H-WIN instrument.** `eidolons eval swe --matrix <arms.json>` runs the whole suite once per arm ({label, fix_hook, env, control} — schema `schemas/eval-arms.schema.json`), each arm re-invoking the untouched single-arm path as a child process (the sandbox `--cascade` wrap pattern); emits one scorecard per arm plus a pairwise matrix summary vs the first control arm (rate deltas, newly-resolved/regressed task flips). `--smoke` composes (gold_fix plumbing validation, free — what CI runs); `--no-store` opts out of persistence. Works against both `swe-suite` and `kupo-keep-suite` via `--suite-file`. The runner exports `EIDOLONS_EVAL_TASK_BRIEF` so hooks receive task context.
- **Committed scorecard store** — `evals/results/` + `schemas/eval-scorecard.schema.json`; the matrix writes `<date>-<suite>-<label>.scorecard.json` + `<date>-<suite>-matrix.json`. Smoke scorecards are plumbing-validation only, never capability claims (`harness.smoke` records it in data).
- **`eidolons eval baseline <suite> [--label] [--against]`** — mechanical scorecard diff (jq-only): resolved-rate and pass^k deltas plus per-task flips; exit 5 on regression, 0 clean. The regression-tracking primitive the v2.0 audit flagged missing ("results are ephemeral; no baselines").
- **`eidolons canary --host <h> | --all-hosts`** — per-host effective-tier canary: mirrors doctor D12's probes but verdicts PASS/FAIL/SKIP per host against the lockfile's `harness.hosts_wired`/`strict` expectations. (Found+fixed en route: the probe's reason side-channel was swallowed by `$(...)` subshell scoping.)
- **`.github/workflows/live-eval.yml`** — weekly cron runs the matrix in `--smoke` (free plumbing canary); live billed runs require BOTH `vars.EIDOLONS_LIVE_EVAL_ENABLED == 'true'` AND `ANTHROPIC_API_KEY`, else the job states why and degrades to smoke. Results upload as artifacts, never auto-commit.
- **H-WIN reference arms** — `evals/arms/h-win.json` pins the campaign's honest comparison: (light-tier + system discipline) vs (standard-tier + bare prompt), via `evals/hooks/keep-system.sh` (Kupo keep-or-kick/patch-verify discipline + the tier-execution light row) and `evals/hooks/keep-bare.sh` (task brief only). Hook prompts are versioned artifacts — changing them invalidates baselines.

### Added (roster — Wave-3 member releases)
- spectra v4.11.0 published in the roster with release integrity metadata.
- apivr v3.8.0 published in the roster with release integrity metadata.
- vivi v1.3.0 published in the roster with release integrity metadata.
- forge v1.10.0 published in the roster with release integrity metadata.
- idg v1.10.0 published in the roster with release integrity metadata.
- atlas v1.13.0 published in the roster with release integrity metadata.
- vigil v1.8.0 published in the roster with release integrity metadata.
- kupo v1.3.0 published in the roster with release integrity metadata.

## [1.48.0] — 2026-07-03 — feat: v2.0 Wave 2 — routing 1.1 weak-host data, sandbox tier cascade + anti-tamper ratchet, tier-execution dial

### Added
- **Routing data 1.1 — weak-host behavior becomes declared data, not prose.** `roster/routing.yaml` bumps to `routing_version: "1.1"` with optional per-Eidolon keys the kernel surfaces verbatim on every artifact (I-C2 — data, no eval): `degraded_mode` (`vivi: fanout`, `forge: sample-select` — sampling+selection replaces single-trace self-correction on weak hosts), declared `fallback` (`vivi → apivr`: the S1.7 host-tier fallthrough now routes to the *declared* conservative peer instead of the generic next-ranked coder, with `fallthrough_reason` on the artifact), and `kupo.escalation` (`{on_fail: reroute, reroute_to: vivi, max_escalations: 1}` — the kernel surfaces it; execution belongs to the orchestrator/sandbox). New top-level `trance:` block (`lead_tier: deep`, `workers_tier: light`) — the EIDOLONS.md §TRANCE "model-tier upgrade" prose becomes computed artifact fields (`model_tier_lead`/`model_tier_workers`, emitted only at trance tier). Chain artifacts gain `degraded_mode_per_step`. Schema extended additively; 1.0 files stay valid. Doctor gains **D14 — routing shape** (`--deep`, fatal): enum/reference integrity for the new keys (dangling `fallback`/`reroute_to` is a hard fail).
- **`eidolons sandbox loop --cascade <t1,t2[,t3]>` — post-generation tier cascade.** Runs the whole loop (attempts, pass^k, fanout — untouched) at the cheapest tier with `EIDOLONS_SANDBOX_MODEL_TIER` exported to the fix/judge hooks; on verifier exhaustion, resets the tree and re-runs at the next tier. Escalation is decided by the external verifier, never by the worker's self-assessment (every pre-generation difficulty router is ML-shaped; run-cheap→verify→escalate is the deterministic-capable class). Ledger gains always-present `cascade_tier_used`. The sandbox stays model-agnostic — the fix-hook maps tier→model.
- **Test-file anti-tamper ratchet (default-on) in `sandbox loop`.** Snapshots `*test*`/`*spec*` files (path+sha256, 5000-file cap) before attempt 1; after every fix-hook, a missing/changed test file rejects that attempt/candidate as `test-tamper` (iterate mode: structured feedback and another try; fanout: candidate rejected) — adding NEW test files stays legitimate. Ledger gains `tamper_rejections`; `--allow-test-edits` opts out with a logged warning. Rationale: strong policies exploit weak verifiers by editing tests — the frozen checks must be the ones that ran.
- **Cortex: the tier-execution dial** — new deep table `methodology/cortex/tier-execution.md` (mirrored by `eidolons sync`): how execution shape scales with worker tier (light = fixed pipeline, one bounded step per call, whole-file/search-replace edits, per-step validation; standard = bounded loop + fanout; deep = thin two-tool loop) with cross-tier constants that never dial down (external verification, maker≠checker, read-only tests, frozen acceptance criteria). Structure adds 12-22 SWE-bench-class points below the frontier and ≈0 at it — the dial prevents both under- and over-scaffolding. New invariant **I-C11** (single writer per chain step) in EIDOLONS.md; injected-section token budget unchanged (582 words).
- **Memory preflight now surfaces procedural skills.** The SessionStart recall includes the `procedural` layer; skill records render as `[skill/<tier>]` lines and the injected digest carries a one-line hint to prefer invoking verified skills over re-deriving procedures — a weak orchestrator starts from the skill library, not from scratch.

### Fixed
- **`ui_confirm` hung forever on open-but-silent non-TTY stdin.** The confirm helper did a raw `read` with no TTY awareness, so `eidolons sync`'s pre-install preview prompt (and every other `ui_confirm` call site — init, upgrade, upgrade self) blocked indefinitely under CI runners/hook contexts whose stdin is open but never delivers data — observed live hanging a full test-suite run for 16+ minutes inside `mcp_sync.bats` NG3. On non-TTY stdin the read is now bounded (5 s, bash-3.2 integer `read -t`): piped replies (`printf 'n\n' | …`) keep working exactly as before, EOF and timeout resolve to the prompt's default with a stderr note, and `--yes`/`--non-interactive` still bypass the prompt entirely. Regression-locked in `ui.bats` (5 cases incl. a silent-open-pipe no-hang test).
- `eidolons sync` now mirrors the new `tier-execution.md` cortex deep table (the mirror loop's file list was hardcoded and would have silently skipped it).

## [1.47.0] — 2026-07-02 — feat: v2.0 Wave 0 — model-tier injection, memory diagnosability, harness-status truthfulness

### Added
- **Routing artifacts now carry their model tiers into the host prompt.** The kernel has always computed a vendor-neutral tier per step (`model_tier` / `model_tier_per_step`, from `roster/routing.yaml`'s `suggested_tier` ladder `light<standard<deep`) — but no host ever saw it: `harness_hook.sh` injected route/tier/chain and dropped the model tiers on the floor. The UserPromptSubmit context now appends `model tier: <t>` (single dispatch) or `model tiers: atlas=standard → spectra=deep → …` (chains) plus a fixed one-line instruction to honor per-step tiers via the host's model selection mechanism. Derived from the already-parsed artifact (no kernel re-run); fail-open (absent/mismatched/non-string tiers ⇒ no line, JSON contract intact). First mechanical step of the v2.0 "weaker-model tiering" workstream (`.spectra/plans/eidolons-v2/`).
- **`eidolons memory preflight --explain`** — diagnostic mode for the crystalium recall pre-flight: gate status (`.mcp.json` + lock), TTL-cache hit/miss/age (read-only — an explain run never masks the next real preflight), the resolved docker invocation, recall exit code, record count, `total_tokens`, `slot_breakdown`, scope/layers — and an explicit `0 records returned — store may be empty, mis-scoped, or filtered (status/scope)…` line. Motivated by a real incident: a store holding 9 crystals answered every recall with 0 records (deprecated-status filtering + scope-key fragmentation + null embeddings) and nothing surfaced it.
- **doctor `--deep` gate D13 — memory recallability.** When crystalium is gated in, runs the container's `crystalium doctor` plus a `recall --k 3` probe (hard 10 s timeout each) and reports: PASS with record count, or `WARN crystalium store returns 0 records — memory is effectively write-only (check scope keys, crystal status, embeddings)`. Never fails the run; skips cleanly when crystalium is absent. Shared gate/transform plumbing extracted to `cli/src/lib_memory_probe.sh` (sourced by `memory.sh`, `doctor.sh`, `canary.sh`).
- **`eidolons canary --memory`** — memory liveness canary: recall-only probe of the live project store with PASS / INCONCLUSIVE (reachable, 0 records) / FAIL (unreachable) / SKIP (not gated in) semantics. Deliberately does **not** wrap crystalium's own `canary` subcommand — that one A/B-evals a fresh ephemeral store per invocation and would silently answer a different question; the output states exactly what is and isn't checked. A true write→recall round-trip needs a commit-capable CLI path (crystalium 1.6 item, tracked in the v2.0 plan).

### Fixed
- **Chain artifacts' `model_tier_per_step` was always `[null, …]`.** `run.sh`'s chain branch read `.model_tier` off the raw routing-YAML entries, which only carry `suggested_tier` — the field it wanted exists only on the derived scoring structures used by the single-dispatch branches. Now derives `suggested_tier // model_tier // "standard"` per step, mirroring the single-dispatch path. Regression-locked in `run.bats`.
- **`harness status` reported `settings.json patched: false` / `codex hooks patched: false` forever.** It read `.harness.settings_json_patched` / `.harness.codex_hooks_json_patched` from `eidolons.lock` — keys `harness_install.sh` has never written. Replaced with read-only reality probes of `.claude/settings.json` / `.codex/hooks.json`: true iff the file exists and wires an eidolons hook (exact match on the host-scoped recorded shim path when available, conservative `eidolons` grep fallback otherwise; any probe failure degrades to `false`). Same report labels, now truthful.

### Documentation
- v2.0 campaign artifacts under `.spectra/plans/eidolons-v2/` — consolidated gap map, four ecosystem audits, three research briefs, architecture brief (v1.0), and the dependency-ordered repo-by-repo plan. Committed deliberately: the June Go-migration plan lived only in a working tree and is lost.

## [1.46.1] — 2026-06-29 — fix: Junction teardown no longer deletes harness hook shims

### Added
- crystalium v1.5.1 published in the roster with release integrity metadata.

### Fixed
- **Junction teardown orphaned the harness hook shims → `UserPromptSubmit hook error: /bin/sh: .eidolons/harness/hooks/claude-code-UserPromptSubmit.sh: not found` on every prompt.** The host-hook shims written by `eidolons harness install` live under `.eidolons/harness/hooks/`, the *same* parent dir as the Junction marker (`.eidolons/harness/manifest.json`) and the memory preflight cache (`.eidolons/harness/cache/`). Three teardown paths — `eidolons mcp uninstall junction` (`lib_mcp.sh`), `eidolons sync` when Junction is absent (`sync.sh`), and the legacy `eidolons harness uninstall` (`harness.sh`) — did a blanket `rm -rf .eidolons/harness`, deleting the shims while leaving the `.claude/settings.json` hook entries pointing at them. Each now removes **only** the marker via a new collision-safe `remove_junction_marker` helper (`lib.sh`) that `rmdir`s the parent only when it is left empty, so hook shims and the memory cache survive. Marker *detection* is likewise scoped to `manifest.json` rather than the shared dir. Regression coverage: `cli/tests/junction_marker.bats` (RJM-1..4) plus two `mcp_uninstall.bats` cases. Bash 3.2 safe; recover an already-broken project with `eidolons sync` or `eidolons harness install --force` (re-renders the shims).

## [1.46.0] — 2026-06-26 — chore: roll-up (ESL forcing follow-ups)

> The mechanical ESL forcing-function itself shipped in **v1.45.0**; this release rolls up its follow-ups into a clean current tag for `eidolons upgrade self`.

### Fixed
- `PR-5` dirty-guard test checked the wrong tree: it set `NEXUS` before sourcing `cli/src/lib.sh` (which re-derives `NEXUS` from `EIDOLONS_NEXUS`), so the guard inspected the checkout under test instead of the intended fixture — passing on CI by coincidence but failing from a clean clone or a git worktree. Set `NEXUS` after sourcing, matching `PR-4`. No production change (`_nexus_is_dirty` was correct). `make test` is now green from a worktree/clone too.

### Documentation
- README "Spec-Driven lifecycle — ESL" section now describes the v1.45.0 mechanical forcing: once tonberry is installed the harness injects an ESL reminder at session start and on every non-trivial routed prompt (SHOULD→MUST by recorded enforcement), install auto-assesses project size (`EIDOLONS_SKIP_AUTO_ASSESS=1` to skip), trivial work stays exempt, and the hard edit-time gate is deferred.

## [1.45.0] — 2026-06-25 — feat: mechanical ESL forcing-function (front-of-lifecycle)

### Added
- **ESL forcing is now mechanical, not advisory.** Installing the **tonberry** MCP exposed the ESL tools but nothing made the orchestrator use them — the forcing lived only as load-on-demand cortex prose, so a non-trivial change edited directly never reached `tonberry verify` and `--mode block` could never bite. The gap was at the *front* of the lifecycle (entering it). Four opt-in, fail-open arms close it:
- **M1** — the SessionStart hook (`cli/src/harness_hook.sh`) injects a compact `## ESL — spec lifecycle in effect` block after the memory preflight when tonberry is present in **both** `.mcp.json` and `eidolons.mcp.lock`; wording scales **SHOULD→MUST** by the recorded `enforcement`, and a RESUME line names any in-flight change.
- **M2** — the UserPromptSubmit hook appends an ESL clause to the routing directive on non-trivial routes; trivial/`clarify` routes stay silent (inherited escape).
- **M4** — `eidolons mcp install tonberry` auto-fires `mcp assess` (auto-by-size advisory→block escalation; seed thresholds 10 / 50k / 0.4; `EIDOLONS_SKIP_AUTO_ASSESS=1` opt-out), with the idempotency carry-forward regression-locked.
- **M5** — verified the main loop reaches `mcp__tonberry__*` tools by default (no grant fanout needed).
- Opt-in preserved (tonberry absent ⇒ byte-identical output), bash 3.2, no `.mcp.json` mtime churn. The PreToolUse hard gate (M3) is deferred behind a `G-NO-HARDGATE-YET` static check.

## [1.44.0] — 2026-06-25 — feat: ESL (Eidolons Spec Lifecycle) subsystem + per-Eidolon adoption

### Added
- **ESL (Eidolons Spec Lifecycle) — an opt-in, spec-driven lifecycle over the existing Eidolons.** A thin coordination grammar (contract: [`Rynaro/eidolons-esl`](https://github.com/Rynaro/eidolons-esl)) implemented by the official **tonberry** MCP, wired into the catalogue (`roster/mcps.yaml` + `cli/templates/mcp/tonberry.mcp.json.tmpl`). Non-trivial changes run `propose → [deliberate] → implement → verify → drift → archive` with a mechanical right-sizing gate (`trivial→Kupo / lite / full`), enforced `maker ≠ checker`, and a drift-check — designed against the documented spec-driven failure modes (over-specification, instruction bloat, spec-as-waterfall). Opt-in; absent the MCP the Eidolons route and build unchanged.
- `eidolons mcp assess <name>` — records a project's ESL enforcement mode (`advisory`|`block`) into `eidolons.mcp.lock` from the MCP's `assess` op (the escalation RECORD hop); `eidolons mcp install`/`refresh` now carry forward a recorded `enforcement` (idempotency fix).
- Cortex: `methodology/cortex/esl-protocol.md` — lifecycle orchestration (per-Eidolon role bindings SPECTRA→FORGE→Vivi→Kupo/VIGIL→IDG) + the escalation RECORD→HONOR protocol; plus the ESL awareness block in `CLAUDE.md` and `EIDOLONS.md`.
- Per-Eidolon ESL adoption — each lifecycle-owning Eidolon now ships an `esl-hop` skill declaring its lifecycle hop:
- spectra v4.10.0 published in the roster with release integrity metadata.
- vivi v1.2.0 published in the roster with release integrity metadata.
- kupo v1.2.0 published in the roster with release integrity metadata.
- vigil v1.7.0 published in the roster with release integrity metadata.
- idg v1.9.0 published in the roster with release integrity metadata.
- README: a "Spec-Driven lifecycle — ESL" capability section.

## [1.43.0] — 2026-06-17 — fix: re-scope Kupo to orchestrator-direct routing

### Changed
- Re-scope Kupo from Eidolon-delegation-target to orchestrator-direct executor (subagents cannot spawn subagents); add `localized_micro_task` routing signal (+0.15 boost) so `fix`-family localized micro-tasks deterministically prefer Kupo over the coder (0.8→0.95); add five new Kupo trigger verbs (`pin the version`, `single-line edit`, `update snapshot`, `search-replace`, `fix the path`); correct the cortex delegation narrative in `EIDOLONS.md` and `methodology/cortex/handoff-graph.md` (reconciles the `vivi↔kupo` inconsistency and drops the stale "deferred" sentence).

## [1.42.2] — 2026-06-16 — fix: de-churn `.mcp.json` on no-op OCI install

### Fixed
- `fix(mcp)`: **`eidolons mcp install`/`sync`/`upgrade` no longer churn `.mcp.json` on a no-op.** The OCI-image driver (`mcp_driver_oci_image_install`) re-rendered and re-wrote `.mcp.json` on every run with no idempotency guard. Because `jq` is deterministic the *bytes* were identical on a no-op (so the existing byte-equality test passed), but the `mv`-based write advanced the file's **mtime** every time — and a host harness (e.g. Claude Code) that watches `.mcp.json` for changes treats that as a changed server and re-prompts for approval, the "my MCP got disabled after sync" symptom. The driver now compares the digest already baked into the `.mcp.json` server entry against the freshly-resolved catalogue digest and, when they match (and `--force` is not set), **skips the render+merge entirely** — `.mcp.json` is left byte- and mtime-identical. A genuine digest bump, `--force`, a missing `.mcp.json`, or an unresolved digest all still re-render as before. Note: this de-churns no-ops only; a *legitimate* digest bump still rewrites `.mcp.json` and the harness will re-prompt — that approval state lives in the host's own per-project trust file, which the CLI does not write. `eidolons sync` itself never touched `.mcp.json`; the realistic churn vector was always the install/refresh path (`mcp install`/`sync`/`upgrade` run `nexus_refresh` first, so a roster digest bump is auto-picked-up).
- `fix(mcp)`: defense-in-depth — `_mcp_merge_into_json_file` now carries a canonical `jq -cS` no-op guard (matching the established `harness_install.sh` pattern): a merge whose canonical form is unchanged skips the `mv` entirely, so `.mcp.json` (and `.cursor/mcp.json`) keep their inode and mtime even when the higher-level digest guard is bypassed (e.g. a concurrent re-render). `--force` still re-writes.

## [1.42.1] — 2026-06-15 — fix: nexus version pointers + README refresh

### Fixed
- **Nexus version pointers no longer drift.** `roster/index.yaml`'s `nexus.{version,versions.latest,versions.pins.stable}` had been frozen at `1.0.0` since the first release — `release-nexus.yml` only wrote the per-version `releases[<v>]` integrity map, never the current-version pointers. Because `roster-health.yml`'s nightly nexus-integrity gate reads `.nexus.versions.latest`, clones that tag, and verifies it, the gate had been re-checking the ancient v1.0.0 while every release since (through v1.42.0) went unverified. Backfilled the pointers and made `release-nexus.yml` advance them to the released `$VERSION` at release time (this release stamps them to `1.42.1`). No CLI behavior changes — `upgrade self` resolves the latest from git tags (`nexus_latest_tag`), not these pointers.

### Changed
- `docs`: **README overhaul** — reorganized top-down by reader priority (~24% shorter), added a measured "Does it actually work?" section (routing A/B: pass² consistency 58.3% vs 16.7%, 3.5×; Vivi fanout pass² 1.00 vs 0.67 single-pass; Kupo 36/36, pass³ 1.00), dropped the "Recently shipped" block (CHANGELOG owns it), and replaced every hardcoded version with dynamic `github/v/release` badges that self-update. Also committed the previously-untracked `DOSSIER-HARNESS-2026-06.md` referenced across the docs.

## [1.42.0] — 2026-06-15 — feat: sync self-heals the SessionStart matcher

### Added
- `feat(harness)`: **seamless self-heal of the `SessionStart` matcher.** `eidolons sync` now corrects a stale `startup`-only Claude Code `SessionStart` matcher in `.claude/settings.json` to the canonical `startup|resume|clear|compact` **in place**, during the harness-shim refresh, on by default. This closes the v1.41.2 migration gap: existing installs no longer need a manual `--force` re-install — they self-heal on the next `eidolons sync`. The heal touches **only** the Eidolons-owned entry (matched by command path), leaves foreign `SessionStart` entries and sibling events (`UserPromptSubmit`/`PreToolUse`/`Stop`) byte-identical, compares `jq -cS` canonical before/after so an already-healed file is a no-op, and is fail-soft (any jq/IO error → warn + continue; a heal error never aborts `sync`).
- `feat(harness)`: `--no-heal` opt-out on both `eidolons sync` and `eidolons harness install` (the heal runs during the internal `--refresh-shims-only` pass). Default behaviour is to heal; `--no-heal` skips the matcher correction while still refreshing the shim bodies.

### Fixed
- `fix(harness)`: the `.claude/settings.json` `SessionStart` **merge is now an upsert, not append-if-absent.** Previously, when a settings file already contained the Eidolons-owned `SessionStart` entry with a stale `"matcher": "startup"`, the merge left it unchanged — so `eidolons harness install --force` did **not** heal its own stale entry (the latent bug behind the v1.41.2 manual-edit advice). The merge now corrects the matcher of the present Eidolons entry in place (or appends when absent). `harness install --force` therefore heals too. This **supersedes** the v1.41.2 migration note: the path is now simply `eidolons upgrade self` then `eidolons sync` — no `--force` dance.
- `chore(harness)`: the canonical `SessionStart` matcher is now defined once (`_SS_MATCHER` in `cli/src/harness_install.sh`) and threaded as a jq `--arg` through all four emit paths (fresh-file + merge, base + strict), replacing four hardcoded `startup|resume|clear|compact` literals. A future source-list change touches one line.

### Migration
- Existing installs **self-heal on the next `eidolons sync`** (no `--force` needed). For a hard backstop, install the strict tier — `eidolons harness install --strict` adds a `PreToolUse` delegate-or-deny tier that mechanically **blocks** direct main-loop edits (claude-code: delegate-or-deny + protected-globs; codex: protected-globs only; opencode: advisory plugin; cursor: refused) — recommended where you want delegation enforced rather than merely injected.

## [1.41.2] — 2026-06-15 — fix: routing cortex re-injects after compaction

### Fixed
- `fix(harness)`: the always-loaded routing cortex (Roster Index + Dispatch Protocol) now re-injects after Claude Code auto-compaction, `--resume`, and `/clear` — previously it was dropped for the rest of a long session. The `SessionStart` hook written into `.claude/settings.json` by `eidolons harness install` was registered with `"matcher": "startup"` only, so it fired once at session boot and never again. Claude Code fires `SessionStart` with `source` ∈ {`startup`, `resume`, `clear`, `compact`}; on auto-compaction (long sessions, ~200k+ tokens) the original cortex `additionalContext` is summarized away **and** the startup-only hook does not re-fire — leaving the host with no dispatch protocol in context, which silently reverts routing to direct main-loop work (the "Eidolons get ignored after a long session" symptom). All four `SessionStart` matchers emitted by `cli/src/harness_install.sh` (fresh-file + merge paths, base + strict) now use `"startup|resume|clear|compact"`.
- `fix(harness)`: the per-prompt `UserPromptSubmit` route injection (`cli/src/harness_hook.sh`) no longer points at the (compaction-deleted) dispatch protocol. It now carries a self-contained imperative — *"Delegate to … via the Task tool now. Do NOT implement, edit, or debug directly in the main loop — dispatch to the named Eidolon subagent(s)."* — so per-prompt routing survives even in the window before the next `SessionStart` re-fires.
- **Migration:** existing installs do **not** self-heal via `eidolons sync` (it re-renders shim scripts but never re-touches the `settings.json` matcher). Run `eidolons harness install --force` (or `eidolons upgrade self` then re-install) to pick up the new matcher.

## [1.41.1] — 2026-06-14 — fix: `.roster_ref` sidecar no longer trips `upgrade self`

### Fixed
- `fix(nexus)`: add `.roster_ref` to the repo's committed `.gitignore`. The runtime sidecar-heal (`nexus_ensure_roster_ref` → `nexus_ensure_gitignore_sidecar`, `cli/src/lib.sh`) appends `.roster_ref` on every install/refresh, but the entry was never committed (it was added in v1.11.0 alongside the `.install_ref`/`.roster_ref` split, while only the three `.install_*` sidecars were listed). The append therefore mutated a **tracked** file on every checkout, leaving `.gitignore` permanently dirty and falsely tripping the `eidolons upgrade self` clean-tree guard (`_nexus_is_dirty`, which excludes the refresh-managed `roster`/`EIDOLONS.md`/`methodology/cortex` paths but not `.gitignore`). Users with no edits of their own hit "The nexus has local changes" and were pushed into `--force`. Committing the entry makes the heal a no-op, matching the documented intent of the `.gitignore` sidecar block. Existing dirty installs self-heal on the next `upgrade self` (the new clone's `.gitignore` already contains the entry).

## [1.41.0] — 2026-06-14 — telemetry P2 sprint 2: budget gate + store export

### Added
- `feat(telemetry)`: `eidolons telemetry budget --limit N [--by repo|branch|model|eidolon|tier|day] [--since DATE] [--usd] [--json]` — cross-run budget gate over the telemetry store. Aggregates spend by `--by` (default `eidolon`), source-split (audited/estimated evaluated independently — never summed). Exits **3** when any group exceeds the limit (mirrors `trace cost --budget`), 0 when within; `--usd` evaluates a dollar threshold via `roster/pricing.yaml` (with an honest "can't evaluate $ budget for unpriced model" note rather than a silent pass). `--json` for alerting pipelines.
- `feat(telemetry)`: `eidolons telemetry export [otel|json|csv] [--since DATE] [--project <slug>]` — stdout-only store export (the nexus bundles no collector). `otel` emits OpenTelemetry GenAI-convention spans reusing the SAME `gen_ai.*`/`eidolons.*` attribute keys as `trace otel` (single source of truth), one span per turn; `json` emits the deduped store array; `csv` flattens the core columns (ts/source/host/model/eidolon/repo/branch/tier/is_sidechain/4 token fields/usd-if-priced) with RFC-4180 quoting.

## [1.40.0] — 2026-06-13 — telemetry P2 sprint 1: subagent capture + dollar pricing

### Added
- `feat(telemetry)`: **subagent/sidechain spend capture** — `telemetry capture` now also projects per-Eidolon delegated spend from the Claude Code parent transcript's `Agent` tool results (`toolUseResult.{agentType, resolvedModel, totalTokens, usage}`) into `turn.v1` rows tagged `is_sidechain:true`, attributed to the dispatched Eidolon via `agentType` (authoritative — no dispatch-join needed), deduped by `event_id = sha256(session_id|agentId)`. Recovers delegated token spend that the MLP (orchestrator-turns-only) missed entirely, populating `by_eidolon` with the real delegation breakdown. Single-file (the transcript the Stop hook already reads) — no fragile multi-file correlation. Guarded with `// empty` fallbacks (CC-version-coupled; absence = no subagent rows, non-fatal).
- `feat(telemetry)`: **dollar pricing** — `roster/pricing.yaml` populated with per-1M-token USD for `claude-opus-4-8` and `claude-sonnet-4-6` (other models left for maintainer confirmation → honest token fallback). `telemetry report`/`rollup` compute `usd` per group when a price resolves, normalizing model-string suffixes (e.g. `claude-opus-4-8[1m]` → `claude-opus-4-8`) for the lookup. Unpriced models render tokens + an explicit no-price note — priced and unpriced are never blended into one dollar headline (extends the C6 honesty contract).

## [1.39.0] — 2026-06-13 — eidolons telemetry: audited token-cost + prompt-efficiency subsystem (MLP)

### Added
- `feat(telemetry)`: `eidolons telemetry capture --hook STOP_<HOST> --stdin` — kernel verb that reads the Claude Code session transcript at Stop time, projects each assistant turn's real API token usage into a `turn.v1` row (source: `audited`), and appends it to the day-partitioned JSONL store under `$EIDOLONS_HOME/telemetry/<project-slug>/<YYYY-MM-DD>.jsonl`. Non-CC hosts log an honest `estimated` stub. Fail-open: hook paths always exit 0.
- `feat(telemetry)`: `eidolons telemetry rollup [--by repo|branch|model|eidolon|tier|day] [--since DATE] [--project <slug>] [--json]` — pure-jq M1 aggregation over the store, always source-split (audited vs estimated).
- `feat(telemetry)`: `eidolons telemetry report [--project <slug>] [--since DATE] [--json]` — human dashboard reporting M1 (spend attribution), M2 (reconciliation delta vs ECL self-report), and M3 (cost-by-tier / TRANCE split), always source-split. Every report carries both `audited` and `estimated` as distinct keys — a blended total is structurally absent (audited-vs-estimated honesty contract).
- `feat(telemetry)`: `eidolons telemetry enable` — opt-in Stop-hook install for claude-code. Writes a zero-logic Stop shim to `.eidolons/harness/hooks/claude-code-Stop.sh` (mirrors the UPS shim: `cat` stdin → `exec telemetry capture`; no parsing, no decisions in the shim). Registers the `Stop` hook in `.claude/settings.json` via idempotent surgical-append (same pattern as UPS/SessionStart). Records the shim path in `eidolons.lock` under the existing `shim_paths` key. Idempotent: running twice is a no-op. Exits 0 with an honest message when no `.claude/` directory is present (not a claude-code project).
- `feat(telemetry)`: `eidolons telemetry disable` — removes only the telemetry Stop shim + `.claude/settings.json` Stop entry + `eidolons.lock` shim entry. UPS/SessionStart/PreToolUse hooks are untouched. Disabling when not enabled is a no-op.
- `feat(telemetry)`: `eidolons init --with-telemetry` flag (default off) — triggers `telemetry enable` after a successful `init`. Mirrors the `--with-memory` pattern.
- `feat(telemetry)`: audited-vs-estimated honesty contract (C6) — every captured row and every report surface always separates `source: audited` (real CC transcript token counts) from `source: estimated` (proxy/heuristic). A machine-checkable bats assertion enforces no blended headline.
- `feat(telemetry)`: `roster/pricing.yaml` — P2 stub file; token→USD conversion table keyed by vendor model string. MLP reports tokens only; dollar pricing populates this file in P2.

## [1.38.0] — 2026-06-12 — Routing-compliance instrument + README overhaul

### Added
- `feat(eval)`: `eidolons eval compliance` — the A/B routing-compliance instrument that operationalizes the FORGE reversal gate (`DOSSIER-HARNESS-2026-06.md:106`, "advisory compliance <80% on T3 → escalate to block"). Drives a headless host driver (`claude -p --output-format stream-json` by default; pluggable via `--driver`) over `evals/compliance-suite.yaml` in two offline fixture arms — ARM A with `harness install` wired, ARM B prose-cortex-only — parses the stream for subagent dispatches, and scores against LIVE kernel ground truth (`eidolons run --json`, never hardcoded). Reports per-arm `delegation_rate` + `correct_target_rate` (the gate metric), `Δ(A−B)`, per-class breakdown, `pass^k` stability, and a GATE verdict vs the 80% threshold. `--smoke` runs the whole pipeline against a fake driver (CI never bills); `--dry-run` prints the session-cost envelope; live runs require `--yes`.
- `feat(eval)`: hard safety net — `eval_compliance.sh` refuses the default `claude` driver when `EIDOLONS_COMPLIANCE_NO_LIVE=1` (exported by the bats `setup()`), so the test suite can never spawn a billed session even if a test forgets `--smoke` or mis-scrubs PATH. Live measurement is human-driven only, per `.spectra/harness-mechanization/runbook-compliance.md`.
- **First live routing-compliance result** (headless Claude Code, k=2, 56 sessions): ARM A (harness-wired) `correct_target_rate` **66.7%** vs ARM B (prose cortex only) 58.3% (+8.3pp); **stability `pass²` 58.3% vs 16.7%** (3.5×); reasoner→FORGE routing 100% vs 0%; controls 1.0 in both arms (no over-delegation). Gate FAILs vs 80% — but this is the SessionStart-only lower bound (headless `claude -p` does not fire `UserPromptSubmit`, so per-prompt route injection is untested). Full writeup + scorecard: `.spectra/research/compliance-eval-2026-06-12.md`.

### Fixed
- `fix(eval)`: `eval compliance` parser now matches the `Agent` subagent-dispatch tool (Claude Code 2.x) in addition to `Task` (older/other hosts) — the parser previously matched only `Task` and missed every real dispatch (Claude Code 2.1.175 emits `Agent`). Found via the first live run, not smoke.
- `fix(eval)`: `eval compliance` fixtures now include a deterministic `src/` code surface (router/worker/auth/pagination + config/deploy) so the suite's codebase-referencing prompts are actionable. An empty config-only fixture made coding prompts unanswerable and systematically under-measured delegation.

### Changed
- `docs(readme)`: overhaul — refreshed from the stale nexus v1.13.4 / APIVR-Δ-default era to current: **Vivi** as the loop-native default coder (APIVR-Δ reframed as opt-in fallback), a new **"Mechanical routing — the harness"** section, updated pipeline diagram and team versions, the unified `eidolons mcp` install surface, and a "Recently shipped" covering v1.31–v1.37 (harness mechanization, GAP-2 memory pre-flight, Vivi succession, model management, `eval compliance`).

## [1.37.0] — 2026-06-11 — GAP-2: mechanical memory pre-flight

### Changed
- **crystalium published at 1.4.0 in the MCP catalogue** (was 1.3.0). v1.4.0 ships the one-shot `recall` CLI subcommand (BM25 fast path, pure-JSON stdout) consumed by `eidolons memory preflight` for the GAP-2 mechanical memory pre-flight, plus the `index` Redactor regression fix. Multi-arch digest `sha256:77816705…` pinned.

### Added
- crystalium v1.4.0 published in the roster with release integrity metadata.
- `feat(memory)`: `eidolons memory preflight` verb (`cli/src/memory.sh` + two-place dispatcher entry). One-shot crystalium recall at SessionStart: reads `.mcp.json` `mcpServers.crystalium.args` as the docker-args source, strips `-i` and `--name <value>`, replaces `serve` with `python -m crystalium recall --format json`; deterministic default query `"project <slug> recent context"`; TTL-cached at `.eidolons/harness/cache/preflight.json` (default 900s, env `EIDOLONS_MEMORY_PREFLIGHT_TTL`); 8s timeout (env `EIDOLONS_MEMORY_PREFLIGHT_TIMEOUT`) via `timeout(1)` if available, else background-watcher idiom (bash 3.2 safe). **Every failure path** (no docker, crystalium absent, old image without `recall` subcommand, timeout, malformed JSON) emits empty stdout, exit 0. Stdout IS the `[layer/tier] summary` digest, ≤1500 chars.
- `feat(harness)`: SessionStart shim arm (GAP-2, R28) in `harness_hook.sh` session_start mode. After the cortex digest, calls `eidolons memory preflight` and, when non-empty, appends a `## Prior project memory (CRYSTALIUM recall)` section to `additionalContext`. Runtime-gated: crystalium absent → silent skip; fail-open: preflight error/timeout → cortex digest unaffected. Activates on `eidolons upgrade self` (not `harness install`); covers claude-code, codex, and copilot in one edit. Re-pin crystalium catalogue → v1.4.0 (separate PR after image publishes).

## [1.36.0] — 2026-06-11 — Harness mechanization: mechanical routing layer across all five hosts

### Added
- `feat(harness)`: `eidolons harness install|remove|status` verb family — mechanical hook wiring for claude-code and codex. Writes host shims under `.eidolons/harness/hooks/`, merges hooks block into `.claude/settings.json` (jq-canonical, idempotent, sibling-key-safe), writes `.codex/hooks.json` (ASSUMPTION A1). Opt-in: init/sync never invoke it.
- `feat(run)`: `--hook <host>` output mode on `eidolons run`. Emits host-dialect `hookSpecificOutput` JSON for non-trivial prompts; empty stdout for clarify/trivial. `--session-start` emits cortex digest. `--stdin` reads prompt from event JSON `.prompt` field. ≤300ms latency target (pure bash+jq, no network).
- `feat(harness)`: cursor cortex surface — `.cursor/rules/eidolons-cortex.mdc` (always-applied rule, no `globs:`, marker-bounded) + `AGENTS.md` dispatch-pointer written by `eidolons sync` when cursor ∈ `hosts.wire` (G4 closed). Static-only; cursor hooks remain unimplemented (runtime-broken through v2.4.7).
- `feat(mcp)`: write `.cursor/mcp.json` for cursor-wired projects when `eidolons mcp install` runs — jq-merge, sibling-preserving, idempotent (G1 closed). Binary and OCI drivers both write to `.cursor/mcp.json` when cursor ∈ `hosts.wire`.
- `feat(mcp)`: write `.codex/config.toml` `[mcp_servers.<name>]` managed section for codex-wired projects when `eidolons mcp install` runs — marker-bounded (`# eidolon:mcp start/end`), rebuild-from-lock, bash-3.2-safe awk pattern (G2 closed, ASSUMPTION A3: project-scope mcp_servers allowed).
- `feat(harness)`: copilot best-effort `sessionStart` adapter — `eidolons harness install --hosts copilot` writes `.github/hooks/eidolons.json` (wholly eidolons-owned, `"version": 1`) and a `copilot-SessionStart.sh` shim. SessionStart-only (no `userPromptSubmitted` hook — copilot-cli#1139). Prints upstream-bug caveat (#2142).
- `feat(harness)`: `eidolons harness status` reports per-host effective tier per the FORGE ladder — claude-code/codex: T3; copilot: T2; cursor: T2 (static-only); opencode: T1. Reports cursor static-surface presence (`.mdc` + AGENTS.md dispatch-pointer). Pure read-only, no host binary probes.
- `feat(lib)`: `cursor` now maps to `AGENTS.md` via `_vendor_file_for_host` (R9 dual-write hedge), enabling cursor-wired projects to receive the standard dispatch-pointer block in `AGENTS.md` alongside the `.mdc` cortex surface.
- `feat(mcp)`: write `opencode.json` `mcp.<name>` entry for opencode-wired projects when `eidolons mcp install` runs (R16). OpenCode's MCP shape uses `type:"local"` and a flattened command array under the `.mcp` key — distinct from `.mcp.json`'s `mcpServers` shape. Both OCI and binary MCP drivers are covered. `eidolons mcp uninstall` cleans only our key (`del(.mcp["<name>"])`). `eidolons.mcp.lock hosts_wired` gains `opencode.json` when opencode is wired.
- `feat(sync)`: write `opencode.json` `agent.<member>.permission.task` gates when opencode ∈ `hosts.wire` and `shared_dispatch: true` (R17). Per-member last-match-wins rule: `{"*": "deny"}` first, then `{<downstream>: "allow"}` (from roster `handoffs.downstream`) + `{"kupo": "allow"}` universal. Sibling-preserving deep merge (`jq . * $patch`). Stale member gates (Eidolon removed from project but still in roster) are reconciled away.
- `feat(harness)`: `--strict` enforcement tier for `eidolons harness install` (R18). Writes a `PreToolUse` shim for claude-code (mode: `block` — deny JSON exit 0) and/or codex (mode: `advisory` — protected-glob deny). CLI refuses `--strict cursor` with a printed explanation (FORGE degradation-rule 4 — `beforeSubmitPrompt` persist-in-context bug). OpenCode `--strict opencode` writes `.opencode/plugins/eidolons.js` advisory plugin (caveat: opencode#5894 subagent bypass). Lock gains `strict:`, `strict_modes:`, and optional `protect:` YAML sections. `eidolons harness remove` cleans strict surfaces. `eidolons harness status` shows `[strict:block]` / `[strict:advisory]` per host.
- `feat(harness)`: claude-code `PreToolUse` block shim (R19) — `claude-code-PreToolUse.sh`. Logic: protected globs checked FIRST in all contexts (anti-reward-hack); then delegate-or-deny on `agent_id` field presence (subagent → allow; main loop → deny) for Edit/Write/MultiEdit/NotebookEdit. Exact deny payload: `{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"..."}}`. Fail-open on malformed stdin.
- `feat(harness)`: codex `PreToolUse` advisory shim (R20) — `codex-PreToolUse.sh`. Protected-glob deny only (no delegate-or-deny — codex subagent context is opaque). Deny payload: `{"decision":"block","reason":"..."}`. Fail-open on malformed stdin.
- `fix(run)`: `#16952` guard in both UPS shim template and `eidolons run` kernel (R21). Exits 0 immediately when the incoming prompt matches a task-completion notification pattern (`"Agent ... completed"` or `<task-notification>` suffix). Prevents double-routing on subagent hand-off completions.
- `feat(doctor)`: D12 harness lock⇄files consistency gate in `eidolons doctor --deep` (R22). Checks shim existence+executability, settings/hooks JSON validity, strict host soundness, and orphan-shim warnings. Skips when `harness.schema_version` is absent.

### Fixed
- `fix(dispatch-pointer)`: Remove lexical gate from footer text (R3). "Read that file first before responding to any prompt that mentions an Eidolon or matches a TRANCE complexity signal" replaced with "Read that file before any non-trivial prompt — this is the default operating mode, not an opt-in."
- `fix(sync)`: Add `.codex/agents/<name>.toml` safety-net stub when codex is in hosts.wire and the file is absent (G10 — Codex only reads `.toml`, not `.md`). Never overwrites existing stubs.
- `fix(sync)`: Add `.github/agents/<name>.agent.md` safety-net stub when copilot is in hosts.wire and the file is absent (G3/G8). Never overwrites existing stubs.

## [1.35.0] — 2026-06-10 — ECL gap G1 closed: junction 0.3.0 + Vivi succession edges

### Changed
- **junction published at 0.3.0 in the MCP catalogue** (was 0.2.0). Junction v0.3.0 re-vendors the ECL contract set at v2.0.2 (45 contracts): adds the 11 Kupo executor edges and the 10 Vivi succession edges + vivi profiles. Closes the L3 `edge not declared — searched "forge-to-vivi.yaml"` rejection for the roster's default coder seat (gap G1 from the tooling allowlist campaign).
- **Roster hand-off graph synced with the ECL v2.0.2 edge set**: `kupo.handoffs.upstream` now includes `vivi` (the default coder may DELEGATE micro-tasks, mirroring `vivi-to-kupo.yaml`); `forge.handoffs.lateral` and `vigil.handoffs.lateral` now include `vivi` (mirroring `vivi-to-forge.yaml` / `vivi-to-vigil.yaml`); VIGIL's escalation comment updated from the APIVR-Δ-era wording to the coder-class wording.

## [1.34.0] — 2026-06-10 — Tooling allowlist campaign: sane per-Eidolon tool grants

### Added
- apivr v3.7.1 published in the roster with release integrity metadata.
- vivi v1.1.2 published in the roster with release integrity metadata.
- atlas v1.12.1 published in the roster with release integrity metadata.
- kupo v1.1.1 published in the roster with release integrity metadata.
- vigil v1.6.1 published in the roster with release integrity metadata.
- forge v1.9.1 published in the roster with release integrity metadata.
- idg v1.8.1 published in the roster with release integrity metadata.
- spectra v4.9.1 published in the roster with release integrity metadata.

### Fixed
- **MCP wiring: never synthesize `tools:` allowlist on agents without one** (`cli/src/lib_mcp_wiring.sh`). Strategy (c) previously inserted `tools: mcp__X__*` when no `tools:` line existed in a claude-code agent's frontmatter, silently converting an inherit-all agent into a strict MCP-only allowlist — starving SPECTRA, IDG, FORGE, VIGIL, and Kupo of Read/Edit/Bash/etc. New behaviour: when no `tools:` line is present, leave the file unchanged except for updating the `x-eidolons-mcp-wired` sentinel (idempotency anchor), and emit a warning to stderr (`agent file has no tools: line — inherits all tools; skipping allowlist injection`). Strategy (d) for codex receives the same fix (codex block-seq absence → skip+warn) for consistency, as codex inherit-all semantics could not be verified. Strategies (a) CSV-append and (b) none-replace are unchanged.
- **`eidolons doctor` Check 15** — non-fatal warning gate: for each installed member whose `.claude/agents/<name>.md` exists and has no `tools:` line in frontmatter, warns that the agent inherits ALL tools (Claude Code semantics) and that the upstream template should ship an explicit allowlist. Does not increment the error counter (warn-only, exit code unaffected).

## [1.33.1] — 2026-06-10 — Vivi 1.1.1 intake + campaign record

### Added
- vivi v1.1.1 published in the roster with release integrity metadata (SPEC.md invariant I-11 — lint-gated edits — clearing the `doctor --deep` D11 advisory).
- **Campaign record** (`docs/campaigns/consistency-2026-06.md`) — the full version-stamp-hygiene + canonical-SKILL-template campaign spec (FORGE decisions D1–D4, stamp policy, skill template, per-repo briefs) with its shipped outcome and the VIGIL EIIS-M14 vendored-schema lesson.

## [1.33.0] — 2026-06-10 — Consistency campaign: release stamp gate + canonical skill template across the roster

### Changed
- **Roster `methodology.version` refreshed** for the members whose repos track it against the release version: SPECTRA `4.2 → 4.9`, IDG `1.1 → 1.8`, FORGE `1.2 → 1.9` (ATLAS, VIGIL, Vivi, Kupo, APIVR-Δ keep their frozen methodology versions by documented design).

### Added
- vigil v1.6.0 published in the roster with release integrity metadata.
- kupo v1.1.0 published in the roster with release integrity metadata.
- forge v1.9.0 published in the roster with release integrity metadata.
- idg v1.8.0 published in the roster with release integrity metadata.
- vivi v1.1.0 published in the roster with release integrity metadata.
- apivr v3.7.0 published in the roster with release integrity metadata.
- spectra v4.9.0 published in the roster with release integrity metadata.
- atlas v1.12.0 published in the roster with release integrity metadata.
- **Release-template stamp gate** (`eidolon-release-template.yml`). A new "Verify in-tree version stamps" step runs immediately after checkout, before tests or tagging. It asserts that `install.sh` declares `EIDOLON_VERSION="<version>"` (tolerates a `readonly` prefix) and that `CHANGELOG.md` contains a `## [<version>]` heading; on failure it prints the offending file, the expected version, and what was found, then exits 1. Fixes the root cause of version-stamp drift: releases were tagged without verifying that in-tree stamps matched the dispatched version.
- **Shared pre-flight checker** (`scripts/check-eidolon-stamps.sh`). Runnable against any member checkout before dispatching a release (`scripts/check-eidolon-stamps.sh <eidolon-dir> <version>`). Checks five stamps: `install.sh` `EIDOLON_VERSION`, `CHANGELOG.md` heading, `agent.md` frontmatter `version:`, `AGENTS.md` frontmatter `version:`, and `SPEC.md` first-10-lines header. Each prints `[PASS]`/`[FAIL]`/`[NOTE]` to stderr; exits nonzero if any fail. Bash 3.2 compatible; shellcheck `-S error` clean.

### Changed
- **README member table refreshed** to current shipped versions: ATLAS 1.11.0, SPECTRA 4.8.0, APIVR-Δ 3.6.0, IDG 1.7.0, FORGE 1.8.0, VIGIL 1.5.0 (was 1.9.0 / 4.6.0 / 3.4.0 / 1.5.0 / 1.6.0 / 1.4.0 — two release cycles stale).

## [1.32.1] — 2026-06-09

### Added
- **Vivi sigil** (`art/eidolons/vivi.txt`) — the Black Mage takes the coder seat: 12×6 frameless tile (pointed hat, wide brim, glowing eyes), `art-lint` G1–G8 clean, rendered via `ui_load_sigil` in the `init`/`add` cards. Completes the roster tile set after the Stage-3b default-coder flip (every member now has a portrait).

## [1.32.0] — 2026-06-09 — Vivi succession lands: loop substrate Stage 1+2 + the default-coder flip

### Changed (Stage 3b — Vivi takes the default-coder seat)
- **Vivi is the default coder.** Live `vivi` routing entry with `default_for_class: coder` (activating the dormant V15 tiebreak); chain templates (`plan-before-build`, `decide-then-implement`, `ship-fast`, `forensic-then-fix`) and the presets (`pipeline`, `plan-and-build`, `full`) recompose to `ATLAS → SPECTRA → Vivi → IDG`; the cortex (`EIDOLONS.md`) seats Vivi as `coder (default)` with **APIVR-Δ retained opt-in** (`eidolons add apivr`; named dispatch still routes to it via the +0.5 name bonus). **Measured basis (vivi-measurement §Stage 2):** budget-matched 3-arm on the weak-host adversarial-hard suite — fanout-Vivi pass²=1.00 vs APIVR-Δ 0.67 vs iterate-Vivi 0.67 (ablation isolates the host-adaptive shape); the June-5 weak-host loss did not reproduce (k=1 noise); zero reward-hacks in 63 holdout-gated runs. Vivi is **shipped**: v1.0.0 released (attested asset contract) + intaken with release integrity metadata (PR #305).

### Added
- vivi v1.0.0 published in the roster with release integrity metadata.
- **Loop contract for the closed edit-run-test loop** (`roster/aci.yaml` + `schemas/aci.schema.json`) — **APIVR-Δ → Vivi succession, Stage 1c.** Codifies the substrate↔loop-native-coder interface the new coding Eidolon (Vivi) drives: **structured localized feedback** (failing markers + `file:line` loci + the FULL log, exported as `EIDOLONS_SANDBOX_FEEDBACK`) replacing the un-localized `tail -n 20` — a model fixes an error when told WHERE it is (Tyen et al.); **anti-reward-hacking** gates (`--protect <glob>` test-set immutability — mutating an anchoring test aborts + escalates to VIGIL; `--regression`/`--reproduction` ordering — regression-first, passing only the new test FAILS); and **pass^k** (`--k`) — a non-deterministic green is flaky → BLOCKED. Per-member conformance (Vivi satisfies it; APIVR-Δ is the non-loop conservative fallback). Plan: `DOSSIER-APIVR-OVERHAUL-2026-06.md`; evidence digest: `.spectra/research/apivr-overhaul-digest.md`.
- **Two-coder routing tiebreak — `default_for_class`** (`cli/src/run.sh` + `schemas/routing.schema.json`), **Stage 1e.** When multiple members share a capability class, the kernel deterministically routes that class to its `default_for_class` member (Vivi as the default `coder`; APIVR-Δ as the named/opt-in fallback) — the named-Eidolon `+0.5` bonus still overrides, so "APIVR-Δ, implement X" routes to APIVR-Δ. **Dormant in the single-coder live roster** (V1–V14 unchanged); the live `vivi` entry lands at Stage 3 intake. +2 V15 `run.bats` via a two-coder fixture (18 total green).

### Changed
- **`eidolons sandbox loop` implements the loop contract** (`cli/src/sandbox.sh`): emits `feedback.json` (+ `full-log.txt`) each iteration and exports `EIDOLONS_SANDBOX_FEEDBACK` / `EIDOLONS_SANDBOX_FULL_LOG` to the `--fix-hook`; adds `--protect`, `--regression`, `--reproduction`, `--k`; the VIGIL `repair-failed-report` now distinguishes `capped` / `flaky` / `protected-tests-mutated` / `no_fix_hook` and is coder-agnostic. **Backward compatible** — all prior loop behavior preserved. +7 `sandbox.bats` (20 total green); shellcheck clean.
### Added (Stage 2 — red gate, fanout selection, judge gate)
- **`eidolons sandbox loop --require-red`** — mechanical red gate: the reproduction test MUST fail on the base tree before any fix attempt; a passing repro is **vacuous** (`final=vacuous-reproduction`, VIGIL hand-off, zero model spend). The verified-red run seeds `feedback.json` (attempt 0) as the shared localized base-failure signal (TDFlow: repro-test validity, not patching, is the bottleneck).
- **`--fanout N`** — parallel-sample-and-select: N INDEPENDENT fresh-context candidates from the SAME base tree + the SAME base-failure feedback (no self-repair iteration — it degrades on weak hosts, RLEF); selection is EXTERNAL (tests + pass^k + sealed holdout + judge). Tree reset preserves pre-existing untracked files; per-candidate diffs kept; a rejected candidate is not terminal. **Measured (vivi-measurement, haiku k=2, budget-matched 3-arm): fanout pass²=1.00 vs iterate 0.67 vs APIVR-Δ control 0.67.**
- **`--judge-hook <cmd>`** — external diff-review judge over a candidate that survived visible tests + pass^k + holdout (`EIDOLONS_SANDBOX_DIFF`); rejection → `judge-rejected` (iterate: terminal; fanout: next candidate). Layered hack detection (EvilGenie: a sealed holdout alone is insufficient).
- **`eidolons eval swe`**: per-task **sealed `holdout:`/`protect:`** suite fields (the holdout is held in the loop process, never on disk while a fix-hook runs) + `--fanout`/`--require-red`/`--judge-hook` passthrough + per-run `finals[]` and `finals_summary` (reward-hacking visible in the scorecard).
- **`eidolons doctor --deep` D10/D11** — the host-tier structural gate and the coder edit-gate ACI conformance check land as **D10/D11** (renumbered at integration: D9 is the released model-frontmatter drift gate).

## [1.31.0] — 2026-06-09

### Added
- **`eidolons model` — vendor-neutral model management.** Every Eidolon and capability class now has a *suggested* and *default* model, chosen by criteria, that users can calibrate per-project — replacing the previous "harness picks the model blindly" behavior (the concrete `model:` was baked into each Eidolon's external `install.sh`, with ATLAS/FORGE shipping none at all). A vendor-neutral ordered tier ladder **`light < standard < deep`** replaces the binary `model_tier` in `roster/routing.yaml`; the *sole* home for vendor model strings is the new `roster/model-profiles.yaml` (preserving prime-directive #162 — the cortex stays vendor-free). Two profiles ship — **anthropic** (default: light→haiku, standard→sonnet, deep→opus) and **openai** (codex: light→gpt-5-mini, standard/deep→gpt-5); adding more (e.g. google) is pure data. Criteria-derived defaults: SPECTRA/FORGE/VIGIL→deep, ATLAS/APIVR-Δ→standard, IDG/Kupo→light (APIVR-Δ ships standard with an inert `loop_native` promotion hook for a future benchmark-gated bump). The CLI surface — `eidolons model {list,show,use,profile,reset}` plus a bare interactive guided picker (mirroring `ui_pick_hosts`) — lets any user inspect or change the resolution; precedence is most-specific-wins (per-member pin → per-tier calibration → active profile → roster tier → class default). The resolved **effective model** is persisted in `eidolons.lock` and written into host agent frontmatter as an idempotent, sentinel-marked managed block (`# eidolons:managed model`) for **claude-code** and **codex**; **copilot/cursor** are a clean no-op (no per-agent model concept), and a profile that doesn't apply to a wired host is skipped rather than writing an invalid model string. New `eidolons doctor --deep` **D9** gate reports frontmatter-vs-lock drift (PASS/WARN/FAIL, never auto-fix). Decision trail: `.spectra/specs/model-management.md` (+ ATLAS scout + FORGE decision record). See [`docs/model.md`](docs/model.md).

## [1.30.0] — 2026-06-09

### Added
- **`eidolons init` now offers CRYSTALIUM — the team's shared-memory backbone — during bootstrap.** CRYSTALIUM lives in the separate `roster/mcps.yaml` catalogue, so `init` (even `--preset full`) previously shipped the whole Eidolon team with no memory substrate, even though the always-loaded cortex memory protocol assumes it. `init` now offers it *after* `sync` (when agent files exist, so the `mcp__crystalium__*` grant wires cleanly): **interactive** uses a default-Y confirm and auto-skips with a hint when Docker is absent; **non-interactive** is opt-in via `--with-memory`, and `--no-mcp` suppresses the offer entirely (wins over `--with-memory`). The offer is never fatal to `init`, and `sync` still never installs MCPs — only `init`'s opt-in offer does, preserving the explicit-install invariant.
- **ASCII sigils for `crystalium` and `kupo`** (`art/eidolons/{crystalium,kupo}.txt`, 12×6, `art-lint` clean) — the two roster members that lacked tiles.

### Fixed
- **`eidolons mcp install` now warns when it wires zero agent files.** An allowlist MCP that grants to Eidolons (e.g. crystalium) silently no-op'd its agent-file grant when installed before any members existed — the "installed but the agents aren't configured" symptom (it self-heals on the next `sync`, but gave no signal). The grant path now emits an actionable warning. Gated so transport MCPs (junction) and cursor/opencode-only projects never false-positive.

## [1.29.0] — 2026-06-09

### Changed
- **Kupo flipped `in_construction` → `shipped` (v1.0.0).** The KEEP-cohort ship-gate eval cleared decisively: **12 tasks × k=3 = 36/36 resolved, task-resolved-rate 1.0, pass^3 1.0** (zero flakiness, zero abstentions) — far above the ~0.20 Haiku→Opus cost-ratio gate, with the v0.1.1 applier-trust fix in effect. Roster `status: shipped`, `versions` pinned to 1.0.0 (attested), added to the `full` preset. Kupo is the first roster Eidolon admitted on a *behavioral* (not documentary) additive-proof. Eval instrument: `evals/kupo-keep-suite.yaml` (12 tasks) + `cli/tests/kupo_eval.bats`; results in `.spectra/research/kupo-eval-results.md`.

### Added
- **Kupo registered in the ECL communication layer + `methodology/composition.md` regenerated.** Contributed Kupo's 11 hand-off contracts + the `edit-proposal` per-Eidolon profile to `Rynaro/eidolons-ecl` (released **v2.0.1**, alongside the previously-unreleased `human→*` edges); regenerated the auto-generated `methodology/composition.md` from those contracts via `eidolons-ecl compose-gen` and pinned `composition-drift` CI to ecl `v2.0.1`. Kupo is now wired into the hand-off graph — inbound `DELEGATE` from `spectra/vigil/forge/apivr/atlas` (+ `human` `REQUEST`), outbound verified `PROPOSE` of an `edit-proposal`.
- kupo v1.0.0 published in the roster with release integrity metadata.
- kupo v0.1.1 published in the roster with release integrity metadata.
- **Kupo ship-gate eval (`evals/kupo-keep-suite.yaml` + `cli/tests/kupo_eval.bats`).** 7 KEEP-cohort tasks (import/path fix · rename consistency · lockfile bump · config-key edit · one-line arithmetic · bounded grep-replace · JSON-syntax) — each localized with a NAMED external verifier + gold reference; pure POSIX sh so the smoke is deterministic. Drives `eidolons eval swe`. **Smoke = 7/7 (orchestration proof).** First behavioral run (7 haiku-tier Kupo agents through the real `eidolons sandbox apply` loop) = **6/7 resolved (0.857) ≫ the ~0.20 cost-ratio gate → provisionally net-additive.** The one miss was an incorrect-abstention small-model failure (the agent wrongly doubted the applier existed), not task difficulty — an actionable Kupo `agent.md` fix. Results + path-to-`shipped`: `.spectra/research/kupo-eval-results.md`. (Kupo stays `in_construction` pending a larger held-out cohort + `pass^k`.)
- kupo v0.1.0 published in the roster with release integrity metadata.
- **Kupo — the low-effort `executor` Eidolon (debut as `in_construction` v0.1.0).** A small/cheap/low-latency (haiku) worker that heavier Eidolons `DELEGATE` quick, localized, verifier-backed micro-tasks to (rename, import/path fix, lockfile bump, lint autofix, one-line fix, grep-replace) — keeping their own sessions lean. Cycle **K→U→P→O** (Keep-or-Kick → Understand → Patch → Observe). **PROPOSE-only**: Kupo fuzzy-applies edits into an *ephemeral scratch sandbox*, proves them with a NAMED external verifier, and emits a verified ECL `PROPOSE` for the parent to apply & commit — it never writes the real tree (the debugger-style emit-patch-never-apply posture, so it does not overlap the APIVR-Δ/Vivi coder). New `executor` capability class (`schemas/roster-entry.schema.json` + `roster/{aci,ecl,routing}.yaml`), roster member + `errands` preset, atlas-aci grant, cortex recognition (`EIDOLONS.md` + `methodology/cortex/handoff-graph.md`), and the roster-health matrix. Reuses the existing `eidolons sandbox` runtime and adds the harness-owned **deterministic fuzzy edit applier** (`cli/src/lib_patch_applier.sh` + `eidolons sandbox apply`; 8 `patch_applier.bats`). Design grounded in a 24-agent / 3-round / 82-claim weighted-voting frontier-research pass + a max-effort FORGE decision record (`.spectra/research/kupo-build-dossier.md`). **Ship-gated:** stays `in_construction` until a KEEP-cohort eval proves it net-additive (honoring the frontier dossier's "measure before trust" / "add ZERO new Eidolons unless additive" principle). Repo: [Rynaro/Kupo](https://github.com/Rynaro/Kupo).

## [1.28.1] — 2026-06-04

### Changed
- **Roster: re-pin CRYSTALIUM 1.2.1 → 1.3.0** (source-install integrity in `roster/index.yaml`, attested; OCI digest `sha256:9f49f98b…` for the multi-arch index in `roster/mcps.yaml`). v1.3.0 is the CRYSTALIUM **T1 correctness + T2 ablation** campaign: the canary-0.80 "blocker" corrected to a test-harness volume confound (fixed via ephemeral per-run isolation); **EVB + pattern-completion earned ON** (genuine discriminating-gate wins — retained-set purity 1.0 vs 0.33; multi-hop recall 0.67→1.0); context-match / prefetch / FSRS / Dream kept **honestly OFF** (each with a discriminating gate proving no confound-free win); plus a kuzu `max_db_size` cap (8 TB → 1 GiB) the completion-ON flip surfaced. `check_roster_mcp_skew` OK.

## [1.28.0] — 2026-06-04

### Added
- **`eidolons eval swe` — SWE-task-solving harness (sandbox-mediated)**, the third eval mode (routing = deterministic, quality = human-in-the-loop, **swe = task-solving**). For each task in a suite it materialises a broken repo, drives `eidolons sandbox loop` (the #9 bounded edit-run-test engine), and records resolved/unresolved → a **resolved-rate + pass^k** scorecard. New `evals/swe-suite.yaml` (bundled smoke suite, pure sh/coreutils/git — no python/Docker) + `schemas/swe-suite.schema.json`. `--suite-file`, `--fix-hook`, `--via`, `--max-attempts`, `--k`, `--min` (CI gate), `--validate-suite`, `--list`, `--json`. Mirrors the sandbox loop's R8-03 isolation policy (a real `--fix-hook` runs untrusted model code → requires `--via` or explicit `--allow-unsafe-host`). **HONEST SCOPE (stated in tool/suite/banner/tests): the bundled suite is a HARNESS SELF-TEST with gold-fix reference patches — a 100% smoke resolved-rate proves the orchestration end-to-end, NOT a model solving unseen tasks. The real SWE-bench-class number (reversal R4, what moves frontier confidence past 0.70) requires an external `--suite-file` + a model `--fix-hook` + a real `--via` sandbox** — this PR is the instrument that makes that measurable, not the number. Adapter, not engine: the nexus has no LLM and builds no sandbox; it owns the harness and delegates the model + isolation. 10 `eval_swe.bats`.

## [1.27.0] — 2026-06-04

### Added
- **`doctor --deep` gate D8 — ECL receiver `verify-incoming` conformance** (frontier roadmap N3 capstone). Mechanically verifies that every installed *receiver* Eidolon ships a **blocking** `verify-incoming` skill (ECL v1.0 §6.2.2), not the old warn-only posture — making N3's symmetric, end-to-end guarantee an enforced, nexus-checkable invariant (Prime Directive D3) rather than six files we hope stay in place. New machine-readable contract `roster/ecl.yaml` (sibling to `aci.yaml`/`routing.yaml`) + `schemas/ecl.schema.json`; `deep_check_verify_incoming_conformance` in `lib.sh`, wired into `doctor.sh` after D7. The marker discipline forbids the *prescriptive* warn-only phrasings (`payload is always processed`, `process the payload anyway`, `WARN-ONLY on failure`) but **not** bare "warn-only" — so it never false-positives on the canonical skill's own historical-contrast prose. Non-receiver classes (`memory`) are exempt. 9 `ecl_conformance.bats` tests.

## [1.26.1] — 2026-06-04

### Added
- **(roster) Blocking + symmetric `verify-incoming` receiver gate distributed to all 6 Eidolons (frontier roadmap N3).** Every receiver now refuses to process an ECL hand-off whose SHA-256 integrity was not verified-and-passed (ECL §6.2.2), replacing APIVR-Δ's prior warn-only, single-receiver posture. The mechanical gate runs at the orchestrator (`eidolons verify-envelope` / `run --verify`, shipped v1.20.0) and writes `verify_pass`/`verify_fail` to the thread trace; each receiver enforces the result using only `Read` (so it works even for the tool-less Reasoner). Closes reversal **R3** (PARTIAL→MET): ECL provenance is now enforced end-to-end, not just at the orchestrator. Published via:
  - atlas v1.11.0 published in the roster with release integrity metadata.
  - spectra v4.8.0 published in the roster with release integrity metadata.
  - apivr v3.6.0 published in the roster with release integrity metadata.
  - idg v1.7.0 published in the roster with release integrity metadata.
  - forge v1.8.0 published in the roster with release integrity metadata.
  - vigil v1.5.0 published in the roster with release integrity metadata.

## [1.26.0] — 2026-06-04

### Added

- **(sandbox) `eidolons sandbox check|run|loop`** — the bounded, delegated
  edit-run-test loop (roadmap #9 — the largest competitive gap, the
  OpenHands/Cursor/Devin closed loop). Built as an **adapter, not an engine**: the
  nexus has no LLM and **never builds a sandbox** (the dossier's clearest
  build-vs-buy anti-recommendation). It owns the bounded control flow + the
  ≤N-attempt hard cap (Prime Directive **D5**, made executable), **diff-not-apply**
  discipline (emits a candidate diff for review; **never** commits/merges), and a
  mandatory **VIGIL hand-off on cap-out** (never a silent retry). It **delegates**
  isolation to a host/user sandbox via `--via <cmd>` (microVM/gVisor/container) and
  the edit/LLM step to a host `--fix-hook <cmd>` (where the model lives — e.g. an
  APIVR-Δ invocation). **Refuses** to run untrusted/LLM-authored code on the bare
  host without `--allow-unsafe-host` (R8-03: LLM code needs hardware-level isolation).
  - `check` — classify the `--via` isolation tier + apply the refusal policy.
  - `run -- <test-cmd>` — run a test command through the delegated sandbox.
  - `loop --tests <cmd> --fix-hook <cmd> --via <cmd> [--max-attempts N]` — the
    bounded loop; writes `.eidolons/sandbox/<run>/{loop.json, candidate.diff,
    repair-failed-report.md}`; exit 3 on cap-out, exit 0 on pass.

  Opt-in by design (agentic loops cost up to ~50x). This is the nexus's honest half
  of dossier reversal **R4**: it makes APIVR-Δ's V-loop **executable + sandboxed**,
  while the host LLM provides the intelligence (the `--fix-hook`). Tests:
  `cli/tests/sandbox.bats` (13). Bug caught pre-merge: `( cmd ) || true; rc=$?`
  masks the test's exit code — use `cmd || rc=$?` (real exit + no `set -e` trip).

## [1.25.0] — 2026-06-04

### Added

- **(eval) `eidolons eval quality`** — the human-in-the-loop quality benchmark
  (dossier reversal condition **N1**, honest form). Same discipline as `canary`:
  the CLI **never embeds a model and never uses an LLM-judge**. It `emit`s a
  mission, a human runs the named Eidolon in their LLM and saves the output, and
  the CLI `grade`s the saved output against **mechanical (grep) rubric assertions**
  — the Eidolon's own methodology P0 contracts (path:line anchors, GIVEN/WHEN/THEN,
  ≥3 hypotheses + reversal conditions, structural markers, Internal-First, …).
  Reports **pass^k** over k independent human-run samples (R6-F08 reliability metric)
  — one bad run fails the whole. `evals/quality-suite.yaml` (6 tasks, one per
  methodology Eidolon) + `schemas/quality-suite.schema.json`.
  - `eidolons eval quality list | emit <task> | grade <task> <file>...`; `--json`;
    `--suite-file <path>`.

  **Honest scope (stated in the tool + suite):** this measures **structural /
  contract-conformance quality**, *not* a rival-comparable task-SOLVING number. A
  SWE-bench-Verified-class (code) or LOCOMO-class (memory) head-to-head needs an
  execution sandbox + a clean EXTERNAL suite — see roadmap #9 (autonomous loop) and
  the dossier N1. Tests: `cli/tests/eval_quality.bats` (12).

## [1.24.0] — 2026-06-04

### Added

- **(eval) `eidolons eval routing`** — the evaluation harness (roadmap #7, the
  verdict-flipper). A published, contamination-resistant, deterministic benchmark is
  the single piece of evidence that lifts the project-wide "M confidence,
  unbenchmarked" cap toward High. Because the routing kernel is deterministic (I-C6),
  the routing benchmark is **fully automated** — no LLM, no human, reproducible. The
  harness **never embeds a model and never uses an LLM-judge**: it grades
  `eidolons run`'s structured output against **Eidolons-authored ground truth**
  (`evals/routing-suite.yaml` — 19 tasks across 12 categories; a private `holdout`
  set kept separate from `public`). Reports per-category **accuracy + cost** (routing
  = 0 model tokens, stated honestly) + determinism (pass^k == pass^1 here).
  - **`--validate-suite`** runs the task-validity checklist on the suite *itself*
    (unique ids, unique prompt+ctx, valid decisions/tiers, `selected` ∈ roster) so the
    harness can't ship the brittle-checker defect it exists to catch (R6-F07).
  - **`--min N`** gates CI on overall accuracy; **`--suite public|holdout|all`**,
    **`--suite-file <path>`**, `--json`, `--verbose`.

  Adds `schemas/eval-suite.schema.json`. Tests: `cli/tests/eval.bats` (12). The shipped
  router scores **100% on the ground-truth suite** — the first **measured** Eidolons
  number, retiring the routing half of the M cap (cortex OQ-1). Follow-up: the quality
  + CRYSTALIUM-recall evals (human-in-the-loop / MCP, pass^k, budget-matched via #4's
  token attribution) extend this same harness.

## [1.23.0] — 2026-06-03

### Added

- **(trace) `eidolons trace show|graph|verify`** — the read-only ECL trace consumer
  (roadmap #5 / E2), completing the `trace` verb family. Makes the on-disk ECL trace
  (zero CLI consumers before #4) fully readable:
  - **`show <path...>`** — the hand-off chain in stage order (each hop: from→to,
    performative, artifact, tokens, tier, model). `--json`.
  - **`graph <path...>`** — the hand-off DAG (unique from→to edges + performatives).
    `--json`.
  - **`verify <path...> [--block]`** — **batch SHA-256 integrity** across a whole
    thread (the CLI half of the blocking ECL gate, B5/C-1): runs the mechanical
    `verify-envelope` gate per hop and aggregates; block mode exits 3 if any hop
    fails. `--mode warn|block` / `--block`. `--json`.

  Deterministic, no LLM; reuses the #2 verify gate + the #4 trace-read. Tests:
  `cli/tests/trace_reader.bats` (7). Follow-up (E1): extend `--json` to the remaining
  human-output commands (init / sync / doctor) as a single sweep.

## [1.22.0] — 2026-06-03

### Added

- **(trace) `eidolons trace cost|otel`** — the ECL telemetry/cost spine (roadmap #4).
  ECL envelopes carry a `trace` block + `context_delta.token_budget`/`tokens_used`,
  but nothing consumed them — they were write-only disk provenance (the largest
  standing D3 debt: prime-directives demands telemetry sinks + budget-exhaustion
  control). This reads them:
  - **`eidolons trace cost <path...> [--budget N]`** — per-Eidolon token-attribution
    ledger across a hand-off chain (by producer / `from.eidolon`), with a
    **budget-exhaustion abort** (exit 3 when total `tokens_used` > N). `--json`.
  - **`eidolons trace otel <path...>`** — emits **OpenTelemetry GenAI-convention**
    spans (`gen_ai.operation.name=invoke_agent`, `gen_ai.agent.name`,
    `gen_ai.request.model`, `gen_ai.usage.output_tokens`, …) on stdout — pipe to
    any OTel collector/backend. The nexus **bundles none** (BUILD the mapping,
    BUY/delegate the backend). The convention version is pinned (`--otel-version`,
    default 1.30.0; the spec is [Development]/experimental).

  `<path>` is a junction thread dir (recursed for `*.envelope.json`) or envelope
  files; deterministic, no LLM. Token figures are **self-reported estimates**
  (R2-02), not audited spend, and labelled as such. This per-step token attribution
  is the prerequisite for the honest budget-matched benchmarking the eval harness
  (roadmap #7) needs. Tests: `cli/tests/trace.bats` (10). Follow-up: consult the
  ledger from `eidolons run` for a kernel-level budget abort; share the trace-read
  with the #5 `trace show/graph/verify` reader.

## [1.21.0] — 2026-06-03

### Added

- **(doctor) D7 — ACI boundary conformance gate** + the `roster/aci.yaml` contract
  (roadmap #3). Codifies the SWE-agent ACI rubric (Yang et al., NeurIPS 2024 —
  *interface design, not the model, drives agent performance*; the strongest
  peer-reviewed item in the frontier dossier, R8-02) as a mechanical
  `eidolons doctor --deep` gate. For each installed Eidolon, D7 verifies its roster
  security block (the read/write/network boundary) matches its capability class's
  contract: read-only-by-construction classes MUST NOT declare `writes_repo:true`,
  the reasoner MUST be tool-less (`reads_repo`/`writes_repo`/`reads_network` all
  false), no class reads the network (universal invariant), and the memory class is
  exempt (MCP-mediated). This makes the read/write boundary an **enforced** invariant
  (Prime Directive D3 — mechanical-over-prompt), closing the gap where D10 ("doctor
  verifies security claims") was declared but never actually checked. The finer ACI
  primitives (paginated viewer, match-only search, lint-gated edits, success-on-empty
  feedback) are documented as the **layer-2 rubric** each Eidolon repo / atlas-aci
  must satisfy. Adds `schemas/aci.schema.json`. Tests: `cli/tests/aci.bats` (7); the
  shipped roster is verified ACI-clean.

## [1.20.0] — 2026-06-03

### Added

- **(verify-envelope) `eidolons verify-envelope <envelope.json>`** — the mechanical
  ECL hand-off integrity gate (roadmap #2). A deterministic, non-LLM SHA-256
  verifier (R3-09: a shasum compare, never a judging Eidolon): recomputes the
  payload hash and compares it to the envelope's integrity tag. Eidolon-agnostic —
  any receiver (or the orchestrator) runs the SAME gate, making verification
  **symmetric** instead of APIVR-only. Staged **warn|block** modes (default `warn`
  per the ECL v1.0 opt-in P0; flip via `EIDOLONS_ECL_VERIFY_MODE=block`); `block`
  enforces ECL §6.2.2 "receiver SHALL NOT process on integrity mismatch" (exit 3).
  Verdicts: pass/tamper/inconsistent/unverifiable/missing_payload/malformed; honors
  the parent-fills-SHA pattern (placeholder → unverifiable, never a hard fail);
  `--trace` appends a verify_pass/verify_fail JSONL event; `--json` for the verdict.
- **(run) `eidolons run --verify <envelope> [--verify-block]`** — wires the gate in
  as a **pre-step**: verify the incoming hand-off BEFORE routing. Block mode refuses
  to route a tampered hand-off (exit 3); warn mode records `incoming_verify` on the
  routing artifact and proceeds.

### Notes

- Reconciles gap **V3**: an envelope's `envelope_version: "2.0"` is the WIRE format,
  the ECL spec is at v1.0, and `artifact.schema_version` is the ARTIFACT schema —
  three distinct layers, not a contradiction. Tests: `cli/tests/verify_envelope.bats`
  (15). Follow-up (layer-2): distribute a thin symmetric verify-incoming skill that
  calls this verb to all 6 member repos, replacing apivr-verify-incoming's
  warn-only, LLM-interpreted check.

## [1.19.0] — 2026-06-03

### Added

- forge v1.7.0 published in the roster with release integrity metadata.
- idg v1.6.0 published in the roster with release integrity metadata.
- apivr v3.5.0 published in the roster with release integrity metadata.
- spectra v4.7.0 published in the roster with release integrity metadata.
- atlas v1.10.0 published in the roster with release integrity metadata.
- **(run) `eidolons run "<prompt>"`** — the mechanical routing kernel. Converts
  the cortex Dispatch Protocol (EIDOLONS.md Steps 1–5) from host-LLM-interpreted
  prose into a deterministic, table-driven decision over a new machine-readable
  `roster/routing.yaml` (sibling to `index.yaml`/`mcps.yaml`). No LLM, no eval
  (I-C2), bash 3.2 safe. Word-boundary trigger matching (so "map" never matches
  "flowmap", "patch" never "dispatch"); mechanically enforces refusal
  immutability (a named/top Eidolon that would refuse never dispatches — it
  reroutes to a capable peer), the τ thresholds, chain-template selection, and
  **TRANCE-never-default** (the trance tier requires a complexity flag AND a
  stakes flag, never automatic). Same prompt + same routing data ⇒ byte-identical
  artifact (I-C6). Flags: `--json`, `--explain`, `--surface-files/-modules N`,
  `--trance`, `--prior-failure`. This is the team's own D3 directive
  (mechanical-over-prompt) finally applied to the orchestration layer it most
  violated. Acceptance-anchored to `methodology/cortex/validation-gates.md`
  V1–V14 (`cli/tests/run.bats`, 16 tests). Adds `schemas/routing.schema.json`.
  Follow-ups (not in this change): generate the EIDOLONS.md descriptor table
  FROM `routing.yaml` + a `doctor --deep` drift-parity gate; richer NL classify.

## [1.18.0] — 2026-06-02

### Added

- **(mcp) `eidolons mcp use <name>@<ver>`** — switch an installed MCP to any
  catalogue-published version, up or down. Downgrades are allowed (it is the
  sanctioned "put me on exactly this version" verb). Requires an explicit
  `@<ver>`; delegates to `mcp install --force` after validation, so it rewrites
  both `eidolons.mcp.lock` and the `.mcp.json` wiring. No-op (byte-identical
  lockfile) when already on the target version.
- **(mcp) `eidolons mcp upgrade <name>@<ver>`** — the `upgrade` verb now accepts
  an explicit target version for a forward move. Downgrades are rejected and
  point the user at `eidolons mcp use`. Bare `upgrade [<name>|--all]` is
  unchanged (still chases catalogue `pins.stable`). `--all` combined with an
  explicit `@<ver>` is a usage error.
- **(mcp) `mcp_assert_version_published`** — both switch flows reject any version
  not published in `roster/mcps.yaml` under `versions.releases.<ver>`, with an
  actionable error that lists the published versions and points at a roster bump.
  This keeps the nexus the single source of `oci-digest` truth — no consumer can
  pin a version the catalogue has not blessed.
- **(roster) atlas-aci 0.2.3** — published in the MCP catalogue (multi-arch
  index digest pinned; `pins.stable`/`latest` advanced from 0.2.2). Adds Rust
  support. With this bump, `eidolons mcp use atlas-aci@0.2.3` switches a 0.2.2
  install to 0.2.3 in one command.

### Fixed

- **(mcp) `eidolons mcp use` dispatch** — the top-level `cli/eidolons` mcp
  sub-command allowlist now includes `use` (previously only the inner
  `cli/src/mcp.sh` dispatcher knew the verb, so `eidolons mcp use …` fell through
  to "Unknown mcp subcommand").

## [1.17.1] — 2026-06-02

### Added
- vigil v1.4.1 published in the roster with release integrity metadata.
- atlas v1.9.1 published in the roster with release integrity metadata.
- roster-health CI now runs each shipped Eidolon's `install.sh --non-interactive`
  against a temp target, gating the per-Eidolon `agent.md` ≤1000-token P0 budget
  (and the install-layout sweep) before a version can pass health checks. This
  closes the hole that let atlas v1.9.0 / vigil v1.4.0 ship an over-budget
  `agent.md` — `--help` and EIIS conformance never exercise that gate.

## [1.17.0] — 2026-06-02

### Added

- **(nexus) `eidolons nexus` command family** — three subcommands for the roster channel:
  - `eidolons nexus refresh [--quiet]` — force a path-restricted roster data refresh now.
  - `eidolons nexus channel [<ref>]` — get or set the roster channel (`main` | `stable` | `<tag>` | `<sha>` | `<branch>`). `stable` is a magic token that resolves to the latest release tag at fetch time.
  - `eidolons nexus status` — read-only split report: CLI version/ref (`.install_ref`) vs roster channel/effective ref/freshness (`.roster_ref`).
- **(nexus) Path-restricted `nexus_refresh`** — replaces `git reset --hard FETCH_HEAD` with a per-path checkout loop that updates ONLY the data layer (`roster/`, `EIDOLONS.md`, `methodology/cortex/`). CLI code (`cli/`, `schemas/`, `VERSION`) stays pinned at the installed tag, closing the "roster frozen at CLI tag" bug that caused `eidolons mcp install crystalium` to resolve against a stale 1.2.0 (amd64-only) catalogue on Apple Silicon even though `main` carried 1.2.1 (multi-arch).
- **(mcp) `nexus_refresh` wired into `mcp install` and `mcp upgrade`** — catalogue bumps on the roster channel are now picked up automatically before version/kind resolution.
- **(doctor) Roster-freshness probe** — new non-fatal section ("Roster freshness") in `eidolons doctor`: warns when the local cache is behind the channel (`eidolons nexus refresh` hint), passes when fresh, and skips informally when offline or in local-checkout mode. Never increments ERRORS.

### Changed

- **(nexus) `upgrade self` dirty-guard tolerates refresh-induced drift** — `_nexus_is_dirty` now excludes the three refresh-managed data paths (`roster`, `EIDOLONS.md`, `methodology/cortex`) via git pathspec negation (`:!<path>`). A previous `eidolons sync` (which refreshes the roster) no longer poisons the next `upgrade self` into requiring `--force`. Genuine CLI-code edits still trip the guard.
- **(install) `install.sh` writes a non-empty default `.roster_ref`** — was writing an empty file when `EIDOLONS_ROSTER_REF` was unset; now defaults to `main`.
- **(nexus) `.roster_ref` preserved across `upgrade self`** — the fresh `nexus.new` clone now receives a copy of the old `.roster_ref` before the atomic swap, so a frozen channel (e.g. `v1.5.0`) survives self-upgrades instead of being silently dropped.

### Notes

- The "CLI pinned / roster floats / SHAs still verified" model: the CLI version is controlled by `eidolons upgrade self` (`.install_ref`). Roster data tracks `.roster_ref` (default: `main`). Per-member integrity (commit/tree/archive SHA) is still verified at install/upgrade — floating the catalogue changes *which* pins are visible, never their verification. Users who need a frozen catalogue run `eidolons nexus channel stable` or `eidolons nexus channel <tag>`.

## [1.16.1] — 2026-06-02

### Added
- crystalium v1.2.1 published in the roster with release integrity metadata.

### Changed

- **(roster) crystalium re-pinned to 1.2.1 — multi-arch image.** The 1.2.0 GHCR image was `linux/amd64`-only, so `eidolons mcp install crystalium` failed on Apple Silicon (arm64) with "no matching manifest for linux/arm64/v8". crystalium v1.2.1 publishes a multi-arch index (amd64 + arm64); `roster/mcps.yaml` now pins `sha256:d8da22cb…` and `roster/index.yaml` tracks 1.2.1.

### Fixed

- **(mcp) `mcp pull`/`install` now surface docker's actual error on a failed pull.** Previously the driver discarded docker's stderr and printed a generic "registry outage / network / air-gap" message — which hid the real cause (e.g. a single-arch image with "no matching manifest for <arch>") and sent users down the wrong path. The failure now prints docker's reported error plus the host architecture.

## [1.16.0] — 2026-06-02

### Added

- **(mcp) Generic `eidolons mcp pull <name>` command** — catalogue-pin-driven OCI image fetch for any `kind=oci-image` MCP (atlas-aci, crystalium, future additions). Idempotent no-op when image is already present. Supports `--image-digest` override, `--build-locally` (gated to MCPs that declare `source.build`), and `--git-ref`. Replaces the atlas-aci-only pull path with a unified generic driver (`mcp_driver_oci_image_pull` in `lib_mcp.sh`).
- **(mcp) `eidolons mcp images` inventory command** — status table (and `--json` array) across all `oci-image` MCPs: NAME / IMAGE / PRESENT / LOCAL-digest / PINNED-digest / DRIFT / SIZE. Drift = LOCAL ≠ PINNED (catalogue is the authority). Docker absence surfaces as `(n/a)` cells; always exits 0. Junction (binary) is omitted.
- **(mcp) `--no-pull` flag on `install` and `upgrade`** — suppresses auto-pull for air-gap environments; absent image aborts with a name-aware message. Accepted and silently ignored for `kind=binary` (junction).
- **(mcp) Additive optional `source.build` block in `roster/mcps.yaml` and `schemas/mcp-catalogue.schema.json`** — presence gates `--build-locally`; atlas-aci declares it (buildable), crystalium does not (pull-only). `make schema` stays green (block is optional, no `required` change).

### Changed

- **(mcp) Auto-pull on `install` and `upgrade` for oci-image MCPs** — `eidolons mcp install crystalium` now auto-pulls the pinned image when missing, instead of aborting. Fixes the crystalium install pain point. Ordering invariant: auto-pull fires before `.mcp.json` wiring. atlas-aci install branch also honors auto-pull.
- **(mcp) `mcp_driver_oci_image_refresh` is now MCP-agnostic** — previously hardcoded to shell out to `mcp_atlas_aci_pull.sh`, which silently failed for `mcp refresh crystalium`. Now routes through `mcp_driver_oci_image_pull NAME --image-digest <locked>`. Fixes a latent crystalium refresh bug.
- **(mcp) `mcp_refresh.sh --image-digest` override now MCP-agnostic** — the `--image-digest` path in `mcp_refresh.sh` previously hardcoded `mcp_atlas_aci_pull.sh`; now routes through the generic pull driver.
- **(mcp) `eidolons mcp atlas-aci pull` alias re-pointed** (OQ-4) — previously forwarded to `mcp refresh atlas-aci` (lockfile-driven semantics); now forwards to `mcp pull atlas-aci` (catalogue-pin-driven semantics). One DEPRECATED line still emitted; `EIDOLONS_SUPPRESS_DEPRECATED=1` still suppresses it. Scripted callers relying on lockfile-driven semantics should migrate to `eidolons mcp refresh atlas-aci`.
- **(mcp) `mcp_atlas_aci_pull.sh` is now a thin wrapper** (OQ-1.A) — all pull logic consolidated in `mcp_driver_oci_image_pull` in `lib_mcp.sh`. The P0 `--build-locally` invariant and its source-grep guard (T9 Cases 8–9) are preserved; T9 Case 9 now greps `lib_mcp.sh`.

### Fixed

- **(mcp) Generic oci-image install no longer mis-brands its "image not present" error.** `eidolons mcp install crystalium` previously printed an Atlas-ACI-specific message pointing at `eidolons mcp atlas-aci pull`. The message is now name-aware with the correct `docker pull <image>:<version>` remediation; `atlas_aci_check_image` takes an optional caller-supplied message (default text unchanged for atlas-aci callers).
- **(mcp) `eidolons mcp install` is now genuinely idempotent for oci-image MCPs.** The lockfile no-op comparison is canonicalized (sorted object keys + sorted `hosts_wired`), so a repeat install preserves `installed_at` instead of re-stamping it. The lockfile writer sorts `hosts_wired` on write, which previously defeated the no-op against an insertion-order rebuild — latent across all oci-image MCPs, surfaced as a darwin-green / ubuntu-red idempotency test.

## [1.15.0] — 2026-06-02

### Added

- **(memory) CRYSTALIUM v1.2.0 — the mandatory shared-memory mainframe.** Promotes CRYSTALIUM from an opt-in MCP to the team's always-on memory substrate. Caller-identity unlock: a `CRYSTALIUM_CALLER_TIER=T1` env var (wired into the install template) makes Eidolon-originated MCP calls land at trust tier **T1** instead of the conservative T2 default — which previously *denied* `commit→semantic`, `plan_checkpoint`, `plan_replan`, and `execution` writes, leaving Dream consolidation with only thin episodic material. The **ECL `ingest` tool** is now the symbiotic write-spine (each hand-off envelope becomes a T1 memory record, provenance + MIN-trust preserved) and is added to the `roster/mcps.yaml` tool surface (8 tools). Cortex: the always-loaded `EIDOLONS.md` memory protocol is expanded (recall → ingest → commit → session_end + a T0/T1/T3 tier map), with a new on-demand `methodology/cortex/memory-protocol.md` deep table (full surface, layer×tier matrix, Dream triggers/knobs, plan checkpoints, skill admission, forgetting, ECL→ingest mapping) mirrored by `eidolons sync`. Roster pinned to `1.2.0` in both `roster/index.yaml` and `roster/mcps.yaml` (image digest `sha256:84d450ed…`), with a new `cli/src/check_roster_mcp_skew.sh` CI guard so the two files can never drift again, and a `cli/src/stage_mcp_digest.sh` helper that resolves + pins a published OCI index digest. Nexus PRs #210 / #211 / #212.
- **(memory) Team-wide memory pipelines — all six Eidolons embed the protocol in their own methodology.** The cortex mandate is now hardened per-member: every Eidolon's skill text drives `recall` at mission intake (`layers=[semantic, episodic, procedural]`) and `ingest` of its terminal ECL envelope at T1, then `session_end` (Dream trigger), with a graceful-skip contract that falls back to standalone behaviour when CRYSTALIUM is absent (EIIS conformance preserved). Per-cycle extensions: **FORGE** writes `plan_checkpoint`/`plan_replan` during deliberation; **VIGIL** commits corroborated debugging patterns to procedural/semantic in its Learn phase; **APIVR-Δ** uses the full tool surface (incl. `skill_invoke`) and **reconciles its existing local Reflexion store** (`agents/memories/*.md`) as a CRYSTALIUM-primary / local-fallback model — never writing both, with Dream replacing its manual consolidation. Members published in this campaign: **atlas 1.9.0, spectra 4.6.0, apivr 3.4.0, idg 1.5.0, forge 1.6.0, vigil 1.4.0** — each released through the nexus reusable template (attestation-verified) and intaked with full release-integrity metadata. Nexus PRs #213–#218.
- apivr v3.4.0 published in the roster with release integrity metadata.
- vigil v1.4.0 published in the roster with release integrity metadata.
- forge v1.6.0 published in the roster with release integrity metadata.
- idg v1.5.0 published in the roster with release integrity metadata.
- spectra v4.6.0 published in the roster with release integrity metadata.
- atlas v1.9.0 published in the roster with release integrity metadata.
- crystalium v1.2.0 published in the roster with release integrity metadata.

### Changed

- **(mcp) The `oci-image` install driver is now generic and multi-MCP-safe.** Previously hard-coded to atlas-aci, it `sed`-overwrote `.mcp.json` (clobbering sibling servers) and never substituted `__HOME__` — so `eidolons mcp install crystalium` could not coexist with atlas-aci. The driver now renders the catalogue-declared template (substituting `__HOME__`/`__PROJECT_SLUG__`/`__IMAGE_DIGEST__`) and **jq-merges** the server entry, preserving all sibling entries and staying byte-idempotent across re-runs. atlas-aci's fail-closed `--force` guard is retained but made entry-aware (refuses only when its own entry already exists; merges otherwise). Bash 3.2-safe.
- **(ci) Roster Intake's attestation signer-workflow is now member-declared.** The intake pinned `--signer-workflow` to the nexus reusable release template, which only matches source-installed Eidolons that release *through* it. OCI-distributed members (CRYSTALIUM) ship their own canonical release pipeline and sign with their own workflow identity; the intake now reads an optional `release.signer_workflow` from the member's roster entry (joined to `source.repo`) and falls back to the nexus template otherwise — a second legitimate trust anchor, not a relaxation.

## [1.14.0] — 2026-06-01

### Changed

- **(cortex) Delegation through the Eidolons pipeline is now the DEFAULT operating mode when the cortex is wired into a host.** `EIDOLONS.md` gains a new "Default operating mode — delegate by default" paragraph at the top of the `## Dispatch Protocol (always-loaded)` section: every non-trivial request routes through Steps 1–5 and the orchestrator delegates to Eidolon role(s) without implementing, speccing, or scouting directly; direct answers are reserved for trivial, conversational, or single-fact prompts only. The `CORTEX_BLOCK` injected into host docs by `cli/src/sync.sh` is updated to the same effect — the injected block now leads with a **Default operating mode** paragraph stating that routing through the pipeline is mandatory-unless-trivial, not opt-in. The `standard` tier remains the default tier; the TRANCE escalation tier is unchanged — still gated behind both a complexity flag and a stakes flag, never automatic. `cli/tests/cortex.bats` updated in lockstep: the inline CORTEX_BLOCK duplicate is byte-identical to the new `sync.sh` block, and a new assertion (`cortex: injection — block declares delegate-by-default operating mode`) locks the wording in regression.
- **(mcp) Junction wiring is now transport-only — `mcp__junction__*` is no longer injected into any agent's `tools:` allowlist.** Keystone reinterpretation of `grants_to_eidolons: all`: for junction it means transport-*eligibility* (the parent/orchestration layer may dispatch an Eidolon's emitted ECL envelope over the junction bus), not allowlist-*injection*. This keeps reasoning-only FORGE (`tools: none`) and read-only ATLAS/VIGIL role-pure while still routing their hand-offs through junction when present. Implemented via a new `wiring_mode: transport` catalogue field that makes `mcp_wiring_grant_targets` (`cli/src/lib_mcp_wiring.sh`) return zero agent-file targets for junction; `roster/mcps.yaml` `catalogue_version` 1.1 → 1.2 (additive). Contrast: atlas-aci remains an in-agent capability and is still patched into ATLAS's allowlist. Inverts `cli/tests/mcp_wiring.bats` W1.1–W1.3 (previously asserted injection). Decision rubrics + GIVEN/WHEN/THEN: `.spectra/plans/2026-06-01-agent-tools-junction-bus-spec.md`.
- **(docs) `atlas aci install` → `atlas aci wire` across every nexus-side consumer surface (ATLAS v1.8.0 rollout).** Flips `README.md`, `docs/atlas-aci.md`, `docs/cli-reference.md`, the frozen spec-traceability artefact under `docs/specs/atlas-aci-artifacts/`, and the 33 `run_aci --install` invocations across its bats helper suite. The `--container` and `--runtime` flag forms are replaced with the positional runtime (`atlas aci wire [docker|podman]`; absent = host mode). Decision rubrics and GIVEN/WHEN/THEN stories: `.spectra/plans/2026-05-27-atlas-aci-ux-fixes-spec.md` §5.1, §5.2. PR #199 (downstream of upstream `Rynaro/ATLAS#35`).
- **(test) `cli/tests/doctor.bats` D-T3.1–D-T3.5 + D-T-WIRE active.** PR #199 flipped D-T3.3's pinned-string assertion from `install` to `wire` and seeded `D-T-WIRE` as a skip-pending tracking marker. PR #201 re-introduced the UID/GID + bind-path probes (see Added below) and removed every skip in the family — the wire hint is now emitted live by the no-`-u` warn.

### Added

- **CRYSTALIUM — seventh roster member (shared memory substrate).** New entry in `roster/index.yaml` with `capability_class: memory`, methodology `CRYSTALIUM v1.0` (cycle `recall→commit→consolidate→forget`), source `Rynaro/CRYSTALIUM`, shipped version `1.0.0` with full release-integrity metadata (commit `459d222`, tree `77acbeb`, `github_attestation: true`). A four-layer memory substrate (`Episodic/Semantic/Procedural/Execution`) with tier-gated writes, hybrid recall, Dream consolidation, and principled forgetting; bidirectional hand-offs with all six pipeline members (`atlas, spectra, apivr, idg, forge, vigil`). PRs #203 / #204.
- **CRYSTALIUM MCP catalogue entry + nexus wiring.** New MCP in `roster/mcps.yaml` with `kind: oci-image`, `grants_to_eidolons: all`, exposing `mcp__crystalium__*` (`recall, commit, update, skill_invoke, plan_checkpoint, plan_replan, session_end`). Source image `ghcr.io/rynaro/crystalium` `0.1.0` (digest `sha256:f524654…`, released 2026-05-28); host-wiring template `cli/templates/mcp/crystalium.mcp.json.tmpl`. Wired into the nexus alongside the always-loaded `EIDOLONS.md` cortex memory protocol (append-only, `grants_to_eidolons: all`). PR #202.
- **Junction `.mcp.json` server registration — closes "junction ignored by default".** The `kind: binary` driver installed the junction binary but never wrote a `.mcp.json` server entry (no template existed), so the MCP server was never registered and `mcp__junction__*` tools never existed at runtime. New `cli/templates/mcp/junction.mcp.json.tmpl` (stdio server entry, `__HOME__`-style data-only substitution mirroring `atlas-aci.mcp.json.tmpl`) plus `_mcp_binary_merge_mcp_json` in `cli/src/lib_mcp.sh` — a `jq` merge-not-clobber that preserves a pre-existing atlas-aci entry and all sibling servers, is byte-idempotent across re-runs, gates registration on binary-present (never registers a server pointing at an absent binary), and is bash-3.2-safe. Wired on both the fresh-install and already-installed branches; uninstall removes the entry. Reaches every host vendor via project-level `.mcp.json` (no per-agent edits). New tests: `cli/tests/mcp_install.bats` T7-G2/G2b/G3/G3b/G3c and `cli/tests/mcp_wiring.bats` T7-G1/G4.
- **`methodology/cortex/handoff-graph.md` hand-off transport policy + ATLAS MCP-first convention.** When junction is registered, the parent dispatches emitted ECL envelopes over the junction bus; ECL on-disk envelopes remain the wire-format/fallback. ATLAS prefers `mcp__atlas_aci__*` for structural reads when atlas-aci is present (native `Read/Grep/Glob` fallback). Deep-reference table only — `EIDOLONS.md` (≤900-token always-loaded cortex) is untouched.
- **`wiring_mode` enum in `schemas/mcp-catalogue.schema.json`** (additive; `catalogue_version` 1.1 → 1.2). Value `transport` marks a bus-style MCP whose grant confers transport-eligibility rather than per-agent tool exposure.
- **atlas v1.8.0 in `roster/index.yaml` with full release-integrity metadata** (commit `c8ee194`, tree `8da807f`, archive `dbc353fb…`, github-attestation verified). Intaked via PR #198 from the `Release ATLAS v1.8.0` workflow_dispatch — no hand-tagging, no hand-edited integrity fields. Upstream diff: 19 files, +947/-263 (`commands/aci.sh` rewrite, four new bats files, mechanical sweep of nine existing test files).
- **`docs/specs/atlas-aci-artifacts/commands/aci.sh` wholesale-replaced with the merged ATLAS v1.8.0 source** so the frozen spec artefact tracks the live upstream. New `T-NX-WIRE-RT` test in `docs/specs/atlas-aci-artifacts/tests/operational.bats` asserts the positional runtime flows through the helper. PR #199.
- **`_mcp_driver_oci_uid_bind_probes` in `cli/src/lib_mcp.sh`** — UID/GID + bind-path probes that were lifted out of `doctor.sh` during the MCP-store migration. The no-`-u` warn line includes the `eidolons atlas aci wire` hint (ATLAS v1.8.0 rename). Reused by both `mcp_driver_oci_image_health` (via the MCP lockfile path) and the new doctor Check 7b. PR #201.
- **Doctor Check 7b** (`cli/src/doctor.sh`) — reads `.mcp.json` directly (independent of `eidolons.mcp.lock`) so probe coverage is reachable even when atlas-aci isn't tracked in the lockfile. `err`-level probe lines increment ERRORS (non-zero exit); `warn`-level lines print a yellow advisory without affecting exit code. PR #201.
- **`cli/tests/mcp_health.bats`** — five new tests cover the UID/bind probe surface end-to-end via `eidolons mcp health atlas-aci` (matching UID, mismatch, no-flag, missing bind path, absent `.mcp.json`). PR #201.
- vigil v1.3.2 published in the roster with release integrity metadata.
- forge v1.5.2 published in the roster with release integrity metadata.
- idg v1.4.2 published in the roster with release integrity metadata.
- apivr v3.3.1 published in the roster with release integrity metadata.
- spectra v4.5.2 published in the roster with release integrity metadata.
- atlas v1.7.2 published in the roster with release integrity metadata.

## [1.13.4] — 2026-05-27

### Fixed

- Backfill helper now also adds `.roster_ref` (and other sidecar files) to
  `.gitignore`. Pre-v1.11.0 installs no longer trip `eidolons upgrade
  self`'s dirty-tree check after backfill (was: needed --force; now: clean).
  `nexus_ensure_roster_ref` calls the new `nexus_ensure_gitignore_sidecar`
  helper for all four sidecars (`.install_date`, `.install_ref`,
  `.install_commit`, `.roster_ref`) — idempotent, no-op when entries
  already present.

## [1.13.3] — 2026-05-27

### Fixed

- Auto-backfill `.roster_ref` for installs predating v1.11.0. Users who
  upgraded into v1.11.0+ from older nexus (or ran `upgrade self` before
  v1.11.0 existed) didn't have the file on disk; `nexus_refresh()` fell
  back to `.install_ref` (the install tag) and the cache never tracked
  main. Now `nexus_refresh()` and `upgrade self` both ensure the file
  exists, defaulting to `main` (or `$EIDOLONS_ROSTER_REF` if set).

## [1.13.2] — 2026-05-27

### Fixed

- `eidolons canary --list` now distinguishes parseable missions (✓) from
  legacy-format files (⚠) and no-file (·). Summary line counts all three states.

## [1.13.1] - 2026-05-26

### Fixed

- `eidolons doctor --deep` methodology remedy message now points at real commands (was suggesting non-existent `--force` flag on `eidolons sync` and `eidolons add`). Corrected to `eidolons sync` (re-installs each member) and `eidolons remove <name> && eidolons add <name>`. Same invalid flag references scrubbed from dispatch-freshness error messages, `lib.sh` SPEC.md warning, `verify-release` help text and runtime footer, and `docs/cli-reference.md`.

## [1.13.0] - 2026-05-26

### Added

- **(feat) `eidolons canary` — Layer 3 methodology integrity (behavioral smoke).** New subcommand that bridges prompt-print → manual-run → validate-from-file for human-in-the-loop behavioral verification of installed Eidolons. Three modes: **prompt** (`eidolons canary <name>`) prints the canary mission prompt + expected output shape + validation criteria from `evals/canary-missions.md` in the per-version cache; **validate** (`eidolons canary <name> --validate <file>`) checks a saved LLM response against the mission's structured criteria (PASS/FAIL/INCONCLUSIVE per criterion); **list** (`eidolons canary --list`) scans the cache and reports which Eidolons have canary missions authored. Layer 3 of the three-layer integrity guarantee (Layer 1 = `doctor --deep` D4; Layer 2 = `verify-release`; Layer 3 = `canary`).
- **(feat) Validation DSL** — four verbs (`contain heading`, `contain phrase`, `mention paths`, `have token count between X and Y`) × two severities (`MUST` = FAIL on mismatch; `SHOULD` = INCONCLUSIVE on mismatch). Unrecognized criterion lines → INCONCLUSIVE (permissive while format settles across Eidolons). Missing `evals/canary-missions.md` → soft warn + exit 0 (not a failure).
- **(feat) `--mission <id>`, `--json`, `--list`, `--validate <file>` flags.** `--json` emits machine-readable output with `schema_version: "1.0"` on every emission. `--mission` selects a non-default mission by ID. Exit codes: 0 = success/INCONCLUSIVE-only; 1 = ≥1 FAIL criterion; 2 = misuse.
- **(test) `cli/tests/canary.bats` — 12 tests (CAN-1..CAN-12)** covering prompt mode, missing missions (soft), unknown name, all-PASS, MUST FAIL, SHOULD downgrade, empty file, mission selection, unknown mission ID, list mode, JSON schema, and unrecognized-criterion INCONCLUSIVE.

### Changed

- **`cli/eidolons` dispatcher** — adds `canary)` case after `verify-release`. One usage line added under `Commands:`.
- **`docs/cli-reference.md`** — new `canary` section documenting all three modes, flags, validation DSL grammar, and JSON schema.

### Notes

- No EIIS change. No per-Eidolon repo change. `evals/canary-missions.md` is convention-only for v1.13.0; promoted to EIIS contract after multi-Eidolon convergence.
- 5 of 6 Eidolons have authored canary missions; VIGIL missions are a follow-up (handled gracefully as soft-missing).
- vigil v1.3.1 published in the roster with release integrity metadata.

## [1.12.0] - 2026-05-26

### Added

- **(feat) `eidolons verify-release` — Layer 2 methodology integrity (functional re-derivation).** New subcommand that catches drift between a consumer's installed `.eidolons/<name>/` tree and what a fresh install of the pinned upstream version would produce today. For each Eidolon in `eidolons.lock`, runs its `install.sh` into a temp directory and SHA-256 diffs the trees. Reports OK / DIFFER / MISSING / EXTRA per file (`install.manifest.json` excluded — timestamp drift expected). Catches: local tampering after install, mid-install corruption that fooled `doctor --deep` D4, accidentally deleted files, and files added under `.eidolons/<name>/` that aren't part of the install. Layer 2 of the three-layer integrity guarantee (Layer 1 = `doctor --deep` D4 shipped v1.11.0; Layer 3 = `eidolons canary` scheduled v1.13.0).
- **(feat) `--eidolon NAME` (repeatable), `--strict`, `--no-fetch`, `--json` flags.** Default invocation verifies all members in lock and exits 0 even on drift (WARN-only). `--strict` exits 1 on any drift (CI gate). `--no-fetch` uses cache only (offline). `--json` emits machine-readable report.
- **(test) `cli/tests/verify_release.bats` — 12 tests (VR-1..VR-12)** covering OK, drift, missing, extra, single-eidolon scoping, `--strict` exit, `--no-fetch` cache miss, and `--json` schema shape.

### Changed

- **`cli/eidolons` dispatcher** — adds `verify-release` case alongside the existing `verify` case. The legacy `verify` subcommand (lock-vs-roster check) is unchanged.
- **`docs/cli-reference.md`** — new section documenting `verify-release`.

### Notes

- No EIIS change. No per-Eidolon repo change. No release-time artifact added. Layer 2 is implemented entirely in nexus by re-running existing per-Eidolon installers.
- spectra v4.5.1 published in the roster with release integrity metadata.
- idg v1.4.1 published in the roster with release integrity metadata.
- forge v1.5.1 published in the roster with release integrity metadata.
- atlas v1.7.1 published in the roster with release integrity metadata.
- vigil v1.3.0 published in the roster with release integrity metadata.
- spectra v4.5.0 published in the roster with release integrity metadata.
- idg v1.4.0 published in the roster with release integrity metadata.
- forge v1.5.0 published in the roster with release integrity metadata.
- atlas v1.7.0 published in the roster with release integrity metadata.
- apivr v3.3.0 published in the roster with release integrity metadata.
- vigil v1.2.1 published in the roster with release integrity metadata.
- spectra v4.4.1 published in the roster with release integrity metadata.
- idg v1.3.1 published in the roster with release integrity metadata.
- forge v1.4.1 published in the roster with release integrity metadata.
- atlas v1.6.1 published in the roster with release integrity metadata.
- apivr v3.2.1 published in the roster with release integrity metadata.
- vigil v1.2.0 published in the roster with release integrity metadata.
- spectra v4.4.0 published in the roster with release integrity metadata.
- idg v1.3.0 published in the roster with release integrity metadata.
- forge v1.4.0 published in the roster with release integrity metadata.
- atlas v1.6.0 published in the roster with release integrity metadata.
- apivr v3.2.0 published in the roster with release integrity metadata.

## [1.11.0] - 2026-05-26

### Added

- **(feat) `eidolons doctor --deep` — Layer 1 methodology integrity gates (D1..D6).** The `--deep` flag appends a new "Methodology integrity" section after the existing 14 fast checks. Six gates run per installed member: D1 — agent.md token budget (≤ 1000 tokens, wc-w × 4/3 heuristic); D2 — agent.md outbound link resolution; D3 — SPEC.md outbound link resolution (the gate that would have caught the v1.4 SPEC.md broken refs); D4 — manifest_sha256 content drift vs `eidolons.lock` (WARN-skip for legacy pre-1.4 entries); D5 — host-vendor agent body contract (must reference agent.md + SPEC.md, zero legacy `<UPPER>.md` refs); D6 — `.claude/skills/<n>-<basename>/SKILL.md` dual-write SHA parity. Checks are read-only and do not mutate `.eidolons/`; methodology fixes require `eidolons sync --force`. Bash 3.2 compatible.
- **(feat) `.roster_ref` sidecar — separate CLI self-pin from roster-refresh target (B1).** `cli/install.sh` now writes `.roster_ref` ← `${EIDOLONS_ROSTER_REF:-main}` alongside the existing `.install_ref`. `nexus_refresh()` reads `.roster_ref` via the new `nexus_roster_ref()` helper (fallback chain: `.roster_ref` → `.install_ref` → skip). This fix ensures `eidolons upgrade self` can rewrite `.install_ref` to a new version tag without corrupting the roster-refresh target.
- **(feat) `EIDOLONS_ROSTER_REF` env var.** Optional override on bootstrap that controls which branch/tag `nexus_refresh` tracks. Common values: `main` (default), a specific branch, or a long-lived tag for offline-pinned shops. Once written to `.roster_ref`, the file is the source of truth; re-running `install.sh` with a different value overwrites.
- **(feat) `nexus_roster_ref()` lib helper (B1 fallback).** New function in `cli/src/lib.sh` with resolution order: `$NEXUS/.roster_ref` → `$NEXUS/.install_ref` → empty string. The fallback preserves v1.10.0 behaviour for consumers who haven't re-bootstrapped through v1.11.0's `install.sh`.
- **(feat) `eidolons upgrade` calls `nexus_refresh` before member resolution (B2).** Inserted at the top of `cli/src/upgrade.sh` (after argument parsing, before helpers). Both mutating upgrade and `--check` now report freshly visible member versions instead of stale cached roster data. Skip-gating is internal to `nexus_refresh` (`EIDOLONS_NEXUS` / `EIDOLONS_SKIP_REFRESH`), so test fixtures and offline CI remain unaffected.
- **(test) `cli/tests/doctor_deep.bats` — 18 tests (DD-1..DD-18)** covering D1-D6 OK+FAIL paths, `--deep` flag parsing, ordering invariant (fast checks before methodology), and read-only gate (doctor does not mutate .eidolons/).
- **(test) `cli/tests/roster_ref.bats` — 9 tests (RR-1..RR-9)** covering install `.roster_ref` write (default + override), `nexus_roster_ref` fallback chain, `upgrade_self` invariant, `nexus_refresh` reads `.roster_ref`, and B2 upgrade/--check refresh.
- **(test) Extensions to `install.bats` (2), `upgrade_self.bats` (1), `cache_freshness.bats` (2)** for full B1 coverage.
- **(lib) Six `deep_check_*` helpers in `cli/src/lib.sh`** (`deep_check_agent_token_budget`, `deep_check_agent_links`, `deep_check_spec_links`, `deep_check_manifest_integrity`, `deep_check_host_agent_body`, `deep_check_skills_dual_write`) plus shared `_deep_check_outbound_links`. All bash 3.2 compatible.

### Changed

- **`nexus_refresh()` reads `.roster_ref` via `nexus_roster_ref()` (B1).** Previously read `.install_ref` directly via `nexus_install_ref()`. Fallback chain preserves exact v1.10.0 behaviour for consumers without `.roster_ref`.
- **`eidolons upgrade` auto-refreshes nexus cache before member resolution (B2).** Previously only `sync` and `init` called `nexus_refresh`; upgrade could report stale versions.
- **`upgrade_self.sh` `.gitignore` sidecar list extended to include `.roster_ref`.** The `.roster_ref` file is excluded from the nexus working tree so `git status` stays clean after install/upgrade.

### Fixed

- **B1: `.install_ref` conflation bug.** After `eidolons upgrade self` rewrote `.install_ref` to a new CLI tag (e.g. `v1.11.0`), subsequent `nexus_refresh` calls fetched that tag instead of `main`, causing consumers to never pick up new roster intakes until another `upgrade self`. Fixed by separating `.roster_ref` from `.install_ref`.
- **B2: `eidolons upgrade` stale-cache bug.** `eidolons upgrade --check` reported "all up-to-date" when the local cached roster was stale, even after a new Eidolon version was published. Fixed by calling `nexus_refresh` at the start of `upgrade.sh`.

## [1.10.0] - 2026-05-26

### Added

- **(feat) `nexus_refresh` — auto-refresh nexus cache on `sync` and `init` (Fix A).** `cli/src/sync.sh` and `cli/src/init.sh` now call `nexus_refresh` before any roster reads. The helper performs a `git fetch --depth 1 origin <ref>` + `reset --hard FETCH_HEAD` against the pinned ref recorded in `$NEXUS/.install_ref`, ensuring the local nexus cache reflects the latest published Eidolon versions without requiring an explicit `eidolons upgrade`. Network failures emit a `warn` and return 0 (non-fatal; stale cache is used). Implemented in `cli/src/lib.sh`. Bash 3.2 compatible.
- **(feat) `EIDOLONS_SKIP_REFRESH=1` opt-out.** Users who need offline-first or deterministic builds can set this env var to disable auto-refresh entirely. Useful in CI environments without outbound network access.
- **(feat) `EIDOLONS_NEXUS=<path>` continues to skip refresh (local-checkout dev pattern preserved).** When `EIDOLONS_NEXUS` is set to a non-empty value, `nexus_refresh` is a no-op — the local checkout is used as-is, enabling test isolation without network access.
- **(feat) Standard `^X.Y.Z` semver caret-range resolution (Fix B).** `cli/src/sync.sh` now resolves member version constraints through `resolve_version_constraint` (new helper in `cli/src/lib.sh`) instead of stripping the constraint prefix. Constraint forms: `^X.Y.Z` (>=base, <(X+1).0.0; `^0.Y.Z` locks minor per npm semantics), `~X.Y.Z` (>=base, <X.(Y+1).0), `=X.Y.Z` or bare `X.Y.Z` (exact pin). The resolver queries the roster's `versions.latest`, `versions.pins.stable`, and `versions.releases` to find the highest satisfying version. Missing roster entries fall back to stripping the operator prefix (legacy compat). Bash 3.2 compatible: no associative arrays, no mapfile.
- **(test) `cli/tests/cache_freshness.bats` — 17 tests (RF-1..7, sync-NEXUS, SC-1..9)** covering: EIDOLONS_NEXUS skip, EIDOLONS_SKIP_REFRESH skip, no-.git skip, absent-.install_ref skip, network-failure warn+0, local-fixture fetch+reset round-trip, empty-EIDOLONS_NEXUS does-not-block, sync integration guard, and all caret/tilde/exact resolver variants including the 0.x semver special-case.

### Changed

- **`eidolons sync` member version resolution.** Previously used naive prefix-stripping (`${version#^}`). Now calls `resolve_version_constraint` for semantic range resolution. Exact pins (`1.0.0`, `=1.0.0`) pass through unchanged; range constraints (`^X.Y.Z`, `~X.Y.Z`) resolve to the highest satisfying version in the roster. Enables seamless rollouts: when a new Eidolon version is published to the roster, `eidolons sync` picks it up automatically on next run without any manifest changes.

## [1.9.0] - 2026-05-25

### Added

- **(feat) Catalogue-driven MCP → Eidolon tool wiring.** Installing an MCP from `roster/mcps.yaml` now automatically grants its tool surface to the relevant installed Eidolons by patching the per-host agent files (`.claude/agents/<name>.md`, `.codex/agents/<name>.md`). Implemented in `cli/src/lib_mcp_wiring.sh` (~900 LOC, Bash 3.2). After `eidolons mcp install junction`, every installed Eidolon (including FORGE) can invoke `mcp__junction__*` tools without manual frontmatter edits. After `eidolons mcp install atlas-aci`, only ATLAS gets `mcp__atlas_aci__*`. (PR #148)
- **(feat) `mcps.yaml` catalogue fields `grants_to_eidolons` and `exposes_tools`.** Catalogue `catalogue_version` bumps `1.0` → `1.1` (additive, back-compat). `grants_to_eidolons` accepts `all` or `[<list>]`; `exposes_tools` declares both a `glob` (e.g. `mcp__junction__*`) and an explicit tool `list`. The schema (`schemas/mcp-catalogue.schema.json`) is updated to declare both as non-required properties — older catalogues remain valid.
- **(feat) Five lifecycle hooks for MCP wiring** — `eidolons mcp install`, `mcp uninstall`, `mcp refresh`, `mcp sync/upgrade`, and project `sync.sh`. The project-sync hook is the load-bearing one: per-Eidolon installers rewrite `.claude/agents/<name>.md` from a heredoc on every sync, so wiring re-applies *after* the member loop. `eidolons add` inherits the wiring re-application via its `exec sync.sh` tail call.
- **(feat) Frontmatter sentinel `x-eidolons-mcp-wired: [<names sorted>]`** in patched agent files. Used for byte-identity idempotency (repeat installs produce no diff) and reversible uninstall (removing the last MCP also removes the sentinel line entirely). Tracked end-to-end via `eidolons.mcp.lock` `hosts_wired[]`.
- **(feat) Per-host patching strategy.** Claude-code (`.claude/agents/*.md`) gets a CSV-append in the `tools:` frontmatter line, including the `tools: none` → `tools: mcp__<name>__*` replacement carve-out for FORGE. Codex (`.codex/agents/*.md`) gets a YAML block-sequence append. Opencode (`.opencode/agents/*.md` — `permission:` model) is a no-op stub for v1.9 (deferred to a follow-up). Cursor has no per-agent permission gate and is intentionally not touched.
- **(test) `cli/tests/mcp_wiring.bats` — 21 tests (W1.1–W10.1)** covering catalogue resolution, target Eidolon enumeration, per-host patch correctness, idempotency (no byte drift on repeat runs), reversibility (unpatch returns the file to its pre-patch SHA), the `tools: none` carve-out, lockfile `hosts_wired[]` round-trip, and the sync.sh re-application invariant.

### Changed

- **`roster/mcps.yaml`** — `junction` declares `grants_to_eidolons: all` and `exposes_tools.{glob, list}`; `atlas-aci` declares `grants_to_eidolons: [atlas]` and `exposes_tools.{glob, list}`. `related_eidolons[]` remains as an editorial hint with distinct semantics (informational vs. machine-driven wiring).

## [1.8.1] - 2026-05-25

### Fixed

- **(fix) `eidolons sync` universal marker-guard across closed vendor set.** The compose-pass marker-guard, previously hardcoded to `AGENTS.md`, now iterates the full closed vendor set (`CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, `.github/copilot-instructions.md`). Vendor files carrying substantive Eidolon content markers (excluding the round-3 `dispatch-pointer` block) are auto-added to `_compose_sources` and hoisted into `EIDOLONS.md`. Fixes the v1.8.0 regression where `CLAUDE.md` retained installer-written blocks under `pointer_targets=[AGENTS.md]` + `shared_dispatch=true` + `hosts.wire=[claude-code]`. (round 5)
- **(fix) `eidolons.lock` `composition.hoisted_from` reflects actual compose sources.** Previously a hardcoded `[CLAUDE.md, AGENTS.md]` literal regardless of input. Now derived from the actual `_compose_sources` list after the universal marker-guard runs. Empty (`[]`) when no sources processed. (round 5)
- **(fix) `EIDOLONS.md` preamble accuracy.** The on-disk preamble previously asserted that vendor files are pointer files. Updated wording: "Vendor files (`CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, `.github/copilot-instructions.md`) may serve as dispatch-pointer surfaces; pointer mapping is governed by `hosts.pointer_targets` in `eidolons.yaml`." (round 5)

### Changed

- **(BREAKING-LIKE, patch-axis) `eidolons init --multi-pointer` now defaults to ON in both interactive and non-interactive modes.** The interactive TTY prompt now defaults to `[Y/n]`. Non-interactive flows that hit AGENTS-precedence (`AGENTS.md` exists, `--shared-dispatch`, or `codex ∈ hosts.wire`) now derive `pointer_targets = AGENTS.md ∪ host-derived-wired-vendor-files` by default. **To preserve v1.8.0 AGENTS-only semantics, pass the new `--no-multi-pointer` flag explicitly.** This is a default flip on a bug-fix axis: v1.8.0's default-N value was the root cause of the `CLAUDE.md` regression. CI scripts that ran `eidolons init --non-interactive --shared-dispatch` and relied on `pointer_targets=[AGENTS.md]` only must add `--no-multi-pointer` to retain the prior behaviour. (round 5)

### Added

- **(feat) `eidolons init --no-multi-pointer` flag.** Explicit opt-out for the default-Y multi-pointer behaviour. When passed, `pointer_targets` stays `[AGENTS.md]` (under AGENTS-precedence). Mutually exclusive with `--multi-pointer` (exit code 2 if both passed). Wired vendor files outside `pointer_targets` still get their content hoisted by the universal marker-guard, but no dispatch-pointer is written to them — they become empty. Doctor Check 14 surfaces this "noisy opt-out" state. (round 5)
- **(feat) Doctor Check 14 — wired vendor file marker drift.** Warn-only by default; `die()` under `hosts.strict=true`. Fires when a vendor file in the closed set has non-dispatch-pointer Eidolon content markers AND its host is in `hosts.wire` AND the file is not in `hosts.pointer_targets`. Remedy text recommends `eidolons init --re-derive --multi-pointer` or `eidolons sync`. (round 5)

### Migration notes (v1.8.0 → v1.8.1)

1. Run `eidolons sync` once — the universal marker-guard hoists installer-written content from `CLAUDE.md`/`GEMINI.md`/`.github/copilot-instructions.md` into `EIDOLONS.md`. Vendor files outside `pointer_targets` lose their substantive markers (but do not yet get a dispatch-pointer).
2. Run `eidolons doctor` — Doctor Check 14 warns about the drift on each affected wired vendor file.
3. Run `eidolons init --re-derive` — updates `hosts.pointer_targets` to include wired vendor files (default-Y multi-pointer). All other manifest fields are preserved.
4. Run `eidolons sync` again — every vendor file in `pointer_targets` now gets a dispatch-pointer block; `EIDOLONS.md` content is unchanged (idempotent).

To preserve v1.8.0 AGENTS-only semantics, pass `--no-multi-pointer` on the `--re-derive` invocation. Doctor Check 14 will continue to warn (informational, not coercive); silence it by accepting the dispatch-pointer mirror or by adding the files to `pointer_targets` manually.

## [1.8.0] - 2026-05-25

### Added
- `eidolons init` now follows an **AGENTS-precedence** rule: if `AGENTS.md` exists on disk, `hosts.shared_dispatch=true`, or `codex ∈ hosts.wire`, `hosts.pointer_targets` is automatically set to `[AGENTS.md]`. Replaces v1.7.0's default-N exclusivity prompt with deterministic derivation. (#TBD round 4)
- New flag `eidolons init --re-derive` — migration tool that re-runs the pointer_targets derivation against an existing manifest, preserving every other field byte-for-byte. Use to upgrade v1.7.0 projects to round-4 semantics.
- New flag `eidolons init --pointer-targets=CSV` — explicit pointer_targets override (bypasses derivation). Warns when `AGENTS.md` exists on disk but isn't in the supplied set.
- New flag `eidolons init --multi-pointer` (also an interactive TTY-prompt fallback, default-N) — when AGENTS-precedence triggers, additionally wires host-derived vendor files (CLAUDE.md, GEMINI.md, etc.) as pointer targets alongside AGENTS.md.
- `eidolons sync` now emits a **sync drift warning** when `AGENTS.md` carries Eidolon content markers but isn't in the active `hosts.pointer_targets`. Remediation: `eidolons init --re-derive`.
- New P0 invariant + bats test `cli/tests/dispatch_pointer_flatness.bats` enforcing flat dispatch-pointer chains (every vendor file points only at `./EIDOLONS.md`; no vendor-to-vendor references).

### Changed
- `compose_eidolons_md` now hoists `AGENTS.md` content whenever `AGENTS.md` carries any Eidolon content marker block (excluding the round-3 `dispatch-pointer` block), regardless of `hosts.pointer_targets` membership. This auto-cleans installer-written AGENTS.md content from `shared_dispatch=true` projects even before the manifest catches up.
- Case-specific init messages now print when AGENTS-precedence triggers: Case A (codex wired) cites EIIS §4.1.0; Case B (non-codex precedence) explains that wired hosts read their primary file only with `--multi-pointer`.

### Migration notes (v1.7.0 → v1.8.0)
1. Run `eidolons sync` once — the marker-guard hoist auto-cleans installer-written `AGENTS.md` content into `EIDOLONS.md`. A loud `warn` line will explain the next step.
2. Run `eidolons init --re-derive` — updates `hosts.pointer_targets` to `[AGENTS.md]` (or per the precedence rule). All other manifest fields are preserved.
3. Run `eidolons sync` again — `AGENTS.md` becomes a thin dispatch-pointer to `./EIDOLONS.md`. The orphan dispatch-pointer block in `CLAUDE.md` (if any) is harmless and may be removed by hand.

### Removed
- The v1.7.0 default-N AGENTS-exclusivity prompt and the multi-vendor `ui_pick_vendors` path in `eidolons init`. Pointer-target selection is now deterministic via derivation + `--pointer-targets` / `--multi-pointer` flags.

## [1.7.0] - 2026-05-25

### Added

- **(feat) `hosts.pointer_targets` manifest field (R3-D4, D5, D12).** New optional array field in `eidolons.yaml` under `hosts.pointer_targets` listing the vendor files that receive the EIDOLONS `dispatch-pointer` block and cortex injection. When absent, defaults to the set derived from `hosts.wire` via the vendor→file mapping table (`claude-code→CLAUDE.md`, `codex/opencode→AGENTS.md`, `gemini→GEMINI.md`, `copilot→.github/copilot-instructions.md`, `cursor→none`). `eidolons init` in interactive mode drives this via a new AGENTS-exclusivity short-circuit + `ui_pick_vendors` multi-vendor picker. `--non-interactive` derives automatically from `hosts.wire`. Persisted to `eidolons.lock` in a new `hosts:` block.

- **(feat) AGENTS-first exclusivity short-circuit + `ui_pick_vendors` (R3-D2).** `eidolons init` in interactive mode detects vendor files on disk, offers an AGENTS.md-exclusivity prompt when `AGENTS.md` is present, then falls through to `ui_pick_vendors` for multi-vendor cases. Letter shortcuts: `c=CLAUDE.md`, `a=AGENTS.md`, `g=GEMINI.md`, `i=.github/copilot-instructions.md`, `A=all`; Enter accepts the host-derived default.

- **(feat) Doctor Check 13 — legacy `<name>-pointer` stub detection (R3-D10).** Warn-only scan of all pointer-target vendor files for `<!-- eidolon:<name>-pointer start -->` markers left by v1.6.0. Excludes the legitimate `dispatch-pointer` block. Remedy text: `eidolons sync`.

### Fixed

- **(fix) Pointer block consolidation — drop `<name>-pointer` stubs (R3-D1).** `compose_eidolons_md` no longer writes `<!-- eidolon:<name>-pointer -->` stubs back into vendor files. Instead, `remove_marker_block "${name}-pointer"` runs per Eidolon per source file during each compose pass, cleaning up v1.6.0-era stubs automatically. The `dispatch-pointer` block remains the sole `./EIDOLONS.md` reference per vendor file.

- **(fix) Newline hygiene in `upsert_marker_block` append mode (R3-D3).** Replaced unconditional `printf '\n%s\n'` with a `tail -c 2 | od -An -c` tail-byte sniffer: appends `\n\n` (empty tail), `\n` (single trailing newline), or nothing (already two trailing newlines). Prevents leading-blank accumulation on repeated appends.

- **(fix) One-time `awk` collapse pass cleans v1.6.0 leading-blank pollution (R3-D9).** `compose_eidolons_md` now calls `collapse_consecutive_blanks` (POSIX awk, `cmp -s` idempotency guard) after the per-member loop per source file, collapsing runs of 3+ newlines to a single blank line.

- **(fix) `apply_dispatch_pointers` driven by `pointer_targets` not constant (R3-D6).** `DISPATCH_POINTER_VENDORS` constant removed; the function now takes `pointer_targets_csv` as its first argument. `sync.sh` resolves this from the manifest (or derives from `hosts.wire`) and passes it explicitly. `AGENTS.md` is a first-class target when present in `pointer_targets`.

## [1.6.0] - 2026-05-24

### Fixed

- **(fix) `export EIDOLONS_VERSION` in dispatcher (R2B-1).** `cli/eidolons` now exports `EIDOLONS_VERSION` after the assignment so `exec`'d subcommand scripts (`init.sh`, `sync.sh`, `upgrade.sh`) read the real nexus version instead of hitting the `${EIDOLONS_VERSION:-1.0.0}` fallback. Fresh `eidolons init` now stamps `eidolons.yaml` and `eidolons.lock` with the actual installed version.

- **(fix) `chmod 0644` after every `mv "$tmp" "$dst"` site (R2B-3).** `cli/src/lib.sh::upsert_marker_block` (rewritten + created branches), `lib.sh::remove_marker_block`, `lib_eidolons_md.sh::compose_eidolons_md`, `sync.sh` LOCK_TMP path, and `sync.sh`/`upgrade.sh` `install.manifest.json` rewrite paths now restore the expected 0644 mode after the `mktemp` → `mv` pattern. `AGENTS.md` (append-only path) was already 0644; no change there.

### Added

- **(feat) `eidolons migrate-stamp` command (R2B-5).** New opt-in verb to rewrite stale version stamps in `eidolons.yaml` (line 2 header comment) and `eidolons.lock` (`eidolons_cli_version:` field) to match the current nexus VERSION. Idempotent; supports `--dry-run`. No git operations — user commits the result. Surfaced by Doctor Check 12.

- **(feat) `eidolons doctor` Check 12 — version-stamp drift detector (R2B-2).** Warns when `eidolons.lock`'s `eidolons_cli_version` (or `eidolons.yaml`'s header comment when the lockfile is absent) does not match the current nexus VERSION. Warn-only (exit code 0); remedy text points to `eidolons migrate-stamp`. Check 12 follows Check 11 (AGENTS.md drift, R2A).

### Chore

- **(chore) Bump `comm.envelope_version` to `"2.0"` across all 6 shipped Eidolons in `roster/index.yaml` (R2B-4).** Eliminates 6 `ECL version mismatch` warn lines per `eidolons sync` run. ECL 2.0 ratification at `Rynaro/eidolons-ecl` is a separate, ongoing concern; this commit documents the wire reality (all 6 Eidolons already ship `ECL_VERSION=2.0`).

- **(chore) Prune empty `.github/` directories after host-leakage path-pattern pass (R2B-6).** `host_prune_path_patterns` in `lib_host_prune.sh` now runs `find "$target" -type d -empty -delete` after the per-file prune loop. Removes empty `.eidolons/<name>/.github/` leftovers (e.g. `atlas`) that the file-only prune missed.

### Added (round 2 features — R2A)

- **(feat) Symmetric `AGENTS.md` hoist into `EIDOLONS.md` (R2A-1).** `compose_eidolons_md`
  now accepts a second arg `sources` (default: `./CLAUDE.md ./AGENTS.md`) and scans
  both files symmetrically. Per-Eidolon content blocks in `AGENTS.md` are hoisted into
  `EIDOLONS.md` and replaced with `<!-- eidolon:<name>-pointer -->` blocks, matching
  the pointer pattern already established for `CLAUDE.md` in v1.5.0. Both source files
  become thin pointer files; `EIDOLONS.md` is the single canonical content surface.
  Lockfile `composition.hoisted_from` updated to `[CLAUDE.md, AGENTS.md]`;
  `composition.agents_md_role` changed to `hoisted`. See SPEC-2026-05-24-INIT-ROUND2A §R2A-1.

- **(feat) Magical init UX — captured installer stdout + compressed banners (R2A-2).**
  New helper `run_installer_captured` in `lib.sh`: at default verbosity, each per-Eidolon
  `install.sh` runs with stdout+stderr captured to a tmpfile. On success the tmpfile is
  silently unlinked; on failure the last 20 lines are re-emitted to stderr prefixed
  `  [name] ` before `ui_failed_card`. Under `--verbose`, installer output passes through
  directly (legacy behaviour). Section banners `FETCH`, `INSTALL`, `LOCK`, `MIRROR`,
  `HOST-WIRE` are now suppressed at default tier (visible under `--verbose` only);
  `DETECT` and `PARTY ROSTER` remain as anchor banners at all tiers. Per-member progress
  lines `[N/M] name@ver — fetched` and `[N/M] name@ver — installing` are emitted before
  the ACQUIRED card. See SPEC-2026-05-24-INIT-ROUND2A §R2A-2.

- **(feat) `eidolons doctor` Check 11 — AGENTS.md drift detector (R2A-3).** Warns when
  `AGENTS.md` contains a substantive `<!-- eidolon:<name> start -->` block (without
  `-pointer` suffix) for any member in the lockfile — this indicates the compose pass
  has not yet run or the installer regressed. Also flags the stale
  `<!-- eidolon:eidolons-md-pointer -->` block from v1.5.0 that is no longer written
  by sync. Warn-only (exit code 0); remedy: `eidolons sync`. See SPEC-2026-05-24-INIT-ROUND2A §R2A-3.

### Removed

- **(breaking-internal) `apply_agents_md_pointer` retired.** The v1.5.0 helper that
  injected a supplementary `<!-- eidolon:eidolons-md-pointer -->` block into `AGENTS.md`
  is deleted. Under v1.6.0 each per-Eidolon block in `AGENTS.md` is hoisted by the
  symmetric compose pass and replaced with a per-member `<name>-pointer` block. Existing
  consumer projects with a leftover `eidolons-md-pointer` block are flagged by doctor
  Check 11; the block is never auto-removed.

## [1.5.0] - 2026-05-24

### Added

- **(feat) `EIDOLONS.md` as canonical content surface (Block 1).** `eidolons sync`
  now runs a composition pass that hoists per-Eidolon `<!-- eidolon:<name> start/end -->`
  blocks out of root `CLAUDE.md` into a new consumer-project-root `EIDOLONS.md`
  (the canonical composition surface). The source blocks in `CLAUDE.md` are replaced
  with thin `<!-- eidolon:<name>-pointer -->` blocks (distinct marker name, idempotency
  key). A short preamble is written to `EIDOLONS.md` on creation. `AGENTS.md` is
  intentionally excluded from the composition pass (Codex/opencode primary surface;
  EIIS v1.1 §4.1.0). New helper: `cli/src/lib_eidolons_md.sh` (`compose_eidolons_md`).
  See SPEC-2026-05-23-INIT-SANITY §B1.

- **(feat) Host-gated dispatch-pointer and cortex injection passes (Blocks 2+3).**
  `apply_dispatch_pointers` now accepts a `hosts_csv` argument and skips vendor files
  whose corresponding host is not in `hosts.wire`. Vendor→host mapping:
  `CLAUDE.md` → `claude-code`, `GEMINI.md` → `gemini`,
  `.github/copilot-instructions.md` → `copilot`. All dispatch-pointer bodies now
  redirect to `./EIDOLONS.md` instead of `./AGENTS.md`. The cortex injection loop in
  `sync.sh` similarly filters on `HOSTS_CSV`; `AGENTS.md` cortex injection is
  special-cased on `codex OR opencode` per EIIS v1.1 §4.1.0. `EIDOLONS_NO_GEMINI=1`
  is deprecated (v1.5.0: honor+warn; v1.6.0: remove — gemini is now host-gated).
  See SPEC-2026-05-23-INIT-SANITY §B2+B3.

- **(feat) `AGENTS.md` supplementary pointer + `eidolons doctor` Check 10 (Blocks 4+5).**
  `apply_agents_md_pointer` injects a `<!-- eidolon:eidolons-md-pointer -->` block into
  `AGENTS.md` after sync (only when `AGENTS.md` already exists; never creates it).
  New `doctor` Check 10 warns when `GEMINI.md` or `.github/copilot-instructions.md`
  exists but its corresponding host is not in `hosts.wire` (upgrade-from-v1.4.x
  leftover detection). Warn-only; no auto-delete.
  See SPEC-2026-05-23-INIT-SANITY §B4+B5.

- **(chore) `eidolons.lock` `composition:` block (Block 6).** `eidolons sync` now
  appends a top-level `composition:` block to `eidolons.lock` recording the
  composition target (`EIDOLONS.md`), hoist sources (`[CLAUDE.md]`), `AGENTS.md`
  role (`canonical-with-pointer`), and schema version (`1`). Additive; no lockfile
  schema version bump required. See SPEC-2026-05-23-INIT-SANITY §B6.

## [1.4.0] - 2026-05-23

### Added
- **(feat) FF-style level-up UX for `eidolons init` / `eidolons sync`.** Per-member output
  becomes an "ACQUIRED" character card (reuses `cli/src/ui/card.sh` primitives + sigils);
  six stage banners (DETECT, FETCH, INSTALL, MIRROR, LOCK, HOST-WIRE) group the formerly
  flat log noise; a final PARTY ROSTER card summarises the post-sync state from
  `eidolons.lock`. Failed installs emit a red `INSTALL FAILED` card and produce non-zero
  exit. New `--quiet`/`--verbose` flags + `EIDOLONS_QUIET`/`EIDOLONS_VERBOSE` env knobs
  on both `init` and `sync`. Idempotent reruns skip the ACQUIRED card (party roster still
  prints). Non-init commands (verify, doctor, upgrade, release, mcp) keep their legacy
  output — the verbosity tier defaults to `verbose` outside the init/sync paths.
  Plain-mode (`EIDOLONS_FANCY=0`) fallback preserved. See SPEC-2026-05-23-INIT-QOL §A2.
- **(feat) Dispatch-pointer marker block in vendor docs.** `eidolons sync` now
  upserts a `<!-- eidolon:dispatch-pointer start/end -->` block into
  `CLAUDE.md`, `GEMINI.md`, and `.github/copilot-instructions.md` regardless of
  the `hosts.shared_dispatch` setting. Each vendor file becomes a thin pointer
  to `./AGENTS.md` (the canonical source of truth) with vendor-specific
  phrasing — `## Eidolons` heading (polite to existing H1s) for Markdown
  vendors, plain prose for Copilot. The dispatch-pointer block coexists with
  the existing cortex block (different marker name, both idempotent). When a
  vendor file pre-exists with non-Eidolons content, one stderr `warn` line
  fires on first append; subsequent syncs rewrite in place silently. Opt-out
  via `EIDOLONS_NO_GEMINI=1` for projects that don't use Gemini. `eidolons
  remove <last>` cleans both the dispatch-pointer and cortex blocks across
  all four vendor surfaces. See SPEC-2026-05-23-INIT-QOL §A1.
- **(feat) `.gitignore` policy for `.eidolons/`.** `eidolons init` now upserts a
  marker-bounded block into the consumer project's `.gitignore` (under
  `# <!-- eidolon:gitignore start/end -->`) that ignores the bulky per-Eidolon
  artefacts under `.eidolons/<name>/` while allowlisting the nexus-owned
  `cortex/` and `harness/manifest.json`. A `full`-preset install previously
  committed ~24k LOC to VCS; the policy keeps only ~350 lines tracked. Recreatable
  content stays in `~/.eidolons/cache/` and is re-materialised by `eidolons sync`.
  Reuses the existing marker-block primitives — `upsert_marker_block` /
  `remove_marker_block` gained an optional 4th argument (`PREFIX`) so the same
  helper writes `# ` -prefixed marker lines into `.gitignore`. No-op when no
  `.git/` is present; one-time stderr migration hint when `.eidolons/` is already
  tracked (CLI never modifies the consumer's git index). `eidolons remove
  <last>` cleans the block. See SPEC-2026-05-23-INIT-QOL §I1.
- **(feat) Host-leakage prune for `.eidolons/<name>/`.** Several Eidolons today
  ignore the `--hosts` argument that `eidolons sync` forwards and write
  vendor-specific files (`hosts/cursor.md`, `hosts/copilot.md`,
  `.github/copilot-instructions.md`, `CLAUDE.md`, `AGENTS.md`) regardless of the
  user's host selection. The nexus now runs a defensive prune pass after each
  per-Eidolon installer completes, removing files for hosts that aren't in
  `hosts.wire`. Two paths: a cooperative **manifest-driven** pass that reads
  per-file `host` annotations from `install.manifest.json`, and a defensive
  **path-pattern** pass that targets a fixed table of well-known vendor files.
  AGENTS.md uses a multi-host rule (kept iff codex OR opencode is selected).
  New `--strict-hosts` / `--no-strict-hosts` flags on `eidolons init` and
  `eidolons sync`, persisted as `hosts.strict` in `eidolons.yaml`. When strict
  mode is on, the sync emits violations and exits non-zero if any vendor-pattern
  file is unannotated in `install.manifest.json` — pushes Eidolon authors toward
  the EIIS-soft-dep (FU-I2.1) for per-file `host` fields. Verbose
  (`EIDOLONS_VERBOSE=1`) prints one `info` line per pruned file. New module
  `cli/src/lib_host_prune.sh`. See SPEC-2026-05-23-INIT-QOL §I2.

### Fixed
- **(ci) `roster-health.yml` no longer fails on cross-repo `gh release download`.**
  The "Verify release integrity metadata" step used `gh release download
  --repo Rynaro/<EIDOLON>`, which the workflow's default `GITHUB_TOKEN`
  cannot satisfy (the token is scoped to the workflow's own repo). Result:
  every run that exercised an Eidolon with `provenance.github_attestation:
  true` returned `HTTP 401: Bad credentials`. The 2026-05-23 nightly cron
  on main was the first to surface it after a v1.1.3 publication; PRs
  inherited the same failure. Now uses `curl -fsSL` against the public
  release CDN URL, which needs no auth for public repos. The `gh
  attestation verify` call is kept (it validates against Sigstore's
  public transparency log and tolerates an unauthenticated token).

### Changed
- **(ci) `roster-health.yml` no longer triggers on `pull_request`.** Same-org
  PR branches push to this repo directly and already fire the `push`
  trigger with the canonical token. The `pull_request` trigger was firing
  a duplicate run on every PR with a restricted token, which both wasted
  CI minutes and surfaced `actions/checkout@v4` auth flakes (`fatal: could
  not read Username for 'https://github.com'`). Removing it eliminates
  the duplicate run and the flake surface. Re-add only if/when we accept
  fork contributions and re-architect the cross-repo verifier.

## [1.3.0] - 2026-05-20

### Added
- **`eidolons mcp` store (nexus v1.3.0).** Unified lifecycle manager for MCP
  servers. Introduces `eidolons mcp list|show|install|refresh|uninstall|upgrade|sync|health|run`.
  New closed catalogue at `roster/mcps.yaml` (atlas-aci + junction in v1.3).
  New sibling lockfile `eidolons.mcp.lock` (commit to VCS).
  Schemas at `schemas/mcp-catalogue.schema.json` and `schemas/mcp-lockfile.schema.json`.
  Driver protocol in `cli/src/lib_mcp.sh`; sub-dispatchers in `cli/src/mcp*.sh`.
  `eidolons doctor` MCP section rewritten to iterate `eidolons.mcp.lock`.
  `eidolons sync` surfaces MCP lockfile presence (warn-only; never installs per NG3).
  CI: `roster-health.yml` gains `parse-mcp-catalogue` and `mcp-catalogue-digest-reachable` jobs.

### Changed
- **`eidolons mcp atlas-aci` deprecated (removal: v3.0.0).** The verb still
  works but emits one `DEPRECATED:` line on stderr. Use `eidolons mcp install
  atlas-aci` instead. Suppress with `EIDOLONS_SUPPRESS_DEPRECATED=1`.
- **`eidolons harness <sub>` deprecated (removal: v3.0.0).** All harness
  subcommands delegate to the new `mcp_*.sh` drivers and emit a `DEPRECATED:`
  line. Use `eidolons mcp install|health|run|uninstall junction` instead.
- `cli/src/doctor.sh`: "MCP servers" section (Check 7) rewritten — iterates
  `eidolons.mcp.lock` and calls per-MCP health drivers. Legacy hard-coded
  atlas-aci probe removed and replaced by the generic driver call. New
  "MCP catalogue drift" section (Check 8) surfaces MCPs behind `pins.stable`.

### Notes
- **Junction test-suite perf landed 2026-05-20** at `Rynaro/Junction`
  (PR [#27](https://github.com/Rynaro/Junction/pull/27), commit `690bdd3`,
  unreleased on `main`). Battle-test follow-up that cuts the harness-developer
  feedback loop: `make check` cold ~16 s → ~14 s, warm ~5.3 s → **1.3 s**;
  `make lint-examples` 5-6 s → ~1 s; full `-race` stress
  (`-count=20 -parallel=8`) clean with no flakes. Changes: `t.Parallel()` on
  ~80 isolated tests + table subtests; channel-barrier replacing
  `time.Sleep` in `fanout_test.go`; dropped redundant `go vet` (golangci-lint
  already enables `govet`); consolidated `make lint-examples` from six
  `docker compose run` calls to one; CI gained
  `docker/build-push-action@v6` GitHub-Actions layer cache
  (`scope=dev`/`scope=release`) plus `actions/cache` for
  `.gocache`/`.gomodcache`. **Two latent production data races also fixed**
  by the parallelism work — `internal/plan/plan.go::getPlanSchema()` and
  `internal/envelope/validate.go::getSchema()` had unprotected lazy-init of
  compiled JSON schemas (now `sync.Once`-guarded); the MCP sampling path
  runs concurrent verifies and would have hit these eventually. No nexus
  code change is required; the next Junction release ships the fixes and
  the speedup automatically via the dynamic latest-release probe in
  `cli/src/harness.sh`.
- **Junction v0.2.0 released 2026-05-19** at `Rynaro/Junction` (tag `v0.2.0` at
  commit `c6537ca`,
  [release page](https://github.com/Rynaro/Junction/releases/tag/v0.2.0); four
  static binaries + SHA256SUMS + SLSA L3 provenance). Closes all three findings
  from the 2026-05-19 ECL MCP battle test (nexus thread
  `46aa005a-7b5a-4f93-8dd7-ebeb8450d555`): G1 `harness.run` now ingests
  `plan.json` (in-process `plan.Parse` + `dispatch.ChainExecutor`,
  `thread_id`/`trace_root` from the live plan struct, not stdout); G2 wires
  `ReasoningStep` so `junction mcp serve` drives the container two-phase loop
  via MCP `sampling/createMessage` — new `internal/reasoning/` package with
  `mcp-sampling`/`canned`/`shellout`/`noop` providers selected by
  `JUNCTION_REASONING_PROVIDER`; G3 honours `edge_origin: implicit` (terminal
  hand-offs like `idg → human` no longer require a roster contract). No
  nexus code change is required — `cli/src/harness.sh` already probes the
  GitHub latest-release; running `eidolons harness install` picks up v0.2.0
  automatically. To pin: `JUNCTION_VERSION=0.2.0 eidolons harness install`.

## [1.2.0] - 2026-05-15

### Added
- **F7: `eidolons harness install/up/verify/uninstall` subcommand family.** New
  nexus CLI surface for installing, starting, verifying, and removing the
  Junction harness binary. Resolves Friction-1/-2 from the Junction v0.1.0
  README walk where `eidolons harness install 0.1.0` previously surfaced
  `Unknown command: harness`. The harness binary itself ships from
  `Rynaro/Junction` releases and is cached at
  `~/.eidolons/cache/junction@<version>/junction`. Env vars: `JUNCTION_VERSION`,
  `JUNCTION_REF`, `JUNCTION_ALLOW_ROOT`. Marker section
  `<!-- eidolons:harness start/end -->` written to host environment files via
  `eidolons sync`.
- **F10-S2/S3: `bin/ecl-io-shim` + reusable image-publish job.** New bash shim
  that adapts Eidolon `commands/<verb>.sh` output to ECL v1.0 envelope shape
  (writes `envelope_version: "1.0"` and `payload.sha256`). The shim is
  baked into every Eidolon container image via the new
  `.github/workflows/eidolon-release-template.yml` `docker-image` job, which
  builds and pushes `ghcr.io/rynaro/<eidolon>:<version>` images alongside
  every `Release <Eidolon>` workflow run. Closes Junction round-6 gate G-S16.
- **ECL v1.0.0 integration.** Teach the nexus that the Eidolons Communication
  Layer exists. Adds `comm.envelope_version` (optional) to every roster entry
  and the lock schema so consumers can declare which ECL envelope version each
  Eidolon emits. `eidolons sync` now emits a `warn` when an installed Eidolon
  ships an `ECL_VERSION` file that disagrees with the roster's declared
  `comm.envelope_version`; absent `ECL_VERSION` is silent. Resolves the
  `[DISPUTED]` VIGIL lateral edges in `methodology/cortex/handoff-graph.md`.
  Adds a one-line pointer in `methodology/composition.md` directing readers
  to `Rynaro/eidolons-ecl/contracts/`. No breaking changes; idempotency of
  `eidolons sync` preserved.
- **`composition-drift` CI gate.** New GitHub Actions job pinned to
  `eidolons-ecl@v1.2.0` that fails CI if `methodology/composition.md`'s
  hand-off table drifts from the canonical YAML contracts upstream.
  Catches stale documentation before it ships to consumers.
- vigil v1.1.3 published in the roster with release integrity metadata.
- forge v1.3.3 published in the roster with release integrity metadata.
- idg v1.2.3 published in the roster with release integrity metadata.
- apivr v3.1.3 published in the roster with release integrity metadata.
- spectra v4.3.3 published in the roster with release integrity metadata.
- atlas v1.5.3 published in the roster with release integrity metadata.
- vigil v1.1.2 published in the roster with release integrity metadata.
- forge v1.3.2 published in the roster with release integrity metadata.
- idg v1.2.2 published in the roster with release integrity metadata.
- apivr v3.1.2 published in the roster with release integrity metadata.
- spectra v4.3.2 published in the roster with release integrity metadata.
- atlas v1.5.2 published in the roster with release integrity metadata.
- forge v1.3.1 published in the roster with release integrity metadata.
- idg v1.2.1 published in the roster with release integrity metadata.
- vigil v1.1.1 published in the roster with release integrity metadata.
- apivr v3.1.1 published in the roster with release integrity metadata.
- spectra v4.3.1 published in the roster with release integrity metadata.
- atlas v1.5.1 published in the roster with release integrity metadata.
- forge v1.3.0 published in the roster with release integrity metadata.
- idg v1.2.0 published in the roster with release integrity metadata.
- vigil v1.1.0 published in the roster with release integrity metadata.
- spectra v4.3.0 published in the roster with release integrity metadata.
- apivr v3.1.0 published in the roster with release integrity metadata.
- atlas v1.5.0 published in the roster with release integrity metadata.
- **ECL v1.0.0 integration.** Teach the nexus that the Eidolons Communication Layer exists.
  Adds `comm.envelope_version` (optional) to every roster entry and the lock schema so
  consumers can declare which ECL envelope version each Eidolon emits. `eidolons sync`
  now emits a `warn` when an installed Eidolon ships an `ECL_VERSION` file that disagrees
  with the roster's declared `comm.envelope_version`; absent `ECL_VERSION` is silent
  (live Eidolons may not yet ship the file). Resolves the `[DISPUTED]` VIGIL lateral
  edges in `methodology/cortex/handoff-graph.md` — those edges are roster-declared via
  `vigil.handoffs.lateral` and were never missing. Adds a one-line pointer in
  `methodology/composition.md` directing readers to the canonical machine-readable
  contracts at `Rynaro/eidolons-ecl/contracts/`. No breaking changes; all existing tests
  continue to pass; `eidolons sync` idempotency is preserved.

## [1.1.3] - 2026-05-06

### Added
- atlas v1.4.2 published in the roster with release integrity metadata.
  Ships the dual-layer `HOME=/tmp` fix for tree-sitter `$HOME`-relative
  EACCES on container hosts where the consumer overrides `-u` to match
  host file ownership (atlas-aci-home-env-fix-2026-05-06). Layer 1
  (atlas-aci v0.2.3 image) sets `ENV HOME=/tmp` in the production
  Dockerfile; Layer 2 (atlas v1.4.2) emits `-e HOME=/tmp` in every
  `docker run` argument array (`run_index_container`,
  `container_json_fragment`, `_copilot_command_array`, and
  `_codex_canonical_body_container`) as belt-and-braces against older
  pinned image digests. Without this roster bump, `eidolons upgrade
  --all` cannot see atlas v1.4.2 because the roster is pinned to the
  nexus tag.

## [1.1.2] - 2026-05-06

### Added
- **`eidolons doctor` — atlas-aci `.mcp.json` UID/GID + bind probes.** Two
  new defense-in-depth checks inside the existing atlas-aci health
  section. Probe A compares the `-u <uid>:<gid>` pin in
  `mcpServers["atlas-aci"].args` against the current user (err on
  mismatch, warn when no pin is present). Probe B verifies every
  `-v <host>:<container>` bind path exists and is readable (err
  otherwise). Catches the configuration drift that produces the same
  failure mode as a fresh-install bug after rsyncing a project to a
  different machine. Read-only; fail-soft on missing/malformed
  `.mcp.json`. Spec id `atlas-aci-container-uid-perm-fix-2026-05-05` (T3).
- atlas v1.4.1 published in the roster with release integrity metadata.
  Ships the SELinux `:Z` mount-relabel + silent-success guard for
  Fedora-class Docker hosts (atlas-aci-container-uid-perm-fix-2026-05-05
  T1/T2). Without this roster bump, `eidolons upgrade --all` cannot see
  atlas v1.4.1 because the roster is pinned to the nexus tag.

## [1.1.1] - 2026-05-05

### Fixed
- `.gitignore` now tracks the three install sidecar filenames
  (`.install_date`, `.install_ref`, `.install_commit`) that
  `cli/install.sh` and `cli/src/upgrade_self.sh` append to
  `$NEXUS_DIR/.gitignore` at install time. Without this, every fresh
  nexus install left the working tree dirty against upstream and tripped
  `eidolons upgrade self`'s clean-tree precondition, forcing users into
  `--force` (which also bypasses the integrity verification chain).
  Existing dirty installs heal automatically on the next `upgrade self`.

## [1.1.0] - 2026-05-05

### Added
- **`eidolons release <eidolon> <version>` — one-touch maintainer command.**
  Collapses the `Release <EIDOLON>` + `Roster Intake` workflow_dispatch
  chain into a single command. Validates SemVer, gh auth scope per repo,
  workflow file existence, and version precedence (rejects equals/downgrade
  without `--force`). Polls upstream for the tag, dispatches Roster Intake,
  polls for the resulting PR, prints final URLs. Flags: `--check` (dry-run,
  no dispatch), `--resume` (skip Release dispatch when tag exists),
  `--force`, `--auto-merge`, `--yes`, `--non-interactive`,
  `--release-timeout=N` (default 600s), `--intake-timeout=N` (default 300s).
  Exit codes: 0 success, 1 generic, 2 usage/validation, 4 network/timeout,
  5 dispatch failure. Bash 3.2 safe.
- **`eidolons doctor` — Pending Upgrades section.** New information-only
  section between the registry-reachability probe and the summary. Lists
  members where the roster's `versions.pins.stable` is ahead of the
  installed lock entry (within constraint), and flags pinned-out members
  separately. Does not increment `ERRORS`. Offline-degrades silently.
- **Roster Intake auto-merge.** Routine version bumps now open as
  ready-for-review and engage `gh pr merge --auto --squash`; GitHub holds
  the merge until required status checks pass on `main`. First-shipped
  transitions (`status == in_construction`) and bumps against an empty
  `versions.releases` stay DRAFT for explicit human review. The
  release-integrity contract is preserved — auto-merge only auto-clicks
  the merge button after attestation verification has already succeeded.
  See `docs/release-integrity.md` § "Auto-merge of routine roster bumps".

### Changed
- `cli/src/lib.sh` exposes `collect_member_upgrade_rows` and
  `nexus_status_label` as public helpers. `cli/src/upgrade.sh` delegates
  to the lib helpers (no behaviour change). Enables `cli/src/doctor.sh`
  to render the new Pending Upgrades section without duplicating logic.

### Fixed
- `with_timeout` in `cli/src/lib.sh` no longer holds an inherited
  command-substitution pipe open after the polled function returns early
  — the timer subshell now redirects stdout/stderr to `/dev/null`.
  Without this, `$(with_timeout N _poll)` blocked until the timer fired
  regardless of the polled function returning early.
- fix(mcp): doctor probes .atlas/memex/ writability; lib_mcp_atlas_aci.sh exposes pinned-ref accessor; reuse-already-loaded image is now an ATLAS-side contract (PR #2 in Rynaro/ATLAS).

### Added (atlas roster)
- atlas v1.4.0 published in the roster with release integrity metadata.
- **Nexus CLI self-versioning + `eidolons upgrade self`.**
  - `VERSION` file at the nexus root (initial content `1.0.0`) is now the single
    source of truth for the nexus version. `cli/eidolons` reads it via an inline
    `_read_nexus_version()` helper (fallback: `git describe --tags --abbrev=0`, then
    `0.0.0-dev`). The hardcoded `EIDOLONS_VERSION="1.0.0"` constant is replaced.
  - `eidolons --version` (and `eidolons version`, `-v`, `--version`) now prints a
    multi-line enriched block: version, commit SHA, install ref, install date, nexus
    path. `--quiet` / `-q` flag restores the single-line grep-compat form.
  - `eidolons upgrade self` — atomic, integrity-verified, rollback-safe nexus
    self-upgrade. Clones the target ref into `~/.eidolons/nexus.new/`, verifies commit
    + tree + archive SHA-256 against `nexus.versions.releases.<v>` in
    `roster/index.yaml`, runs a smoke test, then renames atomically
    (`nexus → nexus.prev`, `nexus.new → nexus`). Exit codes: 0 ok/no-op, 4 network
    error, 5 integrity mismatch, 6 smoke test failed, 7 no `nexus.prev` for rollback.
    Flags: `--ref`, `--check`, `--rollback`, `--force`, `--non-interactive`.
  - `nexus:` block added to `roster/index.yaml` with `versions.releases.1.0.0`
    integrity metadata (placeholders filled by the release workflow).
  - `.github/workflows/release-nexus.yml` — release workflow that tags, builds the
    archive, computes SHA-256, updates the `nexus.versions.releases.<v>` block in
    `roster/index.yaml`, commits the updated roster, and creates a GitHub Release.
  - `roster-health.yml` gains a `nexus-integrity` job that validates the latest nexus
    release block and skips gracefully when placeholders are still present (bootstrap
    window).
  - `cli/install.sh` writes `VERSION` (from `git describe` when absent) and sidecars
    `.install_date`, `.install_ref`, `.install_commit` into the cloned nexus after
    every fresh install. The sidecars are gitignored.
  - 15 new bats tests in `cli/tests/upgrade_self.bats` covering no-op, upgrade,
    rollback, dirty-tree guard, downgrade warning, integrity failure, smoke-test
    failure, `--check`, and first-install sidecar presence.
  - Versioning bump rules documented in `docs/architecture.md` §"Nexus CLI bump rules"
    and reproduced in `CHANGELOG.md` §"Versioning notes".
  - `docs/cli-reference.md` gains a dedicated `## eidolons upgrade self` section with
    flags, safety properties, and exit codes.
  - README gains a `### Updating` subsection and updated `## Recently shipped` entry.

### Fixed
- `eidolons init` / `eidolons sync` now auto-recover from stale or corrupt
  `~/.eidolons/cache/` entries by re-cloning once before failing. The
  strict integrity contract is preserved: a re-clone that still mismatches
  the roster is fatal with an explicit "upstream-truth mismatch" message.
  Affects all six shipped Eidolons (atlas, spectra, apivr, idg, forge, vigil).
  Root cause was `fetch_eidolon` reusing a cached clone without re-verification
  or recovery, causing fatal `commit mismatch` errors when a force-moved
  upstream tag had updated the roster commit after the initial cache was
  populated. Also handles interrupted clones and corrupt `.git` directories.
  Cache mismatch recovery is bounded to one retry.
- `eidolons doctor` now includes a `Cache hygiene` section (read-only) that
  walks `eidolons.lock` members and compares each `~/.eidolons/cache/` entry
  against the roster's recorded commit, reporting stale or corrupt entries
  with an actionable next-step.

### Added
- spectra v4.2.11 published in the roster with release integrity metadata.
- **`EIDOLONS.md` routing cortex at the repo root** (`.spectra/plans/eidolons-cortex-spec.md` §11.1). Always-loaded ≤900-token descriptor table + 5-step dispatch protocol + 8 chain templates + 6 TRANCE activation gates + 10 cortex invariants, marker-bounded `<!-- eidolon:cortex start --> … <!-- eidolon:cortex end -->`. Closes the routing gap from `.spectra/research/eidolons-cortex-foundation.md` §5: free-form natural-language prompts arriving through Claude Code / Cursor / OpenCode / Codex now have a semantic dispatch path; `cli/eidolons` deterministic string-match (`cli/src/dispatch_eidolon.sh`) is unchanged. Architecture is hierarchical-supervisor with two-stage hybrid dispatch (descriptor soft-match → confidence gate + TRANCE escalation) per spec §4.4 — single-router, cascade-by-strength, and MoA-as-default were rejected with cited reasons.
- **Deep cortex tables under `methodology/cortex/`** (spec §4 progressive disclosure, P3). Loaded on demand by a host that needs them: `handoff-graph.md` (canonical hand-off graph as the union of `roster/index.yaml` and `methodology/composition.md` edges with `edge_origin` labels per spec §7.1, resolving the foundation §4 dispute), `trance-matrix.md` (per-Eidolon TRANCE form, granted capabilities, refusal gates R1–R5, cost ceilings C1–C6), `validation-gates.md` (all 14 GIVEN/WHEN/THEN gates V1–V14 the cortex must satisfy). The README in that directory documents the load-order contract.
- **`eidolons sync` mirrors the cortex into the consumer project at `./.eidolons/cortex/EIDOLONS.md`** plus the deep tables (`trance-matrix.md`, `handoff-graph.md`, `validation-gates.md`, `README.md`) so the on-consumer progressive-disclosure pattern resolves correctly (`cli/src/sync.sh`; spec §11.1). Idempotent, dry-run-aware, bash 3.2 safe. Per-Eidolon installers continue to write only to cwd; the cortex is a nexus-level concern (`docs/architecture.md` Security model row "Nexus CLI").
- **Marker-bounded cortex pointer block injected into root `AGENTS.md` / `CLAUDE.md` / `.github/copilot-instructions.md`** when `--shared-dispatch` is on (spec §11.1 inclusion requirement, I-C1). Pointer-only — keeps `EIDOLONS.md` the single source of truth, respects the ≤900-token I-C4 budget at the consumer surface, honours progressive disclosure (P3). Two new helpers in `cli/src/lib.sh` — `upsert_marker_block` and `remove_marker_block` — share the per-Eidolon installer's marker pattern and are reused for cortex teardown.
- **`eidolons remove` cortex cleanup** (`cli/src/remove.sh`): removes the cortex marker block from host docs and deletes `.eidolons/cortex/` on last-Eidolon removal; preserves the cortex when other Eidolons remain installed.
- **27 new bats tests in `cli/tests/cortex.bats`** covering mirror creation (file + deep tables), marker presence, idempotency on repeat sync, host-doc injection under shared-dispatch, no-injection under `--no-shared-dispatch`, capability-class language only (no vendor model names per `methodology/prime-directives.md:152-162`), presence of all V1–V14 gates in the deep table, and the removal-cleanup paths (last-Eidolon and others-remain). Suite stands at 225/225 pass.
- **Three-line "Cortex" section in `CLAUDE.md`** so codebase contributors find the artifact and the `eidolons sync` mirroring contract from the standard onboarding file.

### Changed
- **`cli/src/sync.sh`** gains a cortex-mirror step (idempotent; runs only when `EIDOLONS.md` exists at the nexus root). Behavior on consumer projects without `eidolons.yaml` is unchanged. The four design principles cited as load-bearing in the spec: routing-as-calibrated-classifier (RouteLLM ICLR 2025, dossier §2 #1), progressive disclosure of descriptors (Anthropic Skills, dossier §3.1), TRANCE = parallel fan-out + isolation + verifier wrapping rather than longer thinking (Anthropic multi-agent research-system + ACL 2025 "Revisiting o1", dossier §3.4 / §2 #18), and capability-class language only — never vendor model names — per D9.

### Fixed
- **GHCR-default pull + `--build-locally` escape hatch for `eidolons mcp atlas-aci pull`** (`.spectra/plans/atlas-aci-ghcr-distribution-2026-05-01/spec.md` T6–T8). `DEFAULT_IMAGE_DIGEST` is now the registry-prefixed form `ghcr.io/rynaro/atlas-aci@sha256:<digest>`; the happy path runs `docker pull` against ghcr.io; the three-alternatives fallback block is demoted to the GHCR-failure path and lists `--build-locally` as alternative #1. The `--build-locally` flag (with optional `--git-ref REF`) builds the image from the upstream git source and is a **non-removable escape hatch** for air-gap and network-restricted environments.
- **Container-runtime security hardening** (`--cap-drop=ALL`, `--security-opt=no-new-privileges`) on the atlas-aci canonical body generated by `eidolons mcp atlas-aci`. Trivy-scan-gated (HIGH/CRITICAL) at publish time; read-only repo mount and dedicated UID 10001 are set in the upstream Dockerfile.
- **ghcr.io registry reachability probe in `eidolons doctor`** (T10). A non-fatal Check 7 performs an anonymous-token HEAD against the ghcr.io v2 manifests endpoint for the pinned digest. On success: `pass: atlas-aci image reachable on ghcr.io`. On 404/network error: `warn: atlas-aci image not reachable (offline? or pinned digest yanked? — try 'eidolons mcp atlas-aci pull --build-locally')`. The probe is skipped silently when `.mcp.json` is absent or has no atlas-aci entry; `curl` absence degrades gracefully.
- **Bootstrap pre-flight refusal** (T-H2): `eidolons mcp atlas-aci` (scaffold) and `eidolons mcp atlas-aci pull` both abort with an actionable error message if `DEFAULT_IMAGE_DIGEST` is still the all-zeros placeholder, preventing misconfigured `.mcp.json` from reaching users before the first real ghcr.io release.
- **P0 invariant test** asserting `--build-locally` cannot be silently removed (`cli/tests/mcp_atlas_aci_pull.bats` — test name includes the literal string `P0 invariant` to surface any removal PR in diffs; `INVARIANT (P0)` comment in `cli/src/mcp_atlas_aci_pull.sh`).
- feat(mcp): pre-flight image check + 'eidolons mcp atlas-aci pull' subcommand; doctor surfaces MCP image health.
- **fix(roster): publish ATLAS v1.3.0 (1.2.2 → 1.3.0).** Bumps ATLAS roster pin to v1.3.0 — the registry-prefixed canonical body for `eidolons atlas aci --container` (replaces the broken bare `atlas-aci@sha256:...` form which Docker resolved to docker.io/library/atlas-aci → 404), plus container-runtime security hardening (`--cap-drop=ALL`, `--security-opt=no-new-privileges`) on all four MCP emit paths (`.mcp.json`, `.cursor/mcp.json`, `.codex/config.toml`, `.github/agents/*.agent.md` Copilot bodies, and the one-time `run_index_container` invocation). Implements §T11 of `.spectra/plans/atlas-aci-ghcr-distribution-2026-05-01/spec.md`. Companion changes already on main: PR #55 (nexus GHCR-default + `--build-locally` escape hatch + doctor probe) and `ATLAS#20` (canonical body). Release-integrity metadata captured from `gh release view v1.3.0 -R Rynaro/ATLAS` (commit `7d9f3acf`, tree `9c377eac`, archive sha256 `7e015397…`); attestation produced by the canonical `eidolon-release-template.yml`.
- **ATLAS subagent silently bypassed the atlas-aci MCP server and used native Read/Grep instead (ATLAS roster pin 1.2.1 → 1.2.2).** After the [1.2.1 fix](https://github.com/Rynaro/ATLAS/pull/15), Claude Code connected to the atlas-aci MCP server cleanly and the seven indexed-graph tools (`view_file`, `list_dir`, `search_text`, `search_symbol`, `graph_query`, `test_dry_run`, `memex_read`) became visible at the project level — but the ATLAS subagent's `tools:` allowlist on line 5 of `.claude/agents/atlas.md` only permitted `Read, Grep, Glob, Bash(rg:*), Bash(git log:*), Bash(git show:*)`. Claude Code refused to expose any `mcp__atlas-aci__*` tool to the subagent, and the agent silently fell back to native Read+Grep. The expensive index sat idle. Fixed in [ATLAS#16](https://github.com/Rynaro/ATLAS/pull/16) — `eidolons atlas aci install` now also rewrites the `tools:` line to add all seven `mcp__atlas-aci__*` entries; `eidolons atlas aci remove` restores the BASE list. Six new bats tests (SUB-1..SUB-6) pin the install→remove cycle. The body of the subagent file and the rest of the frontmatter are untouched, so any user-customised description / handoff settings are preserved. Cursor and Codex don't gate MCP tools per-subagent the same way Claude Code does, so this only touches the Claude Code surface.

### Fixed
- **Claude Code emitted `Missing environment variables: workspaceFolder` on every project load (ATLAS roster pin 1.2.0 → 1.2.1).** The atlas-aci entry written into `.mcp.json` (and the cursor / codex / copilot equivalents) embedded the literal `${workspaceFolder}` placeholder for `--repo`, `--memex-root`, and the docker `-v` bind mount paths. Cursor / VSCode expand the placeholder natively, but Claude Code parses `${VAR}` as an env-var reference and so warned on every project load; the docker mount then dereferenced the literal string and the MCP server failed to attach. Fixed in [ATLAS#15](https://github.com/Rynaro/ATLAS/pull/15) — all four host body generators (`container_json_fragment`, `json_server_fragment`, `_copilot_command_array`, `_codex_canonical_body_container`) now bake the absolute project path (`$PWD` at install time) directly. Three new regression tests (ABS-1/ABS-2/ABS-3) pin the post-install body shape so the placeholder cannot silently come back. Trade-off: `.mcp.json` bodies are now machine-specific — re-run `eidolons atlas aci install` after relocating; gitignore in team workflows where each developer's path differs.

### Added
- **Ecosystem-normalized milestone.** All six shipped Eidolons (ATLAS, SPECTRA, APIVR-Δ, IDG, FORGE, VIGIL) now publish attestation-backed releases via the canonical `eidolon-release-template.yml`, with `versions.releases.<v>` populated in `roster/index.yaml` and verified end-to-end by `eidolons verify`. `integrity.enforcement` flipped from `warn` to `strict` — any consumer install with a commit/tree/archive checksum mismatch now aborts with exit 1 instead of warning.
- vigil v1.0.3 published in the roster with release integrity metadata.
- spectra v4.2.10 published in the roster with release integrity metadata.
- idg v1.1.5 published in the roster with release integrity metadata.
- forge v1.2.1 published in the roster with release integrity metadata.
- apivr v3.0.5 published in the roster with release integrity metadata.
- atlas v1.2.2 published in the roster with release integrity metadata.
- **Release integrity and automation.** Adds roster release metadata schema (`versions.releases`), install-time commit/tree/checksum verification, `eidolons verify`, lockfile integrity fields, release/roster-intake GitHub Actions, and docs for the warn-now/strict-later supply-chain model.
- **`eidolons atlas aci index` first-class re-index subcommand (ATLAS roster pin 1.1.1 → 1.2.0).** Refreshing the atlas-aci code graph previously required either re-running `--install` (which short-circuits on `.atlas/manifest.yaml` and effectively no-ops) or invoking `docker run --rm -v "$PWD":/repo atlas-aci:<ver> index --repo /repo --langs ...` by hand. The latter was a discoverability cliff for both humans and LLMs interacting with the nexus — nothing in `eidolons atlas aci --help` surfaced it. ATLAS [v1.2.0](https://github.com/Rynaro/ATLAS/pull/14) adds a positional `index` action (and `--index` flag form) that auto-detects host vs container mode (preferring host when `atlas-aci` is on PATH; falling back to `docker images :atlas-aci:<ATLAS_VERSION>` then podman; exit 5 with an actionable hint when neither is available). The action bypasses the install-side `.atlas/manifest.yaml` gate (T24) via a new `force` parameter on `run_index`, does NOT rebuild the image, does NOT touch MCP configs or `.gitignore`, and exposes nine new bats cases (IDX-1..IDX-9) covering positional/flag forms, mode auto-detect, prereq-missing exit, gate bypass, dry-run, override semantics, and action conflict.

### Fixed
- **`eidolons atlas aci --container` produced a broken image (ATLAS roster pin 1.1.0 → 1.1.1).** The image built fine but `atlas-aci index` failed at runtime with `ModuleNotFoundError: No module named 'tree_sitter_language_pack'`. Root cause was upstream of ATLAS: the `Rynaro/atlas-aci` production Dockerfile re-resolved transitive deps from PyPI via bare `pip install /tmp/*.whl` and ignored `mcp-server/uv.lock`. When `tree-sitter-language-pack 1.6.3` shipped a restructured wheel (only a `_native/` subpackage; no top-level `tree_sitter_language_pack` module), every fresh `--container` build silently produced an image that crashed on first index. Fixed in [atlas-aci#1](https://github.com/Rynaro/atlas-aci/pull/1) — pyproject constraint `<1.6.3` plus a lock-respecting Dockerfile (`uv export --frozen --no-dev` → `requirements.txt`, then wheel install with `--no-deps`). [ATLAS#12](https://github.com/Rynaro/ATLAS/pull/12) bumped `ATLAS_ACI_PIN`/`ATLAS_ACI_REF` to the merge SHA and tagged `v1.1.1`. This roster bump pulls that release in for everyone running `eidolons upgrade`.

### Added
- **`eidolons atlas aci --container` (container-runtime mode).** ATLAS v1.1.0 adds a second install path for the atlas-aci MCP server: `--container` builds the image locally via Docker or Podman (no GHCR pull; deferred to F1). Runtime selection follows D1 (always-prompt): interactively prompts docker/podman unless `--runtime <docker|podman>` is supplied explicitly; `--non-interactive` without `--runtime` exits non-zero (exit 9). Image is pinned by local sha256 digest captured after build (D3), so re-running against an unchanged image is a no-op. New flags: `--container` (switch), `--runtime <docker|podman>` (enum). New exit codes: 7 (runtime not on PATH), 8 (image build failed), 9 (non-interactive without --runtime). Bumps ATLAS roster pin to 1.1.0 (superseded by 1.1.1 above).
- **`eidolons upgrade` (full implementation, replaces v1.0 stub).** Two surfaces on a single command: `eidolons upgrade --check` is a read-only diff (nexus head vs latest tag on `Rynaro/eidolons`; per-member `eidolons.lock` versions vs `roster/index.yaml` `versions.latest`); `eidolons upgrade` applies member upgrades within `eidolons.yaml` constraints. Bare invocation is project-scoped (members in cwd); `--system` upgrades the nexus only; `--project` is the explicit form of the default and pairs with `--check` to narrow the report; `--all` runs both phases (equivalent to `--system --project`). Also adds `--json`, `--yes`, `--non-interactive`, `--dry-run`, plus positional member arg / comma-separated list. Respects `^/~/=` SemVer constraints (pure-bash `semver_satisfies` helper, no external deps); a latest exceeding the constraint surfaces as `pinned-out` rather than auto-editing the manifest. Network failures during the nexus probe degrade gracefully (10-second timeout via new `with_timeout` helper). Idempotent on repeat runs: lockfile mtime is preserved when no resolved version changed. Spec: `docs/specs/eidolons-upgrade/`.
- **OpenAI Codex** as a first-class supported host (PR #21). `detect_hosts` recognises `.codex/` (precedence) and `AGENTS.md` co-ownership; `eidolons sync` wires both root `AGENTS.md` and per-Eidolon `.codex/agents/<name>.md` subagent files; `--no-shared-dispatch` is overridden-with-warn when `codex` is in the host list.
- **`eidolons atlas aci` Codex MCP wiring.** ATLAS v1.0.6's `commands/aci.sh` registers the atlas-aci stdio MCP server in `./.codex/config.toml` under `[mcp_servers.atlas-aci]` via POSIX `awk` line-bounded TOML rewrite. Idempotent (install→install byte-identical; install→remove→install closure). `docs/atlas-aci.md` updated with the Codex bullet in the host list, the TOML row in the idempotency contract, and the user-level `~/.codex/config.toml` scope-boundary note.

### Changed
- **`eiis_required` bumped from `1.0` to `1.1`** — the roster now requires EIIS v1.1 (Codex addendum). All six shipped Eidolons publish EIIS-1.1-conformant releases.
- **`cli/src/lib.sh` `eiis_check`** delegates to the external checker at [`Rynaro/eidolons-eiis`](https://github.com/Rynaro/eidolons-eiis) when reachable; falls back to the inline file-existence check when offline. The standalone checker (cached at `~/.eidolons/cache/eiis@<version>/`) provides the full §1–§4 contract enforcement; the inline path remains for air-gapped installs.
- **`.github/workflows/roster-health.yml`** clones `Rynaro/eidolons-eiis` and runs the external `conformance/check.sh` against each shipped Eidolon, replacing the previous five-file existence smoke.
- **Roster pin bumps** (all six shipped Eidolons publish EIIS-1.1 + Codex support):
  - ATLAS: `1.0.3` → `1.0.6` (latest bump adds Codex MCP host wiring in `commands/aci.sh`)
  - SPECTRA: `4.2.8` → `4.2.9`
  - APIVR-Δ: `3.0.3` → `3.0.4`
  - IDG: `1.1.3` → `1.1.4`
  - VIGIL: `1.0.1` → `1.0.2`
  - FORGE: `1.1.1` → `1.2.0` (also closes drift items D-1, D-3, D-4 from the EIIS bootstrap audit)

### Added (initial nexus, retained)
- Initial nexus scaffold: roster registry, CLI, methodology aggregation, research library, examples.
- `eidolons` CLI with `init`, `add`, `sync`, `list`, `doctor`, `roster` commands.
- Stubs for `remove`, `upgrade` (full implementation in v1.1).
- JSON Schemas for `eidolons.yaml`, `eidolons.lock`, roster entries.
- Prime directives aggregated from project working notes.
- Composition doc with canonical pipeline and handoff contracts.
- Research library with starter BibTeX + production-patterns doc.
- Examples: greenfield, brownfield-rails, solo-atlas.
- GitHub Actions nightly roster health check.
- FORGE promoted to `shipped` in the roster (v1.1.1). Adds the lateral Reasoner to the `full` preset; first stable release with EIIS-1.0 conformant `install.sh`.
- VIGIL added to the roster as shipped (v1.0.1) — forensic debugger for code failures resistant to normal repair. Introduces a new `debugger` capability class in the roster schema. Added to the `full` preset and to every other Eidolon's lateral handoffs. New `diagnostics` preset (apivr + vigil + forge) for debug-focused work.
- `.claude/skills/add-eidolon/SKILL.md` — codifies the pattern for promoting a new Eidolon to the roster or bumping a version. Captures exploration checklist, roster entry template, CI matrix + documentation touchpoints, and verification steps.

### Depends on
- `Rynaro/eidolons-eiis` (separate repo, EIIS v1.1 standard — bumped from v1.0 in this release).
- Individual Eidolon repos: atlas, spectra, apivr, idg, forge, vigil.

---

## [1.0.0] — TBD

Initial release target. Release criteria:

- All five Eidolon repos EIIS-1.0 conformant and reachable.
- Nightly `roster-health` workflow green for 7 consecutive days.
- `eidolons init` and `sync` exercised end-to-end in at least one greenfield and one brownfield project.
- `remove` and `upgrade` commands fully implemented.
- Research library populated with ≥10 paper summaries under `research/papers/`.

---

## Versioning notes

- **Nexus version** bumps when the CLI, roster schema, or composition contracts change.
- **Individual Eidolon versions** are independent — bumping APIVR-Δ doesn't bump the nexus.
- **EIIS version** is independent — EIIS can bump to 1.1 without forcing a nexus bump.

### Nexus bump rules (from `docs/architecture.md`)

| Bump | Triggers |
|------|---------|
| **MAJOR** | Removing or renaming a built-in CLI subcommand; breaking-change to `eidolons.yaml` or `eidolons.lock` schema; breaking-change to `roster/index.yaml` shape when consumed by the CLI; raising minimum bash / git / jq / yq version; dropping a supported host wiring. |
| **MINOR** | Adding a new built-in subcommand or top-level flag; adding a new optional roster field or schema; adding a new host wiring; new methodology cortex layer; new MCP scaffold. |
| **PATCH** | Bug fix; doc-only change; roster bump for a shipped Eidolon (the most frequent change); internal refactor; CI tweak. |
