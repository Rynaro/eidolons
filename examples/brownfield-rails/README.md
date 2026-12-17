# Example — Brownfield Rails Project

> Running Rails monolith, ~80k LOC, existing AGENTS.md for another workflow.
> You want to layer Eidolons on top without disrupting what's there.

## Scenario

An existing Rails app at a SaaS company. The team already has:

- `.github/copilot-instructions.md` with team coding conventions
- `CLAUDE.md` pointing at internal docs
- A workflow that uses generic AI assistance, not a structured team

You want to introduce the full Eidolons pipeline for new feature work, without breaking the existing conventions.

## Setup

```bash
cd ~/code/our-rails-app

# Peek first — this never writes anything
eidolons list --presets

# Non-interactive install, pipeline preset
eidolons init --preset pipeline --non-interactive
```

## What happens

The CLI detects:

- `CLAUDE.md` exists → wire Claude Code (will append sections)
- `.github/` exists → wire Copilot (will append to `copilot-instructions.md`, create root `AGENTS.md`)
- No `.cursor/`, no `.opencode/` → skip those hosts

The installer writes each member once and wires the selected hosts to that
package. For example, `.claude/agents/locke.md` points to the scout under
`.eidolons/locke/`. The other pipeline members live under `.eidolons/ramza/`,
`.eidolons/vivi/` and `.eidolons/orran/`.

Your pre-existing content in `CLAUDE.md` and `copilot-instructions.md` is **preserved** — the Eidolons only add new sections below what's there.

## `eidolons.yaml`

```yaml
version: 1
hosts:
  wire: [claude-code, copilot]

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

## Verify

```bash
eidolons doctor
```

Expected output:

```
▸ eidolons doctor — checking /home/you/code/our-rails-app

Manifest + lock
  ✓ eidolons.yaml present
  ✓ eidolons.lock present

Installed members
  ✓ locke installed with valid manifest
  ✓ ramza installed with valid manifest
  ✓ vivi installed with valid manifest
  ✓ orran installed with valid manifest

Host wiring
  ✓ CLAUDE.md present (claude-code)
  ✓ Copilot dispatch present

✓ All checks passed.
```

## Use for a new feature

```
@locke — map the current password-reset flow. Decision target: module list + the
OTP/token handling surface + test coverage map.

@ramza — given Locke's report, plan "add TOTP 2FA with backup codes" with
validation gates for PCI compliance.

@vivi — implement RAMZA's spec.

@orran — chronicle the session and write the ADR for the 2FA decision.
```

## Rollback

If things don't work out:

```bash
# Remove an Eidolon (v1.1+)
eidolons remove locke

# Or nuclear option — just revert
git checkout -- .
rm -rf .eidolons/
```

Because everything's in git, rollback is cheap.
