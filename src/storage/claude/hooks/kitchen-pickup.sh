#!/usr/bin/env bash
# SessionStart hook, on compact and resume: a summary drops the kitchen skill from the
# context, and a resume leaves the order's claim on a process that is gone. Kitchen prints
# what the session must reload and claim, which Claude Code adds to the context. A subagent's
# hook carries its parent's session id, so it would be told to claim the parent's orders.

kitchen="$HOME/.claude/skills/kitchen/dependencies/scripts/kitchen.zsh"
[[ -f $kitchen ]] && command -v zsh > /dev/null && command -v jq > /dev/null || exit 0

sid=$(jq -r 'select((.agent_id // "") == "") | .session_id // empty' 2> /dev/null)
sid=${sid%$'\r'}
[[ -n $sid ]] && zsh "$kitchen" pickup "$sid" 2> /dev/null
exit 0
