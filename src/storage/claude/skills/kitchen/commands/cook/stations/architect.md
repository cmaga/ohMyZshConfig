# Architect

Sketch types, signatures, and module structure before code, then stay in the loop while implementation fills in. Use for "architect this", "design this", or non-trivial work where jumping to code would lock in the wrong shape.

Sketch types, function signatures, class shapes, and module boundaries with `not implemented` bodies and pseudocode. Synthesize across multiple model perspectives, then fill in code against the chosen sketch.

## Start

Open the task list with one entry per phase before starting.

1. Ground
2. Sketch
3. Agree
4. Implement
5. Scrap

## Phase A: Ground the problem

Build a real mental model of every system the new code touches. Run the [how](how.md) station over the relevant subsystems. Naming a file isn't grounding. Produce the architectural explanation `how` prescribes. If the design redefines ownership or layering, also run the [why](why.md) station on the existing shape so the rationale becomes a constraint, not a guess.

When the repo has no precedent for this kind of problem, research current practice before any sketch. Fan out agents on the explore role ([SKILL.md](../../../SKILL.md#subagents)), one per angle: industry standards and clean solutions for this type of problem, how similar projects solved it, and the current docs of what it would build on. Tell each to cite every source. With the user here, first ask whether to run this research, with your recommendation; headless, run it. Phase B gets the findings and their sources with the grounding. This is the [look it up](../../../dependencies/principles/look-it-up.md) principle at design scale.

Skip the grounding only when the work is genuinely greenfield with no surrounding system to integrate. The research still runs, since greenfield work has no precedent.

## Phase B: Sketch

Run the [arena](arena.md) station with the design-sketch task and the Phase A grounding artifacts. Pass [the runner prompt](architect/runner-prompt.md) as each runner's prompt.

The runners default to two, one on the judgment role and one on the other family role ([SKILL.md](../../../SKILL.md#subagents)). A seat that cannot start follows the runner rules in the arena station's Phase A.

Design it twice. Require at least two structurally distinct candidates before synthesis, even when the first looks sufficient. This is the [exhaust the design space](../../../dependencies/principles/exhaust-the-design-space.md) principle made concrete. Whole-shape alternatives, not point fixes inside one shape.

Screen every candidate against [the design red flags](architect/design-red-flags.md) before synthesis. Assume the next contributor is an agent that sees only the files it opened, copies the nearest example, and takes the shortest path that compiles. Prefer the design where a change that looks right from one file is right for the whole repo.

Compare viable candidates on interface depth. Prefer the design that hides more complexity behind a smaller, simpler public surface. A rich interface can keep call chains short by concentrating capability instead of scattering it across layers.

Arena returns one synthesized design package. Its synthesis decision fills the rationale's "Synthesis decision" section.

## Phase C: Agree

Run the [chef's table](chefs-table.md) station on the synthesized design: the calls that are the user's go to them, and the rest of the design proceeds with no checkpoint.

Surface the whole design and pause for sign-off only when the invoker explicitly asks: "architect with checkpoint," "stop and show me before implementing," or similar.

The synthesis can ship as its own commit either way, as the "scaffold first" mode of the [foundational thinking](../../../dependencies/principles/foundational-thinking.md) principle. Planned and scoped breakage during fill-in is fine, per the [outcome-oriented execution](../../../dependencies/principles/outcome-oriented-execution.md) principle. For adversarial pressure on the design before implementing, run the [interrogate](interrogate.md) station on the synthesized sketch.

If the human pushes back on the shape (in a checkpoint or after the fact), treat that as Phase A evidence. Re-ground and re-run Phase B before writing more code.

## Phase D: Implement against the sketch

A recipe with a contract step stops before this phase: its code delegate implements against the sketch.

Replace `not implemented` bodies with code, pseudocode with logic. The synthesized sketch is the contract. Deviations from it are signal to surface, not friction to absorb silently. If a function needs a parameter the sketch didn't anticipate, ask whether the sketch was wrong, the requirement was missed, or the implementation is overreaching.

## Phase E: Scrap when the architecture is wrong

If implementation keeps producing friction the sketch can't absorb, throw the sketch out. Don't bolt fixes onto a wrong design, per the [redesign from first principles](../../../dependencies/principles/redesign-from-first-principles.md) and [fix root causes](../../../dependencies/principles/fix-root-causes.md) principles.

The signal is a *pattern*, not single instances. Tells:

- The same shape of workaround appearing repeatedly across unrelated code.
- Multiple unrelated edge cases that all need special-case branches.
- Types that need escape hatches (`any`, casts, optional fields always set in practice) to compile.
- The "we need a lock" reflex when the sketch said the state wasn't shared.
- Callers having to know the abstraction's internal rules to use it.
- Two or more independent Phase D deviations of the same shape across the implementation.

Use judgment. A few edge cases don't condemn an architecture. Some problems are legitimately complex. Complexity in the data is not complexity in the design.

When you scrap:

1. Re-run the [how](how.md) station over what's been built.
2. Redesign as if the new constraints had been day-one assumptions, per redesign from first principles.
3. Subtract before adding, per the [subtract before you add](../../../dependencies/principles/subtract-before-you-add.md) principle. The new sketch should be smaller than the old one before it grows.
4. Return to Phase B and re-run arena.

## Outputs

The caller's usage is written first and the type sketch derived from it. One file with new types and signatures for small changes. Module map plus type definitions for larger work. The rationale ships alongside, shaped per [the rationale template](architect/rationale-template.md), including the usage sketch and the synthesis decision.
