# Example — Greenfield Project

> Empty folder, fresh start, full pipeline.

## Scenario

You're starting a new project. You want the full Eidolons team from day one — scout, planner, coder, chronicler — with reasoner on the sidelines.

## Setup

```bash
mkdir new-project
cd new-project
git init
eidolons init --preset pipeline
```

## What gets written

```
new-project/
├── .github/
│   └── copilot-instructions.md          ← dispatch for Copilot
├── .cursor/
│   └── rules/
│       ├── locke.mdc
│       ├── ramza.mdc
│       ├── vivi.mdc
│       └── orran.mdc
├── .opencode/
│   └── agents/
│       ├── locke.md
│       ├── ramza.md
│       ├── vivi.md
│       └── orran.md
├── .eidolons/
│   ├── locke/         ← full ATLAS methodology + install.receipt.json
│   ├── ramza/       ← full RAMZA
│   ├── vivi/         ← full Vivi
│   └── orran/         ← full IDG methodology
├── AGENTS.md          ← open-standard aggregated entry (one section per Eidolon)
├── CLAUDE.md          ← Claude Code pointers to each agent
├── eidolons.yaml      ← manifest (below)
└── eidolons.lock      ← resolved versions
```

## `eidolons.yaml`

```yaml
# eidolons.yaml — per-project manifest
# Docs: https://github.com/Rynaro/eidolons/blob/main/docs/getting-started.md

version: 1
hosts:
  wire: [claude-code, copilot, cursor, opencode]

members:
  - name: locke
    version: "^1.15.0"
    source: github:Rynaro/Locke
  - name: ramza
    version: "^1.1.0"
    source: github:Rynaro/Ramza
  - name: vivi
    version: "^1.4.0"
    source: github:Rynaro/Vivi
  - name: orran
    version: "^1.12.0"
    source: github:Rynaro/Orran

composition:
  pipeline: [locke, ramza, vivi, orran]
```

## First use

In Claude Code or Copilot:

```
@locke mission — map the proposed architecture from this brief:
"A Rails API + Next.js frontend with a PostgreSQL backend.
Feature flags via Flipper. Background jobs via Sidekiq."

Decision target: entity list + module boundaries + key decisions needed before implementation.
```

Locke responds with a scout-report. You hand it to RAMZA:

```
@ramza — here's the Locke scout-report. Produce a spec for "Phase 1:
authentication + user profile CRUD" with all validation gates.
```

RAMZA produces a spec. You hand it to Vivi for implementation. Then Orran chronicles the session.

## Next

```bash
# Check health after install
eidolons doctor

# See everything installed
eidolons list

# Add Ignis for deliberation
eidolons add ignis

# Commit the whole thing
git add .
git commit -m "bootstrap: install Eidolons team (pipeline preset)"
```
