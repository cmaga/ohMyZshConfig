---
name: claude-feature-authoring
description: |
  Guidelines for writing markdown files consumed by LLMs as instructions — CLAUDE.md, SKILL.md, subagent definitions, hooks, rules, and workflow commands. Use when creating, revising, or reviewing any context-injection file for Claude Code, or similar agentic coding tools. Also use when the user mentions CLAUDE.md, SKILL.md, AGENTS.md, .claude, or asks how to structure instructions for an AI coding assistant.
---

# Claude Feature Authoring

Write instructions that change what Claude does. Every line costs context in each session that loads it.

## Process

1. **Settle the intent**: the problem, what should trigger the feature, and whether it is for one project or all. Ask only what would change your recommendation.
2. **Pick the feature** from the table below. When the user asked for a different one, say what each would cost them.
3. **Look for one to reuse**: this session's skills, the project's `.claude/`, then published skills and plugins, `anthropics/skills` first. Install or extend a close match instead of writing a new one.
4. **Look up how the feature behaves** in the current docs (index: `https://code.claude.com/docs/llms.txt`) before you rely on a field, event, default, or loading rule.
5. **Show the plan and wait for approval**: what the user wants, the feature and why, and what you will create or change. A change the user already approved needs no second approval.
6. **Write it**, then run the checks at the end of this file. Change an existing file with the smallest edit that does the job.

## Pick the feature

| It should apply | Feature |
| --- | --- |
| Always, as facts about the whole project | CLAUDE.md |
| Always, as one focused concern, or only for some paths | Rule, with `paths:` when scoped |
| When the task calls for it, or when the user asks | Skill |
| On an event, with no judgment needed | Hook |
| In its own context, or with fewer tools | Agent |

What a linter, script, or hook can enforce goes there, not in prose.

## Where it goes

- **One project:** its `.claude/`.
- **Every project:** `~/dev/personal/ohMyZshConfig/src/storage/claude/`, never `~/.claude/`, which each deploy overwrites. Hooks are registered in `hooks.json` there. Tell the user to run `make deploy-claude` once they have committed.
- An agent's filename and `name` end in `-agent`.

## Write

- Keep only what a capable session would get wrong without it. Cut what it does unprompted, such as reading a file before changing it, and what it can read from the code.
- One instruction per bullet, in the imperative. Say what to do rather than what to avoid.
- State a rule once, in the step it governs. A rule that spans steps gets one section of its own.
- Prefer an example to an explanation.
- Point to files instead of pasting their contents, one level deep.
- Link a file only when some reader arrives without having read it. When every route in has already read it, name it plainly.
- Put a task with one right answer in a script.

## Check

- A skill whose description names trigger phrases leaves `disable-model-invocation` off. A skill that changes state with no approval step sets it to `true` and names none.
- Each step that changes state names its exact command and the check that follows.
- An agent's body says what its caller passes. Callers pass file paths, not pasted content.
- A feature that writes files or starts anything that outlives a step follows [artifacts](references/artifacts.md).
- Every path, command, and link resolves.
