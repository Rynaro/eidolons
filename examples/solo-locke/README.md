# Example — Solo Locke

> Just the scout. Read-only audit of an unfamiliar codebase.

## Scenario

You've inherited a codebase. Unknown language mix, unclear architecture, no documentation. You want to understand it without changing anything.

You don't need planning. You don't need implementation. You don't need chronicles yet. You need a scout.

The previous name `atlas` still selects Locke. An existing ATLAS pin keeps its original package path.

## Setup

```bash
cd ~/code/inherited-project
eidolons init --members locke
```

Or explicitly:

```bash
eidolons init --preset minimal
```

## What gets installed

Just Locke. Minimal footprint:

```
inherited-project/
├── .github/                     (only if .github/ already existed)
├── .eidolons/
│   └── locke/                   ← ATLAS methodology + install.receipt.json
├── AGENTS.md                    ← Locke section only
├── CLAUDE.md                    ← pointer to the installed team
├── eidolons.yaml
└── eidolons.lock
```

## `eidolons.yaml`

```yaml
version: 1
hosts:
  wire: [claude-code]    # or whichever host you use

members:
  - name: locke
    version: "^1.15.0"
    source: github:Rynaro/Locke
```

## Use

Locke refuses write verbs — it will never edit, commit, or modify anything.

```
@locke mission — I inherited this codebase. Map the top-level architecture.

Decision target: module inventory + entry points + test coverage surface +
a 5-finding prioritized list of "things a new engineer needs to know."

Constraint: no changes. This is reconnaissance only.
```

Locke runs the 5-phase ATLAS cycle (`A→T→L→A→S`) and produces a `scout-report.md` with evidence-anchored findings.

## Adding a teammate later

When you're ready to plan changes:

```bash
eidolons add ramza
```

The new member installs alongside Locke. The scout report you already have becomes a valid upstream for RAMZA — the handoff works immediately.

## Why solo

Partial-team deployment is a first-class configuration, not a degraded mode. Locke was designed to be useful on its own. The handoff contracts to RAMZA and Vivi are optional outputs — Locke doesn't need them to work.

See [`../../methodology/composition.md`](../../methodology/composition.md) §3 for the full partial-deployment guide.
