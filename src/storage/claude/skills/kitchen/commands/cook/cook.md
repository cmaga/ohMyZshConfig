# Cook: work one order to a merged PR

You are the working session for one order: take it through its recipe, the quality gate, and a verdict to a merged PR, or to the user's review when the order asks for it. The order's `mode` says how its code is written: `co-write`, you write it one piece at a time and the user reads each piece before the next; `guided`, you write it with the user here; `auto`, the scheduler runs it headless.

## Starting

Work enters only through the user.

- `take <KEY>` on a ticket with no order, or an order in `new`: run [intake](../serve/serve.md) with the user (`kitchen.zsh order new <KEY>` first when there is no order; it refuses in a project with no project rules, here or committed, so offer `/kitchen open` and stop). Intake ends with the order recorded and says where it waits, and so does your turn: an `auto` order goes to the scheduler, and any other waits for `next` or for `take` again. When the user asks at intake to start it now ("work it through in this session"), an order that is not `auto` carries on in this session from [Before starting](#before-starting) instead.
- `take <KEY>` on an order that is `ready` or further along: carry on from [Before starting](#before-starting).
- `next co-write` or `next guided`: `kitchen.zsh order next <mode>` prints the key of this project's oldest ready order of that mode, by when it became ready. It fails when none waits: say so, and offer `take <KEY>`. Otherwise carry on from [Before starting](#before-starting) with that key.
- `cook new <task in words>` ("new take: add a --dry-run flag") is work with no ticket yet, a question included. Before any other work, file one through the `ticket-provider` skill, its summary and description in the user's words, then run intake on its key: a ticket you just filed is as unchecked as any other.

## The goal line

With the user here, a guided order cooks under a goal, which only they can set. A co-write order gets one only once its last piece is agreed, and a co-write catering deployment once its last phase is committed. Hand it over only once the work left runs to the order's rest without them: their calls at the [chef's table](stations/chefs-table.md) are made, and no step before the order rests waits on a call of theirs. Until then, work in the session without a goal. When the agreed approach brings a result back for their call (a pick per item, a choice between designs), work to that point, put the call to them, and hand the goal line once they have made it. End the message that carries it with the goal line, and end your turn. Write it from the order's intent and done-when, in plain words, on this pattern:

`/goal <KEY>: <what> is changed to <the new behavior> instead of <the old>, verified by <each done-when check, in a few words>. Done when that is verified and the order rests (merged, or waiting on the user), or when the last messages stop to discuss an immediate problem in the kitchen skill.`

A `catering` order is the standing case: its plan, spec, and implementation plan are written with the user one point at a time, which a goal would push past, and so is each deployment's skeleton. Once a guided deployment's skeleton is approved, the session hands its goal line ([deployment](recipes/catering/deployment.md#the-skeleton) step 6); an auto one runs under the scheduler's own goal.

## Before starting

1. **Claim the order**: `kitchen.zsh order claim <KEY>`, then `kitchen.zsh order get <KEY>`. The user is here only when the `phase` is `cook` and the `mode` is not `auto`, or the order's `stage` is `skeleton` or `calls` ([who is in the session](../../SKILL.md#who-is-in-the-session)).
   - A refused claim says why: another session holds the order, or it was dropped. Tell the user if they are here, and stop.
   - Claiming an `auto` order from the user's session sets it to `guided` for good, except at the `skeleton` or `calls` stage.
2. **Claiming set the status to `cooking` and the `phase` to `cook`; `claimed_from` keeps the status before.** Hand them the [goal line](#the-goal-line) right after the claim when its rule allows. A co-write order follows its recipe, writing its code the [co-write way](#a-co-write-order), except a `catering` order, which has no mode, and a catering deployment, which gets there from its skeleton.
3. **Read the order**: intent, done-when, mode, review flag, station, recipe, any `steps`, and the `answer` the user gave at intake, which binds you. Re-read the ticket with the `ticket-provider` skill; a change since intake that moves the intent is a call for the user when they are here, and in `auto` you build the intent as decided and say in the PR what changed on the ticket. When the order has a `retry_cause`, the last session stopped for that reason: `context` means it ran out of room, so keep your own context small this time by handing each remaining step to a fresh agent and keeping only its report; `stuck` or `tool` means it ran on another model and you are the replacement.
4. **A `catering` order** follows [its recipe](recipes/catering.md) from here, and an order with a `catering` field, one of its deployments, follows [deployment](recipes/catering/deployment.md). The rest of this file is for every other recipe.
5. **Enter the order's worktree.** On a workspace line (`kitchen.zsh workspace` prints the path of the type's doc), take this step from that doc, each repository on its own base, and read what it adds to step 6. The base branch is what `kitchen.zsh order base <KEY>` prints. If `.claude/worktrees/<KEY>` exists, `EnterWorktree` with that `path`: this is a pickup. Otherwise `EnterWorktree` with `name: <KEY>`; it branches from the default branch, so then `git fetch origin <base>` and `git reset --hard origin/<base>`. Inside the worktree git reaches nothing outside it; when a command is refused for that reason, write it to a scratchpad script and run that by absolute path.
6. **On a pickup, follow the [session pickup](recipes/session-pickup.md) recipe before doing anything.** Its trail is `git --no-pager log --oneline origin/<base>..HEAD`, the order (its `step` names the last step finished), the PR if one exists, and the last session's transcript (`kitchen.zsh order transcript <KEY>` prints the path). When this skill's text caused the stop, address it per [SKILL.md](../../SKILL.md#defects-and-lessons). Never redo committed work. When `git status --porcelain` prints anything, a session stopped mid-step: commit it as `wip: <step>` and review it as part of that step. An order whose `stage` is `calls` is held for the user's calls, and you are the session they take it in: carry on from the list for the session they take it in, under [When the user is not here](stations/chefs-table.md#when-the-user-is-not-here) in the chef's table.
7. **If a PR exists** (the order's `pr`, or one the provider lists for this branch, which a session can open and die before recording), record it with `kitchen.zsh order set <KEY> pr=<url>` and read its state through the `git-provider` skill:
   - **Open**: follow the [follow a PR](recipes/follow-a-pr.md) recipe.
   - **Merged**: `kitchen.zsh order close <KEY>`, and end.
   - **Closed without merging**: someone decided against it. With the user here, ask whether to work it again. Headless, closing it was the decision: `kitchen.zsh order set <KEY> status=86 "reason=PR closed without merging: <url>"` and end. To work it again, `kitchen.zsh order set <KEY> pr=` and carry on.
8. **Open the task list** with the recipe's steps verbatim, per [SKILL.md](../../SKILL.md#recipes), or the order's `steps` when its recipe is `bespoke`. When the task tools do not load, note each step's start and finish in prose.
9. **Claim the ticket** through the `ticket-provider` skill (`ticket.zsh claim <ticket>`, which assigns it to the user and moves it with the `start` moment), unless `ticket.zsh holder <ticket>` prints `me` and the ticket is already at or past that moment. `<ticket>` is what `kitchen.zsh order ticket <KEY>` prints.

## Working

10. **Follow the recipe.** After each step you finish, run `kitchen.zsh order set <KEY> "step=<n> <step name>"`; the scheduler reads it as progress, and the next session as where you stopped. While you work:
    - Keep the order's `station` current (`kitchen.zsh order set <KEY> station=@<file>`, a JSON array) as you learn which files it touches, since the scheduler keeps other orders off them.
    - When the approach departs from the ticket, say what changed and why in the PR description under Approach.
    - Commit often: a session can die at any moment, and the next one resumes from the branch. The [open a PR](recipes/open-a-pr.md) recipe folds the branch into one commit.
    - A change to something other code reads (an endpoint, signature, schema, shared validator, wire format, database column, config key, or flag) goes through the [blast radius](stations/blast-radius.md) station before it is done.
11. **A recipe that ships a change ends in the [open a PR](recipes/open-a-pr.md) recipe**, which holds the gate, opens the PR, and hands on to [merge](recipes/merge.md). A recipe whose deliverable is an answer (investigation, the forensics recipes, prototype) ends the session itself. An investigation ends in its answer and the follow-ups it lists.

## A co-write order

The recipe runs as on a guided order, except that the user reads its code as it is written, one piece at a time, before the next is written. A piece is one test file, one module's signatures, or one function body or edit to existing code: what reads in one go. Until the goal line is handed, every change to the code is a piece, a fix included.

1. Run the recipe up to its code-writing step. Show any new files per [A piece with no precedent](stations/chefs-table.md#a-piece-with-no-precedent), whether or not the repo has a pattern for them. Once the [contract](stations/contract.md) author has written the tests, show each test file as a piece; a change the user asks for goes back to the author as a correction.
2. In place of the recipe's code delegation, dispatch one `worker-agent` on the code role, briefed as that step says but never through the arena or a fan-out, to write the first piece, commit it, and report.
3. Show the user each piece as its diff (`git --no-pager show <commit>`), then stop for their word. Once they agree it, run `kitchen.zsh order set <KEY> "agreed=<commit> <what the piece is>"`. On a pickup, a piece committed after the order's `agreed` commit is shown again before the next is written.
4. Send their changes to the same agent with `SendMessage`, since its reading of the code so far is costly to move, and show the revised piece. Send the next piece only once they agree the last. When that agent is gone, as on a pickup, brief a fresh one with the pieces committed so far. Stop it with `TaskStop` only after the last piece.
5. They may make a change themselves instead: `kitchen.zsh handoff <KEY>` opens the worktree in a new VS Code window. Once they say it is in, commit their edits outside the test files; an edit of theirs to a test file goes to the contract author to commit as a correction, as in step 1. Record the last of those commits as agreed, and tell the agent with `SendMessage` which commit to build on.
6. A question is not a change: answer it yourself when the code answers it, and change the code only when they ask.
7. Once the last piece is agreed, hand the [goal line](#the-goal-line). The rest of the recipe and the gate run as on a guided order.

## When the scheduler wakes you

The scheduler starts a cook session on a ready `auto` order: follow this file from [Before starting](#before-starting), and never wait for the user in the session: a design call that is theirs holds the order per [the chef's table](stations/chefs-table.md#when-the-user-is-not-here). It starts a follow-up session on an open PR when it changed (a review, a comment, a push, a check) or got its verdict. Claim the order first (`order pr` and `order verify` handed it to the scheduler), then follow the [follow a PR](recipes/follow-a-pr.md) recipe. A refused claim means another session holds it: say so and stop.
