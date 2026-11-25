# Figure it out

Design an auditable playbook when no narrower recipe fits: a large migration, an ambitious multi-part change, or work a human reviews after stepping away. It scales rigor to the task, runs a hypothesis loop, and logs decisions.

When the task matches no recipe, design one. The deliverable before any code is the workflow itself: a sequence of phases that scales rigor to the task, runs the scientific method, and leaves a decision trail a human can audit after stepping away. On an order, intake runs Phases A and B and writes the phase list as the order's `steps` ([serve](../../serve/serve.md) step 5); a cook session on a `bespoke` order runs those steps under Phases C to E instead of designing new ones.

## Start

Open the task list. Its first item is to read the Principles section of [SKILL.md](../../../SKILL.md#principles). Then add the phases below as tasks.

## Phase A: Frame

Ground first, then commit. Don't start the run until you can state:

- The definition of done as a falsifiable predicate (the [prove it works](../../../dependencies/principles/prove-it-works.md) principle).
- Scope, quantified: rough units and effort, plus the blockers grounding surfaced.
- The rigor level, biased high. One-way doors and high blast radius get more. Reversible low-stakes steps get less. Rigor is gates and artifacts, not "try harder".

Present the framing and tradeoffs before committing to a long run. Reversible work proceeds (the [never block on the human](../../../dependencies/principles/never-block-on-the-human.md) principle), but a multi-hour run earns one checkpoint. Headless, the user's sign-off was that checkpoint.

## Phase B: Design the workflow

Decompose into atomic, independently-landable units. Sequence riskiest-unknown-first. Removal comes before scaffold, and scaffold and verification before features (the [foundational thinking](../../../dependencies/principles/foundational-thinking.md) principle).

- Build the verification harness before the work, with the baseline captured from the pre-change state, so the check reads as "old value vs new value".
- For one-way-door design decisions, run the [architect](architect.md) station (it runs [arena](arena.md)). Skip it for mechanical work whose shape is already concrete. A second arena over a settled design is over-engineering (the [laziness protocol](../../../dependencies/principles/laziness-protocol.md)).
- Decide what fans out. Parallelize only across seams, and give each worker its own worktree or branch (the [separate before serializing shared state](../../../dependencies/principles/separate-before-serializing-shared-state.md) principle). Don't over-fan. Give each agent the role its job needs ([SKILL.md](../../../SKILL.md#subagents)).
- Write the designed phase list down. That list is what the human reviews.

Then execute the design. Add its steps to the task list as concrete items between the Phase C and Phase D entries. Run each under the Phase C loop discipline, and weave the Phase D log through them, a row as each step lands, rather than saving the whole trail for the end.

## Phase C: Run the loop

Each unit is an experiment. State the hypothesis, make the smallest change, measure against the predicate on the real artifact, keep it if it advanced, revert it if it didn't. Apply the [sequence verifiable units](../../../dependencies/principles/sequence-verifiable-units.md) principle, verifying each unit before starting the next instead of batching checks at the end.

- Verify by inspecting the artifact, never a self-report. When something passes too easily, suspect the observation method before the system.
- Pair delegated work with a judge. If a worker games the gate, reset and harden the contract. If the gate itself is wrong, fix the gate in its own change rather than routing around it.
- A verdict is VERIFIED, NOT VERIFIED, or INCONCLUSIVE. Inconclusive is not a pass. Don't hide a negative.

## Phase D: Keep the audit trail

Log the run via the [show me your work](show-me-your-work.md) station. figure-it-out's work is usually ambitious enough to commit the trail so the reviewer can read it in the PR. The trail plus the diff is what lets the human come back and trust the work.

## Phase E: Verify and hand back

Check the whole against the Phase A predicate on the real product, not just the harness. Encode any recurring correction as a gate, a lint rule, a check, or a script (the [encode lessons in structure](../../../dependencies/principles/encode-lessons-in-structure.md) principle).

**Reply:** the playbook you designed, the rigor level and why, the decision-trail path, what's verified against the predicate, and what's still open.
