# Promote Crystalium 2.5.1

Use the published fix for execution-plan expiry and stdio logging. Keep the 2.5.0 adapter available to existing lockfiles. Promote the source and image together after verifying their provenance.

## Acceptance checks

- AC-1. Publish Crystalium 2.5.1 for both Linux architectures and match the upstream source. Verify the release attestation, tag, tree, tar SHA-256 and the linux/amd64 and linux/arm64 OCI index digest.
- AC-2. Keep the source roster, stable MCP digest, lock and local launchers aligned. Run make schema PUBLISH=crystalium@2.5.1 and compare the rendered digest with GHCR.
- AC-3. Recall and graph export include only the active plan on both supported images. Run both live Crystalium round trips with EIDOLONS_TEST_LIVE_MCP=1.
- AC-4. All five MCPs remain usable after the upgrade. Run strict live discovery and call a tool on each server through Codex.
