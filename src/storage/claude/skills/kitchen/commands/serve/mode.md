# Mode: who writes an order's code

Intake recommends a mode with the recipe and the review call, and the user approves or changes it.

## The three modes

| Mode       | Who writes the code                                                              | Who starts it                                           | Can it ask the user                                                                                                          |
| ---------- | -------------------------------------------------------------------------------- | ------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `co-write` | A session, one piece at a time, each read by the user before the next is written | The user, with `/kitchen next co-write` or `take <KEY>` | Yes                                                                                                                          |
| `guided`   | A session, with the user there to answer                                         | The user, with `/kitchen next guided` or `take <KEY>`   | Yes                                                                                                                          |
| `auto`     | A session started by the scheduler, with nobody there                            | The scheduler                                           | Never in its session; an order with a design call of theirs waits for them ([chef's table](../cook/stations/chefs-table.md)) |

## Which modes a project has

Not every project has every mode available to it. `kitchen.zsh modes` prints the ones this project has. An order runs only in those its recipe takes, plus `guided` where the [list below](#which-recipes-take-which-modes) allows it on any project. Recommend only those, since `kitchen.zsh order set` refuses any other.

## Which recipes take which modes

- `co-write` fits only recipes that ship code: feature, bug-fix, refactor, perf, and hillclimb.
- `enforce` and `change-a-skill` run only `guided`, whatever the project has unlocked, and `bespoke` runs only `co-write`.
- Every other recipe is `guided` or `auto`.
- A recipe that ships no code (investigation, prototype, eval, runtime-forensics, trace-forensics, multi-phase-plan) can always run `guided`, even where the project has not unlocked it, since no code of the line's lands.
- `catering` takes no mode. It runs with the user, and each deployment it files takes the project's highest unlocked mode.

## How to pick one

Pick only among the modes the order can run in ([above](#which-modes-a-project-has)); when that is one mode, it is the pick. Otherwise go down this list, skip a rule whose mode the recipe does not take, and take the first rule that matches. When its mode is locked, take the nearest mode the order can run in toward co-write, in the order auto, guided, co-write. Read the project rules first (`kitchen.zsh rules`), and the files you expect the order to touch.

1. **The project names one.** A line under Intake defaults in the project rules gives a mode for this kind of ticket. That is the user's earlier call, so it wins.
2. **Guided, for risk.** A mistake would be expensive and the checks could not catch it: a data model, an interface between parts, or how something fails. Touching a path listed under Critical paths counts. The user makes those calls at the [chef's table](../cook/stations/chefs-table.md), and the line writes the code.
3. **Co-write, for practice.** Under 15% of the orders made ready in this project in the last two weeks are co-write (`kitchen.zsh share` prints the count). The user keeps their hand in the code by reading it as it is written.
4. **Guided, for open calls.** A call only the user can make is likely to come up while the work runs: an open design question, no precedent in the repo, or an area where an earlier order in this project was parked.
5. **Auto** otherwise: a bug fix with a reproduction, a refactor the tests pin down, a mechanical change.

## What to send

The mode and the reason in one sentence, such as "Guided, since nothing in the repo does this yet and the design will need your call." When rule 1 decided it, name the Intake defaults line.

## When the user picks another mode

A user who wants to write the code themselves needs no other mode: on a co-write order they can make any change themselves ([co-write](../cook/cook.md#a-co-write-order) step 5). A locked mode cannot be picked: say what unlocks it, and that `kitchen.zsh line set <slug> <mode>_after=<n>` lowers the threshold if they want it now. Before writing the order with the mode they chose, log it: `kitchen.zsh order set <KEY> mode_override=@<file>`, the file holding the mode you recommended and why, the mode they chose, and their reason.

Before recommending, run `kitchen.zsh overrides`, which lists this project's logged overrides. When the user has made the same kind of override twice, propose an Intake defaults line that makes it the rule, along with your recommendation.
