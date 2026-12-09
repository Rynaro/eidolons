# Release Nexus v5.1.0

## Intent

Release the public `eidolons eval chain` command introduced by PR #678. The v5.1.0 controller qualifies the Nexus v5.0.0 worker runtime.

## Acceptance checks

1. Given the release candidate, when release identity is inspected, then the root VERSION, CLI-reported version, changelog release heading, and intended tag all agree on 5.1.0 / v5.1.0. Verify the files and execute the CLI version command before tagging.
2. Given PR #678, when release notes are read, then they accurately describe the public eval chain command and its prerequisites and distinguish the release identity from the v5.0.0 evaluation target. Verify against merged code and documentation.
3. Given the eval chain command, when its pinned release configuration, tests, and documentation are inspected, then the evaluated Nexus remains version 5.0.0 and tag v5.0.0; do not rewrite the qualification target to v5.1.0. Run the relevant tests and inspect the pinned configuration.
4. Given the candidate release, when the release workflow and its source inputs are reviewed, then version-bearing release surfaces agree with the intended v5.1.0 identity, and the checks applicable before tagging pass. Review workflow and validate candidate without claiming a published asset or tag exists.

## Evidence boundary

The pre-tag review covers the release identity, changelog and qualification fixture. The results are in [verification.md](verification.md).
