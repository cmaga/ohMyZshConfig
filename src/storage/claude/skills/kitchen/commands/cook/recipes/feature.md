# Feature

New or changed behavior, built from a named data shape.

**You own the design. Plan, review, verify.**

1. Run the [how](../stations/how.md) station over the affected subsystem.
2. Run the [architect](../stations/architect.md) station's Phases A to C for parallel design exploration; its sketch is the scaffold the contract author commits in step 3.
   - A change that hinges on a third-party API's behavior or payload: fetch the provider's docs and read the existing integration code for that API.
   - New or changed UI: use the `frontend-design:frontend-design` skill, and carry its direction into the sketch so the coder inherits it as structure, not prose. Where it says to confirm with the client and nobody is there, pick and say so in the reply.
3. Make any removal first, per the [contract](../stations/contract.md#what-the-tests-answer-to) station, in its own commit, with the check that shows it done (nothing outside the removed tree imports it, and the tests pass). Then write and lock the tests per the contract station, and read each against the intent.
4. Write the code, yourself or through a delegate per Who writes the code in SKILL.md. Either way, choose the named data shape and its organizing structure per the [model the domain](../../../dependencies/principles/model-the-domain.md) principle (a state machine over scattered booleans, a table or registry over branching, a typed model over repeated shape assumptions) before any logic is written. A delegate's brief carries that choice and a specific scope: the contract files and their `Contract-Run` command, the agreed values no test carries, never the done-when or how verify will drive the app, file paths, and success criteria. When the implementation admits multiple valid shapes (error handling, abstraction layer), go through the [arena](../stations/arena.md) station instead, so the runners surface the alternatives and the arena's judge guards the pick. Comments per Comments in SKILL.md. Surgical edits, re-ground against the source for upstream-derived files. Port shared-primitive improvements to all consumers and verify each. Commit liberally. Use the [sequence verifiable units](../../../dependencies/principles/sequence-verifiable-units.md) principle, building, verifying, and committing each small unit before the next.
5. Verify the new behavior, and the existing behavior it must leave alone, on the matching surface, through the project's verify skill (`.claude/skills/verify*`), else the `run` skill. A contract or test run is not this step. A command-line change is verified by typing the command, in the session, against a tree the test made, and reading its output. "Inconclusive" or wrong-surface is not a pass. Flag it.
6. Follow-ups go through [left for you](../stations/left-for-you.md).
7. If the design is contested, run the [interrogate](../stations/interrogate.md) station before shipping.
8. Run the [open a PR](open-a-pr.md) recipe.

Work whose parts depend on each other has one owner, and two workers never write the same file at once.

**Reply:** what you built, what you chose and why, open decisions. Tables for design alternatives.
