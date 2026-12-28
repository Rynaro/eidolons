# `eidolons` CLI Reference

Every command, every flag, in one place.

---

## Global

```
eidolons <command> [options]
```

### Environment

| Variable | Default | Purpose |
|----------|---------|---------|
| `EIDOLONS_HOME` | `~/.eidolons` | Where nexus + cache live |
| `EIDOLONS_REPO` | `https://github.com/Rynaro/eidolons` | Nexus repo (for bootstrap) |
| `EIDOLONS_REF` | `main` | Nexus ref for CLI self-pin (for bootstrap). Written to `.install_ref`; `eidolons upgrade self` updates this. |
| `EIDOLONS_ROSTER_REF` | `main` | Nexus ref for roster-refresh target (for bootstrap). Written to `.roster_ref`; `nexus_refresh` reads this. Change to pin a project to a specific roster branch or tag. |
| `EIDOLONS_BIN_DIR` | `~/.local/bin` | Where the CLI is symlinked |
| `EIDOLONS_INTEGRITY_ENFORCEMENT` | roster setting | Override release integrity mode (`warn` or `strict`) |
| `EIDOLONS_SKIP_REFRESH` | `0` | Set to `1` to disable auto-refresh of the nexus cache (offline-first / deterministic builds). |

### Files

| Path | Scope | Purpose |
|------|-------|---------|
| `~/.eidolons/nexus/` | user | Cloned nexus |
| `~/.eidolons/nexus/.install_ref` | user | CLI self-pin ref (written by `install.sh` and `upgrade self`). |
| `~/.eidolons/nexus/.roster_ref` | user | Roster-refresh target ref. Bootstrap writes it; refresh backfills a missing file with `$EIDOLONS_ROSTER_REF` or `main`. `upgrade self --check` never backfills or heals metadata. A successful upgrade preserves existing bytes exactly, or creates a missing file in the validated staged clone with `$EIDOLONS_ROSTER_REF` or `main`. Sidecar maintenance and self-upgrade exclusions use root-anchored entries in Git `info/exclude`, never tracked `.gitignore`. |
| `~/.eidolons/cache/` | user | Cloned Eidolon repos (per name + version) |
| `./eidolons.yaml` | project | Your team manifest |
| `./eidolons.lock` | project | Resolved versions |
| `./EIDOLONS.md` | project | Routing entrypoint |
| `./.eidolons/methodologies/cortex/` | project | Shared routing tables and naming policy |
| `./.eidolons/<n>/` | project | Installed Eidolon files |

---

## `eidolons init`

Initialize a project. Detects greenfield vs brownfield.

```
eidolons init [--preset NAME | --members LIST] [--hosts LIST] [--force] [--non-interactive]
```

| Flag | Purpose |
|------|---------|
| `--preset NAME` | Use a preset (minimal, pipeline, full, ...). See `eidolons list --presets`. |
| `--members LIST` | Comma-separated Eidolon names. Mutually exclusive with `--preset`. |
| `--hosts LIST` | `claude-code,copilot,grok-build,opencode,codex,all`. Grok Build also accepts `grok` and `cursor`. The saved ID remains `cursor`. Defaults to `auto`. |
| `--force` | Overwrite existing `eidolons.yaml`. |
| `--non-interactive` | Fail on any prompt. Requires `--preset` or `--members`. |

**Output**: `eidolons.yaml`, `eidolons.lock`, plus per-Eidolon installs.

`init` delegates to `sync` after writing `eidolons.yaml`. It installs `EIDOLONS.md` at the project root and the shared tables under `.eidolons/methodologies/cortex/`. With shared dispatch enabled, it also adds routing pointers to the configured host documents.

---

## `eidolons add`

Add one or more members to an existing project.

```
eidolons add <name>... [--version SPEC] [--non-interactive]
```

Calls `sync` after writing to `eidolons.yaml`.

---

## `eidolons remove` (v1.1, stubbed in v1.0)

Remove a member cleanly: manifest entry, `.eidolons/<n>/`, bounded sections in dispatch files, and lock entry.

When the last member is removed, `eidolons remove` strips the routing blocks from the root host documents and removes the compatibility link and unmodified shared tables. If other members remain, the routing blocks and tables stay in place.

---

## `eidolons sync`

Reconcile installed state to `eidolons.yaml`. Idempotent.

```
eidolons sync [--non-interactive] [--dry-run] [--no-heal]
```

- Fetches each member's repo (cached in `~/.eidolons/cache/`).
- Runs each per-Eidolon `install.sh` with the right `--hosts` and `--target`.
- Aggregates per-Eidolon manifests into `eidolons.lock`.
- Installs shared tables only in `.eidolons/methodologies/cortex/` and updates references in the project's `EIDOLONS.md` and host adapters. The compatibility link `.eidolons/cortex/EIDOLONS.md` points to the root entrypoint. An older adapter retained during a partial upgrade can still read the naming policy through a relative link until its next sync.
- Removes legacy copies in `methodology/cortex/`, `methodologies/cortex/` and `.eidolons/cortex/` that match the shipped tables. Edited files, unrelated files and symlink targets stay in place. Review any preserved files before removing them.
- When `shared_dispatch: true`, injects a marker-bounded `<!-- eidolon:cortex start/end -->` pointer block into root `AGENTS.md`, `CLAUDE.md`, and `.github/copilot-instructions.md` so the host LLM is directed to the cortex at session start. The block is omitted when shared-dispatch is off.
- When the harness is installed, refreshes the hook shims and **self-heals** a stale `startup`-only Claude Code `SessionStart` matcher in `.claude/settings.json` to the canonical `startup|resume|clear|compact` (only the Eidolons-owned entry is touched; idempotent). Pass `--no-heal` to skip the heal.

| Flag | Effect |
|------|--------|
| `--no-heal` | Skip the seamless `SessionStart`-matcher self-heal during the harness-shim refresh (default: heal a stale `startup`-only matcher in place). |

---

## `eidolons list`

Show Eidolons.

```
eidolons list                 # auto: installed if in a project, available otherwise
eidolons list --available     # everything in the nexus roster
eidolons list --installed     # only what's in this project
eidolons list --presets       # named presets
eidolons list --json          # JSON
```

---

## `eidolons roster`

Detailed roster inspection.

Use `locke`, `orran`, `ignis` and `nashu` for new work. The old IDs `atlas`, `idg`, `forge` and `vigil` respectively still resolve to the same members. A pinned older release keeps its own package ID and installed path.

```
eidolons roster                        # compact team cards
eidolons roster locke                  # full-color portrait
eidolons roster locke --compact        # single card with stats and handoffs
eidolons roster locke --portrait       # request artwork even in plain mode
eidolons roster locke --portrait=line  # ASCII line drawing in color
eidolons roster locke --portrait=ascii # printable ASCII
eidolons roster locke --methodology    # just methodology
eidolons roster locke --handoffs       # handoff contracts
eidolons roster locke --references     # research references
eidolons roster locke --json           # raw JSON
```

In a color terminal, naming an agent shows its [full portrait](terminal-art/gallery/README.md)
in UTF-8 half blocks, the same as `--portrait=block`. Allow 78 columns and
30 rows. Both color styles need a truecolor terminal. The plain theme and
members without portraits, such as CRYSTALIUM, keep the compact card.

Plain mode and redirected output keep the text summary. Request `--portrait`
explicitly to get printable ASCII in those cases. Set `FORCE_COLOR=1` to
capture a color edition in a file. `EIDOLONS_PLAIN=1` and the plain theme
still take precedence. Use the portrait separately from other roster views.

---

## `eidolons doctor`

Health check: manifest/lock consistency, per-member installs, host dispatch
wiring, release-integrity status surfaced from `eidolons.lock`, and (when
`.mcp.json` contains an `atlas-aci` entry) ghcr.io registry reachability.

```
eidolons doctor            # fast checks only (14 structural sections)
eidolons doctor --fix      # fast checks + attempt auto-repair via sync
eidolons doctor --deep     # fast checks + D1..D6 methodology integrity gates
eidolons doctor --deep --fix   # same as --deep; --fix is read-only for D1..D6
```

| Flag | Purpose |
|------|---------|
| `--fix` | Attempt to auto-repair simple structural issues (lockfile drift, missing host wiring). Read-only for methodology gates (D1..D6). |
| `--deep` | Run methodology-integrity gates D1..D6 after the fast checks. Required to catch broken outbound links, token-budget overruns, and content drift vs the release manifest. |

**Deep checks (--deep):**

| ID | Name | Threshold |
|----|------|-----------|
| D1 | `agent.md` token budget | MUST ≤ 1000 tokens (`wc -w × 4/3`) |
| D2 | `agent.md` outbound link resolution | All `(skills\|templates\|schemas)/*.{md,json,y[a]ml}` refs MUST resolve |
| D3 | `SPEC.md` outbound link resolution | Same as D2 against `SPEC.md` (absent on legacy installs → warn) |
| D4 | manifest_sha256 vs lock | MUST match; WARN-skip when lock has no sha (legacy / pre-1.4) |
| D5 | Host-vendor agent body contract | MUST reference `agent.md` + `SPEC.md`; zero legacy `<UPPER>.md` refs |
| D6 | Skills dual-write SHA parity | `.eidolons/<n>/skills/*.md` ↔ `.claude/skills/<n>-<basename>/SKILL.md` SHA MUST match |

D1..D6 are read-only: they report drift but never mutate `.eidolons/`. To repair methodology issues, run `eidolons sync` (re-installs each member) or `eidolons remove <member> && eidolons add <member>`.

The "Release integrity" section is read-only and derives entirely from the
`verification` field of each `eidolons.lock` member. To re-check against the
roster (commit/tree/archive checksum, manifest re-hash) run `eidolons verify`.

**ghcr.io reachability probe (Check 7):** when `.mcp.json` contains an
`atlas-aci` entry with a `ghcr.io/rynaro/atlas-aci@sha256:<digest>` arg, doctor
performs an anonymous-token HEAD against the ghcr.io v2 manifests endpoint:

- `pass: atlas-aci image reachable on ghcr.io` — digest is publicly reachable.
- `warn: atlas-aci image not reachable (offline? or pinned digest yanked? — try 'eidolons mcp atlas-aci pull --build-locally')` — network error or 404.

This probe is **non-fatal**: it does not increment the error count or change
the doctor exit code. It is silently skipped when `.mcp.json` is absent, when
there is no `atlas-aci` entry, or when `curl` is not on PATH.

**Pending Upgrades section:** doctor reads the roster's `versions.pins.stable`
for each declared member and reports any whose installed version (per
`eidolons.lock`) is behind. Two states:

- `<member>  <installed>  →  <latest>  (within <constraint>)` — applying
  `eidolons upgrade <member>` would advance the lock.
- `<member>  <installed>  →  <latest>  (constraint <constraint> — bump to allow)`
  — pinned-out: the constraint pins below the new latest, so `upgrade` is
  blocked until you edit the constraint in `eidolons.yaml`.

The section is informational only — it does not increment the error count or
change the exit code. Network failures degrade silently; the section is
skipped entirely when `eidolons.yaml` is missing.

---

## `eidolons memory`

Mechanical memory pre-flight (GAP-2). Surfaces prior project context from CRYSTALIUM into the SessionStart harness injection.

```
eidolons memory preflight [--query <s>] [--ttl <sec>] [--no-cache] [--timeout <sec>] [--explain]
```

### `eidolons memory preflight`

Runs a bounded one-shot CRYSTALIUM recall (out-of-MCP-session path) and emits a compact injectable digest. **Stdout IS the digest and nothing else.** All failure paths emit empty stdout and exit 0.

| Flag | Purpose |
|------|---------|
| `--query <s>` | Recall query. Default: `"project <slug> recent context"` (deterministic slug from `basename(PWD)` → lowercase → alnum-hyphen). Stable → TTL cache key is stable. |
| `--ttl <sec>` | Cache TTL in seconds. Default: 900 (15 min). Env: `EIDOLONS_MEMORY_PREFLIGHT_TTL`. |
| `--no-cache` | Bypass cache read AND write. Always runs live; never persists the result. |
| `--timeout <sec>` | Docker kill timeout in seconds. Default: 8. Env: `EIDOLONS_MEMORY_PREFLIGHT_TIMEOUT`. |
| `--explain` | Human-readable diagnostic mode (NOT for hook injection): gate status, cache hit/miss/age (read-only — never writes the cache), resolved docker invocation, recall exit code, record count, `total_tokens`, `slot_breakdown`, scope/layers. On a successful recall returning 0 records, prints an explicit `0 records returned — store may be empty, mis-scoped, or filtered (status/scope)…` line. Use when memory "works" but nothing ever comes back. |

**Docker args source:** reads `.mcp.json` `mcpServers.crystalium.args` (the already-rendered invocation). Transforms:
- Strips `-i` (interactive stdin flag — one-shot needs no stdin).
- Strips `--name <value>` pair (avoids collision with the running `crystalium-<slug>` serve container).
- Replaces trailing `python -m crystalium serve` with `python -m crystalium recall --query Q --scope-project SLUG --k 5 --format json`.
- Keeps image ref, `-v` volume, `-e CRYSTALIUM_*` env, `--cap-drop ALL`, `--security-opt` verbatim.

**TTL cache:** `.eidolons/harness/cache/preflight.json` — shape `{cached_at, query, digest}`. Cache HIT when `(now - cached_at) < ttl AND query == default_query`. Cache is project-local; stale entries rerun docker automatically.

**Timeout:** prefers `timeout(1)` if available (Linux/coreutils); falls back to background-watcher idiom (bash 3.2 safe) when absent (macOS default shell).

**Crystalium-present gate:** both `.mcp.json mcpServers.crystalium` AND `eidolons.mcp.lock name: crystalium` must be present. Either absent → empty stdout, exit 0.

**Digest format:** one `[layer/trust_tier] summary` line per record, truncated at 1500 chars.

**SessionStart arm:** `eidolons memory preflight` is called automatically from `harness_hook.sh` session_start mode (R28). Activates on `eidolons upgrade self`; no `harness install --force` needed. The digest is appended to `additionalContext` under a `## Prior project memory (CRYSTALIUM recall)` heading.

**Environment:**

| Variable | Default | Purpose |
|----------|---------|---------|
| `EIDOLONS_MEMORY_PREFLIGHT_TTL` | 900 | Cache TTL override (seconds) |
| `EIDOLONS_MEMORY_PREFLIGHT_TIMEOUT` | 8 | Docker kill timeout override (seconds) |

---

## `eidolons esuna`

[Esuna](https://github.com/Rynaro/esuna) filters shell output locally. It runs independently of the member roster, MCP servers and ECM. Ordinary `init`, `sync` and `harness install` leave it off unless you already configured it.

```bash
eidolons esuna install [--dry-run]
eidolons esuna run [--] <tool or Esuna command> [args...]
eidolons esuna enable --host HOST [--dry-run]
eidolons esuna enable --host codex --workspace-storage [--dry-run]
eidolons esuna check --host HOST [--json]
eidolons esuna disable --host HOST [--dry-run]
```

### Install and use the CLI

`install` runs Cargo with the upstream lockfile and a [pinned source revision](https://github.com/Rynaro/esuna/commit/8b449679a35d18005e16f57c9d67351923ed977c). This revision includes the fix for preserving unrelated JSON numbers during hook setup. Earlier builds also identify as 0.15.0. Use `--dry-run` to print the exact command offline. Building requires Git and Rust 1.80 or newer. Cargo installs the binary in its user install root. Include its bin directory (usually `~/.cargo/bin`) on the shell and host `PATH`. An existing compatible `esuna` on `PATH` works without the install step.

```bash
eidolons esuna run git status
eidolons esuna run cargo test
eidolons esuna run recall "$raw_path" --lines 20:40
eidolons esuna run gain --since 7d
```

`run` passes the argument list, streams and exit status through to Esuna. Use the path printed after `raw:` for `raw_path`. To inspect a large structured result, keep the producer’s original file and exit status, then run, for example, `eidolons esuna run records result.json --at /results --select /id`. Esuna’s `records` and `diagnostics` return 3 when more rows remain. Use the returned `next_offset` with `--offset` on the same input. For the full syntax, see the [upstream CLI reference](https://github.com/Rynaro/esuna/blob/main/docs/REFERENCE.md).

### Optional project hooks

Run from the project root. Each invocation selects one host. `enable` and `disable` delegate to `esuna init --project --agent …` with `--uninstall` for removal. Preview either change with `--dry-run`. Keep diffs and `*.esuna.bak` backups private because they can contain existing settings.

| `--host` | Esuna adapter | Project file |
|---|---|---|
| `claude-code` | `claude` | `.claude/settings.json` |
| `codex` | `codex` | `.codex/hooks.json` |
| `cursor`, `grok`, `grok-build` | `cursor` | `.cursor/hooks.json` |
| `opencode` | `opencode` | `.opencode/plugins/esuna.ts` |

```bash
eidolons esuna enable --host claude-code --dry-run
eidolons esuna enable --host claude-code
eidolons esuna check --host claude-code --json
eidolons esuna disable --host claude-code
```

**Codex approval behavior.** Esuna can emit `permissionDecision: "allow"` for eligible rewrites, including some build and test commands that execute project code. Set `ESUNA_CODEX_AUTO_ALLOW=0` in the host environment to suppress those rewrites. Review the [upstream hook behavior](https://github.com/Rynaro/esuna/blob/main/docs/HOOKS.md) and the host’s hook approvals before use. For Copilot or a workflow that requires manual wrapping, use `run`.

`check` reads `esuna.doctor.v1` and exits successfully only when Esuna reports readiness, the selected project registration is installed and no supported disable flag was detected. A global hook alone is insufficient. JSON includes the host, version, project and global statuses, `disabled_by` and `ok`. The check covers local configuration, including Claude’s `disableAllHooks`. Verify actual invocation in a fresh host session. Removing the harness preserves Esuna. Disabling the project hook leaves the binary, global settings and history in place. Esuna can report `drifted` after removal when a shared hooks file still contains other handlers.

### Codex workspace storage

A Codex session can run the hook yet show the full output if its sandbox prevents Esuna from saving the archive under your home directory. In that case, opt in to workspace storage from the project root. This requires Python 3.11+ and leaves sandbox permissions unchanged.

```bash
eidolons esuna enable --host codex --workspace-storage --dry-run
eidolons esuna enable --host codex --workspace-storage
eidolons esuna check --host codex --json
```

The installer sets `ESUNA_DATA_DIR` and `ESUNA_RECALL_DIR` under `shell_environment_policy.set` in `.codex/config.toml`. It preserves other settings and refuses conflicting values. The paths are absolute so commands in subdirectories use the same store. Keep these machine-specific lines local and repeat setup after moving the checkout. An ordinary terminal outside Codex still uses its own environment.

History and raw output live in `.eidolons/.esuna/` (mode `0700`, Git-ignored). Other commands in the same workspace can read them. Check that `.codex/hooks.json.esuna.bak` is also ignored in existing repositories. New Eidolons projects include that rule.

Start a fresh session in the trusted project and review the Esuna `PreToolUse` command in [Codex `/hooks`](https://learn.chatgpt.com/docs/hooks). Ask Codex to run a plain `grep` over a large, non-sensitive fixture. Verify the command was wrapped, then use `esuna recall "$raw_path" --lines 513:513` on the printed `raw:` path to check an omitted line. A passing registration check alone cannot confirm sandbox access or hook approval.

Run `eidolons esuna disable --host codex` to remove the project hook and unchanged managed settings. Edited settings and stored data are retained.

### Evidence and privacy

Esuna may store output and history under `~/.local/share/esuna`. Archive redaction is best effort and can change recovered bytes. `ESUNA_HISTORY=0` disables the history database only. Use `ESUNA_DISABLED=1` to bypass wrapping and filtering for sensitive or byte-exact commands. Review project filters before using Esuna’s explicit `trust` command. `gain` reports local estimates. Provider usage remains in `eidolons telemetry`.

---

## `eidolons harness`

Mechanical hook wiring — writes host-native hook shims so every prompt submitted inside a supported AI coding host is automatically enriched with routing context.

```
eidolons harness install [--hosts HOST,...] [--strict] [--force]
eidolons harness remove
eidolons harness status
eidolons harness check [--smoke --host codex]
eidolons run "<prompt>" [--host HOST | --preview] [--json] [--verify <envelope> [--verify-block]]
eidolons run --hook <host> [--session-start | --post-tool-use | --stdin]
```

### `eidolons harness install`

Writes shim scripts under `.eidolons/harness/hooks/` and merges hooks blocks into host config files.

| Flag | Purpose |
|------|---------|
| `--hosts HOST,...` | Comma-separated host subset (`claude-code`, `codex`, `copilot`, `cursor`, `opencode`). `grok` and `grok-build` select `cursor`. Default: all hosts in `eidolons.yaml hosts.wire`. |
| `--strict` | Enable the strict enforcement tier (see below). |
| `--protect GLOB` | Add a file-glob to the protected set. May be repeated. Protected globs are denied in ALL contexts including subagents. |
| `--force` | Overwrite existing shims even when already up-to-date. (The `SessionStart` merge is an upsert: a stale `startup`-only matcher on the Eidolons-owned entry is healed in place.) |
| `--no-heal` | Skip the seamless `SessionStart`-matcher self-heal during the internal `--refresh-shims-only` refresh (default: heal). |

**Base tier (default):** writes `UserPromptSubmit.sh` + `SessionStart.sh` shims for claude-code and codex; `sessionStart` shim for copilot; `sessionStart` shim + `.cursor/hooks.json` for cursor. Merges a hooks block into `.claude/settings.json` (claude-code) and `.codex/hooks.json` (codex); merges Cursor `sessionStart` into `.cursor/hooks.json` (foreign hooks preserved). OpenCode receives no base shims (surfaces ride `eidolons sync` / plugin).

Set `harness.hook_failure_policy` in `eidolons.yaml` to `fail-open` (default), `warn`, or `fail-closed`. On a routing-hook failure, fail-open records a local event without adding routing context, warn adds visible failure context, and fail-closed returns a blocking hook result. Under fail-closed, empty kernel output blocks any nonempty ordinary prompt; task-completion notifications remain exempt. `eidolons harness check` checks local registration and shim syntax; `eidolons harness check --smoke --host codex` also runs the local SessionStart and UserPromptSubmit shims against a fixed scout prompt without calling a model. It cannot prove Codex invoked the hooks. Codex project hooks in `.codex/hooks.json` require project trust and approval of the exact hook hash through `/hooks`; see the [Codex hooks guide](https://learn.chatgpt.com/docs/hooks). `eidolons harness status` reports runtime qualification and observed hook execution as unknown until there is runtime evidence.

**Strict tier (`--strict`):** adds a `PreToolUse` shim layer on top of the base tier.

| Host | Strict mode | Shim output | Caveat |
|------|-------------|-------------|--------|
| claude-code | `block` | `{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"..."}}` (exit 0) | Subagent invocations (agent_id present in event JSON) are allowed through — delegate-or-deny. Protected globs deny in ALL contexts. |
| codex | `advisory` | `{"decision":"block","reason":"..."}` (exit 0) | Protected-glob denials only; host may still proceed. |
| opencode | `advisory` | Plugin `.opencode/plugins/eidolons.js` throws on edit tools | Caveat: opencode#5894 subagent bypass — plugin not invoked for subagent calls. |
| cursor | refused | CLI prints reason and exits non-zero | `beforeSubmitPrompt` cannot inject `additional_context`; sessionStart inject is base-tier only. |
| copilot | — | Not available | No `PreToolUse`-equivalent hook in copilot. |

**`#16952` guard:** The UPS shim and `eidolons run` both exit 0 immediately when the prompt is a task-completion notification (`"Agent ... completed"` shape or `<task-notification>` suffix). This prevents double-routing on subagent hand-off completions (Claude Code issue #16952).

**Idempotency:** repeat runs produce byte-identical output (lock + shim files). Use `--force` to re-write even when shims appear current.

**Lock record (`eidolons.lock harness:`):**

```yaml
harness:
  schema_version: "1"
  hosts_wired: [claude-code, ...]
  shim_paths: [.eidolons/harness/hooks/claude-code/UserPromptSubmit.sh, ...]
  settings_json_patched: true
  codex_hooks_json_patched: true
  strict: [claude-code]          # present only when --strict used
  strict_modes:                  # present only when --strict used
    claude-code: block
  protect: ["src/**", ...]       # present only when --protect used
```

### `eidolons harness remove`

Reverses `harness install`: removes shim files, reverts the settings/hooks JSON merges, removes the opencode advisory plugin if present, and clears the `harness:` key from `eidolons.lock`. Preserves all sibling keys in merged JSON files.

### `eidolons harness status`

Read-only report of the current harness state. Reads `eidolons.lock` and performs existence checks on shim files.

- Reports per-host effective tier and enforcement mode (`[inject-only]`, `[strict:block]`, `[strict:advisory]`).
- Lists strict-refused hosts (e.g., cursor in manifest wire set).
- Reports shim presence (`[present]` / `[MISSING]`).
- `settings.json patched` / `codex hooks patched` are **reality probes**, not lock reads: true iff the host file exists AND wires an eidolons hook (exact match on the host-scoped recorded shim path when available; conservative `eidolons` grep fallback; probe failures degrade to `false`).
- Reports cursor static surfaces (`.mdc` + AGENTS.md dispatch-pointer) when cursor is in `hosts.wire`.
- Warns about `.codex/agents/<name>.md` files (Codex only reads `.toml` — G10).

### `eidolons run`

The routing kernel checks the selected members against the project manifest, lock, installed packages and host adapters. Every step in a chain must be available on the same host. Use
`--json` to inspect the eligible hosts in `routing_hosts` and the user’s restrictions in `route_contract.write_constraints`. The router records explicit approval conditions in `route_contract.operation_preconditions` and withholds the affected operation. The hook
sends a compact instruction with the route, model tiers and restrictions.
A read-only route skips the ESL request to open a change. The host remains
responsible for enforcing each restriction.

| Flag | Purpose |
|------|---------|
| `--host HOST` | Require a complete route on this host. With no host specified, the router looks for a host that can run every step. |
| `--preview` | Simulate routing against the full catalogue without dispatching or recording a project route. |
| `--hook HOST` | Emit the host’s hook JSON. Only Claude Code receives Task tool instructions. |
| `--session-start` | Share 4,000 characters across the routing digest, lifecycle instructions, context pins and memory. Recall uses the remaining space. |
| `--post-tool-use` | Read a tool event on stdin. The adapter receives only session and window telemetry and a transcript path. It emits context on a zone change. |
| `--stdin` | Read a prompt from the event JSON’s `.prompt` field on stdin. |
| `--verify PATH` | Check an incoming ECL envelope before routing and record the verdict. The default mode is warn. |
| `--verify-block` | Require `--verify PATH` and a passing verdict. Exit 3 on an integrity rejection or 2 on a missing argument or verifier error. Session and tool events reject verification options. |
| `--trance` | Supply the stakes signal. Escalation also requires sufficient confidence and complexity, currently over 25 files or over 5 modules. |

Routing 1.1 also reports `degraded_mode` or `degraded_mode_per_step`, the
member’s `escalation` policy and `fallthrough_reason` for a host-tier fallback.
Only TRANCE routes include `model_tier_lead` and `model_tier_workers`.

### `doctor --deep` D12 gate

`eidolons doctor --deep` includes gate **D12 — harness lock⇄files consistency**:

- Reads `harness.shim_paths` from the lock and asserts every shim exists and is executable.
- Asserts `settings.json` valid JSON + UserPromptSubmit entry present (when claude-code wired).
- Asserts `codex hooks.json` valid JSON (when codex wired).
- Asserts `opencode.json` valid JSON (when opencode wired).
- Asserts strict hosts never include cursor (unsound surface).
- Warns on orphan shims (exist on disk but not in lock) and advisory plugin without strict record.
- Skips entirely when `harness.schema_version` is absent from the lock.

Exit 0 when D12 passes or skips; the harness error counter increments on FATAL items.

### `doctor --deep` D13 gate

**D13 — memory recallability** (project-level, crystalium-gated):

- Skips cleanly when crystalium is not in both `.mcp.json` and `eidolons.mcp.lock`.
- Runs the container's `crystalium doctor` and a `recall --k 3` probe via the same docker-args transform as `memory preflight` (shared plumbing: `cli/src/lib_memory_probe.sh`); hard 10 s timeout each.
- PASS with record count, or `WARN crystalium store returns 0 records — memory is effectively write-only (check scope keys, crystal status, embeddings)`. Unreachable/timeout ⇒ WARN. Never FATAL.

### `doctor --deep` D14 gate

**D14 — routing shape** (nexus-level, fatal — this is data integrity, not a probe): validates `roster/routing.yaml` 1.1 keys mechanically — `degraded_mode ∈ {fanout, sample-select}`, `fallback`/`escalation.reroute_to` reference existing eidolons (dangling = FAIL), `escalation.on_fail ∈ {reroute, escalate-tier}`, `max_escalations` int ≥ 1, `trance.{lead,workers}_tier ∈ {light, standard, deep}`.

---

## `eidolons model`

Vendor-neutral model management: assign each Eidolon a tier (`light < standard < deep`), pick a vendor profile, and let the nexus resolve and write the concrete model into each host-native agent descriptor.

```
eidolons model                          # interactive picker (TTY) / usage (non-interactive)
eidolons model list [--host HOST]       # show profiles and mark the active one
eidolons model show [<eidolon>] [--host HOST] [--json]
eidolons model use <eidolon>@<tier|model> [--host HOST]
eidolons model profile <name> [--host HOST]
eidolons model reset [<eidolon>] [--host HOST]
```

[Grok Build](model.md#grok-build-profiles) defaults to `grok-build` for included models. Select `grok-build-multi-vendor` to allow separately billed Claude models. The old profile names `cursor-native` and `cursor` retain those respective choices. For host selection, `--host grok-build`, `--host grok` and `--host cursor` all target `models.hosts.cursor`.

Profiles live in `roster/model-profiles.yaml`; per-Eidolon tiers live in `roster/routing.yaml`. An explicit global profile must cover each managed wired host, or `models.hosts.<host>.profile` must supply a compatible override. Codex named descriptors get both top-level `model` and `model_reasoning_effort`; `members[].model.hosts.<host>` in `eidolons.lock` records each host separately. Managed Codex projects pin unnamed children to the selected profile's light model and effort by default; `models.codex.unnamed_subagents` can override that pair, set a concurrency limit, or opt into parent inheritance with `inherit: true`. `eidolons doctor --deep` (D9) checks descriptor drift. Exit codes: `0` success · `2` bad arguments or unknown target · `3` resolve miss · `4` explicit descriptor or lock write failure. See [`docs/model.md`](model.md) for the three-host migration example and policy precedence.

---

## `eidolons verify`

Read-only release integrity verification for installed members.

```
eidolons verify
eidolons verify locke ramza
```

For releases with roster metadata, mismatched commits, Git trees, archive
checksums, or installed manifest checksums fail the command. Members without
release metadata warn in compatibility mode.

---

## `eidolons verify-release`

Layer 2 methodology integrity: compare installed Eidolons against a fresh
re-derivation from their upstream-pinned releases.

```
eidolons verify-release
eidolons verify-release --eidolon locke --eidolon ramza
eidolons verify-release --strict
eidolons verify-release --no-fetch
eidolons verify-release --json
```

| Flag | Purpose |
|------|---------|
| `--eidolon NAME` | Verify only this Eidolon. Repeatable. Unknown name → error. |
| `--strict` | Exit non-zero on any drift. Default: WARN-only (exit 0 even with drift). |
| `--no-fetch` | Use per-version cache only; do not fetch upstream. Cache miss → error. Useful for offline CI. |
| `--json` | Emit a machine-readable JSON report on stdout (see schema below). |

**What it does.** For each Eidolon in `eidolons.lock`, `verify-release`:

1. Fetches (or reuses the cache for) the pinned upstream version.
2. Runs the per-Eidolon `install.sh` into a temp directory, honoring the same `--hosts` and `--shared-dispatch` flags as `eidolons sync`.
3. SHA-256 diffs every file in the temp install against the consumer's on-disk `.eidolons/<name>/` tree.
4. Reports per-file status: **OK** (matching), **DIFFER** (different SHA), **MISSING** (in upstream, not on consumer), **EXTRA** (on consumer, not in upstream).
5. Excludes `install.manifest.json` from the diff — timestamp drift is expected.

**Catches:**

- Local file tampering after install.
- Mid-install corruption that fooled `doctor --deep` D4 (lock + files matched each other but both differ from upstream).
- Accidentally deleted files under `.eidolons/<name>/`.
- Files added under `.eidolons/<name>/` that aren't part of the install.

**Exit codes:**

| Code | Condition |
|------|-----------|
| 0 | All checks ran; no drift — or drift detected and `--strict` not passed. |
| 1 | `--strict` passed and at least one drift detected. |
| 1 | Hard error (no `eidolons.lock`, unknown `--eidolon`, cache miss with `--no-fetch`, installer failure). |
| 2 | Unknown flag. |

**`--json` schema with a legacy pin to `atlas@1.7.1`**

```json
{
  "cli_version": "1.12.0",
  "checked_at": "2026-05-26T14:32:17Z",
  "strict": false,
  "summary": { "verified": 5, "drifted": 1, "errors": 0 },
  "members": [
    {
      "name": "atlas",
      "version": "1.7.1",
      "status": "ok",
      "file_count": 124,
      "diff": []
    },
    {
      "name": "spectra",
      "version": "4.5.1",
      "status": "drift",
      "file_count": 98,
      "diff": [
        { "status": "DIFFER", "path": "skills/planning/SKILL.md",
          "tmp_sha": "a3f5...", "consumer_sha": "9e21..." },
        { "status": "EXTRA", "path": "skills/custom-user-skill.md",
          "tmp_sha": null, "consumer_sha": "c0ff..." }
      ]
    }
  ]
}
```

`status` per member: `ok | drift | error`. `diff[]` entries: `status` in `DIFFER | MISSING | EXTRA`.

**Remediation:** drift is diagnostic only. `verify-release` is read-only and never repairs. To restore:

```
eidolons sync                                     # all members
eidolons remove <name> && eidolons add <name>     # one member
```

---

## `eidolons canary`

Layer 3 integrity: print an Eidolon's canary mission prompt or validate a saved LLM response against structured criteria. Human-in-the-loop: the CLI never invokes an LLM itself.

```
eidolons canary <name>                       # prompt mode
eidolons canary <name> --validate <file>     # validate mode
eidolons canary --list                       # list mode
eidolons canary --memory                     # memory round-trip mode
```

### Modes

| Mode | Invocation | What it does |
|------|-----------|--------------|
| **prompt** | `eidolons canary <name>` | Print mission prompt + expected output shape + validation criteria |
| **validate** | `eidolons canary <name> --validate <file>` | Check saved LLM output against mission criteria |
| **list** | `eidolons canary --list` | Scan cache; report mission status per Eidolon (three states) |
| **memory** | `eidolons canary --memory` | crystalium memory probe against the live project store: SKIP (crystalium not gated in / docker not on PATH). Otherwise runs a capability probe (`commit --help`) first. **crystalium >= 1.7** (has the `commit` CLI verb): TRUE write→recall round trip — commits a uniquely-tokened canary record, recalls it back by that token, best-effort forgets it (cleanup failure never changes the verdict, WARN to stderr only) — PASS (record found on recall) / FAIL (commit refused, or committed but not recallable). **crystalium < 1.7** (capability probe fails): falls back to the original recall-only liveness check — PASS (records returned) / INCONCLUSIVE (reachable, 0 records) / FAIL (unreachable) — and the PASS/INCONCLUSIVE text says explicitly it's liveness-only. Deliberately not crystalium's own `canary` subcommand either way (that A/B-evals a fresh ephemeral store, a different question). Output always states exactly what is and isn't checked. |

### Flags

| Flag | Default | Behaviour |
|------|---------|-----------|
| `--validate <file>` | unset | Switches to validate mode; file must exist and be readable |
| `--list` | unset | Switches to list mode |
| `--mission <id>` | first in file | Select a non-default mission by ID |
| `--json` | false | Emit machine-readable JSON on stdout; suppress human output |
| `-h, --help` | — | Print usage; exit 0 |

### Exit codes

| Code | Meaning |
|------|---------|
| `0` | Prompt printed, OR validation all PASS/INCONCLUSIVE, OR list printed |
| `1` | Validation had ≥1 FAIL criterion |
| `2` | Misuse: unknown name, missing file, unknown flag |

### Validation DSL

Each criterion in `evals/canary-missions.md` follows `- <SEVERITY> <verb>: <argument>`:

| Severity | On mismatch |
|----------|------------|
| `MUST` | FAIL → exit 1 |
| `SHOULD` | Downgraded to INCONCLUSIVE → never causes exit 1 |

Four recognized verbs:

| Verb | Argument | Check |
|------|----------|-------|
| `contain heading: <text>` | exact markdown heading | `grep -Fxq` against lines stripped of leading whitespace |
| `contain phrase: <regex>` | extended regex | `grep -Eq` against full output |
| `mention paths: <p1>, <p2>, ...` | comma-separated path tokens | ALL tokens must appear (each `grep -Fq`) |
| `have token count between X and Y` | two integers | word-count × 4/3 ≥ X and ≤ Y |

Unrecognized verbs → INCONCLUSIVE (`"unrecognized criterion"`), never FAIL.

### JSON output schema

All `--json` emissions share:

```json
{
  "schema_version": "1.0",
  "mode": "prompt|validate|list",
  ...
}
```

Validate mode with a legacy pin to `atlas@1.7.1`

```json
{
  "schema_version": "1.0",
  "mode": "validate",
  "eidolon": "atlas",
  "version": "1.7.1",
  "mission_id": "default",
  "summary": { "pass": 3, "fail": 0, "inconclusive": 0 },
  "criteria": [
    { "criterion": "- MUST contain heading: ## Mission Brief",
      "severity": "MUST", "result": "PASS", "reason": "" }
  ]
}
```

### `evals/canary-missions.md` format

The file lives in the per-version cache at `~/.eidolons/cache/<name>@<version>/evals/canary-missions.md`. It is not shipped to the installed project tree.

```markdown
## Mission: default

### Prompt
<verbatim prompt to feed the LLM>

### Expected output shape
<prose description — human-readable, ignored by the validator>

### Validation criteria
- MUST contain heading: ## Mission Brief
- MUST contain phrase: FINDING-
- MUST mention paths: skills/abstract.md, skills/locate.md
- SHOULD have token count between 1000 and 3000
```

Multiple missions per file are supported. The first `## Mission:` heading is the default; `--mission <id>` selects others.

### Workflow

```
# Step 1: print the prompt
eidolons canary locke

# Step 2: paste into your LLM (Claude Code, claude.ai, API, ...)
# and save the response to a file

# Step 3: validate
eidolons canary locke --validate /path/to/response.md
```

### Notes

- Missing `evals/canary-missions.md` → warn + exit 0 (soft; not every Eidolon has authored missions yet).
- `canary --list` is a fast cache inspection; it does **not** fetch. Absent cache → `(cache not populated; run 'eidolons sync')`.
- `canary --list` uses three display states: `✓` (file exists AND ≥1 `## Mission: <id>` heading parses), `⚠` (file exists but 0 DSL missions found — legacy format), `·` (no `evals/canary-missions.md` at all). Summary line reports all three counts: `N with parseable missions, N with file-only (legacy format), N with no file`.
- `--json` list output uses `schema_version: "1.1"` and per-member `status` field (`"parsed"` / `"legacy"` / `"missing"`). Summary fields are `parsed`, `legacy`, `missing`.
- Requires `eidolons.lock`. Run `eidolons add <name>` first if the member is not in the lock.

---

## `eidolons eval chain`

Qualify the **Eidolons v5.0.0** Codex route on a bundled Python slug-ID allocation task. The command installs the tagged RAMZA 1.1.0 and Vivi 1.4.0 packages into a new fixture project and verifies their release identities. RAMZA runs read-only. Vivi receives RAMZA’s complete plan and can edit the fixture. Each worker must observe the pinned CLI path and version inside its own shell before starting work.

```bash
eidolons eval chain --out ./chain-run
```

From a checkout containing this feature, use `EIDOLONS_NEXUS="$PWD" ./cli/eidolons eval chain --out ./chain-run`. The run requires Python 3.11+, Git, Bash, jq, a YAML reader supported by the CLI, an authenticated Codex CLI with access to the released models, and a running Docker engine. The qualification consumes two model sessions. The first run downloads the release repositories and the digest-pinned Atlas-ACI checker image.

| Option | Effect |
| --- | --- |
| `--out NEW_DIR` | Create a private evidence directory. The default creates a temporary directory and prints its path. An existing directory is refused. |
| `--timeout SECONDS` | Set the time limit per worker. The default is 600 seconds. |
| `--release-source REPO` | Copy the exact release tag from a local Git repository. The expected commit, tree and archive digest still apply. |
| `--member-cache DIR` | Copy the tagged `ramza@1.1.0` and `vivi@1.4.0` Git repositories from this cache. |

A successful run prints the patch SHA-256. The checker applies those exact bytes to a clean baseline and runs the original suite, candidate suite and independent behavioral checks in network-isolated containers. The candidate tests must also detect a deliberately incorrect allocator. Live generations can produce different valid patches. Replaying the same patch exercises the same acceptance cases.

Keep the printed digest separately. A reviewer needs only `receipt.json` and `candidate.patch` from the run to repeat the check. The worker transcripts stay in the private run directory. Supply the retained digest to also check the identity of the patch against your own record.

```bash
eidolons eval chain --verify ./chain-run --expect-sha256 "$PATCH_SHA256"
```

Replay requires Git and the Docker checker. It rebuilds the fixture from the qualification code, grades the patch without a Codex session, and leaves the original receipt intact. A failed or interrupted live run exits unsuccessfully and records the last phase reached.

## `eidolons eval swe --matrix` / `eidolons eval baseline`

The (arm × suite) matrix runner and its regression tracker — the H-WIN measurement instrument.

```
eidolons eval swe --matrix evals/arms/h-win.json [--smoke] [--no-store] [--suite-file evals/kupo-keep-suite.yaml] [--k N]
eidolons eval baseline <suite> [--label <arm-label>] [--against <scorecard.json>]
```

Each matrix arm runs the same frozen suite. Its settings apply only to its edit hook. The evaluator records every repeat, separates invalid setup or grading from unsuccessful repairs, and writes one directory per invocation under `evals/results/runs/`. The final `matrix.json` includes comparisons against the optional control arm. `--min` applies to every arm. Invalid measurements exit 2. `--smoke` uses reference fixes without calling a model. `--no-store` skips persistence.

Baseline compares two matching runs. Exit 5 indicates a lower resolution rate, lower all-repeat reliability or a previously resolved task that regressed. Exit 1 indicates unusable or incompatible evidence. `--allow-legacy` enables descriptive comparisons between two older unpinned cards. See [the scorecard store](../evals/results/README.md) for the evidence fields and limits.

The weekly workflow runs smoke fixtures. A billed workflow is opt-in and requires an approved editing environment and verifier wrapper. No fixture result changes a routing or model default.

### `eidolons canary --host`

```
eidolons canary --host <claude-code|codex|copilot|cursor|opencode>   # one host
eidolons canary --all-hosts                                          # all five
```

Per-host effective-tier canary: probes the actual host surfaces (shims present+executable, settings/hooks wired, strict recipes) against the lockfile's `harness.hosts_wired`/`strict` expectations — PASS (reality matches lock) / FAIL (lock claims what reality doesn't back, with reasons) / SKIP (host not wired). Same probes as doctor D12, but per-host verdicts instead of one aggregate.

---

## `eidolons eval compliance`

This command measures whether a host dispatches the full agent sequence declared for each prompt. Arm A runs with the harness installed. Arm B uses the project's prose routing instructions.

```bash
eidolons eval compliance --smoke --json          # free pipeline self-test (fake driver)
eidolons eval compliance --dry-run --k 2 --arm both   # print the billed-session cost, stop
# live (billed) — see .spectra/harness-mechanization/runbook-compliance.md:
EIDOLONS_COMPLIANCE_NO_LIVE= eidolons eval compliance --arm both --k 2 --yes --json
```

### Options

| Flag | Meaning |
|---|---|
| `--smoke` | Run the whole pipeline against a canned fake driver. No model, no billing. CI default. |
| `--dry-run` | Print the `COST: n_prompts × arms × k` session count and exit 0 without calling a driver. |
| `--yes` | Required to start a live (billed) run. Without it, a non-smoke/non-dry run dies with the cost message. |
| `--arm A\|B\|both` | Which arm(s) to run (default `both`). A = harness wired; B = prose cortex only. |
| `--k N` | Repeats per prompt (default 1). Use ≥2 for any headline claim — k=1 is noise. |
| `--driver '<cmd>'` | Substitute the default `claude -p` driver. The command gets the prompt on argv and stdin and must emit the host stream on stdout. |
| `--model <m>` | Model for the default driver (default `sonnet`). |
| `--max-turns N` | Cap turns per session (default 3). Allow enough turns for the entire expected chain and a successful terminal result. |
| `--suite-file <path>` | Prompt suite (default `evals/compliance-suite.yaml`). |
| `--min N` / `--gate` | Exit 1 if Arm A falls below the selected threshold. At `k=1` this uses `correct_target_rate`. At `k>1` it uses `stability_passk`. |
| `--keep` / `--capture-sample` | Keep fixtures / save the raw stream for parser reconciliation. |
| `--json` | Emit the machine-readable scorecard on stdout. |

### Scorecard

Each prompt declares its expected dispatch sequence in `expected_dispatch`. Controls require an empty sequence. A correct repeat requires a completed driver session and an exact match to the declared sequence. Each prompt’s `repeats` array records individual observations.

The scorecard reports `delegation_rate`, `correct_target_rate`, `control_pass_rate`, `stability_passk` and a per-class breakdown. `correct_target_rate` counts routed prompts with at least one correct repeat. At `k>1`, the gate uses `stability_passk`, which requires every repeat for a routed prompt to pass. The top-level `delta` compares the two arms, and `gate` records the verdict and threshold.

### Safety

The instrument never bills from tests. `eval_compliance.sh` refuses the default `claude`
driver when `EIDOLONS_COMPLIANCE_NO_LIVE=1` is set; the bats `setup()` exports it, so the
suite cannot spawn a billed session even if a test omits `--smoke`. Clear the variable only
for a deliberate, supervised live run (runbook). A custom `--driver` bypasses this net and
owns its own cost gating.

---

## `eidolons nexus`

Inspect and control the nexus roster channel — the split between the pinned CLI
version and the floating roster data.

```
eidolons nexus <subcommand> [options]
```

### `eidolons nexus refresh [--quiet]`

Force a roster data refresh now. Fetches **only** the data-layer paths
(`roster/`, `EIDOLONS.md`, `methodology/cortex/`) from the channel ref, leaving
the CLI code (`cli/`, `schemas/`, `VERSION`) pinned at the installed tag.

Honors skip-guards: no-op (prints "skipped") when `EIDOLONS_NEXUS` is set or
`EIDOLONS_SKIP_REFRESH=1`. Non-fatal when offline. Exit 0 always.

| Flag | Purpose |
|------|---------|
| `--quiet` | Suppress informational output (only errors go to stderr). |

### `eidolons nexus channel [<ref>]`

Get or set the roster channel (the `~/.eidolons/nexus/.roster_ref` sidecar).

- **No arg**: print the current channel. Exit 0.
- **With `<ref>`**: set the roster channel. Accepted values:
  - `main` — track the `main` branch (default).
  - `stable` — magic token: at each refresh, resolves to the latest published
    release tag via `nexus_latest_tag`. Useful for "track releases, not main".
    If offline at refresh time, the refresh is skipped non-fatally.
  - `<tag>` e.g. `v1.16.0` — freeze to a specific tag.
  - `<sha>` — pin to a specific commit.
  - `<branch>` — track any remote branch.

| Exit code | Meaning |
|-----------|---------|
| 0 | Success |
| 2 | Empty / whitespace-only arg |

### `eidolons nexus status`

Read-only split report: CLI version/ref and roster channel/effective/freshness.

```
CLI
  version:    1.16.0
  ref:        v1.16.0
  commit:     a3b4c5d
ROSTER
  channel:    main  (effective: main)
  cache HEAD: f9e8d7c
  upstream:   f9e8d7c  | unreachable
  freshness:  up-to-date | behind (run: eidolons nexus refresh) | unknown (offline)
```

Upstream probe is gated by skip-guards (offline-safe). Exit 0 always.

### Reproducibility model

The **CLI code is pinned** at `.install_ref` (updated only by `eidolons upgrade
self`). The **roster catalogue floats** at `.roster_ref` (updated by
`nexus_refresh` on every `sync`/`init`/`upgrade`/`mcp install`/`mcp upgrade`).

Per-member integrity (commit/tree/archive SHA) is **still verified** at
install/upgrade time — floating the catalogue only changes *which* pins are
visible, never their verification. Users who need a fully frozen catalogue
(reproducible builds, air-gap) run:

```bash
eidolons nexus channel stable   # track latest release tag
eidolons nexus channel v1.16.0  # freeze to exact tag
export EIDOLONS_SKIP_REFRESH=1  # disable all auto-refresh
```

---

## `eidolons upgrade`

Surface and apply upgrades for installed members.

```
eidolons upgrade [TARGET] [OPTIONS]                 # default: project scope (members)
eidolons upgrade --check [SCOPE] [TARGET] [--json]  # read-only diff
eidolons upgrade --system  [OPTIONS]                # nexus only (git fetch + reset --hard)
eidolons upgrade --project [TARGET] [OPTIONS]       # explicit project scope
eidolons upgrade --all     [OPTIONS]                # nexus then members
```

| Flag / arg | Purpose |
|------------|---------|
| `TARGET` | Member name or comma-separated list (mutually exclusive with `--system` / `--all`). |
| `--check` | Read-only diff: prints nexus and member upgrade availability, no disk writes. Pair with `--system` or `--project` to narrow the report. |
| `--system` | Upgrade only the nexus at `~/.eidolons/nexus` (`git fetch + reset --hard`). For an atomic, integrity-verified self-upgrade, use `eidolons upgrade self` instead. |
| `--project` | Operate on cwd members. Equivalent to bare `eidolons upgrade` when given alone; useful for explicit symmetry with `--system` and for narrowing `--check`. |
| `--all` | Upgrade nexus first (must succeed), then members. Equivalent to `--system --project`. |
| `--json` | Combine with `--check` for machine-readable output (banner stays on stderr). |
| `--yes`, `-y` | Skip the confirmation prompt before mutating. |
| `--non-interactive` | Fail on prompts. Mutating runs require `--yes`. |
| `--dry-run` | Print plan without fetching or invoking any per-Eidolon `install.sh`. |

**Pin policy:** member constraints in `eidolons.yaml` are respected. A roster `versions.latest` that exceeds the constraint is reported as `pinned-out` and skipped — `upgrade` never auto-edits constraints.

**Idempotency:** a second run with no roster change reports "all members up-to-date" and leaves `eidolons.lock` mtime untouched.

**Network failure:** `--check` degrades gracefully (10s timeout on the nexus probe; member rows are purely local). Mutating runs fail per-member; the final exit code is 1 if any member upgrade failed. `eidolons upgrade --system` exits 1 if the nexus fetch fails (state is left untouched).

**Statuses (`--check`):** `up-to-date`, `upgrade available`, `pinned-out`, `not-installed`.

---

## `eidolons upgrade self`

Upgrade the nexus CLI itself using a staged, integrity-verified replacement.

```
eidolons upgrade self                      # upgrade to latest stable
eidolons upgrade self --ref vX.Y.Z         # pin to a specific tag or commit
eidolons upgrade self --check              # read-only: show what would change
eidolons upgrade self --rollback           # revert to nexus.prev
eidolons upgrade self --force              # skip dirty-tree and downgrade guards
eidolons upgrade self --non-interactive    # fail on any prompt (for CI)
eidolons upgrade self --allow-unverified   # proceed when integrity has no evidence
```

| Flag | Purpose |
|------|---------|
| `--ref REF` | Specific git tag, branch, or commit SHA to upgrade to. Default: latest stable tag. |
| `--check` | Read-only mode: prints the current version, latest available, and upgrade plan. No disk writes. |
| `--rollback` | Swap `~/.eidolons/nexus.prev` back into place. Only one previous version is retained. Exit 7 if no `nexus.prev` exists. |
| `--force` | Skip the dirty-tree guard and downgrade confirmation. Required when the current nexus has uncommitted changes. |
| `--non-interactive` | Fail instead of prompting (e.g. downgrade confirmation). Safe for CI use. |
| `--allow-unverified` | Proceed when release integrity has no evidence either way (`absent`/`network`/`placeholder`). Never overrides an invalid integrity policy, a detected mismatch, or a corrupt clone. |

**How it works.** `upgrade self` never modifies your current install until it is safe to do so:

1. Resolves the target ref (default: latest stable tag via `git ls-remote`).
2. Checks whether current version already matches — exits 0 (no-op) if so.
3. Validates the shared integrity policy, then clones the target into `~/.eidolons/nexus.new/`. An invalid policy refuses with exit 5 before fetching the replacement, including for non-tag refs and `--allow-unverified`.
4. Verifies integrity by consulting **two sources** and requiring every non-placeholder value they report to agree: the **upstream default branch** (`origin HEAD`, reached through the remote the fresh clone already has — the only source that can structurally hold a release's own commit/tree/archive SHA-256, since the metadata-recording PR merges *after* the tag) and the **currently installed** nexus's own `roster/index.yaml` (the more independent witness, since it predates this fetch and so is the only source that can notice a tag that moved since the last sync). Adding the upstream source only ever makes verification *stricter* — it joins the installed roster, it does not replace it. When sources disagree about which kind of evidence they hold, the most severe wins: `mismatch > corrupt > absent > network > placeholder`. A detected mismatch always refuses (exit 5) regardless of enforcement mode or `--allow-unverified`. With no evidence anywhere, `strict` refuses (exit 5) unless `--allow-unverified` is passed or `EIDOLONS_INTEGRITY_ENFORCEMENT=warn`; placeholder-only release metadata (the bootstrap-window sentinel) follows the same rule: strict refuses without explicit opt-in, while advisory or explicitly allowed upgrades warn and proceed unverified. The terminal summary always carries the outcome: `(integrity: verified)`, `(integrity: verified:local-only)`, or `(integrity: UNVERIFIED - <reason>)`.
5. Runs a smoke test: `bash ~/.eidolons/nexus.new/cli/eidolons --version --quiet` exits 0. Exit 6 on failure.
6. Writes installation metadata in the validated staged clone, preserving existing `.roster_ref` bytes, then renames:
   - `~/.eidolons/nexus` → `~/.eidolons/nexus.prev`
   - `~/.eidolons/nexus.new` → `~/.eidolons/nexus`
7. The symlink at `~/.local/bin/eidolons` is unchanged — it already points at `~/.eidolons/nexus/cli/eidolons`.

On handled failures and interruptions before the swap, the current install is retained. Clone and integrity failures remove staging; smoke failure leaves `nexus.new` for inspection, and interruption may leave it for cleanup on the next attempt. The two renames are not one atomic transaction; this does not guarantee recovery from `SIGKILL` or power loss.

**Downgrade detection.** If `--ref` targets a version older than the current install, the command warns and requires explicit confirmation (or `--force` / `--non-interactive` with `--force`).

**Dirty-tree guard.** Tracked edits, including `.gitignore` and tracked installation sidecars, refuse replacement. Untracked root installation sidecars (`.roster_ref`, `.install_date`, `.install_ref`, `.install_commit`) are distinguished from user changes; similarly named files in nested directories are not exempt. Existing refresh-managed roster, `EIDOLONS.md`, and `methodology/cortex` exclusions remain. Failure to inspect Git state refuses replacement. Review and deliberately commit or stash user changes before retrying.

Linked worktrees and separate-Git-directory installations support safe checks, but replacement and rollback refuse to relocate them.

### Legacy installation recovery

The repair must run from a trusted source checkout containing the patched updater. Running that checkout's `cli/eidolons` dispatcher against an old nexus still selects the old installed updater; the patch does not retroactively replace an installed executable.

Set both paths to the old standalone installation's home and its `nexus` child, so staging and previous-installation paths use the same home:

```bash
env EIDOLONS_HOME=/path/to/eidolons-home \
    EIDOLONS_NEXUS=/path/to/eidolons-home/nexus \
    bash /trusted/checkout/cli/src/upgrade_self.sh --check
```

Inspect the reported target, then repeat the same invocation without `--check` to perform the upgrade. No copying of source files into the old installation is needed. Normal integrity verification still applies; this recovery does not require `--force` or an integrity bypass.

[ACTION] Before retrying a refused upgrade, review tracked edits and deliberately commit or stash them. This includes an old installer's appended `.roster_ref` line in tracked `.gitignore`: its origin cannot be inferred from its bytes, so it remains protected. The regression matrix begins with clean historical tracked snapshots; it does not execute historical installers or establish that an installer-dirtied checkout upgrades without this review.

**Exit codes.**

| Code | Meaning |
|------|---------|
| 0 | Success (or already up-to-date) |
| 1 | Generic failure (details on stderr) |
| 2 | Already at the requested ref (no-op, same as 0 for no-op check) |
| 4 | Network error — could not reach upstream |
| 5 | Invalid integrity policy, integrity verification failed, or no evidence and refused under strict |
| 6 | Smoke test failed on the new nexus |
| 7 | Rollback requested but no `nexus.prev` exists |

---

## `eidolons release`

**Maintainer-only.** One-touch dispatch of an upstream Eidolon's `Release`
workflow followed by this nexus's `Roster Intake`. Replaces the manual two-step
`gh workflow run` chain.

```
eidolons release <eidolon> <version> [OPTIONS]
```

**Behaviour.**

1. Validates SemVer (`X.Y.Z[-pre][+build]`) and the `gh` CLI version
   (requires `gh >= 2.20.0` for `gh pr merge --auto` support).
2. Resolves the Eidolon from the roster; checks `gh auth` scope per repo
   (`Rynaro/<EIDOLON>` and `Rynaro/eidolons`); confirms the upstream
   `release.yml` workflow file exists.
3. Version-precedence guard: rejects when the requested version equals the
   roster `versions.latest` (use `--resume`) or is older (use `--force`).
4. Dispatches `Release <DISPLAY>` on the upstream repo via `gh workflow run`
   (skipped when `--resume` and the tag already exists).
5. Polls `gh release view v<version>` on the upstream repo until the tag
   appears or `--release-timeout` elapses.
6. Dispatches `Roster Intake` on `Rynaro/eidolons` with the resolved
   eidolon + version inputs.
7. Polls `gh pr list` for the resulting `codex/roster-<name>-<v>` branch
   until the PR opens or `--intake-timeout` elapses.
8. Prints the PR URL, auto-merge status, and a follow-up `gh pr checks`
   command. Hints the consumer to run `eidolons upgrade <name>`.

**Flags.**

| Flag | Default | Purpose |
|------|---------|---------|
| `--check` | — | Dry-run: validate plan only; print what would dispatch; no side effects. |
| `--resume` | — | Skip Release dispatch when the upstream tag already exists. Use after a partial completion. |
| `--force` | — | Allow version equal to or less than the current roster latest (intentional rollback path). |
| `--auto-merge` | — | Pass-through hint to Roster Intake (auto-merge is the default for routine bumps anyway). |
| `--yes`, `-y` | — | Skip the interactive confirmation prompt. Required with `--non-interactive` for mutating runs. |
| `--non-interactive` | — | Fail on prompts. Combine with `--yes` for unattended use (CI). |
| `--release-timeout=N` | 600 | Seconds to wait for the upstream tag to appear. |
| `--intake-timeout=N` | 300 | Seconds to wait for the Roster Intake PR to open. |
| `-h`, `--help` | — | Print usage and exit 0. |

**Safety properties.**

- Idempotent: re-running with `--resume` after a partial completion never
  re-dispatches a workflow that already produced its tag.
- No mutating action runs before validation completes (auth, version
  precedence, workflow existence).
- All log output to stderr; stdout reserved for capturable values
  (PR URL on success).
- Bash 3.2 safe.

**Exit codes.**

| Code | Meaning |
|------|---------|
| 0 | Success — tag landed, intake dispatched, PR URL printed |
| 1 | Generic failure (details on stderr) |
| 2 | Usage error or validation failure (bad SemVer, unknown eidolon, version not ahead, missing flags) |
| 4 | Network/timeout — upstream tag never appeared, or intake PR never opened |
| 5 | Dispatch failure — `gh workflow run` returned non-zero |

**Example commands for a hypothetical patch after Locke 1.15.0**

```bash
eidolons release locke 1.15.1                         # interactive prompt
eidolons release locke 1.15.1 --yes                   # skip prompt
eidolons release locke 1.15.1 --check                 # dry-run
eidolons release locke 1.15.1 --resume                # tag already landed
eidolons release locke 1.15.1 --release-timeout=120   # short timeout
```

**Companion automation.** Routine roster bumps that pass attestation
verification + required status checks now auto-merge once Roster Intake
opens the PR. First-shipped Eidolon transitions stay DRAFT for explicit
review. See `docs/release-integrity.md` § "Auto-merge of routine roster
bumps".

---

## `eidolons mcp`

Unified MCP server store. See [`docs/mcp.md`](mcp.md) for the full reference.

```
eidolons mcp list                    # browse catalogue + installed status
eidolons mcp show <name>             # full detail for one MCP
eidolons mcp install <name>[@<ver>]  # install at pins.stable or explicit version
eidolons mcp refresh <name>          # re-fetch artefact (image pull / binary)
eidolons mcp uninstall <name>        # remove from this project
eidolons mcp upgrade [<name>|--all]  # upgrade to catalogue stable
eidolons mcp sync                    # reconcile eidolons.yaml mcps: block
eidolons mcp sync --dry-run          # read-only installed wiring drift preview
eidolons mcp sync --repair-wiring    # explicitly repair installed managed wiring
eidolons mcp verify [<name>] [--json] [--strict] [--probe] # check MCP wiring and optional live discovery
eidolons mcp health [<name>|--all]   # run health probes; exit code always 0
eidolons mcp run <name> [<args>]     # pass-through to binary MCP (junction only in v1.3)
eidolons mcp ps [--all] [--json]     # MCP containers grouped by owning host session
eidolons mcp reap [--yes]            # stop containers whose owning session is gone
```

OCI MCP installs also honor `mcp_runtime.resource_profile` in
`eidolons.yaml` (`minimal`, `standard`, `full`, or `unlimited`) and a
per-entry `mcps[].resource_profile` override. The setting applies Docker
CPU/memory/PID ceilings per MCP container. An absent setting means `standard`;
`unlimited` is an explicit opt-out. Each host session gets one named container
per OCI MCP (`eidolons-<project>-<mcp>-<host>-<pid>`), shared by all of its
sub-agents through the session launcher (`cli/src/mcp_launch.sh`);
`mcp_runtime.container_scope: client` restores one anonymous container per
connection. See [session containers](mcp.md#oci-session-containers). After a
profile or scope change, preview with `eidolons mcp sync --dry-run`
and apply with `eidolons mcp sync --repair-wiring`. Ordinary sync reports drift.
The flags are mutually exclusive and operate offline on locked MCPs. Without
`eidolons.yaml`, repair requires published catalogue pins, matching OCI
digests and any locked Junction binary in the local cache. Ordinary sync
still requires the manifest. Repair preserves user settings and updates the
runtime receipt. `mcp verify` diagnoses drift without repairing it. In a
trusted project, add `--probe` to launch matching published servers and
compare the live tool names with the catalogue. This requires Python 3.
The default probe deadline is 45 seconds per server. See the
[live checks](mcp.md#sync-opt-in-reconciler) for launch restrictions. Managed
Codex TOML updates and comparisons require Python 3.11+ (`tomllib`).
See [`docs/mcp.md`](mcp.md#sync-opt-in-reconciler) for ownership
boundaries and [resource profiles](mcp.md#oci-resource-profiles) for limits.

<!-- IDG provenance: V4-03 maker/reviewer handoffs; campaigns/gauge/receipts/V4-03.md. -->

### Environment

| Variable | Purpose |
|---|---|
| `EIDOLONS_SUPPRESS_DEPRECATED=1` | Silence `DEPRECATED:` lines from legacy verbs |

### Deprecated aliases (removed in v3.0.0)

These still work but emit one `DEPRECATED:` line to stderr on every invocation.
Set `EIDOLONS_SUPPRESS_DEPRECATED=1` to suppress.

| Legacy verb | Replacement |
|---|---|
| `eidolons mcp atlas-aci [--force]` | `eidolons mcp install atlas-aci [--force]` |
| `eidolons mcp atlas-aci pull [...]` | `eidolons mcp refresh atlas-aci [...]` |
| `eidolons harness install [ver]` | `eidolons mcp install junction[@ver]` |
| `eidolons harness up` | `eidolons mcp health junction` |
| `eidolons harness verify [args]` | `eidolons mcp run junction verify [args]` |
| `eidolons harness uninstall` | `eidolons mcp uninstall junction` |

---

## Per-Eidolon subcommands

```
eidolons <eidolon> <subcommand> [args...]
eidolons <eidolon> --help
```

Runs a subcommand shipped by an installed Eidolon. The nexus CLI resolves:

1. `.eidolons/<eidolon>/commands/<subcommand>.sh` in the current project (preferred)
2. `~/.eidolons/cache/<eidolon>@<version>/commands/<subcommand>.sh` (fallback)

The dispatcher passes all remaining args to the script and executes it with `cwd` set to the project root — same convention as `sync` and `doctor`.

### Contract for Eidolon authors

To expose `eidolons <eidolon> <sub>`, ship a bash script at `commands/<sub>.sh` in the Eidolon's source repo and have the per-Eidolon `install.sh` copy `commands/*.sh` into `<TARGET>/commands/`. The script should:

- Read `cwd` as the consumer project root (don't `cd` elsewhere unless deliberate).
- Source its own helpers / execute its own logic; the nexus doesn't inject anything.
- Exit non-zero on failure; output clear error messages to stderr.

The nexus dispatcher adds no contract beyond "be a bash script that does what you promise".

### Example

```bash
eidolons locke --help                # list Locke subcommands
eidolons locke aci --help            # inspect the ACI command
```

### `eidolons locke aci` (opt-in, MCP wiring)

The previous `eidolons atlas aci` invocation selects the same scout. See [`atlas-aci.md`](atlas-aci.md) for the `atlas-aci` MCP integration
command: prereqs, host coverage, exit codes, and the idempotency
contract. The command is opt-in and never invoked by `init` / `sync`.

The `--host` flag restricts wiring to a single host. Allowed values:
`claude-code`, `cursor`, `copilot`, `codex`. Omit `--host` to target
all MCP-capable hosts detected in the project.

**Bootstrap pre-flight:** `eidolons mcp atlas-aci` (scaffold) aborts with an
actionable error if `DEFAULT_IMAGE_DIGEST` is still the all-zeros placeholder
value. This prevents misconfigured `.mcp.json` files from reaching users before
the first real ghcr.io release has been pinned by a maintainer.

#### `eidolons mcp atlas-aci pull` — image fetch flags

```
eidolons mcp atlas-aci pull [OPTIONS]
```

| Flag | Default | Purpose |
|---|---|---|
| `--build-locally` | off | Build the image locally from the upstream git source instead of pulling from ghcr.io. Use in air-gap, restricted-network, or registry-outage scenarios. |
| `--git-ref REF` | `main` | Git ref (branch, tag, or SHA) to build from when `--build-locally` is used. Paired with `--build-locally`; no effect otherwise. |
| `--image-digest DIGEST` | `DEFAULT_IMAGE_DIGEST` | Override the pinned digest. Accepts the bare `sha256:<hex>` form. Bypasses the bootstrap pre-flight check (use to adopt a locally-built tag or a different registry digest). |

**`--build-locally` trade-off:** the locally-built image is tagged
`ghcr.io/rynaro/atlas-aci:locally-built-<timestamp>` and cannot match the
upstream digest pin. `docker run ghcr.io/rynaro/atlas-aci@sha256:<digest>`
will not resolve to it — pass `--image-digest` with the local tag to use it.
See [`atlas-aci.md` §Image distribution](atlas-aci.md#image-distribution) for the
full runbook.

**Bootstrap pre-flight on pull:** `eidolons mcp atlas-aci pull` also refuses to
run when `DEFAULT_IMAGE_DIGEST` is the all-zeros placeholder unless `--image-digest`
is explicitly supplied (which bypasses the guard). The error message names the
two recovery options: wait for the first ghcr.io release, or use `--build-locally`.

---

## Exit codes

| Code | Meaning |
|------|---------|
| `0` | Success |
| `1` | Operation failed (details printed) |
| `2` | Invalid arguments |
| `3` | Existing install conflicts with requested action (use `--force`) |
| `4` | Token budget / conformance violation (from per-Eidolon install) |

---

## Composition with other tools

The CLI is designed to compose:

```bash
# Provision in CI
eidolons init --preset pipeline --non-interactive

# Verify in CI
eidolons doctor || exit 1

# Pin explicitly in a Dockerfile
RUN curl -sSL https://raw.githubusercontent.com/Rynaro/eidolons/v1.0.0/cli/install.sh | bash
RUN eidolons init --preset pipeline --non-interactive
```

<!-- V4-02 documentation provenance: IDG 1.8.1, 2026-09-21; sources: .spectra/changes/gauge-v4-02/spec.md, cli/tests/fixtures/legacy-upgrade/README.md, root handoff to idg_v4_02_docs. Scope: sidecar table and self-upgrade/recovery corrections only. CHT C:5/5 H:5/5 T:5/5. No incoming ECL envelope; verification skipped. CRYSTALIUM unavailable. -->
