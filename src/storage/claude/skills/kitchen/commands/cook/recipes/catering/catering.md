# Recipe: catering

## Description

Used for a new system, a redesign, or a large refactor whose target design is unsettled. With the user, you agree the context and goals, investigate, settle a direction, and write two documents.

- High level design - For the user/team to review
- Implementation plan - In depth, implementation details and front-loaded decisions

## Steps

Start at the step the order's `stage` names; an empty `stage` is step 1.

1. **High level design** (`high-level-design`). Follow [high level design](high-level-design.md).
2. **Implementation plan** (`implementation-plan`). Follow [implementation plan](implementation-plan.md), which writes the plan and files the deployments.
3. **Implementation** (`implementation`). Each deployment is its own order and follows [implementation](implementation.md). When every order in this order's `after` is done (`kitchen.zsh order get <DEPLOYMENT-KEY>` for each), go on. Otherwise say which deployment waits on what, and stop.
4. **Polish** (`polish`). Follow [polish](polish.md).

## Talking to the user

Every stage moves one point at a time: discuss one until the user is satisfied, then stop until they say `next`. Once a point is agreed, run `kitchen.zsh order set <KEY> "step=<stage> point <n> agreed: <the point>"`, so a pickup carries on after it. Discussing and writing are separate acts: a point goes into a document only on their word. When a question needs real data, dispatch it to a background agent and keep discussing.

When a stage shows the user a document, give them its path; they read and edit it directly, and their text wins, so read it again before the next point. Make each change they ask for, say what changed, and stop. A stage moves on only on their go.
