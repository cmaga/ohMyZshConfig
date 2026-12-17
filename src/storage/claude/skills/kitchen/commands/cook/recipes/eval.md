# Eval

Testing how a skill, structure, or prompt change you are unsure of affects agent behavior before promoting it. An obvious or subjective change skips it.

**You own the experiment design. Plan, blind, run, synthesize.**

**Non-negotiables for blinding:**

- No `eval`, `test`, `judge`, `experiment`, `rubric`, `score`, `compare`, `benchmark`, `candidate`, or `arena` in any directory, file, or prompt the candidate sees.
- The candidate prompt looks like an organic user request. State the goal, not the meta.
- No chain-eliciting cues. Don't ask the candidate to list which skills, principles, or files they applied. Ask for design notes generally and grade chain-following from code shape, not self-report.
- Sanitize directory and slug names. Use project-shaped names a user might pick.
- Don't tell the candidate other candidates exist.
- The judge can know it's judging but sees outputs by sanitized label only, never by model name.
- Comparing two variants: one judge scores both sets in a single pass on one scale, blind to which set each came from.
- Candidates and the judge run with auto memory off: `CLAUDE_CODE_DISABLE_AUTO_MEMORY=1` in the environment of a headless `claude -p` run, or a fresh agent whose brief carries nothing from memory. A run that reads memory measures the memory, not the variant.

**Steps:**

1. **Frame.** State what variant is under test and what behavior counts as success. Write the rubric (3-6 concrete criteria) for the judge only. Hold it back from candidates.
2. **Set up sanitized environments.** Per-candidate working dir with the variant in place, under the session's scratchpad directory or in its own worktree. Plant any context an organic task would have: a project skeleton, the skills the candidate would naturally read. A skill variant goes in the dir's `.claude/skills/<name>/`, with every skill and agent the task uses beside it in `.claude/skills/` and `.claude/agents/`, and that candidate is a headless run from its dir: `CLAUDE_CODE_DISABLE_AUTO_MEMORY=1 CLAUDE_CODE_EFFORT_LEVEL=<the effort the skill runs at> CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0 claude -p --setting-sources project --model <the model it runs at> --allowedTools <the tools the task needs> "<prompt>" < /dev/null`, run in the background. `--setting-sources project` loads only the dir's skills and agents, so a deployed copy of the skill cannot shadow the variant; a lower effort than the skill runs at skips steps a real session follows; and the ceiling of 0 keeps print mode from stopping background agents 10 minutes after the run goes idle.
3. **Author one organic prompt.** What a user would type. No leakage of what's being measured.
4. **Spawn N parallel candidates** on different models per the [arena](../stations/arena.md) station's Phase B. Each works in its own sanitized dir. Same prompt to each. Each subagent takes its role from Subagents in SKILL.md.
5. **Spawn one blinded judge** on the most capable model available, as the arena station's Phase C picks it; the session ran the eval, so it never judges here. Judge sees outputs by sanitized label and the rubric, never a model name.
6. **Verify the chain from transcripts, not self-report.** Read each candidate's transcript in the folder of the path it ran from, `~/.claude/projects/<slug>/`, where the slug is that path with each `/` and `.` changed to `-`: a headless run's `<session>.jsonl` under its own dir's slug, or a subagent's under this session's `<session>/subagents/`. Do not glob across `~/.claude/projects/*/`. That crosses workspace boundaries and reads private chats from unrelated projects. Look at which files each candidate actually opened. Grade chain-following from the files it really read plus the shape of the code, never from the candidate's own claims.
7. **Read every candidate output yourself** end to end. Compare to the judge's verdict. Disagreement means a model is biased or the rubric is ambiguous. Synthesize.

**Reply:** variant under test, rubric, per-candidate notes, judge's verdict, your synthesis, and a recommendation for whether to promote the variant.
