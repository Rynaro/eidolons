# Reproducible RAMZA → Vivi qualification

Qualify the released Codex chain on a two-file slug allocation task. Pin the installer and both workers to v5.0.0, preserve the plan passed between sessions, then apply the exact patch to a freshly seeded baseline. A separate checker owns the expected behavior and grades it in a pinned, network-isolated Docker runtime.

- AC-1. Each installed worker observes the pinned executable and release before doing work.
- AC-2. Two distinct completed sessions execute in order and Vivi acknowledges the plan.
- AC-3. The checker rebuilds the baseline, verifies the patch digest and grades the candidate independently.
