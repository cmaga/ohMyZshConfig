# Taskei

Amazon's tracker (also reached as SIM, `i.amazon.com`, `issues.amazon.com`). `ticket.zsh` drives it with `bdei`, a Taskei-backed CLI from the `gtei` toolbox tool that authenticates with the Midway session. It runs bdei from `.claude/ticket-provider/`, where `.beads/config.json` names the project's room, and sets `BEADS_ACTOR=$USER` so claims are made as the user's alias.

## Config

`.claude/ticket-provider/config.json`, shaped like [config.taskei.json](../dependencies/templates/config.taskei.json):

| Field | Meaning |
| --- | --- |
| `me` | The `.assignee` value `ticket.zsh raw show <KEY> --json` prints for a ticket assigned to the user: Taskei's display name, such as `Lixuan Luo` |
| `ready.labels` | Taskei tags the user's own board already filters on, empty when it filters on none; bdei calls tags labels |
| `ready.unassigned` | `true` to take only unassigned tickets |
| `ready.board` | The user's board as a Taskei URL; when set, `ticket.zsh ready` runs its `f=` filter inside the room through SIM search, the issues.amazon.com backend Taskei shares, with the Midway cookie, newest-updated first, up to 100 tickets |
| `columns[]` | One per column of the room's board, each with a `name` and one or both of `step`, the room's workflow step it sets, and `status`, the bdei status it sets (`open`, `in_progress`, `deferred`, or `closed`, which closes the ticket). In a room with workflow steps, `column` reads the step and maps a closed ticket to the column whose `status` is `closed`; in a room without, it reads bdei's status |
| `taskei.roomId` | The room's UUID |
| `taskei.prefix` | The key prefix the room's tickets carry, such as `CARD` |
| `taskei.labels` | Tags added to every ticket filed; may be empty. Room labels are not tags: after `create`, add each `labels:` ID in `ready.board`'s filter with builder-mcp `TaskeiUpdateTask` `addLabels`, so the ticket lands on the user's board |

## Setup

1. **Install bdei:** `command -v bdei || { toolbox registry add s3://buildertoolbox-registry-gtei-us-west-2/tools.json && toolbox install gtei; }`. Every call needs a valid Midway session; on an auth error ask the user to run `mwinit`.
2. **Find the room:** read a recent ticket key from the commit log (`git log -200 --format=%B | grep -oE '[A-Z][A-Z0-9]+-[0-9]+'`), then read that ticket through the builder-mcp `TaskeiGetTask` tool: its `room.id` is the room, its key prefix is the prefix. With no ticket in the log, ask the user for one.
3. **Find `me`:** take a ticket assigned to the user (`TaskeiListTasks` with `assignee: currentUser`), then after step 6 read its `.[0].assignee` with `ticket.zsh raw show <KEY> --json` and write that string exactly. With no such ticket, ask the user for their name as Taskei shows it.
4. **Ready queue:** find the board the user works from instead of asking for it. Read up to 10 of the tickets the commit log names (`TaskeiGetTask`); the room label most of them carry (`localLabels`, `inheritedLabels`) scopes the board. Write it to `ready.board` as `https://taskei.amazon.dev/rooms/<roomId>/tasks?f=labels%3A<labelId>+AND+status%3AOpen&d=board` and show the user that link to confirm; ask only when no label is shared. Write `ready.labels` only from tags that board already filters on; never invent a tag, and never ask the user to tag tickets for kitchen. Set `ready.unassigned` to `false` unless the user says otherwise.
5. **Columns:** read the room's workflow steps (`TaskeiGetRoomResources`, `resources: ["WorkflowSteps"]`) and write a column for each, in that order, with `name` and `step` the step's name, then `{"name": "Closed", "status": "closed"}`, since closing is a status, not a step. A room with no workflow steps takes the template's three columns. Show the user the list.
6. **Write** `config.json`, run `cd .claude/ticket-provider && bdei init -q --room <roomId> --prefix <prefix>`, and add `.claude/ticket-provider/` to `$(git rev-parse --git-common-dir)/info/exclude`.
7. **Verify:** `ticket.zsh raw ping` prints ok, `ticket.zsh get <a known key>` reads it, `ticket.zsh column <that key>` prints one of the names `ticket.zsh columns` prints, and `ticket.zsh ready 5` shows the user the first keys the queue would take.

## bdei behavior

- **Always cap a list.** `ready` and `list` page through the whole room unless given `--max-items` (their `--limit` is only a page size); `search` stops at `--limit`, 50 by default. `ticket.zsh` passes the caps; pass them on any `raw` list too.
- **Claiming is best-effort.** Taskei has no compare-and-swap; `bdei update --claim` refuses a ticket another actor holds, and `--if-assignee` / `--if-status` guard other writes.
- **Search hits other rooms' keys.** A result whose key has a second prefix (`CARD-CARDCTRL-710`) belongs to a linked room; read it before treating it as a duplicate.
- **`get` reads past bdei.** `bdei show` has no custom fields, attachments, parents, or subtasks, so `ticket.zsh get` prints them as a third JSON object, read from SIM with the Midway cookie.
- **`children` misses Taskei subtasks.** It lists only bdei's own parent-child links and prints `[]` for an epic made in Taskei; read subtasks from `get`.
- **No attaching.** `attach` exits 3; link to where the file lives instead.
- `ticket.zsh raw --help` lists every command; `raw history KEY` and `raw dep add` cover what the interface does not.

## Workflow steps and the MCP fallback

bdei's statuses do not reach a room's custom workflow steps (such as "Ready for Release"), so `move` sets a column's `step`, and `column` reads it, through [builder_mcp.py](../dependencies/scripts/builder_mcp.py), which calls one builder-mcp tool from a script (`TaskeiUpdateTask` `workflowAction`, `TaskeiGetTask`). `move` sets a column's status before its step, which reopens a closed ticket first, and its step before a close, since a closed ticket ignores a step move.

bdei has no room-label, sprint, kanban board, or workflow-step filters either (`ready.board` covers room labels for the ready queue). For those, use the builder-mcp Taskei tools with the room from the config: `TaskeiListTasks` (`roomId`, `sprint`, `kanbanBoard`, `workflowStep`) and `TaskeiUpdateTask` (`addSprints`, `addKanbanBoards`). Such a change carries no comment, like any move or field edit.
