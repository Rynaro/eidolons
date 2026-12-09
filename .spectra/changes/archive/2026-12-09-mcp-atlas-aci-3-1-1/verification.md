# Atlas-ACI 3.1.1 pin verification

The published release uses commit `bd41b007e96eb8e3e898857bf1c390307a90d9f6`. Its signing, SBOM, provenance and Trivy gates passed. The multi-architecture index contains Linux AMD64 and ARM64 manifests. The SHA-256 of the raw GHCR index matches the release notes, both local launchers and the portable lock. All ten historical and current Atlas tags in the catalogue resolved to their recorded registry digests. [Release](https://github.com/Rynaro/atlas-aci/releases/tag/v3.1.1) · [Publication workflow](https://github.com/Rynaro/atlas-aci/actions/runs/48335838991)

| Check | Observed result |
|---|---|
| Upgrade from 3.1.0 | The candidate CLI upgraded the Atlas entry to 3.1.1 at `sha256:23eb2c4b4d59d409179766f86ed0e814c459711e3565f65ac50e2c8913fb72a8`. The other four lock entries compared equal. |
| Discovery | Strict verification found all 36 tools across five registered servers with zero findings. |
| Pin regression | Both the catalogue guard and the image drift test failed when given the old Atlas digest. With the published digest, all 12 MCP image tests passed. |
| Repository checks | Lint and schema validation passed. The always-loaded routing instructions measured 825 tokens with the repository's character proxy. |
