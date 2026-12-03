# Workspace type: polyrepo

A directory that holds several git repositories side by side and is in no repository itself, with no build tool over them. Register it with `kitchen.zsh line add <root> --workspace polyrepo`. Everything a project of several repos shares is in [SKILL.md](../../SKILL.md#projects-of-several-repos); this file is only what polyrepo adds.

| Path | What it is |
| --- | --- |
| `<root>` | The project root. Holds the project rules, the tracker config, and the verify skills. |
| `<root>/<repo>` | The project's checkout of each repo, shared by every order. |
| `<root>/.claude/worktrees/<KEY>` | The order's worktree: a git worktree of each repo the order lists, `<KEY>/<repo>`, each on a branch named `<KEY>` that tracks its base. |
| `<root>/.claude/worktrees/verify-<KEY>` | The verifier's worktree, each repo detached at the head of the order's branch. |

## Repos

A repo gets into the project when the user clones it into `<root>`. Its directory name is its name in `packages` and `station`.

## Bases

A repo's base is the branch it merges into: `baseBranch` in the repo's own `.claude/git-provider/config.json` when it has one, else its remote's default branch, `git -C <root>/<repo> symbolic-ref --short refs/remotes/origin/HEAD` without the `origin/`. A ticket that names another branch wins. The order carries no other field, and one order holds any mix of repos.

## Gate

The project's `Gate` is one repo's checks, run from its directory; when the repos use different tools, it is a script in the line's order book directory that runs each repo's own checks by what the repo holds. Across an order it runs as `kitchen.zsh each <KEY> -- <the Gate command>`, once in each repo, from inside the worktree being checked.

## Limits

- A host with no several-repo form, such as GitHub or Bitbucket, takes one PR per repo with commits, as [open a PR](../../commands/cook/recipes/open-a-pr.md) step 5 says.
