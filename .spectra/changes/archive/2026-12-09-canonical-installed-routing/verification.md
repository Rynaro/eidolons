# Installed routing and chain verification

| Check | Evidence |
|---|---|
| AC-1 | A project synced with ATLAS 1.14.0, RAMZA 1.1.0 and Vivi 1.4.0 returned RAMZA → Vivi on Claude Code, Codex, Copilot, Cursor and OpenCode. Asking for VIGIL followed by Vivi returned no dispatch on any host. A separate checker removed the Codex Vivi adapter from a copy. The Codex route then withheld the chain while Claude still returned it. Placing the two workers on disjoint hosts also withheld the host-unspecified chain. |
| AC-2 | Fixing the retry plan parser selected Vivi. The hook and JSON tests preserved named file restrictions, including case. Independent review reproduced three requests that initially authorized edits pending approval. After correction each returned an empty selection, a write prohibition and the approval condition. A commit-only approval condition still permitted the requested local fix. The offline routing suite passed 105 of 105 prompts. |
| AC-3 | The compliance driver tests supplied independent expected sequences. Full ordered dispatch and quiet controls passed. Head-only, tail-only, reversed, duplicated, extra, untyped and incomplete observations failed their expected checks. The compliance and routing test files passed 50 cases together. The generated Arm A fixture produced the declared routes for all 17 compliance prompts. |
| AC-4 | The active catalogue and presets select RAMZA for planning and Vivi for coding. Seventeen removal and v1.8 migration tests passed. A separate checker retired APIVR in a copy of the synced project that contained handwritten Codex and Claude adapters. Removal reported both paths for review, preserved their bytes, and kept ATLAS, RAMZA and Vivi declared. |

The independent checker received the requested behavior and checkout location in a fresh context. It exercised the public CLI and inspected regression tests. The five-host checks used real adapter files and deterministic routing. No hosted model was invoked.
