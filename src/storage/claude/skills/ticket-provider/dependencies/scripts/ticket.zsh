#!/usr/bin/env zsh
# One interface to a project's ticket tracker. Sessions and scripts reach the
# tracker only through this, so a project changes trackers by changing its
# config, never its callers.
#
# Config: the nearest .claude/ticket-provider/config.json at or above the main
# checkout, found from any worktree through git's common dir (outside git, at or
# above the current directory), short of $HOME, so a directory of several repos
# holds one config for them all. The provider's own files sit beside it:
# jira-cli.yml for jira, .beads/ for taskei (bdei runs from that directory).
#
# Usage: a BODY is literal text, or @/path/to/file to read it from a file.
#   ticket provider                     print the provider name
#   ticket whoami                       the user's display name, as `holder` prints an assignee (config `me`)
#   ticket get KEY                      the whole ticket: fields, description, every comment; on taskei also custom fields, attachments, parents, subtasks
#   ticket holder KEY                   me, none, or the assignee's name
#   ticket ready [N]                    keys of the ready queue in the tracker's order, one per line (default 20)
#   ticket search TEXT [N]              open tickets matching TEXT: key<TAB>status<TAB>title (default 20)
#   ticket claim KEY                    assign to the user
#   ticket columns                      the board's columns (config `columns`), in board order, one per line
#   ticket column KEY                   the column the ticket is in: a name `columns` prints, else the tracker's own value
#   ticket move KEY COLUMN              move to that column and read the ticket back; exit 1 unless it landed there; posts nothing
#   ticket comment KEY BODY             add a comment
#   ticket edit KEY BODY                replace the ticket's description
#   ticket create TITLE BODY [--parent KEY] [--type TYPE]   file a ticket; prints its key
#                                       on jira, create, edit and comment read the text back, split any blocks jira-cli
#                                       joined, and exit 1 when what is stored still differs from BODY
#   ticket template                     the project's ticket template, the shape every filed ticket's body takes; exit 1 when it has none
#   ticket link KEY OTHER               relate two tickets
#   ticket attach KEY FILE              attach a file; exit 3 where the provider has no attachments
#   ticket url KEY                      the ticket's web URL
#   ticket raw ARGS...                  run the provider's CLI with this project's config

set -uo pipefail

die() { print -u2 -- "ticket: $*"; exit 1; }

rel=.claude/ticket-provider/config.json
top=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) && top=${top%/.git}
root=${top:-$PWD:A} home=${HOME:A}
while [[ ! -f $root/$rel && $root != (/|$home) ]]; do root=${root:h}; done
# $HOME/.claude is the user's own Claude config, never a project's
[[ -f $root/$rel && $root != $home ]] || root=$top
[[ -n $root ]] || die "not in a git repository"
cfg=$root/$rel
dir=${cfg:h}
here=${0:A:h}
[[ -f $cfg ]] || die "no $cfg; run the ticket-provider skill's setup for this project"
conf() { jq -r "$1 // empty" $cfg; }
provider=$(conf .provider)

# Helpers set REPLY instead of printing, so a die inside them ends the script, not a subshell.
body() { # BODY: REPLY is an absolute path to a file holding it
  if [[ $1 == @* ]]; then
    local p=${1#@}
    [[ -f $p ]] || die "no file $p"
    REPLY=$p
  else
    REPLY=$(mktemp); print -r -- $1 > $REPLY
  fi
}

columns() { # every column's name, in board order
  jq -e '.columns | length > 0' $cfg >/dev/null 2>&1 || die "no columns in $cfg; run the Columns step of the ticket-provider setup"
  jq -r '.columns[].name' $cfg
}

column_of() { # NAME: REPLY is that column's config entry, as JSON
  columns >/dev/null
  REPLY=$(jq -c --arg n "$1" 'first(.columns[] | select(.name == $n)) // empty' $cfg)
  [[ -n $REPLY ]] || die "no column '$1' in $cfg; its columns: $(jq -r '[.columns[].name] | join(", ")' $cfg)"
}

landed() { # KEY COLUMN NOW: exit 1 unless the ticket read back in COLUMN
  [[ $3 == $2 ]] || die "$1 reads back in '$3' after the move, not '$2'"
}

holder() { # ASSIGNEE: print none, me, or the assignee
  if [[ -z $1 ]]; then print none
  elif [[ $1 == $(conf .me) ]]; then print me
  else print -- $1; fi
}

# bdei prints a plain array, or {"items": [...]} when it pages
ROWS='(if type == "array" then . else .items end)'

jira_stored() { # PATH FIELD WRAP BODY-FILE: read the text stored at the REST path's FIELD, split what jira-cli joined, and die when it still differs from the body
  local url="${$(conf .jira.server)%/}/rest/api/2/$1" now fixed why
  now=$(curl -sf -n --max-time 30 $url | jq -r "$2 // empty") || die "could not read the text back from $url"
  fixed=$(print -r -- $now | python3 -I $here/jira_text.py split $4) || die "could not check the text at $url"
  if [[ $fixed != $now ]]; then
    jq -n --arg t "$fixed" "$3" | curl -sf -n --max-time 30 -o /dev/null -X PUT -H 'Content-Type: application/json' --data @- $url || die "the text at $url has joined lines, and repairing it failed"
    now=$(curl -sf -n --max-time 30 $url | jq -r "$2 // empty") || die "could not read the text back from $url"
  fi
  why=$(print -r -- $now | python3 -I $here/jira_text.py check $4 2>&1) || die "the text stored at $url differs from what was sent: $why"
}

spaced() { # BODY-FILE: REPLY is a copy of it with a blank line above each list, without which jira-cli stores the list as text
  REPLY=$(mktemp); python3 -I $here/jira_text.py spaced $1 > $REPLY || die "could not read $1"
}

# ---- jira: jira-cli through the ~/.local/bin/jira shim, which finds jira-cli.yml by walking up
jira_() {
  local key=$(conf .jira.projectKey) a f
  local -a labels=(${(f)"$(jq -r '.jira.labels[]? | "-l" + .' $cfg)"})
  cd $root
  case $1 in
    whoami) conf .me ;;
    get) jira issue view $2 --plain --comments 1000 ;;
    holder)
      a=$(jira issue view $2 --raw) || die "cannot read $2"
      holder "$(jq -r '.fields.assignee.displayName // empty' <<< $a)" ;;
    ready) jira issue list -q "$(conf .ready)" --order-by rank --reverse --plain --no-headers --columns key --paginate ${2:-20} | tr -d '[:blank:]' ;;
    search) jira issue list -p $key -q "text ~ \"${2//\"/\\\"}\" AND statusCategory != Done" --plain --no-headers --columns key,status,summary --paginate ${3:-20} ;;
    claim) jira issue assign $2 $(jira me) ;;
    column)
      a=$(jira issue view $2 --raw) || die "cannot read $2"
      jq -r '.fields.status.name' <<< $a ;;
    move)
      column_of $3
      jira issue move $2 "$(jq -r '.transition // .name' <<< $REPLY)" >/dev/null || exit 1
      landed $2 $3 "$(jira_ column $2)" ;;
    comment)
      body $3; spaced $REPLY; f=$REPLY
      jira issue comment add $2 --no-input < $f || exit 1
      a=$(curl -sf -n --max-time 30 "${$(conf .jira.server)%/}/rest/api/2/issue/$2/comment?orderBy=-created&maxResults=1" | jq -r '.comments[0].id // empty')
      [[ -n $a ]] || die "could not read the comment back from $2"
      jira_stored issue/$2/comment/$a .body '{body: $t}' $f ;;
    edit)
      body $3; spaced $REPLY; f=$REPLY
      jira issue edit $2 -b "$(<$f)" --no-input || exit 1
      jira_stored issue/$2 .fields.description '{fields: {description: $t}}' $f ;;
    create)
      local title=$2 type=Task; body $3; spaced $REPLY; f=$REPLY; shift 3
      local -a extra=()
      while (( $# )); do case $1 in --parent) extra+=(-P $2); shift 2 ;; --type) type=$2; shift 2 ;; *) die "create: unknown $1" ;; esac; done
      a=$(jira issue create -p $key -t $type -s $title $labels $extra --no-input < $f | grep -oE '[A-Z][A-Z0-9]+-[0-9]+' | tail -1)
      [[ -n $a ]] || die "no ticket was filed"
      print -- $a  # filed from here on, so its key goes out even when its text needs a look
      jira_stored issue/$a .fields.description '{fields: {description: $t}}' $f ;;
    link) jira issue link $2 $3 Relates ;;
    attach)
      local api=3; [[ $(conf .jira.installationType) == cloud ]] || api=2
      curl -sf -n -X POST -H "X-Atlassian-Token: no-check" -F "file=@$3" "${$(conf .jira.server)%/}/rest/api/$api/issue/$2/attachments" | jq -e '.[0].id' >/dev/null ;;
    url) print -- "${$(conf .jira.server)%/}/browse/$2" ;;
    raw) shift; jira "$@" ;;
    *) die "unknown command $1" ;;
  esac < /dev/null
}

# ---- taskei: bdei, run from the directory holding .beads/ so it finds this project's room

sim() { # PATH [CURL ARGS...]: GET from SIM, the issues.amazon.com backend Taskei shares, with the Midway cookie
  local p=$1; shift
  curl -sf -L --max-time 60 --cookie ~/.midway/cookie -H 'Accept: application/json' "$@" \
    https://maxis-service-prod-iad.amazon.com/issues$p || die "SIM read failed; if the Midway session expired, run mwinit"
}

# a SIM document's key: the alias in this room's prefix ($p), else its newest alias (SIM lists aliases unordered)
sim_key='[.aliases[]?.id | select(startswith($p))][0] // (.aliases // [] | max_by(.precedence) | .id) // .id'

board_ready() { # N: the board in ready.board, through SIM search, which filters on room labels where bdei cannot
  local url=$(conf .ready.board) room filter q term prefix=$(conf .taskei.prefix) out
  room=${${url#*/rooms/}%%/*}
  [[ $room == $url || -z $room ]] && die "ready.board is not a Taskei room URL: $url"
  # the board URL's f= filter (key:value AND key:value) becomes SIM's key:(value) terms inside the room
  filter=$(python3 -I -c 'import sys,urllib.parse as u; print(u.parse_qs(u.urlsplit(sys.argv[1]).query).get("f",[""])[0])' $url)
  q="containingFolder:($room)"
  for term in ${(s: AND :)filter}; do [[ $term == *:* ]] && q+=" ${term%%:*}:(${term#*:})"; done
  out=$(sim "" -G --data-urlencode "q=$q" --data-urlencode "sort=lastUpdatedDate desc" --data-urlencode maxResults=100) || exit 1
  jq -r --arg p "$prefix-" --argjson un $([[ $(conf .ready.unassigned) == true ]] && print true || print false) --argjson n ${1:-20} \
    "[.documents[] | select((\$un | not) or ((.assigneeIdentity // \"\") == \"\")) | ($sim_key)] | .[:\$n][]" <<< $out
}

mcp() { # TOOL JSON: REPLY is the builder-mcp tool's answer, for what bdei cannot reach
  REPLY=$(python3 -I $here/builder_mcp.py $1 $2) || die "builder-mcp $1 failed; if the Midway session expired, run mwinit"
}

step_of() { # KEY: REPLY is the ticket's Taskei status and workflow step, tab-separated
  mcp TaskeiGetTask "$(jq -nc --arg k $1 '{taskId: $k, commentLimit: 0, includeCustomAttributes: false, includeRelationships: false}')"
  REPLY=$(jq -r '.task | [.status, .workflowAction // ""] | @tsv' <<< $REPLY)
}

related() { # KEY: what bdei show leaves out, as one JSON object: custom fields, attachments, parent tickets, subtasks
  local doc d id side p=$(conf .taskei.prefix)-
  local -a rows
  doc=$(sim /$1) || exit 1
  for side in parentTasks subtasks; do
    for id in ${(f)"$(jq -r ".${side}[]?.id" <<< $doc)"}; do
      d=$(sim /$id) || exit 1
      rows+=("$(jq -c --arg p $p --arg side $side "{side: \$side, id: ($sim_key), title, status}" <<< $d)")
    done
  done
  jq --argjson rel "[${(j:,:)rows}]" '{
    custom_fields: ([.customFields // {} | .[][]? | {(.id): .value}] | add // {}),
    attachments: [.attachments[]? | {fileName, contentType, id}],
    parents: [$rel[] | select(.side == "parentTasks") | del(.side)],
    subtasks: [$rel[] | select(.side == "subtasks") | del(.side)]}' <<< $doc
}

taskei_() {
  [[ -d $dir/.beads ]] || die "no $dir/.beads; run the ticket-provider skill's setup for this project"
  export BEADS_ACTOR=${BEADS_ACTOR:-$USER}
  local a f st
  local -a ready=(${(f)"$(jq -r '.ready.labels[]? | "--label=" + .' $cfg)"})
  [[ $(conf .ready.unassigned) == true ]] && ready+=(--unassigned)
  cd $dir
  case $1 in
    whoami) conf .me ;;
    get) bdei show $2 --json && bdei comments $2 --json && related $2 ;;
    holder)
      a=$(bdei show $2 --json) || die "cannot read $2"
      holder "$(jq -r '.[0].assignee // empty' <<< $a)" ;;
    ready) if [[ -n $(conf .ready.board) ]]; then board_ready ${2:-20}; else bdei ready $ready --max-items ${2:-20} --json | jq -r "${ROWS}[].id"; fi ;;
    search)
      # one status per call, so --limit counts only open work
      for st in open in_progress; do bdei search $2 --status $st --limit ${3:-20} --json | jq -r "${ROWS}[] | [.id, .status, .title] | @tsv"; done ;;
    claim) bdei update $2 --claim ;;
    column)
      local now step
      if jq -e 'any(.columns[]?; has("step"))' $cfg >/dev/null; then
        # a closed ticket is in the column that closes, whatever step it was left at
        step_of $2; IFS=$'\t' read -r now step <<< $REPLY
        if [[ $now == Closed ]]; then jq -r 'first(.columns[] | select(.status == "closed") | .name) // "closed"' $cfg
        else jq -r --arg s "$step" 'first(.columns[] | select(.step == $s) | .name) // $s' $cfg; fi
      else
        # a room without workflow steps has only bdei's statuses for columns
        a=$(bdei show $2 --json) || die "cannot read $2"
        jq -r --arg s "$(jq -r '.[0].status' <<< $a)" 'first(.columns[]? | select(.status == $s) | .name) // $s' $cfg
      fi ;;
    move)
      column_of $3
      local step=$(jq -r '.step // empty' <<< $REPLY) st=$(jq -r '.status // empty' <<< $REPLY)
      [[ -n $step$st ]] || die "column '$3' in $cfg sets neither a step nor a status"
      # the status first, so it reopens a closed ticket before the step moves; the step before a close, since a closed ticket ignores step moves
      [[ -n $st && $st != closed ]] && { bdei update $2 --status $st >/dev/null || exit 1; }
      [[ -n $step ]] && mcp TaskeiUpdateTask "$(jq -nc --arg k $2 --arg s $step '{id: $k, workflowAction: $s}')"
      [[ $st == closed ]] && { bdei close $2 >/dev/null || exit 1; }
      landed $2 $3 "$(taskei_ column $2)" ;;
    comment) body $3; bdei comment $2 --file $REPLY ;;
    edit) print -u2 -- "ticket: edit a taskei description with builder-mcp's TaskeiUpdateTask"; exit 3 ;;
    create)
      local title=$2 type=task; body $3; f=$REPLY; shift 3
      local -a extra=(${(f)"$(jq -r '.taskei.labels[]? | "--labels=" + .' $cfg)"})
      while (( $# )); do case $1 in --parent) extra+=(--parent $2); shift 2 ;; --type) type=${(L)2}; shift 2 ;; *) die "create: unknown $1" ;; esac; done
      bdei create $title --description-file $f -t $type $extra --json | jq -r "${ROWS}[0].id // .id" ;;
    link) bdei link $2 $3 --type relates-to ;;
    attach) print -u2 -- "ticket: taskei has no attachments through bdei"; exit 3 ;;
    url) print -- "https://taskei.amazon.dev/tasks/$2" ;;
    raw) shift; bdei "$@" ;;
    *) die "unknown command $1" ;;
  esac < /dev/null
}

(( $# )) || die "usage: ticket <command> [args]; see the header of $0"
[[ $1 == provider ]] && { print -- $provider; exit 0; }
[[ $1 == columns ]] && { columns; exit 0; }
[[ $1 == template ]] && { [[ -f $dir/ticket-template.md ]] && cat $dir/ticket-template.md && exit 0; print -u2 -- "ticket: no $dir/ticket-template.md"; exit 1; }
# file arguments are resolved here, before a provider changes directory
args=()
for x in "$@"; do [[ $x == @* ]] && x=@${${x#@}:a}; args+=("$x"); done
[[ $1 == attach && -n ${3:-} ]] && args[3]=${3:a}
case $provider in
  jira) jira_ "${args[@]}" ;;
  taskei) taskei_ "${args[@]}" ;;
  *) die "unknown provider '$provider' in $cfg" ;;
esac
