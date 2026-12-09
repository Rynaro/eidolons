# Live MCP validation

## Findings

The previous offline check could succeed while Atlas returned an empty graph,
Crystalium omitted a required tool or Junction had no launch arguments. A
Claude project registration alone left Codex with no project servers. The
Crystalium process wrote startup logs on the JSON-RPC stream and disappeared
during a cold embedding load under its standard memory limit.

## Acceptance

1. When an operator requests a live probe, the CLI shall check each published
   server's advertised tools using generated launch arguments. Missing tools,
   refused launches, invalid responses, timeouts and empty selections must
   return a failing result. Default verification must remain offline.
2. If Junction arguments drift, verification shall detect the drift and
   offline repair shall restore the generated arguments without adopting a
   different command or changing unrelated settings. Switching versions
   in a lock-only checkout must preserve each registered host.
3. The Atlas indexer shall operate offline with only its cache writable.
   Structural queries must locate a known definition. Crystalium shall keep
   stdout protocol-clean and support a bounded write and read round trip on
   the standard profile without downloading model weights. Execution recall
   and graph export must show the unexpired revision and exclude the
   superseded checkpoint. Apply the source backport only to the pinned
   Crystalium 2.5.0 image and verify its preimage and result.
4. A native host shall discover all five servers and make a validated call
   to each. Check member grants in a consumer and pass a real handoff between
   deterministic shell steps, including a tamper check. No paid model turn
   or test memory in the user's store is needed.

This change keeps host approval boundaries, model selection and existing
project memory intact. A successful discovery report only proves the listed
tool names and basic protocol compatibility. Tool semantics need separate
checks. Atlas coverage is limited to languages and files its parser accepts.
