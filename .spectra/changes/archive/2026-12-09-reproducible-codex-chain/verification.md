# Verification

A fresh VIGIL review checked the release, worker and verifier code, the regression suite, and the two output artifacts. The reviewer computed the patch digest independently and checked the session order and versions in the completed receipt.

| Check | Evidence |
| --- | --- |
| AC-1 | The public-release run started with Eidolons 4.8.0 first on the caller's PATH. Each worker observed the same isolated v5.0.0 executable. Regression tests reset PATH separately in RAMZA and Vivi. |
| AC-2 | RAMZA 1.1.0 completed before Vivi 1.4.0 started in a distinct session. Vivi acknowledged the plan delivered by the controller. Interrupted or incomplete turns and missing acknowledgments fail the worker tests. |
| AC-3 | The controller froze both permitted files. Replaying only the receipt and patch against the separately retained SHA-256 passed the two baseline tests, three candidate tests and 24 independent allocation cases. The candidate tests caught a deliberately wrong allocator. A one-byte change to the patch failed the digest check. |

The run qualified the bundled slug allocation task on Codex. Both live workers and release acquisition were exercised outside the offline CI suite. The checker used the digest-pinned Atlas-ACI image with a read-only project mount and networking disabled.
