# Polish

## Description

Once every deployment has merged, replaces the planning documents with documentation of the system they planned. The scribe has written nothing before this point, so it documents only finished code. It runs with the user, without a goal.

## Steps

The merge recipe sends each merged deployment to step 1. A session the user starts with `/kitchen cook <KEY>` on the catering order starts at step 2.

1. **Pick up the catering order.**
   - **Other deployments still wait**: say that the next one starts with `take <ITS KEY>`, and end.
   - **The deployment was the catering order itself** (its `catering` is its own key): closing it returned it to polish and kept its worktree. Claim it again with `kitchen.zsh order claim <KEY>`, then `EnterWorktree` with path `.claude/worktrees/<KEY>`.
   - **It was the last**: `kitchen.zsh order get <its catering>` prints the catering order. Claim it with `kitchen.zsh order claim <its key>`, `ExitWorktree`, then `EnterWorktree` with path `.claude/worktrees/<its key>`.

   In a multi-repo project, skip `ExitWorktree` and `EnterWorktree`, and work under the directory `kitchen.zsh repos path <its key>` prints.
2. **Take the branch.** `kitchen.zsh order set <KEY> stage=polish`, then `git fetch origin <base>` (`<base>` is what `kitchen.zsh order base <KEY>` prints) and `git reset --hard origin/<base>`; the untracked documents survive it. In a multi-repo project, first add to `packages` each repo a deployment changed, with the base it carried, run `kitchen.zsh repos enter <KEY>`, then fetch and reset each repo: `kitchen.zsh each <KEY> -- git fetch origin \$BASE`, then `kitchen.zsh each <KEY> -- git reset --hard origin/\$BASE`.
3. **Document the system.**
   - **The vault**, when the project has `docs/project-knowledge/`: dispatch `vault-scribe-agent` from this worktree per the knowledge-vault-use rule, with a brief per component from the final implementation plan: what it owns, what it talks to, its data, and the DECs behind it with what each beat. Brief only claims you confirmed at `file:line` in the merged code.
   - **The project's docs**, per the Docs section of the project rules: write what it requires for this system, where it says they go.
   - When either changed tracked files, run `kitchen.zsh order set <KEY> review=true "review_why=catering: the docs for <EPIC, or KEY when it has none>"`, then open them as one PR per [open a PR](../open-a-pr.md).
4. **Attach the documents** (`<docs>/high-level-design.md` and `implementation-plan.md`) to the epic, or to this ticket when it has none, through the `ticket-provider` skill, for the record.
5. **Close.** With no PR, `kitchen.zsh order close <KEY>`. With one, the order closes when it merges. Pruning then removes this worktree and the documents in it.
