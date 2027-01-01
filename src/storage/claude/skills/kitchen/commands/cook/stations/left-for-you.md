# Left for you

A PR is finished code: no question rides on it. The design calls that are the user's were put to them before the code, at the [chef's table](chefs-table.md). What only the user can decide after that is asked in the session when they are there (`co-write` and `guided`) and decided by the escalation agent when they are not (`auto`), so an `auto` order past the chef's table reaches its PR unless it cannot run at all (Autonomy). This is how a candidate is routed.

## Discovered issues

A problem found mid-order is routed when found, never parked as prose.

- **Fix it, in the current work.** That holds for a problem that was there before, one that blocks a check, and a quick fix the user asks for, none of which needs a ticket. This is the cheapest moment the fix will ever have.
- **Two cases cannot ride the branch**: a fix that would about double the diff, or one in an unrelated part of the system. Search first: `ticket.zsh search "<terms>"` through the `ticket-provider` skill, once per distinctive term, then read every close candidate with `ticket.zsh get`; search component and file names too. An existing ticket ends the matter: cite its key. Otherwise, by mode:
  - **`co-write`**: raise it when you find it, and work out the problem and the shape of the fix with the user: fold it in, queue it, or leave it.
  - **`guided`**: queue it and keep going. The user sees it once the PR merges ([merge](../recipes/merge.md) step 4).
  - **`auto`**: queue it and keep going. `next` hands it to the user first.
- **Queue a fix** with `kitchen.zsh draft <KEY> "<the problem in one line>" @<file>`, the file holding the problem, the evidence that shows it (`file:line`, a command and its output), who it hurts, and why it could not ride. It becomes an order of its own on the [ticket draft](../recipes/ticket-draft.md) recipe. File no ticket yourself, and never offer one.
- **Before adding a validator that refuses a configuration, grep the tests for the field it would refuse.** A defect-guard test is the record of *we tried that*.

## What qualifies

One test: **can you settle this by looking?** If yes, look, settle it, and it never reaches the user. What survives is three kinds:

- A **fix that genuinely could not ride the branch**: a discovered issue, or a review finding classed **Tech debt**.
- A review finding classed **Design**, never yours to decide alone.
- An **`[ASSUMED: ...]` that was a strategic call**, decided alone because nobody was there to ask.

Everything else fails: a finding you fixed, anything a ticket already owns, an `[ASSUMED]` settled by reading code, context with no decision attached. **If you cannot write it as a question only the user can answer, it is not one.**

## Triage

Decide what you can first. A candidate your own recommendation would fold is folded now, never sent on and never asked. The rest goes to the escalation agent (the escalation role), in one dispatch for the whole batch, told to spawn nothing and cap its return. Send each candidate with its evidence: `file:line`, the finding or marker verbatim, the ticket search result. It returns one verdict per candidate:

- **`fold`**: the fix rides this branch. It needs no decision only the user can make and does not double the diff. Never judge it on the ticket's scope or the defect's age. It names the fix.
- **`escalate`**: it cannot ride the branch, or only the user can answer it; it needs knowledge or authority only they hold. It names that, and gives its recommendation.

Apply every `fold` yourself, all in one go, one commit per fold (a fixup when it corrects a branch commit), then recheck them per [Rechecking a fix](../../taste/taste.md#rechecking-a-fix). Record each verdict with `kitchen.zsh decide`, the `file:line` or command behind it as the evidence. A candidate that turns up later goes through this same triage.

Each `escalate` then goes by the order's mode:

- **A fix that cannot ride** goes by mode, as Discovered issues says.
- **`auto`**: A Design finding or a product call is decided by the escalation agent's own recommendation, recorded with `kitchen.zsh decide`, listed in the PR description under Approach, and sets `review=true "review_why=decided alone: <the call>"`. A better design than the decided one, or a change to what the ticket says to keep, is never made: build the decided one, and queue the alternative with `kitchen.zsh draft`.
- **`co-write` and `guided`**: anything else is asked of the user, as below, a better design or a change to what the ticket keeps included.

## The cap

**More than three follow-ups or calls made alone means the order deferred instead of finishing.** Go back and fix the ones that could have ridden the branch. Zero is the common outcome.

## With the user here

In a `co-write` or `guided` session, present the `escalate` items one at a time: what it is, why it could not ride the branch, the escalation agent's recommendation and yours where they differ. Then stop. The user decides; dispatch a subagent to carry out the decision. **The user saying `next` advances.** Never present two at once. Nothing is held for them afterward: the PR does not wait on an answer.

> **Should a failed export keep its partial file?**
>
> The review found it deletes the file, which the design never ruled on. Keeping it lets a large export resume; deleting it means nobody opens half a file. **I'd delete it: nothing reads a partial file today.**
