# Contract

Write the tests before the code, as a contract between the session that decides what the code must do and the agent that writes it. A coder talks itself out of anything it can argue with; it cannot argue with a test it may not edit. Every recipe that ships code runs this before its code is written, a `bespoke` step that writes code included. Prototype, investigation, the forensics recipes, eval, multi-phase-plan, and change-a-skill skip it.

## Who writes it

A `worker-agent` on the contract role (Subagents in SKILL.md), never the agent that will write the code. Brief it with this file's path, the intent, the done-when, the scope, the recipe, the order's mode, and for a bug fix the planned fix. Existing tests the change makes wrong are its to update, in the contract commit. In each test file it touches, it judges every test against the test behavior principle and reports each that fails, with its reason; it removes the ones you agree in a correction on this branch, even those outside the order's scope.

## What the tests answer to

A test is only as right as what it was checked against, and a test seen only failing has been checked against nothing. Each recipe has its own oracle:

- **Bug fix**: the report. One test that reproduces the bug through the real code path and fails on the base branch with the reported symptom, added as a case to the test that already covers that code when one does.
  - When the planned fix makes the bug unwritable, the contract is instead the check that rejects the buggy code: a `@ts-expect-error` line, or a `# type: ignore` line under mypy's `warn_unused_ignores`, holding the buggy call; a schema test that the bad row is refused; or a new lint rule's test with the buggy code as an invalid case. On the base branch it fails because the base accepts that code. Its `Contract-Run` is the type check, schema test, or lint test command, with no `Contract-Test` lines when that command names no tests: its exit code is the proof.
- **Refactor**: the current code. Pins that pass on the base branch and must still pass after: a characterization test, snapshot, or equivalence harness. A type check or lint is not a pin.
- **Feature**: there is none, so the tests carry the behavior the coder would otherwise get wrong. Write them from the done-when lines and edge cases that pass the test behavior principle, through the interface users touch, never against internals. A line that fails it, such as an agreed title or a link list, goes to the coder in its brief, word for word; the verify session still checks every line. A removal the feature makes (deleting code, or moving code out of a tree it then deletes) lands before the contract, so the scaffold and tests meet only what stays; one that needs the new code first, such as an old API whose callers move to it, comes after. When they need something to call, the author first commits the scaffold: the signatures, types, and modules the code will fill, each body raising the language's not-implemented error. A scaffold the user agreed at the [chef's table](chefs-table.md#a-piece-with-no-precedent) is committed as agreed. Then you, not the author, read each test against the intent before the coder starts, and send back any that pins the wrong behavior or fails the principle.
- **Perf and hillclimb**: the frozen harness and its baseline.

## The fewest tests that hold

Read the [test behavior, not implementation](../../../dependencies/principles/test-behavior-not-implementation.md) principle before writing or keeping any test: it decides which tests earn a place. Count tests against the contract, not the code.

- Each test's name says which done-when line or edge case it pins, in the code's own words: `test_main_stamps_local_head_when_no_change_id_is_set`, not `test_dec4_main_stamps_local_head`. A test that pins none is not written.
- One test per behavior. An edge case gets its own test only when it passes the principle on its own.
- When no done-when line passes the principle, there is no contract. The author says so, and you record `kitchen.zsh decide <KEY> "no contract: <why>"`.
- The tests supply their whole world: every fixture, recording, seed, and piece of state they read exists when the contract lands, so each fails only on the behavior it pins. Ask who owns any you cannot write.
- With no cheap test path (broad harness setup, brittle mocks, production-only state), the contract is the closest runnable check, a script or a drive through the verify skill, and the author says why. No test beats a bad test.

## Lock it

Commit the contract, scaffold aside, as `git commit -m "test(contract): <what it pins>"` with one `--trailer "<key>: <value>"` per trailer line, since git reads trailers only from a message's last paragraph. The message reads:

    test(contract): <what it pins>

    Contract-Files: <test path> <test path>
    Contract-Run: <command that runs these tests, printing one line per test with its result>
    Contract-Test: <a test's name exactly as that command prints it>
    Contract-Test: <the next>

- Pick a run command whose output names each test: `pytest -v`, `vitest run --reporter=verbose`, `jest --verbose`, `go test -v`, `cargo test`. Make it one command, with only leading `NAME=value` or `export` words: the mutation sweep runs it without a shell, so `cd`, `&&`, and pipes break it.
- Every contract commit restates the whole contract. A later one, such as a correction, lists every file, run, and test still in force, and a correction's body says why.
- Leave `Contract-Run` and `Contract-Test` off only for tests too slow to run at every check, such as an end-to-end proof. Their files stay locked.

Only a contract commit may touch a contract file. `bash ~/.claude/skills/kitchen/dependencies/scripts/contract-check.sh origin/<base> --run` checks that, and confirms each named test ran and passed. The [taste](../../taste/taste.md) and [verify](../../taste/verify.md) commands run it, and taste also runs the mutation sweep once the code exists, which lists each changed line whose break no test catches. Pin every survivor that passes the principle in one correction, not one at a time.

## The coder's side

The coder is a delegate or the session itself, per Who writes the code in SKILL.md. A session that codes still briefs a separate contract author.

- A code delegate's brief carries the contract files and the `Contract-Run` command. It does not carry the done-when or how the verify session will drive the app: those stay the check the coder never saw.
- The coder runs the contract as often as it likes, keeps no tests of its own, and challenges a test it believes wrong instead of editing it, a delegate in its report.
- A challenge that holds goes back to the contract author as a correction. The coder never makes a contract commit.

**Report:** each contract test with the line it pins and how it failed before the code (the reported symptom for a bug, the rejecting check's error on the base branch for an unwritable fix, the not-implemented error for a feature), and each place no test was cheap with what stands in for it.
