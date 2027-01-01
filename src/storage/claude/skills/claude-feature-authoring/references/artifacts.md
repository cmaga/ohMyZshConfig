# Files and resources a feature leaves behind

## Files

Pick the shortest life that covers the need, and name it in the feature's own file.

| Lives as long as | Path |
| --- | --- |
| The session | The scratchpad |
| The worktree | `<worktree>/.claude-artifacts/<type>/<feature>/` |
| The project | `<main checkout>/.claude-artifacts/<type>/<feature>/` |
| The user | `~/.claude-artifacts/<type>/<feature>/` |

- `<type>` is `skills`, `workflows`, `rules`, `hooks`, or `agents`. A skill that runs a procedure with side effects writes under `workflows`.
- Never write these under `.claude/` or `~/.claude/`: those hold configuration, and writing there prompts for permission.
- Before the first write in a repository, add `.claude-artifacts/` to `$(git rev-parse --git-common-dir)/info/exclude` if it is missing.
- Project and user files outlive every worktree, so give the feature a command that removes them.

## Resources

A container, server, or tunnel started in a worktree survives `git worktree remove`. The session that cleans up is a later one that never reads your skill, so leave it what it needs:

1. **Name the resource after the worktree**, `$(basename "$PWD" | tr '[:upper:]' '[:lower:]')`, and let the system assign ports (`docker run -P`, read back with `docker port`). Fixed names and ports collide across worktrees.
2. **Record the undo as you start it.** Append one command per resource to `<worktree>/.claude-artifacts/teardown.sh`, every name already expanded. Whatever removes the worktree runs that file first, and several skills share it.
3. **Make the undo safe to run late.** No `set -e`, since the resource may already be gone, and nothing unscoped such as `docker system prune`, which reaches other worktrees.
4. **Check that it reclaims everything.** `docker rm -f` leaves an anonymous volume behind; `docker rm -f -v` removes it.
