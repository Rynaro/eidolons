# Repeatable evaluation and bounded search

The Claude blueprint's *Evaluation contract*, the Grok and Perplexity reports' *Pilot design* and *Run manifest and minimum telemetry*, and the OpenAI report's *Verificação e Avaliação Contínua* all recommend retaining failed attempts and evaluating changes on matched tasks. The Grok report also recommends bounded tool feedback. These are design inputs. Their model rankings and benchmark figures are not measurements of Eidolons. The three overlapping blueprints do not constitute three independent experiments.

## Findings and scope

| Surface | Behavior in the 4.10.0 pipeline | Change to verify |
|---|---|---|
| SWE evaluator | Setup failures could be ignored. A green starting tree could earn repair credit. | Require a valid broken fixture and distinguish invalid runs from a measured failure. |
| Matrix and baseline | A second run could overwrite the first. Baseline could report a comparison between different arms, and the committed store could contain raw hook commands and environment values. | Preserve repeats, persist metadata, and compare distinct runs only when the grading conditions match. |
| Gauge | Historical terminal states and per-check receipts could be credited as task acceptance. | Separate task acceptance from candidate or check success and retain failed work in the cost total. |
| Atlas-ACI | Text search applied the global result limit after capturing ripgrep output across files. | Bound the producer, preserve truncation semantics, and reap it on early exit, timeout and cancellation. The source change belongs in the Atlas-ACI repository. |

Keep the existing routing policy, provider choices, published pins and single-writer rules. The evaluator and Gauge have different evidence contracts. Preserve those boundaries rather than introduce a second execution engine. Hosted model runs, private task data and independent production grader infrastructure are outside this increment.

## Acceptance checks

1. Exercise a valid repair, an ordinary unsuccessful repair and a broken fixture. Retain each requested repeat and distinguish invalid evidence with a nonzero exit.
2. Run a matrix twice on the same date. Preserve both runs, omit raw commands and arm environment values, and reject incompatible or invalid comparisons. Detect a decline in all-repeat reliability.
3. Count all attempts and known costs in Gauge, including cancelled and failed attempts. A partial local check cannot establish task acceptance. Report digest verification and independent metric recomputation as distinct facts.
4. Run Atlas search with a small result limit, an oversized line and a long-running producer. Verify response semantics, deadlines and subprocess cleanup through focused and MCP tests.

## Next experiment

Use an internally approved private suite and a pinned external grader to compare the incumbent with one proposed routing or tool change at equal budgets. Record measured usage, review time and failed attempts. A small fixture run qualifies the plumbing only. Keep the incumbent while quality or cost evidence is inconclusive.
