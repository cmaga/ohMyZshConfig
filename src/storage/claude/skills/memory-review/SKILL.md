---
name: memory-review
description: Review auto memory and cut it down. Turns recurring skill lessons into proposed skill edits, then proposes moving out, promoting, or deleting other entries that no longer belong, and proposes cleanups for the slips the project's reviewers keep catching. Slash-invoked only; pass a skill name to review just that skill's lessons.
disable-model-invocation: true
---

# Memory review

Memory grows one write at a time and shrinks only here. Sessions file skill lessons under `## Skill: <name>` per [lesson format](lesson-format.md), and everything else by the global `memory-use` rule. This reads every project's memory for skill lessons and the current project's memory for everything else, and proposes what, if anything, leaves it.

Keep is the default. A lesson that keeps working stays, and a review that changes nothing is a correct outcome.

With a skill name as the argument, run Part 1 for that skill only, skip Parts 2 and 3, and still run Part 4.

## Part 1: Skill lessons

First, catch the friction no session filed: a session that recovers from a failing command on its own rarely files a lesson. Run `python3 scripts/friction-scan.py --days 30` (or since the last review). For each command whose errors trace to a command a skill tells sessions to run, open one of those sessions to confirm, then file it per [lesson format](lesson-format.md) in the current project's memory, one sighting per session, so the steps below group and rule it like any other lesson.

Then run once per distinct `## Skill: <name>` found in any `~/.claude/projects/*/memory/MEMORY.md`, or once for the skill named in the argument. None anywhere means nothing to do in this part: say so.

1. **Collect the skill's lessons from every project.** Auto memory is one directory per repository, so read the `## Skill: <name>` section of every `~/.claude/projects/*/memory/MEMORY.md` and each topic file it lists.
2. **Find the skill's source.** A global skill's source is `~/dev/personal/ohMyZshConfig/src/storage/claude/skills/<name>/`; a project skill's is `.claude/skills/<name>/` in that project's repository — the memory directory's name flattens the repository path, so confirm the path exists. When both exist, the copy the lesson's project defines is the one that run read. A skill whose source a commit deleted is retired: review its lessons against its replacement, named by that commit or found by searching the repository for the old name, rule each one about a mechanism the replacement dropped as not the skill, and propose moving the ones that stay to the replacement's `## Skill:` section; with no replacement, propose deleting them all. Any other skill with no source (a plugin or built-in skill) is not actionable here: say so and keep its lessons.
3. **Set aside resolved lessons.** A lesson marked `Resolved:` whose change has shipped — it is in the deployed copy under `~/.claude/skills/<name>/` for a global skill, or on the project's base branch for a project skill — is proposed for deletion in step 6. One with a recurrence dated after the change shipped is a fix that did not take: group it with the rest. One whose change is in neither the source nor the deployed copy was discarded: clear its mark and group it with the rest. Keep one whose change has not shipped.
4. **Group by cause, not by wording.** Two lessons naming different files are one group when the same missing sentence produced both, and the same cause filed in two projects is one group. For each group, count sightings — each lesson's `Date` is one, and every date on its `Recurrences:` line is another — and note their spread in time.
5. **Rule each group.** A lesson marked `Declined:` stays out of the groups unless it has a recurrence dated after the decline.
   - **Defect** — the text is wrong, missing, or contradicts itself elsewhere, with three or more sightings.
   - **Anecdote** — fewer than three sightings. Leave it exactly where it is, unmentioned, until the sweep expires it (Part 4 step 1). It resolves by never recurring, and deleting it sooner destroys the evidence its next sighting would need.
   - **Not the skill** — the run misread text that was clear, or the friction was really the code. Propose deleting it, unless its **How to apply** still prevents something.
6. **Present the groups before drafting anything**, defects first, then not-the-skill groups and shipped resolutions, one line each: what recurs, how many times, and the change you would make. The user picks.
7. **Read the surrounding text before writing a word of the fix.** A rule that already exists is a fix that did not take — the most important thing a review can find. A second copy of it elsewhere makes the skill worse; the defect is where the rule sits. Verify the lesson's claim against the file as it stands now — lessons age, and the sentence may already have changed.
8. **Agree each change in plain words first,** one picked group at a time: the problem, then what changes. Show no drafted text until the user agrees. When a script, check, hook, or flag can enforce the lesson, that mechanism is the change; text is for what needs judgment.
9. **Draft the agreed change** through the `claude-feature-authoring` skill, which owns the authoring rules. Edits land in the source from step 2.
10. **Show the rendered instruction, not the diff** — the text a future run will read, before and after.
11. **Trial it blind.** Give a fresh `general-purpose` agent on `sonnet` the edited text and the situation one of the group's lessons describes, without the lesson, and ask what it would do. When it still goes wrong, the edit did not take: revise it before going on.
12. **Resolve on approval.** Mark each acted-on lesson `Resolved: <commit subject or worktree path>` instead of deleting it, so it keeps working until the change ships; the sweep deletes it once deployed (Part 4 step 1). Delete the picked not-the-skill lessons and shipped resolutions: the topic file, its `MEMORY.md` line, and the section heading once the section is empty. A group the user declined stays where it is, with `Declined: <date>` and one line of why appended to each lesson, so the next review does not re-litigate it.

## Part 2: Everything else

1. **Classify every other entry in the current project's memory** — each `MEMORY.md` line, each line of any index file it links to, and each topic file no index links to — reading the topic file whenever its line does not settle it. Skip entries marked `Declined:` unless a recurrence is dated after the decline.
   - **Misfiled skill lesson** — a lesson about how a skill ran, filed outside that skill's `## Skill:` section.
   - **Belongs elsewhere** — it holds something the `memory-use` rule's What Belongs Where table gives a home: ticket state, what merged, a decision or constraint. A lesson about how Claude works is not this class even when it names a constraint; only a bare fact moves.
   - **Promote** — a lesson with three or more dates on its `Recurrences:` line.
   - **Nuance** — a project nuance: something in this project that caused confusion, delay, or difficulty, written down for this review. Its fate is the user's call, whatever its recurrence count: a project change, a global change, a kitchen change, or nothing.
   - **Stale** — contradicted by the code, the tracker, or a newer memory.
   - **Duplicate** — says what another entry already says.
   - **Keep** — everything else, including every lesson still working.
2. **Present the proposals before changing anything**, grouped by class, one line each: the entry, what happens to it, and where it goes. Keep entries are not listed. The user picks. Append `Declined: <date>` and one line of why to each entry they decline.
3. **Apply each picked change.**
   - **Misfiled skill lesson:** rewrite it per [lesson format](lesson-format.md) under its skill's section, keeping its dates, and delete the entry; the next review's Part 1 rules it.
   - **Belongs elsewhere:** confirm its home holds it, and put it there first when it does not — the code or a design per What Belongs Where in the `memory-use` rule, the ticket tracker through the `ticket-provider` skill. Then delete the entry.
   - **Promote:** agree the change in plain words, then draft the rule, skill, hook, or CLAUDE.md text through `claude-feature-authoring` and show the rendered text. Once approved, mark the entry `Resolved: <commit subject or worktree path>`; a later review deletes it once the change ships.
   - **Nuance:** agree its fate in plain words. A project change (a hook, rule, skill, or `CLAUDE.md` line) is drafted fresh from what the note teaches, never by copying the note into the project, and made per the Rules below. A global change, the kitchen included, goes to ohMyZshConfig through `claude-feature-authoring`. Then mark the entry `Resolved:` as for Promote; with no change, delete it or keep it as the user says.
   - **Stale:** name what contradicts it, then correct or delete it.
   - **Duplicate:** fold it into the entry that stays.

## Part 3: Repeat slips

`/kitchen`'s reviewers count the slips they keep catching and raise none of them. In a kitchen project, run `~/.claude/skills/kitchen/dependencies/scripts/kitchen.zsh due` from its main checkout; no output means nothing to do here.

1. **Measure each class it lists.** Search the base branch for the pattern its catches describe, and count the places it still stands. Search the tracker through the `ticket-provider` skill for a ticket that already covers it.
2. **Settle what needs no one.** A class with an open ticket: `kitchen.zsh promoted <class> <KEY>`. One whose pattern no longer stands anywhere: `kitchen.zsh promoted <class> -`, which leaves it until its next catch. Tell the user in one line.
3. **Propose one cleanup ticket for the rest together**, never a new check: each slip, how many places it stands, the command that finds them, and the fix. Show its exact text. Once the user approves, file it with `ticket.zsh create` and run `kitchen.zsh promoted <class> <KEY>` for each class. When they decline, run `kitchen.zsh promoted <class> -` for each.

## Part 4: Sweep

Every review ends here. Say what the sweep will delete and merge, one line each, and apply it on the user's word.

1. **Delete what shipped during the run, and what expired.** A lesson or entry marked `Resolved:` whose change is now deployed goes, as in Part 1 step 3. So does a skill lesson Part 1 read that was seen once, its `Date` more than 30 days before today and its `Recurrences:` line empty, unless it is marked `Resolved:` or `Declined:`: it resolved by never recurring.
2. **Rebuild the index.** One entry per `MEMORY.md` line, each with a short hook, under the heading it belongs to, skill sections on top. No file is linked twice. Check each hook against its topic file and fix one that has gone stale.
3. **Stay under the read limit.** Keep `MEMORY.md` under 140 lines and well under 25 KB. When it is over, merge topic files that share a theme into one, each original kept whole under its own heading, and repoint `[[links]]` to the merged name. Never drop a fact to fit.
4. **Leave it consistent:** every line points at a file that exists, and every topic file has a line.

## Rules

- Change nothing the user did not pick.
- Edit skill and rule sources in ohMyZshConfig or the project's repository, never their deployed copies under `~/.claude/skills/` or `~/.claude/rules/`, which the next deploy overwrites. Memory edits under `~/.claude/projects/` are this skill's job.
- Leave global config edits in ohMyZshConfig uncommitted for the user's review, with `make lint` passing. Make project repository edits in a new worktree of that repository and leave them uncommitted too; its own merge rules apply, and a dirty main checkout blocks other work. Never deploy — `make deploy-claude` is the user's call.
- Recurrence is what separates a defect from a bad day. A skill change takes three sightings.
- Every change is the smallest edit that would have prevented the lesson. Lessons are a machine for accreting rules, and a skill nobody can hold in context is worse than one with a gap in it.
