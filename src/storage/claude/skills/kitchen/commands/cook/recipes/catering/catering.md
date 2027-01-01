# Recipe: catering

## Description

Used for a new system, a redesign, or a large refactor whose target design is unsettled. With the user, you agree the context and goals, investigate, settle a direction, and write two documents.

- High level design - For the user/team to review
- Implementation plan - In depth, implementation details and front-loaded decisions

## Documents

- `<design>`: the HLD, committed. It sits in the Designs folder the project rules name (`docs/designs/` when they name none), named for what it builds in kebab case. In a multi-repo project it goes in the repo that owns the change; ask the user when more than one could. The order records it as `design`.
- `<docs>`: the folder `kitchen.zsh files <KEY>` prints. It holds the implementation plan, the build log, and the owners' notes, and is never committed, since only the HLD goes out for approval.

## Steps

Start at the step the order's `stage` names; an empty `stage` is step 1.

1. **High level design** (`high-level-design`). Follow [high level design](high-level-design.md), which ends by sending the HLD out alone for approval.
2. **Design** (`design`). The HLD's PR waits for approval and merges per [merge](../merge.md). Its merge returns the order at `implementation-plan`.
3. **Implementation plan** (`implementation-plan`). Follow [implementation plan](implementation-plan.md), which writes the plan and files the deployments.
4. **Implementation** (`implementation`). Each deployment is its own order and follows [implementation](implementation.md). When every order in this order's `after` is done (`kitchen.zsh order get <DEPLOYMENT-KEY>` for each), go on. Otherwise say which deployment waits on what, and stop.
5. **Polish** (`polish`). Follow [polish](polish.md).

## Talking to the user

Every stage moves one point at a time: discuss one until the user is satisfied, then write it and raise the next open one in the same message. Once a point is agreed, run `kitchen.zsh order set <KEY> "step=<stage> point <n> agreed: <the point>"`, so a pickup carries on after it. Discussing and writing are separate acts: a point goes into a document only on their word. Settings that trade off against each other are one point: show a small grid of their combinations and recommend a pair. When a question needs real data, dispatch it to a background agent and keep discussing.

When a stage shows the user a document, give them its path; they read and edit it directly, and their text wins, so read it again before the next point. Make each change they ask for, say what changed, and stop. A stage moves on only on their go. Say once, when you hand the document over, that it is theirs to approve. After that never ask whether it is approved, on the whole or on a part: answer their questions, make their edits, and raise points still open. Only their saying it is approved starts the next step, or any agent that reviews the document.
