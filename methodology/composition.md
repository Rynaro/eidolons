# Composing the installed team

RAMZA owns planning. Vivi owns implementation. Locke can supply research before either phase, Ignis can examine a decision, Nashu can diagnose a failure, and Orran can document the result. The orchestrator dispatches each selected worker in order.

| Requested work | Example route |
|---|---|
| Inspect a code path | Locke |
| Fix an existing bug | Vivi |
| Plan and implement a change | RAMZA → Vivi |
| Investigate and document a system | Locke → Orran |

A project can install a subset of the team. Use `eidolons run --host <host> --json "<prompt>"` to inspect its executable route. When a required step is unavailable, the route identifies the missing member. Use `eidolons run --preview --json "<prompt>"` for catalogue-level planning. The [routing contract](../EIDOLONS.md) and [chain templates](cortex/chain-templates.md) describe the selection rules.

The [ECL wire reference](ecl-composition.md) is reproduced from the pinned ECL release. It includes predecessor identities used by historical envelopes. Current project presets, installation choices and dispatch come from the [active roster](../roster/index.yaml). See the [migration guide](../MIGRATION.md) for projects that used a retired member.
