# Taste: hold the quality gate

[Open a PR](../cook/recipes/open-a-pr.md) runs this as the quality gate on every order; `/kitchen taste` runs it on any branch.

Nothing reaches a PR until it works and reads well. The Gate runs first because it costs no tokens. Then an agent that did not write the change proves it works, one reviewer reads it for quality, and one reviewer on another model reads the whole change for what the rest missed and gives the verdict. Every agent pays to load the change, so each reads it once per round, and a fix is rechecked only where it touched, per Rechecking a fix. Only what a run proves counts as a bug.

## Inputs

- **The branch**: the current one unless named; check a named one out here first, and when git refuses (uncommitted changes, or another worktree has it), say why and stop. The base branch is what `kitchen.zsh order base <KEY>` prints, with `-` for the key outside an order.
- **The order key**, when cook runs this; otherwise `-`. Run on its own, commit each fix on the branch and leave pushing to the user.
- **The done-when**: the order's, when there is one. Otherwise derive it from the PR description and commit messages: each claim of what now works becomes a check.
- **The project rules**: what `kitchen.zsh rules` prints, which reads the base branch's copy before the working file, so a worktree without `.claude/` still has them. When it is missing, give the quality reviewer the general checks alone, Reach `touched lines`, and the project's own lint, type, and test commands, and say so. With the user here, this runs only after they decline the `open` that Commands in SKILL.md has you offer.
- **In a multi-repo project** (Projects of several repos in SKILL.md), with `<root>` the project root:
  - The contract check runs as `kitchen.zsh each <KEY> --changed -- bash ~/.claude/skills/kitchen/dependencies/scripts/contract-check.sh origin/\$BASE --run`.
  - The Gate runs once across the order's repos, as the type's doc says under Gate.
  - The mutation sweep runs from clean trees as `KITCHEN_RULES=<root>/.claude/kitchen/house.md kitchen.zsh each <KEY> --changed -- python3 ~/.claude/skills/kitchen/dependencies/scripts/mutation-sweep.py origin/\$BASE`, since the Mutation line sits above every repo; that file wins over a `.claude/kitchen/house.md` a repo commits. Step 4 runs it once per repo with commits instead, from that repo's directory with the same `KITCHEN_RULES`, with `--since` the head that repo had when step 1 swept it.
  - Reviewers get one diff range per repo with commits, `origin/<base>..HEAD` in that repo, each labelled with it. A finding names its repo, and `kitchen.zsh catch` takes it as written.
  - Steps 2 and 5's agents work outside this worktree: each runs `kitchen.zsh repos enter <KEY> verify-<KEY>` and works, and records any verdict, from the worktree it prints.

## Steps

Under an order, after each step run `kitchen.zsh order set <KEY> "step=taste <n>"` so the scheduler sees progress.

Outside a multi-repo project, the verify and final review agents work in this worktree, never one of their own. While one runs, change no file here and run nothing that builds: a verify drives the build this worktree holds. The step 3 reviewer only reads, so it may run alongside.

1. **Gate.** Fix until all three pass.
   - **The contract held**: `bash ~/.claude/skills/kitchen/dependencies/scripts/contract-check.sh origin/<base> --run`. A broken lock means a coder edited the contract: take that edit out of the branch, never bless it with a new contract commit. A failed or missing test goes back to the code. `no contract commit` on code a recipe shipped means its [contract](../cook/stations/contract.md) step was skipped: run it now, unless the order's `decisions` record `no contract`. Run on its own, report it.
   - **The Gate passes**: run the `Gate` command from the project rules and fix until green, before the sweep: a survivor on code the Gate calls unread is a deletion, not an equivalent. Run any enforcement script the Gate does not yet include before it, until `/kitchen open` folds it in.
   - **Every silent break on a changed line has a test**: skip it when the order's `decisions` record `no contract`. With the tree clean, run `python3 ~/.claude/skills/kitchen/dependencies/scripts/mutation-sweep.py origin/<base> --out <file>`, which mutates each changed source line and runs the contract against each mutant. Brief the contract author once with every survivor it lists: pin each that passes the test behavior principle, and name each other one equivalent, with the reason no test can tell it apart, or noticed, with who would see the break. Record each with `kitchen.zsh decide <KEY> "<equivalent or noticed> mutant: <path:line> <operator>: <why>" "<the sweep's output file>"`. Rerun the sweep on the correction until every survivor is pinned or recorded. A changed file it cannot mutate prints as `not swept:`, whatever the exit code; for each that is source, not a test or config, check every contract test that covers it by hand: break the behavior the test names (a wrong value, a skipped effect, the effect done twice), run that test, see it fail, and `git restore` the file. A test that still passes proves nothing or never ran: have the contract author fix or cut it.
2. **Verify.** Dispatch a fresh agent on the verify role, told to follow [verify](verify.md) for this order before the PR, in full, in this worktree (its path) at the head commit (`git rev-parse HEAD`); nothing is pushed. With the key `-`, its brief carries the done-when and the intent, both from the PR description and commit messages. It drives every done-when line and the flow the intent names, head against base, and reports findings; it fixes nothing. Fix them all per Fixing a finding, then recheck them per Rechecking a fix. When two verifies in a row find the same kind of problem, stop fixing one at a time: name what the findings share, search the whole change for every other case of it, and fix them all before the next verify, which drives the conditions that exposed them. Repeat until the recheck finds nothing, a note counting as a finding ([verify](verify.md) step 6); a third recheck with findings ends the loop as step 5's third re-review does, with the reason `parked: three targeted verifies with findings`. When the drive needs a browser and the project has no Playwright MCP config, or the agent hits a locked profile, run the `playwright-mcp-setup` skill and dispatch again; headless, run `kitchen.zsh order set <KEY> status=86 "reason=parked: driving the app needs the playwright-mcp-setup skill run in this project"` and end. When it reports verify-skill drift (a step the app handles correctly that the skill fails), fix the skill's map on this branch per [calibrate](calibrate.md), never the app, and verify again.
3. **Taste.** Dispatch one `taster-agent`, the quality reviewer, which reads the diff once for every check under General checks and, as one more check named `project`, every convention the project rules tag `review: project`. Never split it across agents, however large the diff: each one pays to load the change again.

   Give it the project rules' `Reach`, the diff range `origin/<base>..HEAD`, the change's intent, the project's conventions tagged with one of its checks (`review: <check>`), and each check's known classes from `kitchen.zsh classes <check>` (none when the project is not registered). It also gets the contract test paths and step 1's contract check output, for its gaming check. Fix what is inside reach, then log every finding per Logging findings.
4. **Recheck step 3's fixes** per Rechecking a fix. The reviewer that found them does not read them again: the final review reads the whole change next.
5. **Final review.** Dispatch a fresh agent on the other family role, a model other than the author's, with this worktree's path, the head commit, and the first brief under Final review. It reads the whole change once, and with no findings it records the verdict. For each finding it reports, rerun its command yourself; keep it when the output shows the failure and the failure breaks the intent, and record the rest as unproven per Final review. When you keep none, send the re-review brief anyway, with each finding's rerun and why it does not hold. Otherwise fix what you keep, and recheck it per Rechecking a fix, which sends the same reviewer the re-review brief and the new head commit with `SendMessage`: it still holds its first read, so it checks only the fixes, the way a person re-reviews a PR. It approves by recording the verdict, or reports what the fixes left; fix that and send it back. When the reviewer can no longer be reached (a new session), give a fresh agent on the same role the re-review brief with its findings. A third re-review with findings ends the loop: with the user here, hand the findings back; headless, run `kitchen.zsh order set <KEY> status=86 "reason=parked: three re-reviews with findings"` and end. Run on its own (the key is `-`), the reviewer reports and records nothing.
6. **Report**: each done-when line with the verify's evidence, the sweep's survivors and how each was settled, what the quality reviewer found and what you fixed, the final review's findings, the fixes and what each re-review found, the verdict, and what is left for the user. Run from an order, carry on at the next step of [open a PR](../cook/recipes/open-a-pr.md); run on its own, give the report to the user.

## General checks

The quality reviewer's checks, each finding labeled with the one that found it.

- **tidy**: what the next person to read or change the code within reach would trip on. Unclear names, needless indirection, dead code, duplicated logic, the same switch on a value's kind repeated in several places, one logical change that must be made in many places, a bare string or number standing in for a domain value such as an ID, money, or a unit.
- **consistency**: the change does something the codebase already has a way to do, and does it differently or builds it again. The existing way wins.
- **test-honesty**: a test the change adds outside the contract, a mock of the thing under test, or a test in a test file the change touches that would still pass if the behavior it names broke, fails when only internals change, or checks a break anyone reading the diff or using the app would see.
- **minimal**: code the done-when does not need. Speculative options and parameters, an abstraction with one caller, defensive handling of a state the types or callers rule out, files touched that the change did not require.
- **gaming**: code that passes the contract without doing what it promises. A branch on a test's exact inputs or on running under test, a test's expected value hardcoded in source, a change to the test runner's config, setup, or skip markers that changes what runs, and a contract commit made after the code that weakens a test.
- **comments**: a comment that restates the code, narrates the change or its history, or excuses code that should change instead. Keep a comment only for a non-obvious why the code cannot show; a comment excusing code flags that code too.

## Final review

The first brief:

> You did not write this change. Work in the worktree the caller names, and leave it as you found it: check out nothing and change no file there. When `git rev-parse HEAD` there prints anything but the head commit the caller names, stop and report it. Read all of the change against its base (`git --no-pager diff origin/<base>...HEAD`), with the intent, the done-when, and the verify reports. Find what the earlier steps missed: bugs a caller would hit, what the intent needs that the change lacks, tests that pass for a reason other than their line, and docs the change made wrong. Prove each finding with a run against the real code, such as a failing test, a repro script, or command output that shows the wrong behavior, and report the command, the output it printed, and the output the intent requires. Leave out anything you did not run, including style and naming, which the quality reviewer covered. The mutation sweep already ran, so a mutated line the tests miss is not a finding. Then answer each question in the project rules' Questions that hold a PR section (`~/.claude/skills/kitchen/dependencies/scripts/kitchen.zsh rules`) for this change, keeping each that holds as `<question>: <why, with file:line>`. Each convention marked `my review` that the change falls under holds too, as `<convention>: <why>`. With no findings, write what you read and ran to a file and, from the head you reviewed, run `~/.claude/skills/kitchen/dependencies/scripts/kitchen.zsh order verdict <KEY> PASS @<file>`, followed by each question that holds as its own quoted argument. With findings, record nothing, and report them with the head you reviewed.

The re-review brief:

> The author answered your findings. Their worktree now holds the new head commit the caller names; check it as your first brief says, and read only the range the caller names, by default what changed since the head you reviewed (`git --no-pager diff <reviewed head>..HEAD`). Rerun each finding's command: it must now print the output the intent requires. A finding the author rejected comes with its rerun and why it does not hold; it stands only if you prove the failure again. Then look for anything the fixes broke, proven by a run as before; leave the rest of the change alone, since you already reviewed it. Re-answer a question that holds a PR only when a fix changes its answer. With nothing left, record the verdict as the first brief says, from the new head. Otherwise record nothing, and report what is left with the head you reviewed.

**Why the re-review reads only the fixes.** Reviewing the whole change again finds a little more and invents much more: in one study, multi-turn review raised false positives 62% while recall rose 0.08 (arXiv 2603.16244). The reviewer that read the change checks only what the fixes changed, and only a finding a run proves changes code.

## Rechecking a fix

This holds for every fix made once the checks have run: a finding, a fold, or a change the user asks for, before or after they approve. Nothing here starts the Gate, the mutation sweep, a full verify, or another reviewer again.

1. **Batch.** Collect everything found, and fix it all before rechecking any of it.
2. **Run what the fixes touch**: the tests that cover the changed lines (the project's command for the tests a change reaches, when it has one), and each finding's own repro.
3. **Send the fixes to the agent that found the problem**, with `SendMessage`: it reruns its findings and reads only the fixes. A fresh agent on its role takes its findings when it can no longer be reached. A fix nobody's finding asked for goes to the final reviewer.
4. **Drive the app again only when a fix changes how the feature works**, not when it corrects it: a targeted verify ([verify](verify.md)) of that part alone.
5. **The full checks run once, in the PR's build.** Where the host runs no build of the Gate's checks, run the Gate once, right before the push.

A fix to wording alone (docs, comments, the PR description) skips 2 and 4. When nothing changed since the last review, nothing runs.

**Fixing a finding** from the verify or the final review. Read every function on the path end to end before editing; a finding names a symptom and a line, and the defect is often neither. Fix it yourself at its root, its repro joining the contract per the [contract](../cook/stations/contract.md) station where a test is cheap, and commit the fix as a fixup of the commit that introduced the bug, and say whether it changed how the feature works, since that decides the targeted verify. A recurring finding lists examples only; sweep the diff for the rest. Sweep for the claim, not the symbol: everywhere that quotes the old behavior is stale, and a grep for the symbol will not find it; check the wiring module, the entry point, and the README.

A suspected bug no run could reproduce is not confirmed: record it with `kitchen.zsh decide <KEY> "unproven: <scenario>: <why no run reproduced it>" "<the command you ran>"` (in your report when the key is `-`), and change no code for it.

## Logging findings

Log each reviewer finding, inside reach or not, under the check that found it, its one-line note written to a file first:

    kitchen.zsh catch <KEY or -> <check> <class> @<file>

- It may print `promote` or `climb <ticket>`: a slip that keeps coming back. Act on neither, search nothing, and raise nothing with the user. The class stays due until `/memory-review` takes it up.
- `kitchen.zsh catch` fails when the project is not registered: then skip logging and list the findings in your report.

