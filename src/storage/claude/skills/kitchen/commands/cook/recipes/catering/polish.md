# Polish

## Description

Once every deployment has merged, commits the high-level design as the record of why the system was built as it was, and writes the project's documentation of it. It runs only after the last merge, so it documents only finished code. It runs with the user, without a goal.

## Steps

The merge recipe sends each merged deployment to step 1. A session the user starts with `/kitchen cook <KEY>` on the catering order starts at step 2.

1. **Pick up the catering order.**
   - **Other deployments still wait**: say that the next one starts with `take <ITS KEY>`, and end.
   - **The deployment was the catering order itself** (its `catering` is its own key): closing it returned it to polish and kept its worktree. Claim it again with `kitchen.zsh order claim <KEY>`, then `EnterWorktree` with path `.claude/worktrees/<KEY>`.
   - **It was the last**: `kitchen.zsh order get <its catering>` prints the catering order. Claim it with `kitchen.zsh order claim <its key>`, `ExitWorktree`, then `EnterWorktree` with path `.claude/worktrees/<its key>`.

   In a multi-repo project, skip `ExitWorktree` and `EnterWorktree`, and work under the directory `kitchen.zsh repos path <its key>` prints.
2. **Take the branch.** `kitchen.zsh order set <KEY> stage=polish`, then `git fetch origin <base>` (`<base>` is what `kitchen.zsh order base <KEY>` prints) and `git reset --hard origin/<base>`; the untracked documents survive it. In a multi-repo project, first add to `packages` each repo a deployment changed, with the base it carried, run `kitchen.zsh repos enter <KEY>`, then fetch and reset each repo: `kitchen.zsh each <KEY> -- git fetch origin \$BASE`, then `kitchen.zsh each <KEY> -- git reset --hard origin/\$BASE`.
3. **Document the system.**
   - **The design.** Bring `<docs>/high-level-design.md` in line with what shipped: each decision the build changed, from the final implementation plan and the `decisions` each deployment's order logged (`kitchen.zsh order get <its key>`), gets its new choice and why, and a statement no longer true goes. Add a Revisions row for it. Copy it into the designs folder the project's `CLAUDE.md` names (`docs/designs/` when it names none), named for what it builds in kebab case; in a multi-repo project, into the repo that owns the change, asking the user when more than one could. When it supersedes an earlier design, add under the earlier one's title: `Superseded by [<its title>](<its file>): <which decisions>.`
   - **The project's docs**, per the Docs section of the project rules: write what it requires for this system, where it says they go.
   - Run `kitchen.zsh order set <KEY> review=true "review_why=catering: the design and docs for <EPIC, or KEY when it has none>"`, then open them as one PR per [open a PR](../open-a-pr.md).
4. **Attach the documents** (`<docs>/high-level-design.md` and `implementation-plan.md`) to the epic, or to this ticket when it has none, through the `ticket-provider` skill, for the record.
5. **Close.** The order closes when its PR merges. Pruning then removes this worktree and the documents in it.
