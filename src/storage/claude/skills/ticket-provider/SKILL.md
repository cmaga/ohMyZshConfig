---
name: ticket-provider
description: Ticket tracker operations (Jira, Taskei) behind one interface, configured per project. Use when reading, filing, commenting on, claiming, moving, or searching tickets, when the user names Jira, Taskei, SIM, or a ticket key like ABC-123, or when setting up a project's tracker ("set up ticket provider", "set up jira", "set up taskei").
---

# Ticket Provider

Every tracker operation goes through `ticket.zsh`, so callers never name a tracker. The project's config says which one it uses; the provider's mode holds what only that tracker needs.

```bash
T=~/.claude/skills/ticket-provider/dependencies/scripts/ticket.zsh
```

Shell variables do not survive between Bash calls: start every command with that assignment. Other skills call the same script `ticket.zsh`.

## Critical Rules

- **Reach the tracker only through `$T`.** Use `$T raw ...` for an operation the interface lacks, never the provider's CLI directly: `$T` is what finds the project's config, and a bare CLI files against whichever tracker it was set up for last.
- **Post nothing the user has not seen and approved.** A move or a field edit carries no comment. A comment, a filed ticket, and an edit to a ticket's text go out only once the user has read and approved the text.

## Config

One file per project, never committed: `<main checkout>/.claude/ticket-provider/config.json`. Every worktree reaches it through git's common dir, so nothing is copied into worktrees. Setup adds `.claude/ticket-provider/` to `$(git rev-parse --git-common-dir)/info/exclude`. A project whose repositories sit below one directory, such as a Brazil workspace, keeps the file in that directory's `.claude/ticket-provider/`, since `ticket.zsh` reads the nearest config at or above the main checkout.

| Field | Meaning |
| --- | --- |
| `provider` | `jira` or `taskei`, which picks the mode below |
| `me` | The user's display name exactly as the tracker shows an assignee; `holder` compares against it |
| `ready` | The ready queue, the user's own board, which setup finds from the tickets the commit log names: a JQL string for jira, `{"labels": [...], "unassigned": false, "board": "<url>"}` for taskei |
| `columns` | Every column of the board the project works from, in board order, read from the tracker at setup: a `name`, and what the provider needs to move a ticket there (see its mode). `move` takes a `name` and `column` prints one |
| `jira` / `taskei` | The provider's own fields; see its mode |

No config means the project was never set up: stop and run setup in the provider's mode. Which column a point in the work moves a ticket to belongs to the caller, never to this config: kitchen keeps it per project as its ticket rules. Git settings (base branch, branch and commit formats) belong to the `git-provider` skill, not here.

## Operations

`$T` with no arguments prints usage; its header lists every command. A `BODY` is literal text or `@/path/to/file`; write anything taken from a ticket or a PR to a file with the Write tool and pass `@<file>`, never inline.

| Need | Command |
| --- | --- |
| Read a ticket, every comment included | `$T get KEY` |
| Who holds it | `$T holder KEY` prints `me`, `none`, or a name |
| The ready queue | `$T ready [N]` |
| Find duplicates or related work | `$T search "TEXT" [N]` |
| Take it | `$T claim KEY` assigns it to the user, and leaves its column alone |
| The board's columns | `$T columns` |
| Where it is | `$T column KEY` prints a name `columns` prints, else the tracker's own value |
| Move it | `$T move KEY COLUMN`, `COLUMN` a name `$T columns` prints; it reads the ticket back and exits 1 unless it landed there |
| Comment | `$T comment KEY BODY` |
| File one | `$T template` first, then `$T create "TITLE" BODY [--parent KEY] [--type TYPE]`, which prints the new key |
| Replace a description | `$T edit KEY BODY`; exit 3 means the provider has none |
| Relate two | `$T link KEY OTHER` |
| Attach a file | `$T attach KEY FILE`; exit 3 means the provider has none |
| Link to it | `$T url KEY` |

When `$T template` prints a template (`.claude/ticket-provider/ticket-template.md`), write the title and body in its shape, every section it marks required filled. Keep a ticket problem- and outcome-oriented: enough context that anyone can tell what needs doing, with the implementation left to whoever does it unless the user chose one. Relate tickets with `link`; a key in a description does not relate them.

On jira, `create`, `edit`, and `comment` read the text back and repair lines jira-cli joined. When one prints that the stored text differs from what was sent, the ticket or comment exists: read it, tell the user what is wrong, and never file it again.

## Modes

| Mode | Use for |
| --- | --- |
| [jira](modes/jira.md) | Setup, jira-cli rules that prevent hangs, failure triage |
| [taskei](modes/taskei.md) | Setup, bdei behavior, workflow steps through builder-mcp, the MCP fallback for sprints and boards |

Read the mode for setup, for any `raw` call, and whenever a command fails.
