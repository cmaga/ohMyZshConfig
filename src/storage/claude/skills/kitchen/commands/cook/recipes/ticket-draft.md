# Ticket draft

A fix an earlier order found and could not take, waiting for the user to say whether it becomes a ticket. `kitchen.zsh order next` hands these over before any other order; the scheduler never starts one. Its `found_in` names the order that found it, its `summary` the problem, and its `intent` the evidence.

It ships no code, so it takes no worktree, ticket move, gate, or PR. Claim it, then:

1. **Check it still holds.** Rerun the evidence on the base branch as it is now, and search the tracker through the `ticket-provider` skill, as [left for you](../stations/left-for-you.md#discovered-issues) does. When the problem is gone or a ticket covers it, run `kitchen.zsh order set <KEY> status=86 "reason=<fixed by X, or covered by KEY>"`, tell the user in one line, and go to step 4.
2. **Show the draft**: the title and body exactly as they would be filed, in the project's ticket template when it has one. Keep it to a few lines: the problem, who it hurts, the evidence, and what done looks like. Ask whether to file it, change it, or drop it.
3. **Do what they say.**
   - **File it**: `ticket.zsh create`, then `kitchen.zsh filed <found_in> <NEW-KEY> "<why>"` and `kitchen.zsh order close <KEY>`. It enters the line only when the user takes it.
   - **Change it**: make the change and show it again.
   - **Drop it**: `kitchen.zsh order set <KEY> status=86 "reason=<their words>"`.
   - **Work it now**: file it, then run [intake](../../serve/serve.md) on its key.
4. **Go on**: when the user typed `next`, run `kitchen.zsh order next` again and carry on with what it prints.

**Reply:** the ticket's key and link, or that it was dropped.
