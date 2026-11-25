# Session pickup

Resuming or taking over a prior agent's in-flight work from an order, a transcript, or a pushed branch.

**You own the resume point. Read the prior trail, don't redo it.**

1. Locate the prior trail: an order's last session (`kitchen.zsh order transcript <KEY>` prints its transcript's path), a transcript in this workspace's folder `~/.claude/projects/<slug>/`, where the slug is the workspace path with each `/` and `.` changed to `-`, or a pushed branch. Do not glob across `~/.claude/projects/*/`. That crosses workspace boundaries and reads private chats from unrelated projects. Read the metadata overview and last messages first, then scan back for the decision points. Parse a long transcript in a subagent and keep the reduced timeline in the main thread (the [guard the context window](../../../dependencies/principles/guard-the-context-window.md) principle). Each subagent takes its role from [SKILL.md](../../../SKILL.md#subagents).
2. Reconstruct operational state. The branch and worktree, what already landed (`git log`, `git diff` against the base), the open tasks, the decisions made. The prior trail is authoritative input. Resist the bias to re-derive it.
3. Diff done vs pending. Compare what shipped against what was planned, name the resume point, do not re-run the prior repro or redo completed work. A "let me verify from scratch" pass means you're treating the trail as untrustworthy when it's authoritative.
4. Route the remaining work to the matching recipe and pick the verdict: continue the execution, ship a finished recommendation, ratify or override a prior conclusion, or postmortem a failed run. An order that has a recipe needs no routing: it resumes after the step its `step` names. The routed recipe owns the rest. Its check before done, not a pass at pickup, proves the inherited claims against the original goal on the real artifact (the [prove it works](../../../dependencies/principles/prove-it-works.md) principle). A passing prior self-report is not the proof. The pickup recipe ends here.

**Reply:** where the prior agent stopped, what you inherited vs redid (ideally nothing redone), the resume point, and the outcome.
