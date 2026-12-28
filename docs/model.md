# `eidolons model` — vendor-neutral model management

> **See also:**
> - [`docs/architecture.md`](./architecture.md) — system layers and security model
> - [`EIDOLONS.md`](../EIDOLONS.md) — routing cortex and Eidolon tiers

---

## Overview

`eidolons model` is the management surface for binding each Eidolon to a concrete model. Eidolons themselves stay vendor-neutral — they are assigned a cognitive *tier* (`light`, `standard`, or `deep`), never a vendor model name (prime-directive #162: no vendor model names in any Eidolon methodology or the always-loaded cortex). The nexus owns the mapping from tier to model: it lives in `roster/model-profiles.yaml` as **profiles** (one per vendor), and the resolved model is written into the host-native agent descriptor as a managed block.

This decouples methodology from vendor choice. A project with multiple hosts resolves each wired host separately; a profile selected explicitly for one host cannot silently leave another managed host inheriting its parent's model.

---

## Tier ladder

Eidolons resolve to three vendor-neutral tiers, ordered by cognitive demand:

| Tier | Cognitive load | Autonomy / loop-length | Failure cost |
|---|---|---|---|
| **light** | retrieval, parse, format | stateless / single-step | low |
| **standard** | planning, multi-step reasoning, tradeoffs | short loop, local retry | medium |
| **deep** | long-horizon synthesis, graph search, plan-revision | extended loop, re-scout | high |

The criteria: cognitive load + autonomy/loop-length + failure-cost push **up** the ladder; cost-sensitivity + throughput push **down**.

---

## Default tiers per Eidolon

The roster (`roster/routing.yaml`) assigns each Eidolon a **suggested tier**:

| Eidolon | Suggested tier | Rationale |
|---|---|---|
| **Orran** | light | documentation scriber; low load; cheap to re-run |
| **Kupo** | light | PROPOSE-only micro-task executor; high throughput |
| **Locke** | standard | read-only scout; bounded local reasoning |
| **RAMZA** | deep | default planner; mission-critical requirements and decision quality |
| **Vivi** | standard | default coder; iterative implementation and verification |
| **Gilgamesh** | standard | bounded fallback generalist; autonomous non-specialist work |
| **Ignis** | deep | structured deliberation; multi-hypothesis stress-testing |
| **Nashu** | deep | root-cause graph search + counterfactual intervention |

A new/unknown capability class defaults to **standard**.

---

## Profiles

Vendor model strings live **only** in `roster/model-profiles.yaml` — the sole source of truth for concrete model identifiers (keeping the cortex and every Eidolon vendor-free). Each profile maps the three tiers to a vendor's lineup and declares which hosts its strings are valid for.

Six profiles ship by default. The global default is `anthropic`. Each managed host selects the first compatible profile unless the project makes an explicit choice.

```yaml
profiles:
  anthropic:
    description: "Anthropic Claude family"
    applies_to_hosts: [claude-code]
    tiers:
      light:    haiku
      standard: sonnet
      deep:     opus
  anthropic-pro:
    description: "Claude Pro-oriented tiers without Fable"
    applies_to_hosts: [claude-code]
    tiers:
      light:    haiku
      standard: sonnet
      deep:     opus
  anthropic-max:
    description: "Claude Max-oriented tiers with opt-in Fable for deep work"
    applies_to_hosts: [claude-code]
    tiers:
      light:    haiku
      standard: sonnet
      deep:     fable
  openai:
    description: "OpenAI GPT-6 Codex capability tiers"
    applies_to_hosts: [codex]
    tiers:
      light:    gpt-6-luna
      standard: gpt-6.2-sol
      deep:     gpt-6.3-astra
    reasoning_effort:
      light:    low
      standard: medium
      deep:     medium
    members:
      ramza:
        reasoning_effort: high
  grok-build:
    description: "Grok Build — included models at standard speed (default)"
    applies_to_hosts: [cursor]
    tiers:
      light:    composer-2.5[]
      standard: grok-4.7[reasoning_effort=medium,fast=false]
      deep:     grok-4.7[reasoning_effort=high,fast=false]
  grok-build-multi-vendor:
    description: "Grok Build Multi-Vendor — third-party models for light and deep work"
    applies_to_hosts: [cursor]
    tiers:
      light:    claude-haiku-5-5
      standard: composer-2.5[]
      deep:     claude-fable-5-2
```

Adding another profile (e.g. Google Gemini) is **pure data** — a new entry in `roster/model-profiles.yaml`, no code change. The resolver reads `profiles.<name>.tiers.<tier>` by key; no profile names are hardcoded.

### Claude Pro and Max profiles

The existing `anthropic` default and the explicit `anthropic-pro` profile both use Haiku / Sonnet / Opus. Select `anthropic-max` to use Fable for deep work:

| Tier | Eidolons | `anthropic` / `anthropic-pro` | `anthropic-max` |
|---|---|---|---|
| light | Orran, Kupo | `haiku` | `haiku` |
| standard | Locke, Gilgamesh, Vivi | `sonnet` | `sonnet` |
| deep | Ignis, RAMZA, Nashu | `opus` | `fable` |

Claude Code resolves these [subagent aliases](https://code.claude.com/docs/en/sub-agents#choose-a-model) for the active provider. On **2026-12-27**, the Anthropic API targets were Haiku 5.5, Sonnet 5.6, Opus 5.6 and Fable 5.2. Keeping the aliases lets Claude Code follow new releases. Gateways and provider overrides can resolve them differently. Anthropic recommends [Claude Code 2.1.354 or later](https://code.claude.com/docs/en/model-config#model-aliases) for Sonnet 5.6 and Opus 5.6.

Profile names are selection guidance, not plan detection or an entitlement guarantee. Pro requires usage credits for Fable. Max includes Fable for up to 50% of the weekly usage limit; after that, use credits or switch models. The Pro profile avoids selecting Fable by default. See [Fable on your plan](https://support.claude.com/en/articles/15424964-claude-fable-models-on-your-plan).

Choose a profile for Claude Code explicitly, including in mixed-host projects:

```bash
eidolons model profile anthropic-pro --host claude-code
# Opt into Fable for deep work when available:
eidolons model profile anthropic-max --host claude-code
```

For example, a mixed-host configuration can use:

```yaml
models:
  hosts:
    claude-code:
      profile: anthropic-max
    codex:
      profile: openai
    cursor:
      profile: grok-build
```

To stop selecting Fable for deep work, run `eidolons model profile anthropic-pro --host claude-code`. This rewires managed descriptors and refreshes lock provenance. Explicit member pins and calibration overrides still win: remove any Fable overrides that you also want to downgrade. With no explicit profile, Claude Code continues selecting `anthropic`; Max is never auto-selected.

Optionally launch Claude Code with `claude --fallback-model opus,sonnet` for model availability failures. Native fallback applies to subagents in **2.1.247 and later**; it does not handle billing, rate-limit, or organization-policy errors and does not guarantee zero credit use. Eidolons neither detects your plan nor writes fallback settings. See [native model fallback](https://code.claude.com/docs/en/model-config).

### OpenAI profile

The OpenAI profile uses Luna for light tasks, Sol for everyday coding, and Astra for deep reasoning. The IDs and effort levels below were checked against the Codex catalog on **2026-12-27**. See the [OpenAI model guide](https://learn.chatgpt.com/docs/models) for task and availability guidance.

| Eidolons | Tier | Model | Effort |
|---|---|---|---|
| Orran, Kupo | light | `gpt-6-luna` | low |
| Locke, Gilgamesh, Vivi | standard | `gpt-6.2-sol` | medium |
| Ignis, Nashu | deep | `gpt-6.3-astra` | medium |
| RAMZA | deep | `gpt-6.3-astra` | high |

Terra 6.1 is available as a per-member model pin. For example, to use Terra for Locke on Codex, run `eidolons model use locke@gpt-6.1-terra --host codex`.

Run `eidolons upgrade --yes` in each consuming project to refresh installed managed model and reasoning-effort settings and their lock provenance, even when all member package versions are current. A targeted command such as `eidolons upgrade locke --yes` refreshes only the selected members; unrelated descriptors and their model provenance are preserved. Per-member model pins and per-tier calibration continue to take precedence; unnamed Codex children use the refreshed light model unless explicitly overridden.

`eidolons upgrade --system` updates the nexus only; follow it with a project upgrade to refresh existing agents. `eidolons sync` also refreshes managed descriptors and lock provenance and recreates missing adapters. `--check` and `--dry-run` leave project model settings unchanged.

Model availability varies by Codex host and account. Check your host's model catalog when choosing a pin.

### Grok Build profiles

**Grok Build** (`grok-build`) is the default for the host formerly called Cursor. It stays on the included model pool. **Grok Build Multi-Vendor** (`grok-build-multi-vendor`) adds separately billed Claude models for light and deep work.

| Tier | Grok Build (default) | Grok Build Multi-Vendor |
|---|---|---|
| Light | Composer 2.5 | Haiku 5.5 |
| Standard | Grok 4.7 at medium effort | Composer 2.5 |
| Deep | Grok 4.7 at high effort | Fable 5.2 |

```bash
# Inspect the active profile, including the default in a new project
eidolons model list --host grok-build

# Opt in to separately billed models
eidolons model profile grok-build-multi-vendor --host grok-build

# Select included models again
eidolons model profile grok-build --host grok-build
```

**Existing projects.** With no explicit profile, the next `eidolons sync` selects `grok-build`. Previously saved `profile: cursor-native` selects `grok-build`, and `profile: cursor` selects `grok-build-multi-vendor`. Sync keeps these choices in the manifest and records the current profile name in the lock. The `model profile` command accepts either spelling and writes the current name. Pins and calibration overrides still take precedence.

**Host names.** `--host grok-build`, `--host grok` and `--host cursor` all target the saved host ID `cursor`. Agent files stay in `.cursor/agents/` for the Grok Build Agents Window, legacy CLI and Cloud Agents. The [separate Terminal UI](https://docs.grok.com/build/agents-window/subagents#file-locations) reads `.grok/agents/`, which these profiles do not manage.

Both profiles use [subagent model parameters](https://docs.grok.com/build/agents-window/subagents#model-parameters) to request standard speed. Empty brackets select base Composer 2.5 and `fast=false` disables Grok's Fast premium. [Grok 4.7](https://docs.grok.com/build/agents-window/models/grok-4-7) has the same standard-speed rates as Grok 4.6 at up to 256k input tokens. Its [effort parameter](https://docs.grok.com/build/agents-window/agent-sdk/reference/agent-config) gives deep tasks more reasoning time. Plans with fixed medium effort can run both tiers at medium.

The [Grok Build catalog](https://docs.grok.com/build/agents-window/models-and-pricing) was checked on **2026-12-27**. Haiku 5.5 costs less per input and output token than Gemini 3.8 Flash, even above Haiku's 100k input threshold. [Fable 5.2](https://docs.grok.com/build/agents-window/models/claude-fable-5-2) cuts both rates by 20% from Fable 5.1. Grok Build bills both Claude models separately from the included pool. Fable can also require data-retention approval.

Plan limits, team policy or legacy Max Mode settings can cause a fallback. Check the subagent task card to see which model ran.

---

## Command surface

### `eidolons model` (interactive picker)

On a TTY with no arguments, opens a guided picker to change the active profile and per-member tiers/pins, re-rendering the resolved table after each change. When non-interactive (or no TTY), prints usage and exits 0 — it never blocks.

```bash
eidolons model
```

### `eidolons model list [--host <host>]`

Shows every profile with its model for each tier. The active marker follows `--host` or the project's single managed host. In a mixed-host project, use `--host` to inspect a specific selection. If the host is absent from the project, `--host` shows its shipped default. The following excerpt shows two of the six profiles.

```bash
eidolons model list
```

```
Tier ladder: light < standard < deep

Profiles:

  anthropic [active]
    Anthropic Claude family
    applies to: claude-code
    light     haiku
    standard  sonnet
    deep      opus

  openai
    OpenAI GPT-6 Codex capability tiers
    applies to: codex
    light     gpt-6-luna
    standard  gpt-6.2-sol
    deep      gpt-6.3-astra
```

### `eidolons model show [<eidolon>] [--host <host>]`

Shows each agent's tier, profile, resolution source and effective model. Use `--json` for machine output. For example, a project using the Grok Build default shows the following assignment for Locke.

```bash
eidolons model show locke --host grok-build
```

```
EIDOLON       TIER        PROFILE                  SOURCE            EFFECTIVE MODEL
────────────────────────────────────────────────────────────────────────────────────
locke         standard    grok-build               roster-tier       grok-4.7[reasoning_effort=medium,fast=false] [Grok Build]
```

### `eidolons model use <eidolon>@<tier>`

Set a per-member tier override (`<tier>` ∈ `light` / `standard` / `deep`). Resolves through the active profile, writes `eidolons.yaml` + the lock, and patches the host descriptor.

```bash
eidolons model use ramza@standard
```

```
✓ Set models.members.ramza.tier = standard
· Resolved: sonnet (tier=standard, profile=anthropic, source=roster-tier)
```

### `eidolons model use <eidolon>@<model>`

Pin a concrete model for one Eidolon — the escape hatch. Ignores tier, profile, and calibration; stored verbatim under `models.members.<id>.model`.

```bash
eidolons model use vivi@sonnet
```

```
✓ Set models.members.vivi.model = sonnet (PIN)
· Resolved: sonnet (tier=standard, profile=anthropic, source=pin)
```

### `eidolons model profile <name> [--host <host>]`

Set the global profile or, with `--host`, one wired host's profile. The latter is stored under `models.hosts.<host>.profile`. A host-specific profile takes precedence over `models.profile`. An explicit profile must apply to every host it manages; an incompatible global selection requires host-specific profiles for the other wired hosts.

```bash
eidolons model profile openai
eidolons model profile openai --host codex
```

```
✓ Set models.profile = openai
✓ Re-applied model wiring for all members (profile=openai)
```

### `eidolons model reset [<eidolon>]`

Clear a member's tier override / pin. With no argument, clears **all** member overrides **and** per-tier calibration (the active profile selection is retained).

```bash
eidolons model reset ramza
eidolons model reset
```

### Flags & exit codes

- `--non-interactive` — never prompt; bare `model` prints usage and exits 0.
- `--json` — machine-readable output (`show` / `list`).
- `--dry-run` — resolve and print the diff without writing.
- `--host <host>` — mark that host's active profile in `list` or scope `show`, `use`, `profile`, or `reset` to one wired host.

| Code | Meaning |
|---|---|
| 0 | success |
| 2 | bad arguments / unknown Eidolon or profile |
| 3 | resolve hard-miss (the active profile is missing the requested tier even after resolve-up) |
| 4 | explicit agent-descriptor or lock-provenance write failed |

---

## Resolution precedence

The **effective model** for an Eidolon is resolved most-specific-first.

1. **Per-member model PIN** (`models.members.<id>.model`) — wins outright; ignores everything below.

Otherwise a **tier** is determined (member tier override `models.members.<id>.tier` → roster `suggested_tier` → class default `standard`), then that tier is mapped to a model:

2. **Per-tier calibration** (`models.calibration.<tier>`) — overrides the profile's model for that tier, within the active profile.
3. **Host profile base mapping** (`models.hosts.<host>.profile`, else `models.profile`, else a compatible profile for that host) — the profile's `tiers.<tier>` value. An explicit incompatible choice fails instead of silently skipping the host.

If a profile omits the requested tier, resolution **resolves up** (`light → standard → deep`) rather than down — over-provisioning is a cost penalty; under-provisioning is a capability failure.

### Reasoning effort precedence

Effort resolves separately from the model, in this order:

1. Consumer host member: `models.hosts.<host>.members.<id>.reasoning_effort`.
2. Consumer member: `models.members.<id>.reasoning_effort`.
3. Consumer host: `models.hosts.<host>.reasoning_effort`.
4. Selected profile member: `profiles.<profile>.members.<id>.reasoning_effort` in `roster/model-profiles.yaml`.
5. Selected profile tier: `profiles.<profile>.reasoning_effort.<tier>`.

Profile member effort is a default across tiers, including when a project pins a model or overrides the member's tier. Set a consumer effort override to change it. Only the OpenAI profile gives RAMZA a member default; other profiles retain their existing behavior. Unnamed Codex children continue to use the light-tier effort unless explicitly overridden.

### Terminology

- **Suggested tier** — the roster's recommended tier for an Eidolon; shown in `eidolons model show`.
- **Default** — what ships if you change nothing (suggested tier resolved through the default profile).
- **Effective model** — the resolved concrete model for one host, persisted under `eidolons.lock` `members[].model.hosts.<host>` with its tier, profile, source, and status. The legacy scalar `members[].model` remains for older readers; use the host map for mixed-host projects.

---

## How the model reaches the agent

For Claude Code, the nexus patches YAML frontmatter:

```
# eidolons:managed model
model: <effective_model>
```

For Codex, it patches a quoted top-level TOML assignment:

```toml
# eidolons:managed model
model = "<effective_model>"
# eidolons:managed model_reasoning_effort
model_reasoning_effort = "<resolved_effort>"
```

The `# eidolons:managed model` sentinel marks the line the nexus owns. Writes are **idempotent** — `eidolons model …` and `eidolons sync` produce byte-identical output when nothing changed.

### Host behavior

- **`claude-code`** → writes `.claude/agents/<id>.md`.
- **Grok Build** (`cursor`) → writes `.cursor/agents/<id>.md`. The `model` field accepts `inherit`, an exact ID or an ID with bracketed parameters. See [Grok Build profiles](#grok-build-profiles).
- **`codex`** → writes `.codex/agents/<id>.toml` with top-level model and reasoning effort; table-scoped keys are ignored. Codex model availability depends on the installed host and account. If a model is rejected, select an available model in the host profile or pin a supported one for that host.
- **`copilot`** → model management is a **no-op**; copilot supports a `model` field but the slug syntax varies between VS Code and CLI surfaces, and the nexus lacks validated mappings.
- **`opencode`** → model management is a **no-op**; opencode uses `provider/model-id#variant` format that differs from other hosts; no validated profile exists yet.

Legacy `.codex/agents/<id>.md` files are migration artifacts only and are ignored by Codex and by active model wiring. Run `eidolons sync` to create the canonical TOML descriptor; explicit model commands fail with exit `4` while it is missing.

Successful sync records each wired host under `members[].model.hosts.<host>` in `eidolons.lock`. A managed host records its resolved model, tier, profile, source, and Codex reasoning effort; deliberate opt-outs and unsupported adapters carry their own status. These fields describe local configuration, not a model observed in a Codex child session. Profile changes and resets refresh the affected provenance.

### Mixed-host migration from 4.4.0

An explicit global `models.profile: cursor-native` applies only to Grok Build. In a project wired to Claude Code, Grok Build and Codex, use a profile for each host before running `eidolons sync`:

```yaml
models:
  hosts:
    claude-code:
      profile: anthropic
    cursor:
      profile: grok-build
    codex:
      profile: openai
```

Alternatively, retain `models.profile: cursor-native` and add overrides for both other hosts. With no explicit profile, each host selects a compatible shipped profile. `eidolons model show --host codex` and `eidolons doctor --deep` let you inspect Codex's resolved model and effort after sync. Use `models.hosts.<host>.managed: false` only to opt that host out deliberately; for Codex, sync removes Eidolons-owned model and effort keys from its named descriptors. User-owned keys are left for the user to manage.

Named Codex Eidolons use their descriptors. For unnamed children, managed Codex projects write `default_subagent_model` and `default_subagent_reasoning_effort` under `.codex/config.toml` `[agents]`. Without an override, Eidolons derives the light model and its effort from the selected Codex profile, so an unnamed child does not inherit an expensive parent by accident. `models.codex.unnamed_subagents` can set a supported model and effort explicitly, with optional `max_concurrent_threads_per_session`, or set `inherit: true` to opt into Codex's parent inheritance and remove Eidolons-owned fallback keys. This does not change named Eidolon descriptors.

---

## Drift & the `eidolons doctor` D9 gate

A hand-authored model assignment **without** the sentinel is **preserved with a warning** during a passive `eidolons sync` — the nexus does not clobber user content. An explicit `eidolons model use` / `profile` / `reset` is treated as consent and **clobbers**.

`eidolons doctor --deep` runs the **D9** gate, comparing the managed YAML or TOML model value against the lock's `effective_model`:

| Status | Meaning |
|---|---|
| **unmanaged/unsupported** | host explicitly opted out, or no managed adapter exists |
| **PASS** | managed model and, for Codex, reasoning effort match the host's lock entry |
| **WARN** | hand-authored model without the sentinel |
| **FAIL** | required host lock entry or descriptor missing, duplicate/conflicting assignment, or managed model/effort drift — fatal under `--deep` |

D9 never auto-fixes; it reports and lets you re-run `eidolons model` or `eidolons sync`.

---

## Out of scope

- **EIIS install-contract extension** — having each Eidolon's own `install.sh` accept a `--model` flag is a cleaner long-term boundary, deferred to a future EIIS revision; today model wiring is a nexus-only, post-install concern.
- **copilot model wiring** — copilot supports a `model` property in `.agent.md` files (VS Code) but the slug syntax (string vs array, model IDs vs display names) varies between VS Code and CLI; treated as a no-op until a validated mapping is established.
- **opencode model wiring** — opencode uses `provider/model-id#variant` format which requires a distinct mapping structure; treated as a no-op for now.
- **Additional vendor profiles** — Google Gemini and others are supported by the data model (and validate with zero code change) but are not shipped until a maintainer commits to keeping them current.
