#!/bin/zsh
# Claude Code Deployment Script
# Deploys Claude Code configuration files from git repository to system
# And installs the Claude CLI. --config-only deploys only the configuration, for
# a machine whose Claude CLI comes from its own installer: no CLI install, no
# company accounts, no claude-proxy.

set -e

# Source common utilities
SCRIPT_DIR="${0:A:h}"
source "${SCRIPT_DIR}/lib/common.zsh"

# Get project root and storage paths
PROJECT_ROOT="${SCRIPT_DIR:h:h}"
STORAGE_DIR="${PROJECT_ROOT}/src/storage"

# A deploy from a checkout behind origin/main replaces ~/.claude with skills older than
# ones already pushed from another machine, and every later session runs the old text.
if git -C "$PROJECT_ROOT" fetch --quiet origin main 2>/dev/null; then
    behind=$(git -C "$PROJECT_ROOT" rev-list --count HEAD..origin/main)
    if (( behind > 0 )); then
        print_status "error" "This checkout is $behind commits behind origin/main: run git pull --rebase, then deploy again"
        exit 1
    fi
else
    print_status "warning" "Could not fetch origin/main, so this deploy may be behind it"
fi

# Claude Code Configuration Source
CLAUDE_CONFIG_SOURCE="${STORAGE_DIR}/claude"

CONFIG_ONLY=false
[[ "$1" == "--config-only" ]] && CONFIG_ONLY=true

# Install Claude CLI
print_status "info" "Checking for Claude CLI..."

if $CONFIG_ONLY; then
    print_status "info" "Config only, so the Claude CLI is left to this machine's own installer"
elif command_exists claude; then
    claude_version=$(claude --version 2>/dev/null || echo "unknown")
    print_status "success" "Claude CLI already installed ($claude_version)"
elif [[ "$(detect_os)" == "windows" ]]; then
    print_status "info" "Claude CLI installation not supported on Windows — skipping"
else
    print_status "warning" "Claude CLI not found"
    print_status "download" "Installing Claude CLI..."

    # Native installer writes to ~/.local/bin. npm -g depends on whichever npm the
    # calling shell resolves (root-owned system npm, or none before nvm loads).
    if curl -fsSL https://claude.ai/install.sh | bash; then
        print_status "success" "Claude CLI installed successfully"
        [[ ":$PATH:" == *":$HOME/.local/bin:"* ]] || export PATH="$HOME/.local/bin:$PATH"

        # Verify installation
        if command_exists claude; then
            claude_version=$(claude --version 2>/dev/null || echo "unknown")
            print_status "success" "Claude CLI verified ($claude_version)"
        else
            print_status "warning" "Claude CLI installed but not found in PATH - you may need to restart your terminal"
        fi
    else
        print_status "warning" "Failed to install Claude CLI - continuing with config deployment"
    fi
fi

echo

# CLAUDE.md merge markers. Content BETWEEN the markers in ~/.claude/CLAUDE.md
# is owned by this repo and replaced on each deploy. Content OUTSIDE the
# markers is user-owned (or written by other tools like `graphify install`)
# and preserved across deploys; a warning fires whenever drift is preserved so
# the user knows the on-system file has content not captured in storage.
CLAUDE_MD_BEGIN='<!-- deploy-begin: global-claude-md -->'
CLAUDE_MD_END='<!-- deploy-end: global-claude-md -->'

merge_claude_md() {
    local src="$1"
    local dst="$2"

    # Case 1: fresh install — wrap source in markers and write.
    if [ ! -f "$dst" ]; then
        {
            echo "$CLAUDE_MD_BEGIN"
            cat "$src"
            echo "$CLAUDE_MD_END"
        } > "$dst" || return 1
        return 0
    fi

    # Always back up before touching.
    cp "$dst" "${dst}.bak" || return 1

    local tmp
    tmp=$(mktemp) || return 1

    # Case 2: no markers in dst — first migration. Wrap source at top, keep
    # existing dst content as drift below.
    if ! grep -qF "$CLAUDE_MD_BEGIN" "$dst"; then
        {
            echo "$CLAUDE_MD_BEGIN"
            cat "$src"
            echo "$CLAUDE_MD_END"
            echo ""
            cat "$dst"
        } > "$tmp" || { rm -f "$tmp"; return 1; }
        mv "$tmp" "$dst"
        warn "CLAUDE.md had on-system content not managed by this repo. Preserved below the deploy-managed block in $dst. Backup: ${dst}.bak. Review and consider moving durable pieces into $src."
        return 0
    fi

    # Case 3: markers present — splice source between them, preserve the rest.
    awk -v begin="$CLAUDE_MD_BEGIN" -v end="$CLAUDE_MD_END" -v srcf="$src" '
        $0 == begin {
            print
            while ((getline line < srcf) > 0) print line
            close(srcf)
            in_block = 1
            next
        }
        $0 == end {
            print
            in_block = 0
            next
        }
        !in_block { print }
    ' "$dst" > "$tmp" || { rm -f "$tmp"; return 1; }
    mv "$tmp" "$dst"

    # Detect drift: any non-blank line in the merged file that sits outside
    # the managed block.
    local drift
    drift=$(awk -v begin="$CLAUDE_MD_BEGIN" -v end="$CLAUDE_MD_END" '
        $0 == begin { in_block = 1; next }
        $0 == end { in_block = 0; next }
        !in_block && NF > 0 { found = 1 }
        END { exit (found ? 0 : 1) }
    ' "$dst" && echo "yes" || echo "")

    if [ -n "$drift" ]; then
        warn "CLAUDE.md has content outside the deploy-managed block in $dst. Preserved. Backup of pre-merge state: ${dst}.bak. Review and consider moving durable pieces into $src."
    fi

    return 0
}

# Deploy Claude Code configurations
if [ -d "$CLAUDE_CONFIG_SOURCE" ]; then
    print_status "info" "Deploying Claude Code configurations..."

    # Ensure ~/.claude base directories exist
    mkdir -p "$CLAUDE_DIR" || error "Failed to create Claude directory"
    mkdir -p "$CLAUDE_DIR/rules" || error "Failed to create Claude rules directory"
    mkdir -p "$CLAUDE_SKILLS_DEST" || error "Failed to create Claude Skills directory"
    mkdir -p "$CLAUDE_AGENTS_DEST" || error "Failed to create Claude Agents directory"

    # Deploy CLAUDE.md (global rules) — marker-based merge, not overwrite.
    # Source content is wrapped between deploy-managed markers; anything in
    # the live file outside those markers is preserved and surfaces a warning.
    if [ -f "$CLAUDE_CONFIG_SOURCE/CLAUDE.md" ]; then
        print_status "info" "Deploying global CLAUDE.md..."
        merge_claude_md "$CLAUDE_CONFIG_SOURCE/CLAUDE.md" "$CLAUDE_DIR/CLAUDE.md" \
            || error "Failed to merge CLAUDE.md"
        print_status "success" "CLAUDE.md merged into $CLAUDE_DIR/CLAUDE.md"
    fi

    # Deploy rules (modular rule files)
    if [ -d "$CLAUDE_CONFIG_SOURCE/rules" ]; then
        rule_count=$(find "$CLAUDE_CONFIG_SOURCE/rules" -name "*.md" 2>/dev/null | wc -l)
        if [ "$rule_count" -gt 0 ]; then
            print_status "info" "Deploying Claude rules..."
            cp "$CLAUDE_CONFIG_SOURCE/rules"/*.md "$CLAUDE_DIR/rules/" 2>/dev/null || true
            print_status "success" "Claude rules deployed to $CLAUDE_DIR/rules/ ($rule_count files)"
        fi
    fi

    # Deploy skills (excluding repos and artifacts directories)
    if [ -d "$CLAUDE_CONFIG_SOURCE/skills" ]; then
        print_status "info" "Deploying Claude skills..."
        for skill_dir in "$CLAUDE_CONFIG_SOURCE/skills"/*/; do
            skill_name=$(basename "$skill_dir")
            skill_dest="$CLAUDE_SKILLS_DEST/$skill_name"
            mkdir -p "$skill_dest"

            # Mirror skill files, excluding repos and artifacts directories.
            # --delete removes files dropped from source, inside this repo-managed
            # skill only, so skills that exist only on this machine are never
            # touched; excluded paths are protected, so cloned repos survive.
            if ! command_exists rsync || ! rsync -a --delete --exclude="dependencies/repos/" --exclude="artifacts/" --exclude="evals/" --exclude="__pycache__/" --exclude=".ruff_cache/" "$skill_dir" "$skill_dest/" 2>&1; then
                # The same mirror without rsync, which stock Git Bash lacks
                find "$skill_dir" -not -path "*/dependencies/repos/*" -not -path "*/artifacts/*" -not -path "*/evals/*" -not -path "*/__pycache__/*" -not -path "*/.ruff_cache/*" -type f | while read -r src_file; do
                    rel_path="${src_file#$skill_dir}"
                    dest_file="$skill_dest/$rel_path"
                    mkdir -p "$(dirname "$dest_file")"
                    cp "$src_file" "$dest_file"
                done
                find "$skill_dest" -not -path "*/dependencies/repos/*" -not -path "*/artifacts/*" -not -path "*/evals/*" -not -path "*/__pycache__/*" -not -path "*/.ruff_cache/*" -type f | while read -r dest_file; do
                    [ -e "$skill_dir${dest_file#$skill_dest/}" ] || rm -f "$dest_file"
                done
            fi

            # Run any update-repo script to clone/update skill repositories
            repo_script="$skill_dest/dependencies/scripts/update-repo.zsh"
            if [ -f "$repo_script" ]; then
                print_status "info" "Fetching repositories for skill: $skill_name"
                chmod +x "$repo_script"
                "$repo_script" || print_status "warning" "Failed to fetch repositories for skill: $skill_name"
            fi

            print_status "success" "Skill '$skill_name' deployed to $skill_dest"
        done
    fi

    # Deploy agents (if any exist beyond .gitkeep)
    if [ -d "$CLAUDE_CONFIG_SOURCE/agents" ]; then
        agent_count=$(find "$CLAUDE_CONFIG_SOURCE/agents" -name "*.md" 2>/dev/null | wc -l)
        if [ "$agent_count" -gt 0 ]; then
            print_status "info" "Deploying Claude agents..."
            cp "$CLAUDE_CONFIG_SOURCE/agents"/*.md "$CLAUDE_AGENTS_DEST"/ 2>/dev/null || true
            print_status "success" "Claude agents deployed to $CLAUDE_AGENTS_DEST ($agent_count files)"
        fi
    fi

    # Deploy executable hook scripts to ~/.claude/hooks/
    HOOKS_SCRIPTS_SOURCE="$CLAUDE_CONFIG_SOURCE/hooks"
    HOOKS_SCRIPTS_DEST="$CLAUDE_DIR/hooks"
    if [ -d "$HOOKS_SCRIPTS_SOURCE" ]; then
        script_count=$(find "$HOOKS_SCRIPTS_SOURCE" -name "*.sh" -type f 2>/dev/null | wc -l | tr -d ' ')
        if [ "$script_count" -gt 0 ]; then
            print_status "info" "Deploying Claude hook scripts..."
            mkdir -p "$HOOKS_SCRIPTS_DEST" || error "Failed to create Claude hooks directory"
            for src in "$HOOKS_SCRIPTS_SOURCE"/*.sh; do
                [ -f "$src" ] || continue
                dest="$HOOKS_SCRIPTS_DEST/$(basename "$src")"
                cp "$src" "$dest" || error "Failed to copy $(basename "$src")"
                chmod +x "$dest" || error "Failed to chmod +x $(basename "$src")"
            done
            print_status "success" "Hook scripts deployed to $HOOKS_SCRIPTS_DEST ($script_count files)"
        fi
    fi

    # Deploy the status line script; the settings merge below points statusLine at it.
    STATUSLINE_DEST="$CLAUDE_DIR/statusline-command.sh"
    cp "$CLAUDE_CONFIG_SOURCE/statusline-command.sh" "$STATUSLINE_DEST" \
        || error "Failed to copy statusline-command.sh"
    print_status "success" "Status line script deployed to $STATUSLINE_DEST"

    # Deploy hooks (merge into ~/.claude/settings.json)
    HOOKS_SOURCE="$CLAUDE_CONFIG_SOURCE/hooks.json"
    SETTINGS_DEST="$CLAUDE_DIR/settings.json"

    if [ -f "$HOOKS_SOURCE" ]; then
        if ! command_exists jq; then
            print_status "warning" "jq not found — skipping hooks.json merge (install with: brew install jq)"
        else
        hooks_count=$(jq '.hooks | length' "$HOOKS_SOURCE" 2>/dev/null)
        if [ "$hooks_count" -gt 0 ] 2>/dev/null; then
            print_status "info" "Deploying Claude hooks..."

            if [ ! -f "$SETTINGS_DEST" ]; then
                echo '{}' > "$SETTINGS_DEST"
            fi

            # TEMPORARY, added 2026-12-08: the knowledge vault and the
            # research-before-recommending rule were retired. The merge below keeps
            # entries the source dropped, so this strips the vault's three hooks
            # where an earlier deploy merged them, then removes the retired files,
            # which deploys otherwise leave in place. By February 2027 every machine
            # should have deployed past it; delete it then.
            retired_hooks='guard-vault-write\.sh|capture-documentation/scripts/vault-'
            if jq -e --arg re "$retired_hooks" '[.hooks // {} | .[][] | .hooks[]?.command // "" | test($re)] | any' "$SETTINGS_DEST" >/dev/null 2>&1; then
                jq --arg re "$retired_hooks" '.hooks |= (map_values(map(.hooks |= map(select((.command // "") | test($re) | not)))
                        | map(select(.hooks | length > 0)))
                    | with_entries(select(.value | length > 0)))' \
                    "$SETTINGS_DEST" > "${SETTINGS_DEST}.tmp" \
                    && mv "${SETTINGS_DEST}.tmp" "$SETTINGS_DEST" \
                    || error "Failed to strip the retired vault hooks from settings.json"
                print_status "success" "Removed the retired knowledge vault hooks from $SETTINGS_DEST"
            fi
            for retired in "$CLAUDE_SKILLS_DEST/capture-documentation" "$CLAUDE_AGENTS_DEST/vault-scribe-agent.md" \
                "$CLAUDE_AGENTS_DEST/adr-auditor-agent.md" "$CLAUDE_DIR/hooks/guard-vault-write.sh" \
                "$CLAUDE_DIR/rules/knowledge-vault-use.md" "$CLAUDE_DIR/rules/research-before-recommending.md"; do
                [ -e "$retired" ] || continue
                rm -rf "${retired:?}" && print_status "success" "Removed the retired $retired"
            done

            # Substitute $HOME in hook command paths at deploy time so the
            # deployed settings.json has absolute paths and does not depend
            # on Claude Code shell-expanding variables at hook invocation.
            hooks_resolved=$(mktemp)
            sed "s|\\\$HOME|$HOME|g" "$HOOKS_SOURCE" > "$hooks_resolved"

            # Concat-plus-dedupe merge: per-event arrays are concatenated and
            # deduplicated by exact JSON stringification. Repo entries always
            # present; manual additions survive re-deploy.
            jq -s '
              .[0] as $existing
              | .[1].hooks as $incoming
              | $existing
              | .hooks = (
                  reduce ($incoming | keys_unsorted[]) as $event (($existing.hooks // {});
                    .[$event] = ((.[$event] // []) + $incoming[$event] | unique_by(. | tostring))
                  )
                )
            ' "$SETTINGS_DEST" "$hooks_resolved" > "${SETTINGS_DEST}.tmp" \
                && mv "${SETTINGS_DEST}.tmp" "$SETTINGS_DEST" \
                || { rm -f "$hooks_resolved"; error "Failed to merge hooks into settings.json"; }
            rm -f "$hooks_resolved"

            print_status "success" "Hooks deployed to $SETTINGS_DEST"
        else
            print_status "info" "hooks.json has no hooks — skipping hooks deployment"
        fi
        fi
    fi

    # Merge BashTool timeout env vars into ~/.claude/settings.json, and strip the
    # retired cost-tracker telemetry vars (removed 2026-07-21: the tracker's agent
    # attribution could not measure per-lever slices and the pipeline was not worth
    # its maintenance; lever costs now come from Artificial Analysis cost per task plus
    # published research).
    # The task-list tools (TaskCreate, TaskUpdate, TaskList, TaskGet) are denied: their list
    # clutters the screen, and the order's `step` field is the resumption state. The
    # CLAUDE_CODE_ENABLE_TODO_TOOLS env var that once restored them is deleted, and so is
    # DISABLE_GROWTHBOOK, which forced every feature flag to its compiled default.
    # ANTHROPIC_DEFAULT_SONNET_MODEL is deleted: earlier deploys pinned the `sonnet` alias to
    # one version for its 1M window, which it now has unpinned, and the pin held it back.
    # The mcp__claude_ai_Notion and Google_Drive denies drop unused connectors' tools from
    # every session and subagent: ~57K of a 109K-token prefix (measured 2026-09-27).
    # Idempotent: same keys overwritten with same values on re-deploy.
    if command_exists jq; then
        if [ ! -f "$SETTINGS_DEST" ]; then
            echo '{}' > "$SETTINGS_DEST"
        fi
        print_status "info" "Setting BashTool timeout env vars and tool denies..."
        jq --arg statusline "bash $STATUSLINE_DEST" '.env = ((.env // {}) + {
                "BASH_DEFAULT_TIMEOUT_MS":"600000",
                "BASH_MAX_TIMEOUT_MS":"3600000"
            }) | del(.env.DISABLE_GROWTHBOOK, .env.CLAUDE_CODE_ENABLE_TODO_TOOLS,
                     .env.ANTHROPIC_DEFAULT_SONNET_MODEL,
                     .env.CLAUDE_CODE_ENABLE_TELEMETRY, .env.OTEL_METRICS_EXPORTER,
                     .env.OTEL_EXPORTER_OTLP_PROTOCOL, .env.OTEL_EXPORTER_OTLP_ENDPOINT,
                     .env.OTEL_METRIC_EXPORT_INTERVAL)
            | .permissions.deny = ((.permissions.deny // [])
                | reduce ("mcp__claude_ai_Notion", "mcp__claude_ai_Google_Drive", "TaskCreate", "TaskUpdate", "TaskList", "TaskGet") as $d (.; if any(. == $d) then . else . + [$d] end))
            | .statusLine = {"type":"command","command":$statusline}' \
            "$SETTINGS_DEST" > "${SETTINGS_DEST}.tmp" \
            && mv "${SETTINGS_DEST}.tmp" "$SETTINGS_DEST" \
            || error "Failed to merge env vars into settings.json"
        print_status "success" "BashTool timeouts set (default=10m, max=60m), Notion, Google Drive and task-list tools denied, status line set"
    else
        print_status "warning" "jq not found — skipping env merge"
    fi

    # TEMPORARY, added 2026-11-03: jCodemunch was dropped after a benchmark on a
    # real repo found it cost 35-69% more than the built-in tools at the same
    # accuracy. Earlier deploys registered it at user scope; this removes that
    # registration where it is still present. Once every machine has deployed
    # since then (around 2026-12-03), delete this function and its two calls.
    # The index store (~/.code-index) is left in place; deploys never delete files.
    remove_jcodemunch_mcp() {
        local claude_json="$1" label="$2"
        command_exists claude || return 0
        [ -f "$claude_json" ] || return 0
        if command_exists jq; then
            jq -e '.mcpServers // {} | has("jcodemunch")' "$claude_json" >/dev/null 2>&1 || return 0
        else
            grep -q '"jcodemunch"' "$claude_json" || return 0
        fi
        if env -u CLAUDE_CONFIG_DIR ${3:+CLAUDE_CONFIG_DIR=$3} claude mcp remove jcodemunch -s user >/dev/null 2>&1; then
            print_status "success" "Removed the retired jcodemunch MCP server from $label"
        else
            print_status "warning" "Could not remove the jcodemunch MCP server from $label; run: claude mcp remove jcodemunch -s user"
        fi
    }
    remove_jcodemunch_mcp "$HOME/.claude.json" "$HOME/.claude.json"

    # frontend-design is Anthropic's plugin, which its marketplace keeps up to date.
    # The company accounts share ~/.claude/plugins and settings.json, so one install serves all.
    install_frontend_design() {
        local plugin="frontend-design@claude-plugins-official"
        local installed="$CLAUDE_DIR/plugins/installed_plugins.json"
        if ! grep -qF "\"$plugin\"" "$installed" 2>/dev/null; then
            command_exists claude || { print_status "warning" "Claude CLI not found, so $plugin is not installed"; return 0; }
            env -u CLAUDE_CONFIG_DIR claude plugin marketplace add anthropics/claude-plugins-official >/dev/null 2>&1 || true
            if ! env -u CLAUDE_CONFIG_DIR claude plugin install "$plugin" >/dev/null 2>&1 < /dev/null; then
                print_status "warning" "Could not install $plugin; run: claude plugin install $plugin"
                return 0
            fi
            print_status "success" "Installed plugin $plugin"
        fi
        # TEMPORARY, added 2027-01-01: removes the copy of the skill earlier deploys made, now
        # that the plugin replaces it. Delete these lines once every machine has deployed past
        # it (around 2027-02-01).
        if [ -d "$CLAUDE_SKILLS_DEST/frontend-design" ]; then
            rm -rf "${CLAUDE_SKILLS_DEST:?}/frontend-design"
            print_status "success" "Removed the old frontend-design skill, which the plugin replaces"
        fi
    }
    install_frontend_design

    # TEMPORARY, added 2026-11-15: the kitchen's three-mode redesign changed its
    # order book. This brings a book written before it in line: each project gets
    # its own last-look marker, phase "session" becomes "cook", and an unfinished
    # order a user session worked becomes guided. Since 2026-11-25, when manual
    # mode was retired, a manual order becomes co-write. Since 2026-12-07, when a
    # project of several repos was renamed from workspace to multi-repo project,
    # a line's "workspace" field becomes "multi_repo". It changes only what is
    # still in the old form, so a second run does nothing. By January 2027 every
    # machine should have deployed past it; delete this function and its call then.
    migrate_kitchen_order_books() {
        local book="$HOME/.claude-artifacts/workflows/kitchen" dir f n=0
        local legacy='.phase == "session" or .mode == "manual" or (.mode == null and (.status == "cooking" or .status == "pr-open"))'
        [ -d "$book" ] && command_exists jq || return 0
        for dir in "$book"/*(N/); do
            [ -f "$dir/line.json" ] || continue
            if [ -f "$book/.last-look" ] && [ ! -f "$dir/.last-look" ]; then
                cp "$book/.last-look" "$dir/.last-look" && n=$((n + 1))
            fi
            if jq -e 'has("workspace")' "$dir/line.json" >/dev/null 2>&1; then
                jq '.multi_repo //= .workspace | del(.workspace)' "$dir/line.json" \
                    > "$dir/line.json.tmp" && mv "$dir/line.json.tmp" "$dir/line.json" && n=$((n + 1))
            fi
            local -a orders=( "$dir"/orders/*.json(N) )
            (( $#orders )) || continue
            for f in ${(f)"$(jq -r "select($legacy) | input_filename" $orders)"}; do
                jq '(if .phase == "session" then .phase = "cook" else . end)
                    | (if .mode == null and (.status == "cooking" or .status == "pr-open") then .mode = "guided" else . end)
                    | (if .mode == "manual" then .mode = "co-write" else . end)' \
                    "$f" > "$f.tmp" && mv "$f.tmp" "$f" && n=$((n + 1))
            done
        done
        (( n )) && print_status "success" "Kitchen order books: $n entries brought to the current format"
        return 0
    }
    migrate_kitchen_order_books

    # Each company in COMPANIES signs in with its own Claude account: `oc` under
    # ~/dev/<company>/ sets CLAUDE_CONFIG_DIR=~/.claude-<company>. Only the login
    # and .claude.json are per account; the rest links back to ~/.claude, so one
    # deploy, one settings file, and one memory and session store serve every
    # account. A link Claude Code replaced with a real file is reported, not
    # clobbered. nativestrict makes Git Bash fail rather than copy silently.
    mkdir -p "$CLAUDE_DIR/projects" "$CLAUDE_DIR/plugins"
    $CONFIG_ONLY && COMPANIES=()
    for company in "${COMPANIES[@]}"; do
        account_dir="$HOME/.claude-$company"
        mkdir -p "$account_dir" || error "Failed to create $account_dir"
        for entry in CLAUDE.md rules skills hooks settings.json plugins projects; do
            [ -e "$CLAUDE_DIR/$entry" ] || continue
            link="$account_dir/$entry"
            if [ -e "$link" ] && [ ! -L "$link" ]; then
                print_status "warning" "$link is no longer a link to $CLAUDE_DIR/$entry, left as is"
                continue
            fi
            MSYS=winsymlinks:nativestrict ln -sfn "$CLAUDE_DIR/$entry" "$link" \
                || print_status "warning" "Failed to link $link"
        done
        # Agent frontmatter carries lever values, which the kitchen's roster sets per account.
        if ! { command_exists python3 && python3 "$CLAUDE_SKILLS_DEST/kitchen/commands/roster/scripts/account-agents.py" "$account_dir" "$CLAUDE_AGENTS_DEST"; }; then
            print_status "warning" "Could not build $account_dir/agents for its account; it runs the agents in $CLAUDE_AGENTS_DEST"
            [ -e "$account_dir/agents" ] || MSYS=winsymlinks:nativestrict ln -sfn "$CLAUDE_AGENTS_DEST" "$account_dir/agents"
        fi
        remove_jcodemunch_mcp "$account_dir/.claude.json" "account '$company'" "$account_dir"
        print_status "success" "Claude account '$company': $account_dir (config linked from $CLAUDE_DIR)"
    done

    # claude-proxy backs the DeepSeek model names. deploy-automations registers
    # the launchd agent, systemd user service, or Windows logon task
    # (src/storage/automations/claude-proxy/); the proxy needs only node, which
    # bootstrap already installs. The DeepSeek key is a secret and stays manual.
    if ! $CONFIG_ONLY && [[ "$(detect_os)" == (macos|linux|windows) ]]; then
        ZSHRC_LOCAL="$HOME/.zshrc.local"
        if ! grep -q '^export DEEPSEEK_API_KEY=' "$ZSHRC_LOCAL" 2>/dev/null; then
            print_status "warning" "DEEPSEEK_API_KEY not set — add 'export DEEPSEEK_API_KEY=<key>' to $ZSHRC_LOCAL"
        fi
    fi

    print_status "success" "Claude Code configurations deployed successfully!"
else
    error "Claude Code configuration directory not found at $CLAUDE_CONFIG_SOURCE"
fi

# Show what was deployed. "name: path", never "name -> path": pasted into a
# shell, the '>' truncates the path.
print_status "info" "Deployed Claude Code files:"
echo "  - CLAUDE.md: $CLAUDE_DIR/CLAUDE.md"
echo "  - Rules: $CLAUDE_DIR/rules/"
echo "  - Skills: $CLAUDE_SKILLS_DEST"
echo "  - Agents: $CLAUDE_AGENTS_DEST"
echo "  - Hook scripts: $CLAUDE_DIR/hooks/"
echo "  - Status line: $CLAUDE_DIR/statusline-command.sh (statusLine in $SETTINGS_DEST)"
echo "  - Hooks: $SETTINGS_DEST (merged)"
echo "  - BashTool timeouts, tool denies: $SETTINGS_DEST (env)"
(( ${#COMPANIES} )) && echo "  - Company accounts: ~/.claude-{${(j:,:)COMPANIES}} (config linked from $CLAUDE_DIR)"

print_status "success" "Claude Code deployment complete!"
