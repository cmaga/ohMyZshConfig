# High level design

## Description

Turns a ticket into a high level design (HLD) using the [high level design template](../../templates/high-level-design-template.md).

## Rules

- Keep it out of version control until [polish](polish.md) commits it.

## Steps

1. **Agree on the context and goals.** The scope, the goals, what is out of scope, the stakeholders and customers, and the requirements any solution must meet. Write each point into the HLD as it is agreed.
2. **Investigate**, in the background while step 1 goes on where it can:
   - the [how](../../stations/how.md) station on the code the work touches, and the [why](../../stations/why.md) station where the intent of existing behavior matters;
   - the [look it up](../../../../dependencies/principles/look-it-up.md) principle for how others solved it and current industry best practice for the stack;
   - the [prototype](../prototype.md) recipe for any fork a run can settle;
   - the [benchmark checklist](../../stations/benchmark-checklist.md) station for any number the direction rests on, before it is used.
   - Every fact ends confirmed at `file:line`, by a run, or by a cited source.
3. **Brainstorm.** Run the [arena](../../stations/arena.md) station in the background: each runner proposes, from what step 2 found, the direction at a high level (which systems exist and how they connect) and its alternatives. While it runs, ask the user how they would solve the problem, and discuss their ideas and approaches one point at a time.
4. **Recommend.** Combine arena's result and what the discussion reached into one recommended solution. Send it at a high level: the direction, its basis, and each alternative with why it loses, what stays the same under it, and how that was checked. The agreed solution goes through the [interrogate](../../stations/interrogate.md) station before it is written, and each finding that survives is put to the user. Do not begin writing the HLD until the user gives their approval.
5. **Write the HLD.** Fill every section of `<docs>/high-level-design.md` per the [technical writing](../../stations/technical-writing.md) and [unslop](../../stations/unslop.md) stations: plain language, no schemas or code, and as long as a reviewer needs and no longer. Keep the template's headings as written, title case included. A new deployment starts only when its work cannot ship until the one before is live. A question still open is put to the user now, so the finished HLD holds none.
6. **The user's review.** The user reads and revises the finished HLD. On their approval, run `kitchen.zsh order set <KEY> stage=implementation-plan`, then go on to the [implementation plan](implementation-plan.md).
