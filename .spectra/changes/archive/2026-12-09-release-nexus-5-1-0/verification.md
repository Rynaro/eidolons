# Independent pre-tag review

Kupo reviewed Vivi's release edits to VERSION and CHANGELOG against the merged feature commit `e2d11b34fbe39810cefbf8c33f0df92512df70b6` (PR #678).

- VERSION and `EIDOLONS_NEXUS="$PWD" ./cli/eidolons --version` both report 5.1.0; CHANGELOG heading names 5.1.0 and links intended v5.1.0. Workflow derives v5.1.0 from requested version or tag and requires VERSION to match.
- Changelog accurately describes the public two-worker command, replay and target pin; docs list live and replay prerequisites. `cli/src/chain_release.py` retains version 5.0.0 and tag v5.0.0.
- The focused chain suite passed with the opt-in Docker test skipped. `git diff --check` and `make schema` with PyYAML installed both passed.
- The release changes were reviewed pre-tag; no tag, publication, hosted release, or post-publication test is asserted here.

Reviewed working file SHA-256:
- VERSION: `c0eacacd7e27bbf341d21e7e0e2997a363840a210d8e358d4babaebd765b5bfd`
- CHANGELOG.md: `f829adead8305950d5ca9446e52f259d9371ff19e13f438451b59aec34e4cd4a`
- cli/src/chain_release.py: `0fc18a85943c95b217de0d10ba0bb2ff4b6098c0bb3b58dca984f59015fc5660`
- docs/cli-reference.md: `2681f25afd2bf18f6239e28a24daa95a97722eeb9252c5afe592a352e2e9ca46`
- .github/workflows/release-nexus.yml: `a4ed7ea2343afef5b25ed64fc5713f5fe98135facc53a2f463b8be8e26dd63e8`
