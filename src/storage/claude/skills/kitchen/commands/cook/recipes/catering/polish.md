# Polish

## Description

Once every deployment has merged, brings the committed high-level design in line with what shipped, as the record of why the system was built as it was, and writes the project's documentation of it. It runs only after the last merge, so it documents only finished code. It runs with the user, without a goal.

## Steps

The merge recipe sends each merged deployment to step 1. A session the user starts with `/kitchen cook <KEY>` on the catering order starts at step 2.

1. **Deploy what merged, then pick up the catering order.**
   - **Deploy it first**, before the next deployment or the polish starts. In the message that reports the merge, say it is merged and not live, what stays undone until it is, and ask for the go. On their go, deploy it by the project's own way (the Deploys line of its rules, else its deploy docs or skill), and check on the running system that it works. Then run every check this deployment put off to production that is due, and log each that is not with `kitchen.zsh decide <its KEY> "owed: <the check>: <the date, and who runs it>" "<what makes it due>"`. A deployment with an overdue check is not healthy, and the next one does not start. Say so instead when the project deploys on merge, once you have checked it there, or when it deploys nowhere. With no user here, end with the deploy as what waits on them.
   - **Other deployments still wait**: once this one is live, say that the next one starts with `take <ITS KEY>`, and end.
   - **The deployment was the catering order itself** (its `catering` is its own key): closing it returned it to polish and kept its worktree. Claim it again with `kitchen.zsh order claim <KEY>`, then `EnterWorktree` with path `.claude/worktrees/<KEY>`.
   - **It was the last**: `kitchen.zsh order get <its catering>` prints the catering order. Claim it with `kitchen.zsh order claim <its key>`, `ExitWorktree`, then `EnterWorktree` with path `.claude/worktrees/<its key>`.

   In a multi-repo project, skip `ExitWorktree` and `EnterWorktree`, and work under the directory `kitchen.zsh repos path <its key>` prints.
2. **Take the branch.** `kitchen.zsh order set <KEY> stage=polish`, then `git fetch origin <base>` (`<base>` is what `kitchen.zsh order base <KEY>` prints) and `git reset --hard origin/<base>`. In a multi-repo project, first add to `packages` each repo a deployment changed, with the base it carried, run `kitchen.zsh repos enter <KEY>`, then fetch and reset each repo: `kitchen.zsh each <KEY> -- git fetch origin \$BASE`, then `kitchen.zsh each <KEY> -- git reset --hard origin/\$BASE`.
3. **Document the system.**
   - **The design.** Bring `<design>` ([catering](catering.md), Documents) in line with what shipped: each decision the build changed, from the final implementation plan and the `decisions` each deployment's order logged (`kitchen.zsh order get <its key>`), gets its new choice and why, and a statement no longer true goes. Add a Revisions row for it.
   - **The project's docs**, per the Docs section of the project rules: write what it requires for this system, where it says they go.
   - Run `kitchen.zsh order set <KEY> review=true "review_why=catering: the design and docs for <EPIC, or KEY when it has none>"`, then open them as one PR per [open a PR](../open-a-pr.md).
4. **Attach the documents** (`<design>` and `<docs>/implementation-plan.md`) to the epic, or to this ticket when it has none, through the `ticket-provider` skill, for the record.
5. **Close.** Before you call the work done, read each deployment's PR description and `decisions` for what they put off (a check, a follow-up, an unbounded table), and give the user one line for each still open, with its date. The order closes when its PR merges. Pruning then removes this worktree; `<docs>` stays.
