# Open a PR

The end of every recipe that ships a change: hold the quality gate, fold the branch into one commit, and open a PR a reviewer can read in a minute.

Contents: Steps, Commits, Titles, The PR body, Size and stacks.

## Steps

1. **Hold the quality gate**: follow the [taste](../../taste/taste.md) command on this branch with the order's key and done-when. Nothing goes out until it clears.
2. **Route what is left** per the [left for you](../stations/left-for-you.md) station: follow-ups for the user to file, and calls made alone.
3. **Record the gate.** When a vault rule under `.claude/rules/vault/` loaded for a file you changed, first dispatch `vault-scribe-agent` with what changed and why; nothing else writes vault notes. A catering deployment skips this: its notes wait for [wrap-up](catering/wrap-up.md), once the code stops changing. Then `kitchen.zsh order gated <KEY>` records the change the gate passed, so a later change to it is caught. On a workspace line run it once: it stores one id over every repo, and `gated_head` and `gated_base` as one `<repo>: <sha>` row per repo.
4. **Fold the branch into one commit, then run the full suite once.**
   1. With a clean tree, run `bash ~/.claude/skills/kitchen/dependencies/scripts/contract-check.sh origin/<base>`; it must not report the contract broken. After the fold every test edit sits in one commit, and the check can no longer tell who made it. It names the latest contract commit.
   2. Note `git rev-parse HEAD^{tree}`, `git fetch origin <base>`, then `git reset --soft $(git merge-base HEAD origin/<base>)` and commit per [Commits](#commits). `git rev-parse HEAD^{tree}` must print what you noted. A catering deployment skips the fold and keeps its commit per phase, so the user can read it phase by phase.
   3. `git rebase origin/<base>`, resolving any conflict so both sides' intent survives.
   4. Run the `Gate` command from the project rules (`.claude/kitchen/house.md`). Red: fix, `git commit --amend --no-edit`, re-run only the failures each fix could change, then every failure once, then the full suite; a test that fails twice at the same step after a fix is a finding to trace, not one to rerun. Green: push through the `git-provider` skill (its Push operation).
   - **On a workspace line** ([SKILL.md](../../../SKILL.md#projects-of-several-repos)), run 4.1 through `kitchen.zsh each <KEY> --changed --` against `origin/\$BASE`, as [taste](../../taste/taste.md)'s workspace line says, without `--run`. Do 4.2 and 4.3 in each repo with commits, against that repo's base: the subject is the PR's title in every repo, so the change reads as one, and the trailers are that repo's own latest contract trailers. Then run the Gate once, as the type's doc says under Gate; on red, fix in the repo that failed. On green, push each repo through the `git-provider` skill, in its several-repo form where the host has one (crux mode's several packages in one worktree), which does nothing before the PR exists.
5. **Open the PR** through the `git-provider` skill (its Create PR operation, which says whether it starts ready or as a draft), targeting `<base>`, with a title and body per the sections below written through the [technical writing](../stations/technical-writing.md) and [unslop](../stations/unslop.md) stations. Record it with `kitchen.zsh order set <KEY> pr=<url>` and move the ticket with the `review` moment.
   - **On a workspace line**, `kitchen.zsh workspace check <KEY>` must exit 0 first, so every repo tracks its own base. Run the `git-provider` skill's host detection from a repo's directory. Where the host has a several-repo form, open one PR across the repos with it. Otherwise, or where that form falls back to one PR per base, the order has several PRs: open them in merge order, each repo's after the repos it builds against, record the last as `pr`, and list every PR of the order in each description. Each description adds a heading per repo with what changed in it and its base, and any field the type's doc names under Bases. Push and Merge then run once per PR, and a follow pass reads the comments and checks of every PR the description lists, not only `pr`.
6. Run the [merge](merge.md) recipe. The final review's verdict covers the PR while the fold and rebase changed no line; when they did, `sample` prints `regate` or `verify` first, and the PR goes to the user only when `sample` prints `review`.

Opening a PR does not start a [follow a PR](follow-a-pr.md) pass. The scheduler wakes a session when the PR changes.

## Commits

Commit liberally while working; those commits save work and never reach the base. Step 4 folds them into the PR's one commit, so reverting the PR's merge removes the change whole (a catering deployment's PR keeps one commit per phase instead):

- Subject: the PR's title in the `git-provider` skill's `commitFormat` for the project; with none, Conventional Commits.
- Body: a few lines on what the change does, not how it got there.
- Trailers: when the branch has a contract commit, end with that latest contract commit's trailers (`git log -1 --format='%(trailers)' <sha>`), which restate the whole contract.

A change that needs two commits to read is two PRs, per [Size and stacks](#size-and-stacks). A move whose files also change goes in its own PR first, so git still follows the rename.

## Titles

`type(scope): subject`, no trailing period, unless the project's format says otherwise. Type such as `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, or `perf`; scope is the area; the subject is short, imperative, and names a real symbol when one carries the change. Start it with the ticket key when the project's titles do.

## The PR body

Fill the project's `.claude/kitchen/pr-body.md` when it exists, else the [default template](../templates/pr-body.md). Everyone who can see the PR reads it. A PR is finished code: no question rides on it and nothing in it addresses the user. Calls made without the user go in it under Approach, each with why, and so does each follow-up ticket filed, by key. To change a PR the user asks for its session ([the user's review](merge.md#the-users-review)). Write the body to a file and check it against the template's length limit with `wc -c` before opening the PR; cut it until it fits.

## Size and stacks

Prefer several narrow PRs to one large one; an order whose change splits cleanly becomes, at intake, a [multi-phase plan](multi-phase-plan.md). A stack is a chain of base branches: the root PR targets the base, and each child branch rebases onto its parent's exact tip and targets the parent's branch (Create PR through the `git-provider` skill with the parent's branch as its base). Branch from the base only for independent work.

**Reply:** the PR link as a full URL, what it changes for whom, and whether it waits on the user's review.
