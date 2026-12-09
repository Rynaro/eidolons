# Portable dispatch verification

## What changed

The existing routing suite passed on the starting revision even though a
read-only audit could select a planner and a template could drop a requested
role. The four supplied research reports informed the choice to keep one
deterministic router, pass compact instructions to hosts and put the detailed
decision in the CLI artifact. No additional model call or tool server is
required to route a prompt.

## Repeated measurements

The baseline was `36a809bb7fe1ff805409bfb5f521245df92fde08`. Both runs used
the same empty consumer without optional integrations. For each prompt,
measure `eidolons run --hook codex "$prompt"` with
`jq '.hookSpecificOutput.additionalContext | length'`.

| Prompt | Original characters | Updated characters |
|---|---:|---:|
| implement the authentication flow | 610 | 354 |
| map the codebase, spec the change, then implement it | 815 | 424 |
| audit the loader and do not implement any changes | 677 | 394 |

The multi-phase test in `cli/tests/routing_chains.bats` chooses every subset
of at least two of six explicit English actions in pipeline order. The
original CLI retained all requested classes in 17 of 57 cases. The updated
CLI retained all classes in 57 of 57, with no duplicate roles. The separate
shipped routing evaluation passed 102 of 102 cases. This measures rule
coverage and text length. Provider tokens, quality and elapsed model time
were outside this experiment.

## Acceptance evidence

| Check | Evidence from disposable consumers |
|---|---|
| AC-1 | Named peers, scoped commit and deploy prohibitions, negative instructions and advice requests reached the expected contracts. TRANCE needed both signals. An explicit blocking check ran before hook input filters. |
| AC-2 | Claude and Codex repeated identical instructions for identical inputs. Read-only audits omitted ESL proposals. A generated shim processed a 5 MiB tool response without storing its content in the meter. SessionStart stayed within 4,000 characters with recall, ESL and ECM enabled. |
| AC-3 | Reinstalling with a red threshold of 0.65 updated managed settings to 65 and 130000. Opt-out and host narrowing removed managed settings and retained user edits. A different session could not inherit a named session’s budget, window or compaction count. |
| AC-4 | Project-scoped commands left the caller’s lock intact. Uninstall preserved shared binaries and unrelated settings. A copy of the checkout’s five-server configuration moved to a path containing spaces and an ampersand. Preview changed neither file. Repair retained blocking enforcement, verification returned no findings, and repeat repair left both SHA-256 hashes unchanged. |
| AC-5 | The Claude descriptors for FORGE, IDG and an unknown class listed zero built-ins. ATLAS kept its read-only tools. Grant and revoke restored the descriptors byte for byte. |

## Limits

The host enforces permissions. A passive build failure keeps the established
VIGIL → Vivi proposal route under read-only instructions. Explicit read-only
requests exclude writers. Some scoped prohibitions, such as “fix the bug but
don’t change tests”, conservatively request clarification. Implicit keyword
matches retain the template table’s known coverage gaps. The main ECM meter
holds one latest sample, so concurrent sessions may see unknown telemetry.

## Repository checks

- The full CLI Bats suite ran 2,057 cases. It passed 2,047, skipped 10
  and failed none. The skips covered an opt-in network test, six obsolete
  probes, two Ubuntu workflow checks and a timing test gated on host speed.
  The run used eight file workers and unset the inherited `NO_COLOR` so
  the color-transition test could observe its escape sequence.
- Lint, registry and change schema checks passed. The always-loaded cortex
  measured 2,474 characters or 825 estimated tokens against a ceiling of 850.
  Bash 3.2 parsed the changed shell sources. Python parsed the TOML helper.
- In a disposable consumer, the Codex smoke command and direct execution of
  installed Claude Code and Codex shims returned the expected startup and
  read-only routing context. Both recognized the amber zone.
- A separate VIGIL checker reviewed the implementation from artifacts and
  retested the reported failures. Tonberry 0.5.2, built from the local
  release tag, verified the full change in blocking mode. The drift check
  recorded no mismatches.

Host events and container behavior used local fixtures. The MCP relocation
check used the real lock and local Junction cache without launching a server.

## Checkout repair

With the owner’s approval, the same offline repair was applied to the
tracked configuration in this checkout. Strict verification went from four
stale OCI registrations and one missing Junction target to zero findings.
A second repair was byte-identical and the final preview was empty. All
five versions, integrity fields, host lists and enforcement records matched
the originals. The generated paths and user IDs are local to this machine.
The Junction binary reported version 0.4.0. The Docker daemon was unreachable,
so server startup and live tool calls remain unverified.
