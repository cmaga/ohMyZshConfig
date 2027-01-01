# Lever inventory

Last updated: 2027-01-01 · Method updated: 2027-01-01

> **Effort is not auditable.** A dispatched agent's record carries its model and never its
> effort (measured: 0 of 61 agent records in one run). So every effort lever below is
> unverifiable after the fact — an effort lever that silently failed to bind would look
> exactly like one that worked. `description` prefixes set by the dispatcher are what
> make a dispatcher and its lever value identifiable at all.

> **`inherit` is the model's effort, not the session's.** Since Claude Code 2.1.317 a
> subagent on a different model from the session runs at that model's saved `modelSettings`
> level or its default. A Sonnet worker under an Opus session at xhigh runs at Sonnet's level, whose
> default is medium since Sonnet 5.6.

> Cost: cost per task relative to Opus 5.6 at high effort, from Artificial Analysis
> Intelligence Index v5.1.1 (read 2027-01-01). Cost per task counts the extra turns and
> tokens a model spends, which per-token price misses. Take every ratio from one index
> version, since the figures shift between versions. They are list-price costs on Artificial
> Analysis's tasks, not Claude Code with its cache, so read them as relative. Haiku 5.5's
> figures mix its two prices by each prompt's length, base up to 100K tokens and 5x beyond.
> DeepSeek figures are its own bill at peak prices and draw nothing on the Claude limit; its
> list prices per 1M are flash $0.30/$1.20 and pro $1.32/$3.96 at peak, halved off-peak.
> Ratios are not additive points.
> An alias moves to the newest version of its model as soon as Claude Code ships it, so the
> figures here are for these versions until the next refresh: opus=Opus 5.6 ($4/$20, cache
> read $0.20), fable=Fable 5.2 ($8/$40, cache read $0.20), sonnet=Sonnet 5.6 ($2/$10, cache
> read $0.10), haiku=Haiku 5.5 ($0.10/$0.50 up to a 100K-token prompt, $0.50/$2.50 beyond);
> deepseek-flash=DeepSeek-V4.1-Flash-1214, deepseek-v4-pro=DeepSeek-V4-Pro-0813.

> Perf: Terminal-Bench 4.1, agentic coding, independently run — Artificial Analysis at the
> effort named, Vals.ai (as of 2026-12-31, effort not stated) in parentheses; read 2027-01-01.
> Each score is 198 attempts (66 tasks, 3 repeats), so a gap under about 5 points can be noise.
> Never rank options on the composite Intelligence Index, which mixes in work that is not
> coding, or on vendor-run scores.

> **`sonnet` and `sonnet[1m]` are the same model and window.** Sonnet has the 1M window without
> the suffix, as a subagent of an Opus session and through the proxy too (probed 2027-01-01,
> 2.1.358). Pin no version in `ANTHROPIC_DEFAULT_SONNET_MODEL`: it stops the alias from moving.

> **Behind the claude-proxy (`oc`), two defaults change.** Claude Code turns MCP tool search
> off for a non-Anthropic base URL, which put 48k tokens of MCP tool schemas into every
> request, and runs background requests (titles, summaries, web-page digests) on the
> session model instead of Haiku. `oc` in `zsh/aliases.zsh` restores both with
> `ENABLE_TOOL_SEARCH=true` and `ANTHROPIC_DEFAULT_HAIKU_MODEL` (probed 2026-10-12, 2.1.296);
> re-point that Haiku ID when a new Haiku ships, since the `haiku` alias resolves to it.
> A DeepSeek worker runs from any `oc` session: Claude Code loads every tool
> upfront for a DeepSeek model even with tool search on, and DeepSeek accepts deferred tools
> and tool-reference blocks. It rejects the `tool_addition` blocks that announce a
> late-connecting MCP server's tools (422), which the proxy moves into `tools` (probed
> 2026-10-21, 2.1.306).

> **Four accounts.** `personal`, `work` (gsi) and `ms` each have their own limit, and `amazon` (Bedrock, no
> limit) has none; each has its own value on every row but 1, 2 and 3, whose native homes they share. The code and other family types bind through
> each account's own agent frontmatter, which deploy builds per config dir;
> every other type binds through dispatch opts. On Bedrock `haiku` is Haiku 4.5, and a region can
> keep an older Opus or Sonnet, so these figures hold there only for the versions it serves.

| # | Lever | Where | Options | Cost (x opus/high, per unit work) | Perf (TB 4.1) | Impact (0-100) |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Session model | `/model`, `--model`, `ANTHROPIC_MODEL` (live) | fable<br>opus<br>sonnet[1m]<br>haiku | at high:<br>fable 5.00x<br>opus 1.00x<br>sonnet 0.65x<br>haiku 0.38x | at high:<br>fable 60.1 (66.2)<br>opus 67.7 (67.2)<br>sonnet 57.1 (62.6)<br>haiku 22.7 (35.9) | 100 |
| 2 | Session effort | `/effort` or the `/model` picker (live, hand-set; saves per model under `modelSettings` in user settings; `max` is never saved; `oc` passes xhigh for a model with no saved level, since user settings' top-level `effortLevel` does not reach current models), `--effort`, `CLAUDE_CODE_EFFORT_LEVEL` | max<br>xhigh<br>high<br>medium<br>low | max 5.25x<br>xhigh 1.58x<br>high 1.00x<br>medium 0.74x<br>low 0.66x<br>(Opus 5.6) | max 73.7<br>xhigh 68.7<br>high 67.7<br>medium 66.2<br>low 64.6<br>(Opus 5.6) | 35 |
| 3 | Advisor model | `advisorModel` in `~/.claude/settings.json` (unset), `/advisor`, `--advisor` (live). Off entirely under `CLAUDE_CODE_DISABLE_ADVISOR_TOOL=1`. Deprecated: it turns off on 2027-01-05 (2027-01-20 for organizations billed through a cloud marketplace) unless `CLAUDE_CODE_ENABLE_DEPRECATED_ADVISOR=1` is set | off<br>fable<br>opus<br>sonnet | Per call, the advisor's rate on the full transcript, uncached; nothing between calls. Must rank at or above the model it advises, or it is not attached: an Opus 5.6 session takes only opus or fable. Subagents inherit it and pass the same check, so DeepSeek agents never get it. Anthropic API only, so it passes the proxy only on Claude routes | as row 1 | 35 (est.) |

Types: `lever-state.json` `types`, a model and an effort per account for each; the Subagents table in SKILL.md maps every role to one. A type's cost and score depend on its model and effort together:

| Model (Vals.ai) | max | xhigh | high | medium | low |
| --- | --- | --- | --- | --- | --- |
| fable (66.2) | 14.86x · 62.1 | 8.29x · 62.1 | 5.00x · 60.1 | 2.08x · 55.6 | 1.70x · 54.5 |
| opus (67.2) | 5.25x · 73.7 | 1.58x · 68.7 | 1.00x · 67.7 | 0.74x · 66.2 | 0.66x · 64.6 |
| sonnet[1m] (62.6) | 3.62x · 62.6 | 1.29x · 61.6 | 0.65x · 57.1 | 0.34x · 52.0 | 0.25x · 46.0 |
| haiku (35.9) | 1.03x · 34.3 | 0.60x · 28.8 | 0.38x · 22.7 | 0.21x · 15.2 | 0.08x · 12.6 |
| deepseek-flash[1m] (45.0) | 0.53x · 55.6 | — | 0.52x · 54.5 | — | 0.35x · 46.0 |
| deepseek-v4-pro[1m] (10.1) | — · 14.1 | — | — · 6.1 | — | — |

The same models inside Claude Code, its cache included: Artificial Analysis Coding Agent Index v2.1 (read 2027-01-01), cost per task relative to Opus 5.6 at high · score, the mean of FrontierCode-AA 2.0 (mergeable changes to real repos), Terminal-Bench 4.1 and SWE-Atlas-QnA · minutes per task. Rank the code and critical code types on this grid first. Flash ran in DeepSeek's own harness, not Claude Code.

| Model | max | xhigh | high | medium | low |
| --- | --- | --- | --- | --- | --- |
| fable | 21.42x · 55.7 · 129m | 7.49x · 58.5 · 53m | 3.64x · 58.2 · 31m | 1.40x · 53.0 · 15m | 1.21x · 48.0 · 13m |
| opus | 5.29x · 59.8 · 65m | 1.51x · 59.7 · 24m | 1.00x · 58.7 · 18m | 0.79x · 57.6 · 15m | 0.76x · 57.5 · 13m |
| sonnet[1m] | 1.90x · 57.3 · 42m | 0.81x · 57.2 · 24m | 0.48x · 53.6 · 18m | 0.32x · 50.2 · 15m | 0.25x · 48.5 · 13m |
| haiku | 1.09x · 29.6 · 77m | — | — | — | — |
| deepseek-flash[1m] | 0.21x · 49.0 · 19m | — | 0.18x · 46.5 · 17m | — | — |

Dominated on both grids: fable at every effort, by opus at high; sonnet at xhigh and max, by opus at medium (in Claude Code by 0.4 points, a tie, but in 15 minutes against 24). Haiku is dominated at high and above, by sonnet at low.

| Type | Roles | Binds through | Model options | Effort options | Impact (model / effort) |
| --- | --- | --- | --- | --- | --- |
| judgment | judgment, escalation | dispatch opts | fable<br>opus<br>sonnet[1m]<br>haiku | max<br>xhigh<br>high<br>medium<br>low | 60 / 30 (est.) |
| review | adversary, verify, taste | dispatch opts | fable<br>opus<br>sonnet[1m]<br>haiku | max<br>xhigh<br>high<br>medium<br>low | 60 / 35 |
| code | code | `worker-agent` frontmatter, built per account | fable<br>opus<br>sonnet[1m]<br>haiku<br>deepseek-v4-pro[1m] (proxy; dominated by flash)<br>deepseek-flash[1m] (proxy) | inherit (the model's own)<br>max<br>xhigh<br>high<br>medium<br>low | 30 / 10 |
| critical code | hardest, contract, code on an Extra effort path | dispatch opts | fable<br>opus<br>sonnet[1m]<br>haiku | max<br>xhigh<br>high<br>medium<br>low | 45 / 20 (est.) |
| research | explore | dispatch opts | fable<br>opus<br>sonnet[1m]<br>haiku | max<br>xhigh<br>high<br>medium<br>low | 8 / 3 (est.) |
| other family | other family | `deepseek-flash-agent` frontmatter, built per account | deepseek-v4-pro[1m] (proxy; dominated by flash)<br>deepseek-flash[1m] (proxy) | none | 15 (est.) |
| general | anything else | dispatch opts | fable<br>opus<br>sonnet[1m]<br>haiku | max<br>xhigh<br>high<br>medium<br>low | 40 / 15 (est.) |

DeepSeek: flash costs DeepSeek dollars and nothing on the Claude limit; pro's list price is over 3x flash's and it scores 14.1 against 55.6 at max (Vals.ai 10.1 against 45.0), so flash dominates it until pro is updated. Both fail in a session not launched through `oc`. Always set them with `[1m]`: a bare DeepSeek name gets a 200K window (probed 2026-09-27).

Impact rationale per lever: [lever-impact.md](lever-impact.md)

Excluded — do not re-add: fast mode, context ceiling, skill frontmatter overrides, alwaysThinkingEnabled (thinking already defaults on across current models), fallbackModel (availability, not cost), CLAUDE_CODE_SUBAGENT_MODEL_FORCE / maxEffortLevel / deniedModels (global overrides and caps on the never-set list in roster.md), CLAUDE_CODE_SUBAGENT_EFFORT (one effort for every subagent that names none, shared by every account; a type binds its effort through its own opts or frontmatter), CLAUDE_CODE_WORKFLOW_SUBAGENT_MODEL (one model for every workflow agent; the kitchen runs no workflows), CLAUDE_CODE_WEB_SEARCH_MODEL (who runs and summarizes a web search, too small a share to tune), the fixed models in skills outside the kitchen (memory-review's blind trial on sonnet).

Retired, do not re-add: the tester, scoping, and scoping fan-out models (rows 9, 11, 7f; intake traces causes with the how and why stations, and the bug review is the interrogate station), per-card worker models (every worker runs on the code type), the per-role levers (review, worker, escalation, and the research, code, review and parent fan-out levers; replaced by the types 2026-11-18), and the milestone build's rows 13a-13h (catering's deployments are ordinary orders).
