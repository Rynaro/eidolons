# Publish the Atlas-ACI 3.1.1 pin

Use the released Atlas image for bounded text search. Preserve access to historical image digests for pinned consumers.

## Acceptance checks

- Compare the published release tag, signing workflow and Linux image index. Read the GitHub release, attestations and registry digest for Atlas-ACI 3.1.1.
- Align the stable catalogue pin, checkout lock and both local launchers. Run the CLI upgrade and strict discovery, and compare rendered digests with GHCR.
- Exercise the stable image drift guard and the release registries. Run the MCP images Bats file and make schema.
