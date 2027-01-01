#!/usr/bin/env zsh
# The kitchen skill's deterministic half: the order book, the user's queue, and
# the scheduler pass that keeps work moving. Sessions read and write order state
# only through this script, so the format lives in one place.
#
# State lives in ~/.claude-artifacts/workflows/kitchen/<slug>/ (user lifecycle):
#   line.json          project path, capacity, the unlock thresholds guided_after and auto_after, and ticket_rules:
#                      {EVENT: {"to": COLUMN, "from": [COLUMN...]}}, the board column each event moves the ticket to, from only
#                      the columns listed (any, when from is absent); the columns are those ticket.zsh columns prints
#   orders/<KEY>.json  one order per PR; its ticket field names the tracker ticket it works under, its own key when absent
#   catches.tsv        date key taster class note source
#   promoted.tsv       class ticket time
#   due.tsv            class due count: each class the catch-up lists until a promotion answers it
#   log/               one log per session the scheduler starts
#   notices.tsv        date text: events for the catch-up
#   files/<T>/         the files an order names or a later session reads, one folder per ticket T; nothing deletes it
#
# Usage: a KEY may be an epic's key, for the order building it; a value written
# @/absolute/path is read from that file. A value a session writes may not name a
# temp folder or a worktree, since both die before the order.
#   kitchen [status]                         this project: what waits on the user, what is ready to start, what happened since the last look
#   kitchen review KEY|NUMBER [--line]       open the order's build session in this terminal to review its PR; --line prints the command instead
#   kitchen signoff KEY ANSWER...            bring a dropped order back
#   kitchen pickup SESSION                   what that session reloads and claims after a summary or a resume, for the kitchen-pickup hook; nothing when it holds no cooking order
#   kitchen modes                            the modes this project has unlocked
#   kitchen overrides                        this project's orders that carry a mode_override, oldest first
#   kitchen share                            how many of this project's orders made ready in the last 14 days are co-write
#   kitchen calls                            how many calls the user made at the chef's table in this project's last 20 orders that had one, and how many changed the recommendation
#   kitchen handoff KEY                      open a co-write order's worktree in a new VS Code window, a multi-repo project's as one window of a folder per repo; once its PR is open, first undo the order's commits in each repo, so the user reviews the whole change unstaged
#   kitchen stage KEY                        open a catering deployment's PR as staged changes in a review worktree in VS Code
#   kitchen baseline KEY|- [--done]          hold the project's base worktree for KEY's verify, checked out at the tip of KEY's base, and print its path; waits while another order holds it; --done frees it
#   kitchen draft KEY TITLE TEXT             queue a fix KEY's branch could not take as a ticket draft, an order next hands the user first, and print its key; TEXT holds the problem, its evidence, and why it could not ride
#   kitchen filed KEY TICKET WHY             record a follow-up ticket filed for the order
#   kitchen files KEY                        create and print the folder that keeps the files of KEY's ticket; a catering deployment shares the folder of the order that planned it
#   kitchen ticket TICKET EVENT              move the ticket by this line's rule for EVENT: started (cook claims it), in_review (a PR opens),
#                                            merged (its last open order merges), or dropped (the user drops it as stale); a ticket in a
#                                            column the rule does not move from, or an event with no rule, stays where it is; exit 2 when
#                                            the line has no ticket rules
#   kitchen order get KEY                    print the order
#   kitchen order new KEY [field=value...]   create an order in the current project
#   kitchen order ticket KEY                 the tracker ticket the order works under: its ticket field, else its epic, else its key
#   kitchen order set KEY field=value...     update fields
#   kitchen order claim KEY                  mark the order as worked by this session; refused while another session's process holds it, and taken over when this session, resumed in a new process, claims it again; a session the user started holds it as theirs, and the order keeps its mode
#   kitchen order next [MODE]                key of the project's oldest ticket draft, else its oldest ready co-write or guided order, or of MODE; skips an order whose ticket has another order cooking or with its PR open
#   kitchen order base KEY|-                 the branch the order's work starts from and merges into; - for this repo's
#   kitchen order pr KEY URL                 record the PR and hand it to the scheduler
#   kitchen order merged KEY                 record that a phased order's next phase merged, once its PR reads merged; its last phase's merge closes the order instead
#   kitchen order verify KEY                 hand the PR to the scheduler for a verdict from a session that did not write it
#   kitchen order verdict KEY WORD NOTES [REASON...]  record PASS, PASS+NOTES, or FAIL for the change checked out here; each REASON is a Questions that hold a PR question that holds
#   kitchen order gated KEY                  record the change the quality gate passed; run in the order's worktree
#   kitchen order approve KEY COMMIT         record the change the user approved; it holds while the change stays the same; in a multi-repo project, or while handoff has the order's commits undone, COMMIT is HEAD, and the latter first commits what the user staged
#   kitchen order close KEY                  mark the order done, and fire its ticket's merged event once no other order on the ticket is open
#   kitchen order list [STATUS]              this project's orders, or those with that status
#   kitchen order transcript KEY [--conversation]  path of the order's last session transcript; --conversation prints only what the user and the session said
#   kitchen decide KEY "decision: why" EVIDENCE [--chef kept|changed]  log a call made without the user, with what backs it; --chef logs one the user made, and whether they kept the recommendation
#   kitchen catch KEY|- TASTER CLASS NOTE [--chef]   log a review finding; prints promote, or climb TICKET, when due
#   kitchen classes [TASTER]                 catch classes this project has seen
#   kitchen due                              the catch classes due an answer, each with its catches; the memory review reads it
#   kitchen promoted CLASS TICKET|-          record what answers a due promotion; - leaves it until its next catch
#   kitchen sample KEY                       what the PR needs before it merges: rebase, regate, fix, verify, review, merge-check, wait (a phased order's next check fails), or no
#   kitchen merge-check KEY -- CMD...        run CMD in a scratch merge of each repo's base into its head, $PR_HEAD and $BASE_TIP set; once every repo passes, sample stops asking until the base or the head moves
#   kitchen line add PATH [--multi-repo TYPE] | list | get SLUG | set SLUG field=value... | pause SLUG | resume SLUG | rm SLUG
#   kitchen repos [VERB KEY [ARG...]]        the path of the line's multi-repo type doc, or its VERB run for the order KEY; path KEY [NAME] is where worktree NAME, the order's own by default, lives
#   kitchen each KEY [--changed] -- CMD...   run CMD from the top of each repo the order works in, $BASE in it that repo's base; --changed skips a repo with no commit past its base
#   kitchen house [PATH]                     whether the project is set up: its project rules hold the review and docs sections
#   kitchen rules [PATH]                     print the project rules: the base branch's copy when it holds one, else the main checkout's file
#   kitchen prune [--dry-run]                remove the worktrees of closed orders
#   kitchen tick [--dry-run]                 one scheduler pass over every project; it starts only auto orders

set -uo pipefail
setopt extendedglob
zmodload zsh/datetime
zmodload -F zsh/stat b:zstat

BOOK="${KITCHEN_BOOK:-$HOME/.claude-artifacts/workflows/kitchen}"
ALIASES="${KITCHEN_ALIASES:-${ZSH:-$HOME/.oh-my-zsh}/custom/aliases.zsh}"
TICKET="$HOME/.claude/skills/ticket-provider/dependencies/scripts/ticket.zsh"
WS_DIR="${KITCHEN_MULTI_REPO:-${0:A:h:h:h}/multi-repo}"
MAX_RETRIES=3
LIMIT_WAIT=1800
KILL_AFTER=300
typeset -A UNLOCK_AFTER=(guided 3 auto 5)
DEFAULT_MINUTES='{"cook":360,"follow":120,"verify":90}'
# A session with no side effect this long is stuck: no order update, no commit or reset in its worktree.
DEFAULT_STALL='{"cook":60,"follow":45,"verify":45}'
# A change to these paths moves a check, so a base that changed one leaves a branch untested until it rebases.
CHECK_PATHS='(^|/)(\.github/workflows/|\.gitlab-ci\.yml$|bitbucket-pipelines\.yml$|\.circleci/|\.pre-commit-config\.yaml$|\.husky/|\.eslintrc|eslint\.config\.|tsconfig[^/]*\.json$|\.prettierrc|biome\.jsonc?$|\.?ruff\.toml$|mypy\.ini$|\.golangci|pyproject\.toml$|setup\.cfg$|\.flake8$|tox\.ini$|pytest\.ini$|(jest|vitest)\.config\.|\.claude/kitchen/house\.md$|\.claude/skills/verify[-/])'
# Every project's rules hold all three, empty or not: the paths that always wait for the user, the questions a verifier answers, and where the project's docs go and what a change must update.
REVIEW_SECTIONS=('### Critical paths' '### Questions that hold a PR' '### Docs')
# An added line matching this skips or silences a check.
SKIP_LINES='(eslint-disable|@ts-ignore|@ts-expect-error|@ts-nocheck|#[[:space:]]*type:[[:space:]]*ignore|#[[:space:]]*noqa|nolint|pragma: no cover|\.skip\(|(^|[^[:alnum:]_])x(it|describe)\(|@pytest\.mark\.(skip|xfail)|@Disabled|@Ignore|t\.Skip\()'

# Every verify drives the base in one worktree per project, so it installs once; a hold older than a verify session may run belongs to one that died.
BASELINE_HOLD_MINUTES=90
# Under a tool call's ten-minute limit, so the caller sees the refusal and runs it again.
BASELINE_WAIT=${KITCHEN_BASELINE_WAIT:-480}

# Fields stored as JSON; every other field is a string.
typeset -A JSON_FIELDS=(earned 1 after 1 review 1 filed 1 retries 1 retry_after 1 pid 1 followed 1 done_when 1 steps 1 decisions 1 started 1 handled 1 handed 1 verify 1 verify_fails 1 verified_at 1 touched 1 stop_at 1 packages 1 phases 1)

die() { print -u2 -- "kitchen: $*"; exit 1; }
# Microseconds, so the catch-up can tell an event after the last look from one in the same second.
now_iso() { local r=$EPOCHREALTIME s; strftime -s s '%Y-%m-%dT%H:%M:%S' ${r%.*}; print -- "$s.${${r#*.}[1,6]}"; }
today() { strftime '%Y-%m-%d' $EPOCHSECONDS; }
log() { print -- "[$(now_iso)] $*"; }

# --- order book -------------------------------------------------------------

text_of() { # VALUE: sets REPLY to the value, or to the contents of the file an @/absolute/path names
  REPLY=$1
  [[ $1 == @/* && -f ${1#@} ]] && REPLY=$(<${1#@})
  return 0
}

order_file() { # KEY: path of its order, or of the order building that epic; empty when there is none
  local -a f=( $BOOK/*/orders/$1.json(N) ) all
  if (( ! $#f )); then
    all=( $BOOK/*/orders/*.json(N) )
    (( $#all )) && f=( ${(f)"$(jq -r --arg k $1 'select(.epic == $k) | input_filename' $all)"} )
  fi
  (( $#f )) && print -- $f[1]
}

need_order() { # KEY: path of its order, or die
  local f=$(order_file $1)
  [[ -n $f ]] || die "no order $1"
  print -- $f
}

orders_json() { # SLUG: every order in the line as one JSON array
  local -a f=( $BOOK/$1/orders/*.json(N) )
  if (( $#f )); then jq -s . $f; else print '[]'; fi
}

# An order works under one tracker ticket: its ticket field, else the epic it builds, else its own key.
TICKET_OF='def ticket_of: .ticket // .epic // .key;'

order_ticket() { # ORDER-FILE: the tracker ticket the order works under
  jq -r "$TICKET_OF ticket_of" $1
}

# The user reviews a co-write order's whole change in its worktree before it merges; catering reviews its own way.
WORKTREE_REVIEW='((.mode // "co-write") == "co-write" and .recipe != "catering" and (.catering // "") == "")'

jq_write() { # FILE FILTER [jq args...]: rewrite a JSON file atomically
  local file=$1 filter=$2; shift 2
  local tmp="$file.tmp.$$"
  if jq "$@" "$filter" $file > $tmp; then mv $tmp $file; else rm -f $tmp; die "could not update $file"; fi
}

ws_type() {
  jq -r '.multi_repo // .workspace // ""' $1/line.json
}

ws_file() { # TYPE EXT: the path of the multi-repo type's file with that extension; dies when the type is not installed
  [[ $1 == [A-Za-z0-9_-]## && -f $WS_DIR/$1/$1.$2 ]] || die "multi-repo type [$1] is not installed: no $WS_DIR/$1/$1.$2"
  print -- $WS_DIR/$1/$1.$2
}

ws_run() { # LINE-DIR VERB [ARG...]: the line's multi-repo type runs VERB for the line's project
  local s; s=$(ws_file "$(ws_type $1)" zsh) || exit 1
  zsh $s $2 $(jq -r .project $1/line.json) "${@:3}"
}

slug_here() { # the line whose project holds the current directory
  local root f
  root=$(project_root) || exit 1
  for f in $BOOK/*/line.json(N); do
    [[ $(jq -r .project $f) == $root ]] && { print -- ${f:h:t}; return; }
  done
  # project rules in git mean /kitchen open ran on another machine; the scheduler stays there
  git -C $root ls-files --error-unmatch .claude/kitchen/house.md >/dev/null 2>&1 || die "no line for $root; run /kitchen open there"
  local slug; slug=$(line_write $root true) || exit 1
  print -u2 -- "kitchen: registered $root as $slug on this machine, paused, from its committed project rules"
  print -- $slug
}

base_of() { # PROJECT: its base branch, from its git-provider config, else the host's default (git-provider's config table)
  local b=$(jq -r '.baseBranch // empty' $1/.claude/git-provider/config.json 2>/dev/null)
  [[ -z $b && $(git -C $1 remote get-url origin 2>/dev/null) == *git.amazon.com* ]] && b=mainline
  print -- ${b:-main}
}

project_root() { # [DIR]: the project DIR lies in, the current directory by default: its multi-repo project's, else the main checkout of its repo, even from a worktree
  local d=${${1:-$PWD}:A} common p
  local -a lines=( $BOOK/*/line.json(N) )
  (( $#lines )) && for p in ${(f)"$(jq -r 'select((.multi_repo // .workspace // "") != "") | .project' $lines)"}; do
    [[ $d/ == "$p"/* ]] && { print -- $p; return; }
  done
  common=$(git -C $d rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || die "not in a git checkout"
  print -- ${common:h}
}

house_rules() { # PROJECT [BASE]: the project rules; a copy on the base branch wins, so a branch cannot loosen committed rules
  git -C $1 show origin/${2:-$(base_of $1)}:.claude/kitchen/house.md 2>/dev/null || cat $1/.claude/kitchen/house.md 2>/dev/null
}

house_rows() { # RULES: each row of the Critical paths table, as path, extra effort, waits for me, and its cell count, split by \x1f; a \| in a cell reads as |
  print -r -- $1 | awk '
    /^#/{on = ($0 == "### Critical paths"); next}
    on && /^\|/ && !/^\|[ :|-]*$/ && !/^\|[[:space:]]*Path[[:space:]]*\|/ {
      line = $0; gsub(/\\\|/, "\001", line)
      n = split(line, c, "|") - 2
      for (i = 2; i <= 5; i++) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", c[i]); gsub(/\001/, "|", c[i]) }
      print c[2] "\037" c[4] "\037" c[5] "\037" n
    }'
}

row_problem() { # REGEX-CELL EFFORT REVIEW CELLS: why kitchen cannot read a Critical paths row; nothing when it can
  local re=$1 rx=${${1#\`}%\`}
  if (( $4 != 4 )); then print -r -- "a path row has $4 cells, not 4 (write each | inside a regex as \\|): $re"
  elif [[ $re != \`*\` ]]; then print -r -- "a path row's regex is not in backticks: $re"
  elif [[ -z $rx ]]; then print -r -- "a path row's regex is empty, which would match every path"
  elif [[ $rx == \<* ]]; then print -r -- "a path row is still the template's example; fill or delete it: $re"
  elif [[ $2 != (yes|no) || $3 != (yes|no) ]]; then print -r -- "a path row's Extra effort and Waits for me each take yes or no: $re"
  else print -n | grep -E -- $rx 2>/dev/null; (( $? == 2 )) && print -r -- "a path row's regex is not an extended regular expression: $re"
  fi
}

review_paths() { # RULES: the readable path rows' regexes whose Waits for me says yes, joined into one alternation
  local re effort review n
  house_rows "$1" | while IFS=$'\x1f' read -r re effort review n; do
    [[ -z $(row_problem "$re" "$effort" "$review" "$n") && $review == yes ]] && print -r -- ${${re#\`}%\`}
  done | paste -sd'|' -
}

house_problems() { # RULES: what keeps project rules from counting as set up, one per line; nothing when they do
  local s re effort review n
  for s in $REVIEW_SECTIONS; do print -r -- $1 | grep -qxF -- $s || print -- "lack $s"; done
  house_rows "$1" | while IFS=$'\x1f' read -r re effort review n; do row_problem "$re" "$effort" "$review" "$n"; done
}

house_missing() { # PROJECT: what keeps its project rules from counting as set up, one per line; nothing when they do
  house_problems "$(house_rules $1)"
}

house_cmd() { # [PATH]: exits 0 when the project is set up; else says what keeps its rules from it
  local root=${1:-$(project_root)} missing
  missing=$(house_missing $root)
  [[ -z $missing ]] && { print -- "set up"; return 0; }
  local -a probs=( ${(f)missing} ) lacks=( ${${(M)${(f)missing}:#lack *}#lack } )
  probs=( ${probs:#lack *} )
  (( $#lacks )) && probs=( "lack ${(j:, :)lacks}" $probs )
  print -r -- "not set up: the project rules (origin/$(base_of $root) or $root/.claude/kitchen/house.md) ${(j:; :)probs}; run /kitchen open"
  return 1
}

order_base() { # ORDER-FILE: the order's own base, else its project's
  local b=$(jq -r '.base // empty' $1)
  [[ -z $b && -n $(ws_type ${1:h:h}) ]] && die "a multi-repo project has a base per package: kitchen.zsh repos bases ${1:t:r}"
  [[ -n $b ]] && print -- $b || base_of $(jq -r .project ${1:h:h}/line.json)
}

lock_reason() { # DIR MODE: why the project has not unlocked MODE; nothing when it has
  local need=${2}_after prev merged=0
  case $2 in
    co-write) return 0 ;;
    guided) prev=co-write ;;
    auto) prev=guided ;;
    *) print -- "$2 is not a mode"; return 0 ;;
  esac
  local below=$(lock_reason $1 $prev)
  [[ -z $below ]] || { print -- "$2 is locked: $below"; return 0; }
  local after=$(jq -r --arg k $need --argjson d $UNLOCK_AFTER[$2] '.[$k] // $d' $1/line.json)
  local -a f=( $1/orders/*.json(N) )
  # an order merged before modes existed, or while its mode was locked, is not earned and counts toward nothing
  (( $#f )) && merged=$(jq -s --arg m $prev 'map(select((.status == "done" and (.pr // "") != "" and .mode == $m and .earned == true) or .earned_as == $m)) | length' $f)
  (( merged >= after )) || print -- "$2 is locked: $merged of $after merged $prev orders ($need)"
}

NO_CODE_RECIPES=(investigation prototype eval runtime-forensics trace-forensics multi-phase-plan)
GUIDED_ONLY_RECIPES=(enforce change-a-skill)
CO_WRITE_ONLY_RECIPES=(bespoke)

check_mode() { # DIR MODE [RECIPE]: die unless MODE is one the project has unlocked and the recipe allows
  [[ $2 == (co-write|guided|auto) ]] || die "mode is co-write, guided, or auto, not $2"
  (( ${GUIDED_ONLY_RECIPES[(Ie)${3:-}]} )) && { [[ $2 == guided ]] || die "$3 runs only guided"; return 0; }
  (( ${CO_WRITE_ONLY_RECIPES[(Ie)${3:-}]} )) && { [[ $2 == co-write ]] || die "$3 runs only co-write"; return 0; }
  (( ${NO_CODE_RECIPES[(Ie)${3:-}]} )) && [[ $2 == co-write ]] && die "$3 runs guided or auto, not co-write"
  # the lock builds trust in code the line writes, so a recipe that ships none may always run guided
  [[ $2 == guided && -n ${3:-} ]] && (( ${NO_CODE_RECIPES[(Ie)$3]} )) && return 0
  local why=$(lock_reason $1 $2)
  [[ -z $why ]] || die $why
}

share() { # this project's practice share, for intake's practice pick: co-write orders among those made ready in the last 14 days
  local slug; slug=$(slug_here) || exit 1
  local since=$(strftime '%Y-%m-%dT%H:%M:%S' $(( EPOCHSECONDS - 14 * 86400 )))
  orders_json $slug | jq -r --arg s "$since" 'map(select((.ready_at // "") > $s and .recipe != "ticket-draft")) | "co-write \(map(select(.mode == "co-write")) | length) of \(length) orders made ready since \($s[0:10])"'
}

modes() { # the modes the current project has unlocked
  local slug; slug=$(slug_here) || exit 1
  local m
  for m in co-write guided auto; do [[ -z $(lock_reason $BOOK/$slug $m) ]] && print -- $m; done
  return 0
}

check_kv() { # DIR field=value [RECIPE]: die when order_set would refuse it; sets REPLY to the value
  [[ $2 == *=* ]] || die "expected field=value, got: $2"
  local field=${2%%=*}
  text_of "${2#*=}"
  # a session the user resumes turns an auto order guided whatever the project has unlocked
  [[ $field == mode && -z ${MODE_FORCE:-} ]] && check_mode $1 $REPLY ${3:-}
  if (( ${+JSON_FIELDS[$field]} )); then
    jq -n --argjson v "$REPLY" '$v' >/dev/null 2>&1 || die "$field takes JSON, got: $REPLY"
  fi
  return 0
}

# Files an order names outlive the session and the worktree, so a value naming either is refused at the door.
refuse_dying() { # LINE-DIR KEY field=value...: die when a value names a temp folder or a worktree
  local kv w root wt
  local -a roots=(/tmp/ /private/tmp/ /var/folders/ /private/var/folders/ ${TMPDIR:+${TMPDIR%/}/})
  wt=$(wt_dir $1 $2 2>/dev/null) && [[ -n $wt ]] && roots+=(${wt:h}/)
  for kv in "${@:3}"; do
    text_of "${kv#*=}"
    for w in ${=REPLY//[\`\'\"()<>\[\]\{\},;|]/ }; do
      [[ $w != $BOOK/* ]] || continue
      [[ /$w != */.claude/worktrees/* ]] || die "${kv%%=*} names $w, which prune deletes: move the file into the folder kitchen.zsh files $2 prints and name it there"
      for root in $roots; do
        [[ $w != $root* ]] || die "${kv%%=*} names $w, which dies with the session: move the file into the folder kitchen.zsh files $2 prints and name it there"
      done
    done
  done
}

order_set() { # KEY field=value...
  local f; f=$(need_order $1) || exit 1
  shift
  local -a args=()
  local filter='.updated = $t | .touched = $e' kv field i=0 recipe=$(jq -r '.recipe // ""' $f) recipe_given= mode_given=
  # the session that writes the order records itself, and the one before it becomes the last session, whose transcript the next one reads
  if [[ -n ${CLAUDE_CODE_SESSION_ID:-} ]]; then
    filter+=' | if (.session // "") != $s then (if (.session // "") != "" then .last_session = .session else . end) | .session = $s else . end'
    args+=(--arg s $CLAUDE_CODE_SESSION_ID)
  fi
  for kv in "$@"; do
    [[ $kv == recipe=* ]] && recipe=${kv#recipe=} recipe_given=1
    [[ $kv == mode=* ]] && mode_given=1
  done
  # a recipe that allows only some modes holds the mode the order keeps
  [[ -n $recipe_given && -z $mode_given && -z ${MODE_FORCE:-} ]] && check_mode ${f:h:h} $(jq -r '.mode // "co-write"' $f) $recipe
  for kv in "$@"; do
    check_kv ${f:h:h} $kv $recipe
    field=${kv%%=*}
    [[ $field == status && $REPLY == ready ]] && filter+=' | .ready_at = (.ready_at // $t)'
    if (( ${+JSON_FIELDS[$field]} )); then args+=(--argjson v$i "$REPLY"); else args+=(--arg v$i "$REPLY"); fi
    args+=(--arg k$i $field)
    filter+=" | .[\$k$i] = \$v$i"
    i=$(( i + 1 ))
  done
  jq_write $f "$filter" --arg t "$(now_iso)" --argjson e $EPOCHSECONDS "${args[@]}"
}

order_new() { # SLUG KEY [field=value...]
  local slug=$1 key=$2; shift 2
  [[ -f $BOOK/$slug/line.json ]] || die "no line $slug"
  [[ -z $(order_file $key) ]] || die "order $key already exists"
  # a refused field must not leave a half-made order that blocks the retry
  local kv recipe= mode_given=
  for kv in "$@"; do
    [[ $kv == recipe=* ]] && recipe=${kv#recipe=}
    [[ $kv == mode=* ]] && mode_given=1
  done
  [[ -n $recipe && -z $mode_given ]] && check_mode $BOOK/$slug co-write $recipe
  for kv in "$@"; do check_kv $BOOK/$slug $kv $recipe; done
  mkdir -p $BOOK/$slug/orders
  jq -n --arg k $key --arg t "$(now_iso)" --arg s "${CLAUDE_CODE_SESSION_ID:-}" \
    '{key:$k, status:"new", mode:"co-write", recipe:null, review:false,
      retries:0, retry_after:0, pid:0, phase:null, done_when:[], decisions:[], created:$t, updated:$t}
      + (if $s == "" then {} else {session: $s} end)' \
    > $BOOK/$slug/orders/$key.json
  (( $# )) && order_set $key "$@"
  return 0
}

decide() { # KEY DECISION EVIDENCE [--chef kept|changed]: a call made without the user, with what backs it; --chef logs a call the user made at the chef's table, and whether they kept the recommendation
  local f; f=$(need_order $1) || exit 1
  refuse_dying ${f:h:h} $1 "decision=${2:?decision}" "evidence=${3:?evidence}"
  local d e took=
  text_of "${2:?decision}"; d=$REPLY
  text_of "${3:?evidence}"; e=$REPLY
  if [[ ${4:-} == --chef ]]; then
    [[ ${5:-} == (kept|changed) ]] || die "--chef takes kept or changed"
    took=$5
  fi
  jq_write $f '.decisions = ((.decisions // []) + [{what: $d, evidence: $e} + (if $took == "" then {} else {by: "chef", took: $took} end)]) | .updated = $t' \
    --arg t "$(now_iso)" --arg d "$d" --arg e "$e" --arg took "$took"
}

files_cmd() { # KEY: create and print the folder that keeps the files of KEY's ticket; a catering deployment shares the folder of the order that planned it, and a KEY with no order is its own ticket in this project
  local f=$(order_file ${1:?KEY}) c g dir t=$1
  if [[ -n $f ]]; then
    c=$(jq -r '.catering // ""' $f)
    [[ -n $c ]] && g=$(order_file $c) && [[ -n $g ]] && f=$g
    dir=${f:h:h} t=$(jq -r '.ticket // .key' $f)
  else
    local slug; slug=$(slug_here) || exit 1
    dir=$BOOK/$slug
  fi
  mkdir -p $dir/files/$t || die "could not create $dir/files/$t"
  print -- $dir/files/$t
}

calls() { # the user's calls at the chef's table in this project's last 20 orders that had one, and how many changed the recommendation
  local slug; slug=$(slug_here) || exit 1
  orders_json $slug | jq -r '[.[] | select(any((.decisions // [])[]; .by == "chef"))] | sort_by(.updated) | reverse | .[0:20] as $o
    | [$o[] | .decisions[] | select(.by == "chef")] as $c
    | "calls \($c | length) in \($o | length) orders, changed \($c | map(select(.took == "changed")) | length)"'
}

proc_table() { # one ps snapshot into PROC_PARENT, PROC_NAME and PROC_ARGS by pid; all empty where ps cannot list processes
  typeset -gA PROC_PARENT=() PROC_NAME=() PROC_ARGS=()
  local l; local -a w
  for l in ${(f)"$(ps -A -o pid= -o ppid= -o args= 2>/dev/null)"}; do
    w=( ${=l} )
    (( $#w >= 3 )) && PROC_PARENT[$w[1]]=$w[2] PROC_NAME[$w[1]]=${w[3]:t} PROC_ARGS[$w[1]]="${w[3,-1]}"
  done
  return 0
}

holds() { # PID: true while PID is a process that can hold an order, a Claude session or the subshell tick starts one in (a fork of this script); the OS gives a freed pid to any other process, and on Linux kill also answers for a thread id, which ps never lists. Where ps cannot list processes, kill alone judges
  kill -0 $1 2>/dev/null || return 1
  (( $#PROC_ARGS )) || return 0
  [[ ${PROC_NAME[$1]:-} == claude || ${PROC_ARGS[$1]:-} == *kitchen.zsh* ]]
}

user_held() { # ORDER-FILE: true when a session the user started holds the order: not the scheduler's cook session on an auto order, nor a follow-up or verify; a skeleton, an order held for the user's calls, or an auto order the user took in their own session is always the user's
  jq -r '((.mode // "co-write") != "auto" or .stage == "skeleton" or .stage == "calls" or .held_by == "user") and .phase == "cook"' $1
}

claim() { # KEY: mark the order as worked by the Claude session this runs in
  local f; f=$(need_order $1) || exit 1
  local st=$(jq -r .status $f) pid=$(jq -r .pid $f) p=$PPID own=0
  local -a chain=()
  proc_table
  while (( p > 1 )) && [[ -n ${PROC_PARENT[$p]:-} ]]; do chain+=($p); p=$PROC_PARENT[$p]; done
  # a fired session holds the order while its claude lives, as reap judges it
  local sid=$(jq -r '.session // ""' $f) user=$(user_held $f)
  if (( pid > 0 )) && ! holds $pid && [[ $user != true && -n $sid ]]; then
    pid=${${(k)PROC_ARGS[(R)*--(session-id|resume) $sid*]}[1]:-0}
  fi
  if (( pid > 0 )) && holds $pid; then
    if (( ${chain[(Ie)$pid]} )); then
      [[ $user != true || $st == cooking ]] && { print -- ok; return 0; }
    elif [[ -z ${CLAUDE_CODE_SESSION_ID:-} || $sid != $CLAUDE_CODE_SESSION_ID ]]; then
      # a resumed session runs in a new process while its old window may still live; the session, not the process, holds the order
      die "$1 is being worked by another session (${sid:-no session recorded}, pid $pid)"
    fi
  fi
  # a new order is claimed only by a session the user started, which runs intake itself
  case $st in
    new|ready|cooking|pr-open) ;;
    86) die "$1 was dropped: $(jq -r '.reason // "no reason recorded"' $f). kitchen.zsh signoff $1 @<file> brings it back" ;;
    *) die "$1 is $st" ;;
  esac
  for p in $chain; do [[ $PROC_NAME[$p] == claude ]] && { own=$p; break; }; done
  if (( ! own )); then
    (( $#PROC_PARENT )) && die "cannot find this session's claude process; run /kitchen cook from a Claude Code session"
    print -u2 -- "kitchen: cannot list processes here; the scheduler will not see this session end"
  fi
  # the first session to work an order is the one kitchen review opens later
  local -a mine=()
  [[ -z $(jq -r '.builder // ""' $f) && -n ${CLAUDE_CODE_SESSION_ID:-} ]] && mine=(builder=$CLAUDE_CODE_SESSION_ID)
  # only a session the scheduler did not fire gets here, so the user holds the order and the scheduler never stops it; an auto order keeps its mode, since only the user changes one
  mine+=(held_by=user)
  MODE_FORCE=1 order_set $1 status=cooking phase=cook pid=$own started=$EPOCHSECONDS "claimed_from=$st" $mine
  print -- ok
}

# What an order holds about its PR, cleared when a merge hands the order on to its next PR.
PR_STATE='.review, .review_why, .pr, .pr_seen, .gate_wait, .handed, .followed, .gated, .gated_head, .gated_base, .merge_checked, .approved, .verify, .verdict, .verdict_notes, .verdict_review, .verdict_patch, .verdict_head, .verify_fails, .verified_at'

ticket_event() { # LINE-DIR TICKET EVENT: move the ticket by the line's rule for EVENT and say what happened; exit 2 when the line has no rules
  local line=$1/line.json rule to now
  jq -e 'has("ticket_rules")' $line >/dev/null || { print -u2 -- "the line sets no ticket rules; run /kitchen open to set them"; return 2; }
  rule=$(jq -c --arg e $3 '.ticket_rules[$e] // empty' $line)
  [[ -n $rule ]] || { print -- "$2: no $3 rule, left where it is"; return 0; }
  to=$(jq -r .to <<< $rule)
  local project=$(jq -r .project $line)
  if jq -e 'has("from")' <<< $rule >/dev/null; then
    now=$(cd $project && $TICKET column $2 < /dev/null) || return 1
    [[ $now == $to ]] && { print -- "$2: already in $to"; return 0; }
    jq -e --arg c "$now" '.from | index($c)' <<< $rule >/dev/null || { print -- "$2: in $now, which $3 does not move from; left there"; return 0; }
  fi
  ( cd $project && $TICKET move $2 $to < /dev/null ) || return 1
  print -- "$2: moved to $to"
}

ticket_cmd() { # TICKET EVENT
  [[ ${2:-} == (started|in_review|merged|dropped) ]] || die "ticket TICKET started|in_review|merged|dropped"
  local slug; slug=$(slug_here) || exit 1
  ticket_event $BOOK/$slug $1 $2
}

close_order() { # KEY: mark the order done, and fire its ticket's (catering's epic's) merged event once no other order on the ticket is open
  local f; f=$(need_order $1) || exit 1
  # a ticket draft has no ticket of its own to move, and unlocks nothing
  if [[ $(jq -r .recipe $f) == ticket-draft ]]; then order_set $1 status=done earned=false; return 0; fi
  # a catering design goes out alone for approval, and its plan is written only once it merged
  if [[ $(jq -r .recipe $f) == catering && $(jq -r '.stage // ""' $f) == design ]]; then
    order_set $1 stage=implementation-plan status=ready pid=0
    jq_write $f "del($PR_STATE)"
    print -- "$1: its design merged; write its implementation plan with /kitchen cook $1"
    return 0
  fi
  # a catering order that was its own deployment goes back to its polish
  if [[ $(jq -r '.catering // ""' $f) == $1 && $(jq -r .recipe $f) != catering ]]; then
    # its deployment's merge counts in the deployment's mode, as each deployment of a larger plan does
    local mode=$(jq -r '.mode // "co-write"' $f) earned_as=
    [[ -z $(lock_reason ${f:h:h} $mode) ]] && earned_as=$mode
    order_set $1 recipe=catering mode=co-write stage=polish status=ready pid=0 earned_as=$earned_as
    # it then holds what a catering order holds at polish, so its docs PR starts clean
    jq_write $f "del(.catering, .deployment, .done_when, $PR_STATE)"
    print -- "$1: its deployment merged; polish it with /kitchen cook $1"
    return 0
  fi
  local ticket=$(order_ticket $f)
  local pr=$(jq -r '.pr // empty' $f)
  local open=$(orders_json ${f:h:h:t} | jq -r --arg k $(jq -r .key $f) --arg t $ticket "$TICKET_OF"'
    map(select(ticket_of == $t and .key != $k and .status != "done" and .status != "86") | .key) | join(", ")')
  if [[ -z $open ]]; then
    ticket_event ${f:h:h} $ticket merged >/dev/null 2>>${f:h:h}/log/ticket.log
    case $? in
      0) ;;
      2) notice ${f:h:h} "$ticket was not moved for its merge: the line sets no ticket rules; run /kitchen open to set them" ;;
      *) notice ${f:h:h} "could not move $ticket for its merge; see log/ticket.log" ;;
    esac
  fi
  # a catering order's mode is only the default, so its docs PR unlocks nothing
  local earned=true
  [[ $(jq -r .recipe $f) == catering || -n $(lock_reason ${f:h:h} $(jq -r '.mode // "co-write"' $f)) ]] && earned=false
  order_set $1 status=done earned=$earned
}

order_list() { # [STATUS]: every order of the current project, or those with that status
  local slug; slug=$(slug_here 2>/dev/null) || die "no registered project here; run /kitchen open in a project's checkout"
  orders_json $slug | jq -r --arg s $slug --arg st "${1:-}" \
    '.[] | select($st == "" or .status == $st) | "\($s)\t\(.key)\t\(.status)\t\(.reason // .summary // "")"'
}

overrides() { # the current project's orders that carry a mode_override, oldest first
  local slug; slug=$(slug_here 2>/dev/null) || die "no registered project here; run /kitchen open in a project's checkout"
  orders_json $slug | jq -r 'map(select((.mode_override // "") != "")) | sort_by(.created)[] | "\(.key)  \(.mode_override | gsub("\\s*\n\\s*"; " "))"'
}

transcript() { # KEY [--conversation]: path of the transcript of the last session that worked the order other than this one, or only what the user and the session said in it
  [[ -z ${2:-} || $2 == --conversation ]] || die "order transcript KEY [--conversation]"
  local f; f=$(need_order $1) || exit 1
  local sid=$(jq -r --arg me "${CLAUDE_CODE_SESSION_ID:-}" '[.session, .last_session] | map(select(. != null and . != "" and . != "-" and . != $me)) | .[0] // empty' $f)
  [[ -n $sid ]] || die "$1 has no recorded session"
  local -a t=( $HOME/.claude*/projects/*/$sid.jsonl(N) )
  (( $#t )) || die "no transcript for session $sid"
  [[ -n ${2:-} ]] || { print -- $t[1]; return }
  jq -r '
    def said: if type == "string" then .
      elif type == "array" and all(.[]; .type? != "tool_result") then [.[] | select(.type? == "text") | .text] | join("\n")
      else "" end;
    select((.type == "user" or .type == "assistant") and (.isMeta | not) and (.isCompactSummary | not) and (.isSidechain | not))
    | .type as $who
    | (.message.content | said | gsub("<system-reminder>[\\s\\S]*?</system-reminder>"; "")) as $t
    | (if ($t | test("<command-name>"))
       then ([$t | capture("<command-name>(?<n>[^<]*)</command-name>").n][0]) + " " + ([$t | capture("<command-args>(?<a>[\\s\\S]*?)</command-args>").a][0] // "")
       else $t end
       | gsub("\\A\\s+|\\s+\\z"; "")) as $say
    | select($say != "" and ($say | startswith("<task-notification") | not))
    | "### \(if $who == "user" then "user" else "session" end)\n\($say)\n"' $t[1]
}

pickup() { # SESSION: after a summary or a resume, what the session must do to work its cooking orders again; nothing when it holds none
  local -a f=( $BOOK/*/orders/*.json(N) )
  (( $#f )) || return 0
  # an order written before orders recorded their session carries only the session that built it
  local held=$(jq -r --arg s ${1:?SESSION} 'select(.status == "cooking" and (.session // .builder) == $s)
    | "  \(.key): \(.mode // "co-write") \(.recipe // "order"), last step: \(.step // "none recorded")"' $f)
  [[ -n $held ]] || return 0
  print -r -- "Kitchen: this session holds these cooking orders, and the summary or resume dropped the kitchen skill and their claims. Before anything else, invoke the kitchen skill with cook KEY for the order you were working, and follow cook from Before starting: it claims the order again and resumes after its step. Claim each other order listed with kitchen.zsh order claim KEY. This conversation's summary stands for its earlier part; read no transcript of this session."
  print -r -- $held
}

# --- the user's queue ---------------------------------------------------------

status() { # this project: what waits on the user, what is ready to start, what happened since the last look
  local slug; slug=$(slug_here 2>/dev/null) || die "no registered project here; run /kitchen open in a project's checkout"
  local dir=$BOOK/$slug line=$BOOK/$slug/line.json
  # the look starts before the reads, so an event during them shows again rather than never
  local since=$(cat $dir/.last-look 2>/dev/null || print '0000') look=$(now_iso) book=$(orders_json $slug)
  print -- "$slug$([[ $(jq -r '.paused // false' $line) == true ]] && print ' (paused)')$([[ -n $(house_missing $(jq -r .project $line)) ]] && print '  NOT SET UP: run /kitchen open')"
  [[ -s $dir/due.tsv ]] && awk -F'\t' -v D=$dir/due.tsv '
    FILENAME == D { due[$1] = $2; cnt[$1] = $3; at[++n] = $1; next }
    ($4 in due) { seen[$4] = seen[$4] "\n      " $1 "  " $2 "  " $5 }
    END { for (i = 1; i <= n; i++) { c = at[i]
      print "  PROMOTE   " c "  " (due[c] == "promote" ? cnt[c] " catches" : "back after " substr(due[c], 7)) ", nothing checks it yet" seen[c] } }' $dir/due.tsv $dir/catches.tsv
  # stage refuses a multi-repo project, so its REVIEW row names no stage command
  jq -r --arg s "$since" --arg ws "$(ws_type $dir)" '
    ( (map(select(.status == "86")) | map(.key)) as $gone | map(select(.status == "ready"))[]
      | ((.after // []) - ((.after // []) - $gone)) as $by | select($by | length > 0)
      | "  BLOCKED   \(.key)  waits on dropped \($by | join(", "))" ),
    ( map(select(.status == "pr-open" and .review)) | sort_by(.updated)[]
      | "  REVIEW    \(.key)\(if .recipe == "catering" then "  [catering]" else "" end)  \(.pr)\(if .review_why then "  (\(.review_why))" else "" end)\(if .builder then "  kitchen review \(.key)" else "" end)\(if .catering and $ws == "" and .mode != "auto" then "  kitchen stage \(.key)" else "" end)" ),
    ( (map(select(.status == "done")) | map(.key)) as $done
      | map(select(.status == "ready" and (((.after // []) - $done) | length) == 0)) as $ready
      | ("ticket-draft", "calls", "skeleton", "co-write", "guided") as $m
      | $ready | map(select(if $m == "ticket-draft" then .recipe == $m elif .recipe == "ticket-draft" then false
          elif $m == "calls" or $m == "skeleton" then .stage == $m else .stage != "skeleton" and .stage != "calls" and (.mode // "co-write") == $m end)) | sort_by(.ready_at // .created)[]
      | "  READY     \(.key)  \($m)\(if .catering then "  [\(.catering)]" else "" end)  approved \((.ready_at // .created)[0:16])\(if .recipe == "catering" then "  [catering]" else "" end)  \(.question // .summary // "")" ),
    ( map(select(.updated > $s)) as $new
      | ( $new | map(select(.status == "done" and .pr))[]
          | "  merged    \(.key)  \(.summary // "")",
            ( select((.review // false) | not) | (.decisions // [])[] | select(.by != "chef") | "    decided   \(.what)\(if .evidence then "  (\(.evidence))" else "" end)" ) ),
        ( $new | map(select(.status == "86"))[] | "  dropped   \(.key)  \(.reason // "")" ),
        ( .[] | .key as $k | (.filed // [])[] | select(.at > $s) | "  filed     \($k)  \(.ticket)  \(.why)" ) )' <<< $book
  [[ -f $dir/promoted.tsv ]] && awk -F'\t' -v s="$since" '$3 > s {print "  promoted  " $1 " -> " $2}' $dir/promoted.tsv
  [[ -f $dir/notices.tsv ]] && awk -F'\t' -v s="$since" '$1 > s {print "  notice    " $2}' $dir/notices.tsv
  jq -r --arg d "$(today)" '"  now: \(map(select(.status == "cooking")) | length) cooking, \(map(select(.status == "ready")) | length) ready, \(map(select(.status == "done" and (.updated | startswith($d)))) | length) done today, \(map(select(.status == "86")) | length) dropped"' <<< $book
  print -- $look > $dir/.last-look
}

review() { # KEY|NUMBER: resume the order's build session here, by id, which finds it from any folder
  local -a f=( $BOOK/*/orders/$1.json(N) $BOOK/*/orders/*-$1.json(N) )
  f=( ${(u)f} )
  local -a keys=( ${f:t:r} )
  (( $#f )) || die "no order $1"
  (( $#f == 1 )) || die "$1 matches ${(j:, :)keys}; give the full key"
  local key=${f[1]:t:r} b=$(jq -r '.builder // ""' $f[1]) project=$(jq -r .project ${f[1]:h:h}/line.json)
  [[ -n $b ]] || die "$key has no build session on record; open it with /resume from $(wt_dir ${f[1]:h:h} $key)"
  if [[ ${2:-} == --line ]]; then print -r -- "cd ${(q)project} && oc --resume $b"; return; fi
  cd $project && source $ALIASES && oc --resume $b
}

signoff() { # KEY [answer...]: bring a dropped order back
  local f; f=$(need_order $1) || exit 1
  local key=$1; shift
  local st=$(jq -r .status $f)
  [[ $st == 86 ]] || die "$key is $st, not dropped"
  local recipe=$(jq -r .recipe $f) next=ready
  # an order intake never finished goes back to intake
  [[ $recipe == null ]] && next=new
  # bringing back an order whose PR you closed starts it over with a new PR
  local -a extra=()
  [[ $(jq -r '.reason // ""' $f) == 'PR closed without merging'* ]] && extra=(pr=)
  # what the user agreed at intake still binds the order, so their words now are added to it
  text_of "$*"
  local answer="Brought back: $REPLY" old=$(jq -r '.answer // ""' $f)
  [[ -n $old ]] && answer=$old$'\n'$answer
  order_set $key status=$next "answer=$answer" retries=0 retry_after=0 $extra
  # the scheduler never starts a catering order, so the user carries it on
  [[ $recipe == catering ]] && print -- "$key: run /kitchen cook $key in a session"
  return 0
}

# --- lines --------------------------------------------------------------------

line_add() { # PATH [--multi-repo TYPE]: register the project PATH lies in, refusing one that nests with another line's; prints its slug
  local root type= s f p
  # --workspace is the old name, for sessions that read the old skill text; delete it in January 2027
  if [[ ${2:-} == --multi-repo || ${2:-} == --workspace ]]; then
    type=${3:?TYPE}
    s=$(ws_file $type zsh) || exit 1
    root=$(zsh $s root ${1:?PATH}) || die "$1 is not in a $type multi-repo project"
    # house_rules would read the enclosing repository's branches instead of the project's own file
    git -C $root rev-parse --git-dir >/dev/null 2>&1 && die "$root is inside a git repository"
    for f in $BOOK/*/line.json(N); do
      p=$(jq -r .project $f)
      [[ $p != $root && ( $p/ == $root/* || $root/ == $p/* ) ]] && die "$root and $p, the project of line ${f:h:t}, lie one inside the other"
    done
  else
    root=$(project_root ${1:?PATH} 2>/dev/null) || die "$1 is not a git checkout"
    for f in $BOOK/*/line.json(N); do
      [[ -n $(ws_type ${f:h}) && $(jq -r .project $f) == $root ]] && die "$1 lies in $root, the multi-repo project of line ${f:h:t}, so it is never a line of its own"
    done
  fi
  ( cd $root && $TICKET provider >/dev/null ) || die "no ticket-provider config for $root; run the ticket-provider skill's setup there"
  line_write $root false $type
}

line_write() {
  local project=$1 slug=${1:t}
  if [[ -f $BOOK/$slug/line.json && $(jq -r .project $BOOK/$slug/line.json) != $project ]]; then
    slug=${project:h:t}-${project:t}
  fi
  mkdir -p $BOOK/$slug/orders $BOOK/$slug/log
  local f=$BOOK/$slug/line.json
  [[ -f $f ]] || jq -n --arg p $project --argjson paused $2 --arg w "${3:-}" \
    '{project:$p, max_cooking:2, followup_hours:6, paused:$paused} + (if $w == "" then {} else {multi_repo:$w} end)' > $f
  print -- $slug
}

line_cmd() {
  local f
  case ${1:-list} in
    add) shift; line_add "$@" ;;
    list) for f in $BOOK/*/line.json(N); do jq -r --arg s ${f:h:t} '"\($s)\t\(.project)\t\(if .paused then "paused" else "on" end)"' $f; done ;;
    get) f=$BOOK/${2:?slug}/line.json; [[ -f $f ]] || die "no line $2"; jq . $f ;;
    set)
      f=$BOOK/${2:?slug}/line.json; [[ -f $f ]] || die "no line $2"
      local kv
      for kv in "${@:3}"; do
        [[ $kv == *=* ]] || die "expected field=value, got: $kv"
        if [[ -n ${kv#*=} ]] && jq . <<< "${kv#*=}" >/dev/null 2>&1; then jq_write $f '.[$k] = $v' --arg k ${kv%%=*} --argjson v "${kv#*=}"
        else jq_write $f '.[$k] = $v' --arg k ${kv%%=*} --arg v "${kv#*=}"; fi
      done ;;
    pause|resume)
      f=$BOOK/${2:?slug}/line.json; [[ -f $f ]] || die "no line $2"
      jq_write $f '.paused = $p' --argjson p $([[ $1 == pause ]] && print true || print false) ;;
    rm) [[ -d $BOOK/${2:?slug} ]] || die "no line $2"; rm -rf $BOOK/$2 ;;
    *) die "line add|list|get|set|pause|resume|rm" ;;
  esac
}

repos_cmd() { # [VERB KEY [ARG...]]: the path of the line's multi-repo type doc, or its VERB run for the order KEY
  local dir f
  if (( $# )); then
    f=$(need_order ${2:?KEY}) || exit 1
    dir=${f:h:h}
  else
    local slug; slug=$(slug_here) || exit 1
    dir=$BOOK/$slug
  fi
  local t=$(ws_type $dir)
  [[ -n $t ]] || { (( $# )) && die "${dir:t} names no multi-repo type"; return 0; }
  (( $# )) || { ws_file $t md; return; }
  [[ $1 == path ]] && { ws_run $dir path ${3:-${f:t:r}}; return; }
  ws_run $dir $1 $f "${@:3}"
}

each_cmd() { # KEY [--changed] -- CMD...: run CMD from the top of each repo the order works in, BASE set to that repo's base and $BASE or ${BASE} in CMD replaced by it; a line with no multi-repo type runs it once, its output and exit untouched; else each run is headed with its repo and the worst exit wins
  local f; f=$(need_order ${1:?KEY}) || exit 1
  local dir=${f:h:h} changed= rows row label rdir base rc worst=0
  shift
  [[ ${1:-} == --changed ]] && { changed=1; shift; }
  [[ ${1:-} == -- && $# -gt 1 ]] || die "usage: each KEY [--changed] -- CMD..."
  shift
  if [[ -z $(ws_type $dir) ]]; then
    rdir=$(git rev-parse --show-toplevel 2>/dev/null) || die "not in a git checkout"
    base=$(order_base $f)
    base_args $base "$@"
    cd $rdir && BASE=$base "${reply[@]}"
    return
  fi
  rows=$(ws_run $dir repos $f $PWD) || exit 1
  for row in ${(f)rows}; do
    IFS=$'\x1f' read -r label rdir base <<< $row
    [[ -n $changed ]] && unchanged $rdir $base && continue
    print -r -- "== $label"
    base_args $base "$@"
    ( cd $rdir && BASE=$base "${reply[@]}" ); rc=$?
    (( rc > worst )) && worst=$rc
  done
  return $worst
}

base_args() { # BASE ARG...: sets reply to the ARGs with each $BASE and ${BASE} replaced by BASE; a longer name such as $BASEDIR stays
  local b=$1; shift
  reply=( "${@//\$\{BASE\}/$b}" )
  reply=( "${reply[@]//(#m)\$BASE[[:IDENT:]]#/${${MATCH:#\$BASE}:-$b}}" )
}

unchanged() { # DIR BASE: true only when git counts no commit past origin/BASE in the repo at DIR; a base it cannot read counts as changed
  local n
  n=$(git -C $1 rev-list --count origin/$2..HEAD 2>/dev/null) && (( n == 0 ))
}

# --- catches and promotion ------------------------------------------------------

catch_cmd() { # KEY|- TASTER CLASS NOTE [--chef]
  local key=$1 taster=$2 cls=$3 note=$4 src=line dir
  text_of "$note"; note=$REPLY
  [[ ${5:-} == --chef ]] && src=chef
  if [[ $key == - ]]; then
    local slug; slug=$(slug_here) || exit 1
    dir=$BOOK/$slug
  else
    local f; f=$(need_order $key) || exit 1
    dir=${f:h:h}
  fi
  print -r -- "$(today)	$key	$taster	$cls	${note//	/ }	$src" >> $dir/catches.tsv
  local n=$(awk -F'\t' -v c=$cls '$4 == c' $dir/catches.tsv | wc -l | tr -d ' ')
  local ticket=$(awk -F'\t' -v c=$cls '$1 == c {t = $2} END {print t}' $dir/promoted.tsv 2>/dev/null)
  print -- "count=$n"
  local due=
  if [[ -n $ticket ]]; then
    # a slip past an enforcement that shipped means it did not take
    local tf=$(order_file $ticket)
    [[ -n $tf && $(jq -r .status $tf) == done ]] && due="climb $ticket"
  elif [[ $src == chef ]] || (( n >= 2 )); then
    due=promote
  fi
  if [[ -n $due ]]; then
    awk -F'\t' -v c=$cls '$4 == c' $dir/catches.tsv
    print -- $due
    undue $dir $cls
    print -r -- "$cls	$due	$n" >> $dir/due.tsv
  fi
}

due() { # the current project's classes due an answer: class, promote or climb TICKET, how many catches, then each catch indented
  local slug; slug=$(slug_here) || exit 1
  [[ -s $BOOK/$slug/due.tsv ]] || return 0
  awk -F'\t' -v D=$BOOK/$slug/due.tsv '
    FILENAME == D { at[++n] = $1; row[$1] = $1 "  " $2 "  " $3; next }
    ($4 in row) { seen[$4] = seen[$4] "\n    " $1 "  " $2 "  " $5 }
    END { for (i = 1; i <= n; i++) print row[at[i]] seen[at[i]] }' $BOOK/$slug/due.tsv $BOOK/$slug/catches.tsv
}

undue() { # DIR CLASS: the catch-up stops listing the class as due
  [[ -f $1/due.tsv ]] || return 0
  awk -F'\t' -v c=$2 '$1 != c' $1/due.tsv > $1/due.tsv.new && mv $1/due.tsv.new $1/due.tsv
}

promoted() { # CLASS TICKET|-: a cleanup ticket is on the board, not in the book, so the line comes from the order or the current directory
  (( $# == 2 )) || die "usage: promoted CLASS TICKET|-"
  local f=$(order_file $2) dir slug
  if [[ -n $f ]]; then dir=${f:h:h}; else slug=$(slug_here) || exit 1; dir=$BOOK/$slug; fi
  [[ $2 == - ]] || print -r -- "$1	$2	$(now_iso)" >> $dir/promoted.tsv
  undue $dir $1
}

classes() { # [TASTER]: catch classes this project has seen; none when it is not registered
  local slug; slug=$(slug_here 2>/dev/null) || return 0
  [[ -f $BOOK/$slug/catches.tsv ]] || return 0
  awk -F'\t' -v t="${1:-}" 't == "" || $3 == t {print $4}' $BOOK/$slug/catches.tsv | sort -u
}

patch_id() { # BASE [REF]: the id of REF's change (default HEAD) against origin/BASE, blind to context and line numbers
  git diff -U0 origin/$1...${2:-HEAD} | git patch-id --stable | cut -d' ' -f1
}

each_repo() { # ORDER-FILE FN [ARG...]: run FN BASE [ARG...] in each repo the order works in, with REPO_LABEL set to <repo>/ and each output line prefixed with the repo's name; on a line with no type, once here with REPO_LABEL unset
  local dir=${1:h:h} rows row label rdir base rc=0
  if [[ -z $(ws_type $dir) ]]; then $2 $(order_base $1) "${@:3}"; return; fi
  rows=$(ws_run $dir repos $1 $PWD) || return 1
  for row in ${(f)rows}; do
    IFS=$'\x1f' read -r label rdir base <<< $row
    ( cd $rdir && REPO_LABEL=$label/ $2 $base "${@:3}" ) | sed "s|^|$label: |" || rc=1
  done
  return $rc
}

change_id() { # ORDER-FILE [REF]: one id for the order's change; a lone repo's is its patch id and never fails, a multi-repo project's hashes every repo's and fails when one cannot be read
  if [[ -z $(ws_type ${1:h:h}) ]]; then
    patch_id $(order_base $1) ${2:-}
    return 0
  fi
  local r; r=$(each_repo $1 patch_id ${2:-}) || return 1
  print -r -- $r | git hash-object --stdin
}

head_sha() { git rev-parse HEAD; }
merge_base_sha() { git merge-base HEAD origin/$1; }
fetch_base() { git fetch -q origin $1 2>/dev/null; }

rebase_needed() { # BASE: prints rebase when the base moved a check, or the branch no longer merges cleanly with it
  fetch_base $1
  local mb=$(merge_base_sha $1) moved
  [[ $mb == $(git rev-parse origin/$1) ]] && return 0
  moved=$(git diff --name-only $mb origin/$1)
  # no grep -q: under pipefail it fails the pipe by quitting while print still writes a long list
  if print -r -- $moved | LC_ALL=C grep -E "$CHECK_PATHS" >/dev/null || ! git merge-tree --write-tree origin/$1 HEAD >/dev/null 2>&1; then print -- rebase; fi
}

merge_check_needed() { # BASE CHECKED: prints merge-check when the base moved past this branch's merge base and CHECKED, the order's merge_checked, lacks this base tip and head
  local tip=$(git rev-parse origin/$1)
  [[ $(merge_base_sha $1) == $tip ]] && return 0
  [[ " $2 " == *" $tip:$(git rev-parse HEAD) "* ]] || print -- merge-check
}

merge_check_in() { # BASE CMD...: run CMD in a scratch worktree at HEAD with origin/BASE merged in, PR_HEAD and BASE_TIP set, its output on stderr; prints the base tip and head it passed on, and removes the worktree whatever the result
  local base=$1 tip head scratch rc
  shift
  fetch_base $base
  tip=$(git rev-parse origin/$base) head=$(git rev-parse HEAD)
  scratch=$(mktemp -d "${${TMPDIR:-/tmp}%/}/kitchen-merge-check.XXXXXX") || return 1
  git worktree add -q --detach $scratch $head >&2 || { rmdir $scratch; return 1 }
  git -C $scratch -c user.name=kitchen -c user.email=kitchen@localhost -c commit.gpgsign=false merge -q --no-ff --no-edit $tip >&2 &&
    ( cd $scratch && export PR_HEAD=$head BASE_TIP=$tip && "$@" >&2 )
  rc=$?
  git worktree remove --force $scratch >/dev/null 2>&1 || { rm -rf $scratch; git worktree prune; }
  (( rc )) && return $rc
  print -- $tip:$head
}

merge_check() { # KEY -- CMD...: run CMD on the change merged with the base in each repo of the order; once every repo passes, record the base tips and heads it passed on as the order's merge_checked
  local f; f=$(need_order ${1:?KEY}) || exit 1
  local key=$1 pairs; local -a rows
  shift
  [[ ${1:-} == -- && $# -gt 1 ]] || die "usage: merge-check KEY -- CMD..."
  shift
  pairs=$(each_repo $f merge_check_in "$@") || exit 1
  rows=( ${(f)pairs} ); rows=( ${rows#*: } )
  order_set $key "merge_checked=${(j: :)rows}"
}

risk() { # BASE: why this checkout's change needs the user's eyes, one reason per line
  local files=$(git diff --name-only origin/$1...HEAD) extra rules=$(house_rules $(project_root) $1)
  extra=$(review_paths "$rules")
  {
    # a row kitchen cannot read may be the one that should hold this change, so it holds every change until fixed
    [[ -n $(house_problems "$rules" | grep -v '^lack ') ]] && print -- "project rule: a Critical paths row kitchen cannot read; kitchen.zsh house names it"
    [[ -n $extra ]] && print -r -- $files | grep -E "$extra" | sed 's/^/project rule: /'
    print -r -- $files | LC_ALL=C grep -E "$CHECK_PATHS" | sed 's/^/changes a check: /'
    git diff --name-only --diff-filter=D origin/$1...HEAD | grep -iE '(^|/)(tests?|specs?|__tests__)/|[._-](test|spec)\.' | sed 's/^/deletes a test: /'
    git diff -U0 origin/$1...HEAD | grep -E '^\+[^+]' | grep -E "$SKIP_LINES" | sed 's/^+[[:space:]]*/silences a check: /'
  } | head -5
}

flag_review() { # KEY REASON...: flag the order for the user's review; a reason it already carries (a call decided alone) stays, each new one joins once
  local f; f=$(need_order $1) || exit 1
  local key=$1 had=$(jq -r 'if .review then .review_why // "" else "" end' $f) r
  shift
  for r in $@; do [[ $had == *"$r"* ]] || had=${had:+$had; }$r; done
  order_set $key review=true "review_why=$had"
}

# A phased order opens one PR per phase together and merges them in order, each later one once its phase's check
# passes. Its phases field lists them in merge order, each {branch, repo (in a project of several repos), check, pr, merged}.

next_phase() { # ORDER-FILE: the index of the order's first unmerged phase; empty when it has none left
  jq -r '(.phases // []) | to_entries | map(select((.value.merged // false) | not)) | .[0].key // empty' $1
}

current_pr() { # ORDER-FILE: the PR the order merges next: its first unmerged phase's, else its own
  jq -r '((.phases // []) | map(select((.merged // false) | not)) | .[0].pr // empty) // .pr // empty' $1
}

rest_patch() { # BASE K PHASES [REF]: this repo's patch id once the order's first K phases merged, its change past the last of them here; fails while that branch is missing
  # a row of a worktree a phase names is labelled <repo>@<worktree>, and a phase there matches only its rows
  local from=$(jq -r --argjson k $2 --arg r "${${REPO_LABEL:-}%/}" '($r | split("@")) as $l
    | [.[:$k][] | select(((.repo // "") == "" or .repo == $l[0]) and (.worktree // "") == ($l[1] // "")) | .branch] | last // ""' <<< $3)
  if [[ -n $from ]]; then git rev-parse -q --verify "$from^{commit}" > /dev/null || return 1; else from=origin/$1; fi
  git diff -U0 $from...${4:-HEAD} | git patch-id --stable | cut -d' ' -f1
}

phase_ids() { # ORDER-FILE: the change's id, then the id of what is left once each earlier phase merged; stops at a phase branch it cannot read
  local f=$1 phases=$(jq -c '.phases // []' $1) n k r
  change_id $f || return 1
  n=$(jq length <<< $phases)
  for (( k = 1; k < n; k++ )); do
    if [[ -z $(ws_type ${f:h:h}) ]]; then
      r=$(rest_patch $(order_base $f) $k "$phases") || return 0
    else
      r=$(each_repo $f rest_patch $k "$phases") || return 0
      r=$(print -r -- $r | git hash-object --stdin)
    fi
    print -- $r
  done
}

covers() { # IDS ID: a recorded id, or a phased order's list of them, holds ID
  [[ " $1 " == *" $2 "* ]]
}

widen() { # ORDER-FILE NOW: before a phased order's first merge, each id that holds the whole change also holds what is left after each earlier phase merges, so a clean merge keeps the gate, the verdict, and the approval
  [[ $(next_phase $1) == 0 ]] || return 0
  local ids field key=$(jq -r .key $1)
  ids=$(phase_ids $1) || return 0
  ids=${(j: :)${(f)ids}}
  [[ $ids == *' '* ]] || return 0
  for field in gated verdict_patch approved; do
    [[ $(jq -r --arg f $field '.[$f] // ""' $1) == $2 ]] && order_set $key "$field=$ids"
  done
  return 0
}

check_passes() { # DIR CMD: CMD exits 0 in DIR within two minutes; one that hangs has not passed yet
  ( cd $1 && exec bash -c "$2" ) < /dev/null > /dev/null 2>&1 &
  local pid=$! i
  for (( i = 0; i < 120; i++ )); do
    kill -0 $pid 2>/dev/null || { wait $pid; return; }
    sleep 1
  done
  kill_tree TERM $pid
  return 1
}

sample() { # KEY: what this PR needs before it merges, run from its worktree: rebase, regate, fix, verify, review, merge-check, or no
  local f; f=$(need_order $1) || exit 1
  local now
  # with the order's commits undone for the user's review, no repo's HEAD holds the change until approve commits it
  [[ -n $(jq -r '.review_head // ""' $f) ]] && { print -- review; return 0; }
  [[ -n $(each_repo $f rebase_needed) ]] && { print -- rebase; return 0; }
  now=$(change_id $f) || exit 1
  widen $f $now
  covers "$(jq -r '.gated // ""' $f)" $now || { print -- regate; return 0; }
  # a verdict holds while the change is the one it checked; only a session that did not write the change gives one
  if covers "$(jq -r '.verdict_patch // ""' $f)" $now; then
    [[ $(jq -r '.verdict // ""' $f) == (FAIL|PASS+NOTES) ]] && { print -- fix; return 0; }
  else
    print -- verify; return 0
  fi
  local -a why=( ${(f)"$(each_repo $f risk)"} )
  local judged=$(jq -r '.verdict_review // ""' $f)
  [[ -n $judged ]] && why+=("judged: $judged")
  [[ $(jq -r "$WORKTREE_REVIEW" $f) == true ]] && why+=("co-write: you review the whole change in its worktree")
  (( $#why )) && flag_review $1 $why
  # the user's approval holds while the change is the one they approved
  ! covers "$(jq -r '.approved // ""' $f)" $now && [[ $(jq -r .review $f) == true ]] && { print -- review; return 0; }
  # last, so the check runs right before the merge and not while the PR waits on anything else
  [[ -n $(each_repo $f merge_check_needed "$(jq -r '.merge_checked // ""' $f)") ]] && { print -- merge-check; return 0; }
  # a later phase merges only once the outside step its check names has happened; the scheduler runs it until then
  local i=$(next_phase $f) check
  if [[ -n $i ]] && (( i > 0 )); then
    check=$(jq -r --argjson i $i '.phases[$i].check // ""' $f)
    if [[ -n $check ]] && ! check_passes $PWD "$check"; then order_set $1 gate_wait=$i; print -- wait; return 0; fi
  fi
  [[ -z $(jq -r '.gate_wait // ""' $f) ]] || order_set $1 gate_wait=
  print -- no
}

order_next() { # [MODE]: key of the current project's oldest ticket draft, else its oldest ready co-write or guided order, or of MODE, by when it became ready
  [[ -z ${1:-} || $1 == (co-write|guided) ]] || die "next takes co-write, guided, or no mode, not $1"
  local slug; slug=$(slug_here) || exit 1
  # the user starts a catering order with take, an order waits until every order in its after list is done,
  # and the session working a ticket takes its other orders, so one whose ticket has another order in progress is skipped
  local key=$(orders_json $slug | jq -r --arg m "${1:-}" "$TICKET_OF"'
    (map(select(.status == "done")) | map(.key)) as $done
    | (map(select(.status == "cooking" or .status == "pr-open") | ticket_of)) as $busy
    | map(select(.status == "ready" and .pid == 0 and .recipe != "catering"
        and ((.mode // "co-write") as $o | if $m == "" then $o == "co-write" or $o == "guided" else $o == $m and .recipe != "ticket-draft" end)
        and (((.after // []) - $done) | length) == 0
        and (ticket_of as $t | $busy | any(. == $t) | not)))
    | sort_by(.recipe != "ticket-draft", .ready_at // .created) | .[0].key // empty')
  [[ -n $key ]] || die "no ready ${1:+$1 }order in $slug"
  print -- $key
}

draft() { # KEY TITLE TEXT: queue a fix KEY's branch could not take as a ticket draft; the user settles it with next, and the scheduler never starts one
  local f; f=$(need_order $1) || exit 1
  local key=$(jq -r .key $f) title text n=1
  text_of "${2:?TITLE}"; title=$REPLY
  text_of "${3:?TEXT}"; text=$REPLY
  refuse_dying ${f:h:h} $key "title=$title" "text=$text"
  while [[ -n $(order_file $key-draft$n) ]]; do n=$(( n + 1 )); done
  # the user settles a draft in their session, so it is guided whatever the project has unlocked
  MODE_FORCE=1 order_new ${f:h:h:t} $key-draft$n status=ready recipe=ticket-draft mode=guided "found_in=$key" "summary=$title" "intent=$text" || exit 1
  print -- $key-draft$n
}

filed() { # KEY TICKET WHY: a follow-up ticket filed for the order
  local f; f=$(need_order $1) || exit 1
  local why; text_of "${3:?why}"; why=$REPLY
  jq_write $f '.filed = ((.filed // []) + [{at: $t, ticket: $k, why: $w}]) | .updated = $t' \
    --arg t "$(now_iso)" --arg k "${2:?TICKET}" --arg w "$why"
}

code_on_path() { # puts VS Code's code command on PATH when it is missing, from the app in ~/Applications or /Applications
  (( $+commands[code] )) && return
  local app='Applications/Visual Studio Code.app/Contents/Resources/app/bin' bin
  for bin in $HOME/$app /$app; do
    [[ -x $bin/code ]] && { path=($bin $path); return; }
  done
  die "VS Code's code command is not on PATH, and no Visual Studio Code.app is in ~/Applications or /Applications"
}

undo_commits() { # BASE: move the branch back to its merge base with origin/BASE, leaving its change unstaged and new files untracked; prints the head it moved from, nothing when no commit was past the base
  unchanged . $1 && return 0
  local head=$(git rev-parse HEAD) mb
  mb=$(git merge-base HEAD origin/$1) && git reset -q $mb || return 1
  print -- $head
}

review_tip() { # HEADS: this repo's row of review_head, the head handoff undid here; a lone repo's is the whole field
  if [[ -n ${REPO_LABEL:-} ]]; then print -r -- $1 | sed -n "s|^${REPO_LABEL%/}: ||p"; else print -r -- $1; fi
}

review_left() { # BASE HEADS: what keeps this repo's review from ending, one line each: a commit since handoff, or a change the user has not staged
  unchanged . $1 || print -- "a commit since handoff undid the order's; kitchen.zsh handoff again puts it back among the unstaged changes"
  if [[ -z $(review_tip "$2") ]]; then
    [[ -z $(git status --porcelain) ]] || print -- "changed, though handoff undid no commit here to take the message from"
  else
    git status --porcelain --untracked-files=all | grep -v '^. ' | cut -c4- | sed 's/^/not staged: /'
  fi
  return 0
}

recommit() { # BASE HEADS: commit what the user staged, with the message of the oldest commit handoff undid, the PR's one commit open a PR folded
  local tip=$(review_tip "$2"); local -a undone
  [[ -n $tip ]] || return 0
  git diff --cached --quiet && return 0
  undone=( $(git rev-list --reverse HEAD..$tip) )
  # a hook could rewrite what the user staged; the Gate checks the change once it differs from the gated one
  git commit -q --no-verify -C $undone[1]
}

handoff() { # KEY: open the co-write order's worktree in a new VS Code window; in a multi-repo project, one window of a workspace file with a folder per repo
  local f; f=$(need_order ${1:?KEY}) || exit 1
  local slug; slug=$(slug_here) || exit 1
  [[ ${f:h:h:t} == $slug ]] || die "$1 is not an order of $slug"
  [[ $(jq -r '.mode // ""' $f) == co-write ]] || die "$1 is not a co-write order"
  local wt=$(wt_dir ${f:h:h} $1) dirs=() rows row label rdir base undone had rc target
  [[ -d $wt ]] || die "no worktree at $wt"
  code_on_path
  if [[ $(jq -r "$WORKTREE_REVIEW and (.pr // \"\") != \"\"" $f) == true ]]; then
    undone=$(cd $wt && each_repo $f undo_commits); rc=$?
    # a repo undone before keeps the head it recorded, the PR's commit, whatever a later commit added
    had=$(jq -r '.review_head // ""' $f)
    if [[ -z $(ws_type ${f:h:h}) ]]; then had=${had:-$undone}
    else for row in ${(f)undone}; do [[ $'\n'$had == *$'\n'"${row%%: *}: "* ]] || had=${had:+$had$'\n'}$row; done; fi
    [[ -n $had ]] && order_set $1 "review_head=$had"
    (( ! rc )) || die "could not undo the order's commits in every repo; kitchen.zsh handoff $1 again carries on"
  fi
  target=$wt
  if [[ -n $(ws_type ${f:h:h}) ]]; then
    rows=$(ws_run ${f:h:h} repos $f $wt) || exit 1
    for row in ${(f)rows}; do IFS=$'\x1f' read -r label rdir base <<< $row; dirs+=(${rdir#$wt/}); done
    # Source Control finds a repo at most one folder below a workspace folder, and a type's repos can sit two below the worktree root, so each repo is a folder of its own
    target=$wt/$1.code-workspace
    jq -n '{folders: ($ARGS.positional | map({path: .}))}' --args $dirs > $target || die "could not write $target"
  fi
  code -n $target < /dev/null || die "could not open $target with code"
  print -- "opened $target in a new VS Code window"
}

stage() { # KEY: the catering deployment's PR as staged changes in its own review worktree, opened in VS Code
  local f; f=$(need_order ${1:?KEY}) || exit 1
  [[ -n $(jq -r '.catering // ""' $f) ]] || die "$1 is not a catering deployment"
  [[ $(jq -r '.mode // ""' $f) != auto ]] || die "$1 is auto, so the user reviews it on its PR: $(jq -r '.pr // "none yet"' $f)"
  [[ -z $(ws_type ${f:h:h}) ]] || die "stage does not support a multi-repo project"
  # the session reviewing it holds the order as cooking, so the recorded PR is the test
  [[ -n $(jq -r '.pr // ""' $f) ]] || die "$1 has no PR to stage"
  local key=$(jq -r .key $f) project=$(jq -r .project ${f:h:h}/line.json) base=$(order_base $f)
  local wt=$project/.claude/worktrees/$key rv=$project/.claude/worktrees/review-$key
  [[ -d $wt ]] || die "no worktree at $wt"
  code_on_path
  local head=$(git -C $wt rev-parse HEAD) mb
  git -C $wt fetch -q origin $base 2>/dev/null
  mb=$(git -C $wt merge-base $head origin/$base) || die "no merge base of $key and origin/$base"
  # a second run rebuilds the review from the PR's current head
  [[ -d $rv ]] && { git -C $project worktree remove --force $rv >/dev/null 2>&1 || die "could not remove $rv"; }
  git -C $project worktree add -q --detach $rv $head >/dev/null 2>&1 || die "could not add the review worktree $rv"
  git -C $rv reset -q --soft $mb || die "could not stage the change in $rv"
  code -n $rv < /dev/null || die "could not open $rv with code; the review worktree stays"
  local n=$(git -C $rv diff --cached --name-only | wc -l)
  print -- "staged $key in $rv: ${n// /} files changed"
}

baseline() { # KEY|- [--done]: hold the project's base worktree for KEY, checked out at the tip of KEY's base, and print its path; --done frees it
  local key=${1:?KEY} slug dir project base lock bt holder f waited=0
  [[ -z ${2:-} || $2 == --done ]] || die "usage: kitchen baseline KEY|- [--done]"
  slug=$(slug_here) || exit 1
  dir=$BOOK/$slug lock=$BOOK/$slug/.baseline.lock
  [[ -z $(ws_type $dir) ]] || die "baseline does not support a multi-repo project"
  if [[ -n ${2:-} ]]; then
    [[ $(cat $lock/key 2>/dev/null) == $key ]] && rm -rf $lock
    return 0
  fi
  project=$(jq -r .project $dir/line.json)
  if [[ $key == - ]]; then base=$(base_of $project); else f=$(need_order $key) || exit 1; base=$(order_base $f); fi
  until mkdir $lock 2>/dev/null; do
    holder=$(cat $lock/key 2>/dev/null)
    [[ $holder == $key ]] && break
    if [[ -n $(find $lock -maxdepth 0 -mmin +$BASELINE_HOLD_MINUTES 2>/dev/null) ]]; then rm -rf $lock; continue; fi
    (( waited < BASELINE_WAIT )) || die "the base worktree is held by ${holder:-another order}; run this again"
    sleep 10; waited=$(( waited + 10 ))
  done
  print -r -- $key > $lock/key
  touch $lock
  bt=$project/.claude/worktrees/base
  # the base worktree holds nothing of its own, so a checkout may discard what a launch left in tracked files
  if ! git -C $project fetch -q origin $base 2>/dev/null ||
    ! { [[ -d $bt ]] && git -C $bt checkout -q -f --detach origin/$base 2>/dev/null ||
      git -C $project worktree add -q --detach $bt origin/$base >/dev/null 2>&1; }; then
    rm -rf $lock
    die "could not check out origin/$base in $bt"
  fi
  print -- $bt
}

order_cmd() {
  local f id
  case ${1:-} in
    get) f=$(need_order ${2:?KEY}) || exit 1; cat $f ;;
    new) shift; local slug; slug=$(slug_here) || exit 1; refuse_dying $BOOK/$slug "$@"; order_new $slug "$@" ;;
    ticket) f=$(need_order ${2:?KEY}) || exit 1; order_ticket $f ;;
    set) f=$(need_order ${2:?KEY}) || exit 1; refuse_dying ${f:h:h} "${@:2}"; order_set "${@:2}" ;;
    claim) claim ${2:?KEY} ;;
    next) order_next ${2:-} ;;
    base) if [[ ${2:?KEY} == - ]]; then base_of "$(git rev-parse --show-toplevel)"; else f=$(need_order $2) || exit 1; order_base $f; fi ;;
    pr) f=$(need_order ${2:?KEY}) || exit 1
        [[ $(jq -r .status $f) == 86 ]] && die "$2 was dropped"
        local state seen=() cur
        order_set $2 "pr=${3:?url}"
        # a phased order's scheduler watches the PR it merges next
        cur=$(current_pr $f)
        state=$(pr_state $(jq -r .project ${f:h:h}/line.json) $cur)
        [[ $state == *$'\t'* ]] && seen=("pr_seen=${state#*$'\t'}")
        order_set $2 status=pr-open handed=$EPOCHSECONDS "${seen[@]}" ;;
    merged) f=$(need_order ${2:?KEY}) || exit 1
        local i=$(next_phase $f) n url state
        n=$(jq -r '(.phases // []) | length' $f)
        [[ -n $i ]] && (( i < n - 1 )) || die "$2 has no earlier phase left to merge; the last one's merge closes it with kitchen.zsh order close $2"
        url=$(jq -r --argjson i $i '.phases[$i].pr // ""' $f)
        [[ -n $url ]] || die "phase $(( i + 1 )) of $2 has no PR"
        state=$(pr_state $(jq -r .project ${f:h:h}/line.json) $url)
        [[ ${state%%$'\t'*} == (MERGED|UNSUPPORTED) ]] || die "phase $(( i + 1 )) of $2 has not merged: $url"
        jq_write $f '.phases[$i].merged = true | .pr_seen = "" | .followed = 0 | .updated = $t' --argjson i $i --arg t "$(now_iso)"
        print -- "$2: phase $(( i + 1 )) merged; move the rest onto the base, push, and ask kitchen.zsh sample $2 again" ;;
    gated) f=$(need_order ${2:?KEY}) || exit 1; id=$(change_id $f) || exit 1
        order_set $2 "gated=$id" "gated_head=$(each_repo $f head_sha)" "gated_base=$(each_repo $f merge_base_sha)" ;;
    approve) f=$(need_order ${2:?KEY}) || exit 1
        [[ ${3:?commit} == HEAD || -z $(ws_type ${f:h:h}) ]] || die "a multi-repo project approves only HEAD, each repo's current head: kitchen.zsh order approve $2 HEAD"
        local heads=$(jq -r '.review_head // ""' $f) left
        if [[ -n $heads ]]; then
          # the user staging every file is their review done, so only a fully staged change is committed
          [[ $3 == HEAD ]] || die "$2's commits are undone for the user's review: kitchen.zsh order approve $2 HEAD commits what they staged"
          cd $(wt_dir ${f:h:h} $2) || exit 1
          left=$(each_repo $f review_left "$heads") || exit 1
          [[ -z $left ]] || die "the review of $2 is not done; stage each file once it is reviewed:"$'\n'"$left"
          each_repo $f recommit "$heads" || die "could not commit what the user staged in every repo"
        fi
        id=$(change_id $f $3) || exit 1
        order_set $2 "approved=$id" review_head= ;;
    verify) f=$(need_order ${2:?KEY}) || exit 1
        [[ -n $(jq -r '.pr // ""' $f) ]] || die "$2 has no PR; run kitchen.zsh order pr first"
        order_set $2 status=pr-open verify=true handed=$EPOCHSECONDS ;;
    verdict) f=$(need_order ${2:?KEY}) || exit 1
        [[ ${3:-} == (PASS|PASS+NOTES|FAIL) ]] || die "verdict is PASS, PASS+NOTES, or FAIL"
        each_repo $f fetch_base
        id=$(change_id $f) || exit 1
        local fails=$(jq -r '.verify_fails // 0' $f)
        [[ $3 == (FAIL|PASS+NOTES) ]] && fails=$(( fails + 1 ))
        # pr_seen and followed clear so the scheduler wakes a session to act on the verdict
        order_set $2 "verdict=$3" "verdict_notes=${4:?notes}" "verdict_review=${(j:; :)@[5,-1]}" "verdict_patch=$id" \
          "verdict_head=$(each_repo $f head_sha)" verify=false verify_fails=$fails verified_at=$EPOCHSECONDS pr_seen= followed=0
        print -- "verdict=$3 fails=$fails" ;;
    close) close_order ${2:?KEY} ;;
    list) order_list ${2:-} ;;
    transcript) transcript ${2:?KEY} ${3:-} ;;
    *) die "order get|new|ticket|set|claim|next|base|pr|merged|verify|verdict|gated|approve|close|list|transcript" ;;
  esac
}

# --- worktrees ------------------------------------------------------------------

notice() { # DIR TEXT: a line for the user's next catch-up
  print -r -- "$(now_iso)	${2//	/ }" >> $1/notices.tsv
}

run_teardown() { # DIR WORKTREE: run what the worktree's sessions recorded to undo, before it goes
  [[ -f $2/.claude-artifacts/teardown.sh ]] || return 0
  ( cd $2 && bash .claude-artifacts/teardown.sh < /dev/null ) >> $1/log/teardown.log 2>&1 && return 0
  notice $1 "teardown failed in ${2:t}; see $1/log/teardown.log"
}

land_worktree() { # PROJECT WORKTREE DRY DIR MERGED BASE: remove a closed order's worktree; else say why it stays
  local project=$1 wt=$2 dry=$3 dir=$4 merged=$5 base=$6 l
  local branch=$(git -C $wt branch --show-current 2>/dev/null)
  if [[ -z $branch ]]; then print -- "  kept ${wt:t}: detached or broken"; return 1; fi
  if [[ -n $(git -C $wt status --porcelain 2>/dev/null) ]]; then print -- "  kept ${wt:t}: uncommitted changes"; return 1; fi
  if [[ -z $merged ]]; then
    # a dropped order's work stays while its branch changes anything the base lacks
    git -C $project fetch -q origin $base 2>/dev/null
    if ! git -C $project diff --quiet origin/$base...$branch 2>/dev/null; then
      print -- "  kept ${wt:t}: dropped with changes not in $base"
      return 1
    fi
  fi
  if [[ -n $dry ]]; then print -- "  would remove ${wt:t} ($branch)"; return 0; fi
  run_teardown $dir $wt
  # a test the run timed out can leave its child looping after the worktree is gone
  reap_orphans $wt
  git -C $project worktree remove --force $wt >/dev/null 2>&1
  git -C $project branch -D $branch >/dev/null 2>&1
  [[ -n $(git -C $project ls-remote --heads origin $branch 2>/dev/null) ]] && git -C $project push -q origin --delete $branch >/dev/null 2>&1
  print -- "  removed ${wt:t} ($branch)"
}

wt_dir() {
  if [[ -n $(ws_type $1) ]]; then ws_run $1 path $2; else print -- $(jq -r .project $1/line.json)/.claude/worktrees/$2; fi
}

land_ws() { # LINE-DIR KEY MERGED DRY: a multi-repo project's closed order: each repo's worktree lands as a lone repo's does, then the type removes what is left of each worktree the order works in
  local dir=$1 key=$2 merged=$3 dry=$4 rows= row label wt base common kept= wd=$(wt_dir $1 $2) n vd
  local -a names=( ${(f)"$(ws_run $dir names $dir/orders/$key.json 2>/dev/null)"} )
  (( $#names )) || names=($key)
  if [[ -d $wd ]] && ! rows=$(ws_run $dir repos $dir/orders/$key.json $wd); then print -- "  kept $key: its repos could not be listed"; kept=1; fi
  for row in ${(f)rows}; do
    IFS=$'\x1f' read -r label wt base <<< $row
    common=$(git -C $wt rev-parse --path-format=absolute --git-common-dir)
    land_worktree ${common:h} $wt "$dry" $dir "$merged" $base || kept=1
  done
  if [[ -z $kept && -z $dry ]]; then
    for n in $names; do [[ -d $(wt_dir $dir $n) ]] && ws_run $dir remove $n && print -- "  removed $n"; done
  fi
  for n in $names; do
    vd=$(wt_dir $dir verify-$n)
    [[ -d $vd ]] || continue
    if [[ -n $dry ]]; then print -- "  would remove verify-$n"; continue; fi
    for wt in $vd/src/*(/N); do run_teardown $dir $wt; done
    reap_orphans $vd
    ws_run $dir remove verify-$n && print -- "  removed verify-$n"
  done
  return 0
}

land_order() { # PROJECT DIR KEY EPIC STATUS DRY: remove the worktrees of a closed order
  local project=$1 dir=$2 key=$3 epic=$4 merged= wt
  [[ $5 == done ]] && merged=1
  mkdir -p $dir/log
  [[ -z $(ws_type $dir) ]] || { land_ws $dir $key "$merged" "$6"; return 0; }
  for wt in $project/.claude/worktrees/$key(N/); do
    land_worktree $project $wt "$6" $dir "$merged" $(order_base $dir/orders/$key.json)
  done
  # a verify or staged review checkout is detached and holds nothing of its own
  for wt in $project/.claude/worktrees/{verify,review}-$key(N/); do
    if [[ -n $6 ]]; then print -- "  would remove ${wt:t}"
    else
      run_teardown $dir $wt
      reap_orphans $wt
      git -C $project worktree remove --force $wt >/dev/null 2>&1 && print -- "  removed ${wt:t}"
    fi
  done
  return 0
}

prune() { # [--dry-run]: remove the worktrees of every closed order no session holds
  local dry=${1:-} line slug project typed key epic st US=$'\x1f'
  for line in $BOOK/*/line.json(N); do
    slug=${line:h:t}
    print -- $slug
    project=$(jq -r .project $line)
    typed=$(ws_type ${line:h})
    orders_json $slug | jq -r --arg us $US '.[] | select((.status == "done" or .status == "86") and .pid == 0) | [.key, (.epic // .key), .status] | join($us)' |
      while IFS=$US read -r key epic st; do
        if [[ -z $typed ]]; then
          [[ -d $project/.claude/worktrees/$key || -d $project/.claude/worktrees/verify-$key || -d $project/.claude/worktrees/review-$key ]] || continue
        else
          [[ -d $(wt_dir ${line:h} $key) || -d $(wt_dir ${line:h} verify-$key) || -d $(wt_dir ${line:h} review-$key) ]] || continue
        fi
        land_order $project ${line:h} $key $epic $st "$dry" < /dev/null
      done
    [[ -n $dry ]] || today > ${line:h}/.pruned
  done
}

# --- the scheduler --------------------------------------------------------------

new_uuid() { # sets REPLY to a random version-4 UUID, made without a process
  printf -v REPLY '%04x%04x-%04x-4%03x-%04x-%04x%04x%04x' $RANDOM $RANDOM $RANDOM $(( RANDOM & 0xfff )) \
    $(( (RANDOM & 0x3fff) | 0x8000 )) $RANDOM $RANDOM $RANDOM
}

fire() { # SLUG KEY PHASE STATUS DRY: start a headless session for an order
  local slug=$1 key=$2 phase=$3 st=$4 dry=$5 dir=$BOOK/$1
  local cmd=$phase
  [[ $phase == follow ]] && cmd=cook
  [[ $phase == verify ]] && cmd='taste verify'
  if [[ -n $dry ]]; then print -- "$slug: would $phase $key"; return; fi
  local of=$(order_file $key)
  (( $(jq -r '.pid // 0' $of) == 0 )) || return 0  # a session claimed it since this pass read the book
  local project=$(jq -r .project $dir/line.json)
  # a retry after a tool error or a stall runs on the model stopped() picked; any other session inherits the user's
  local model=$(jq -r '.model // ""' $of)
  local logf=$dir/log/$key.$phase.$(strftime '%Y%m%d-%H%M%S' $EPOCHSECONDS).log
  local -a extra=()
  [[ -n $model ]] && extra=(--model $model)
  mkdir -p $dir/log
  new_uuid; local sid=$REPLY
  # a follow-up resumes the build session of an order the scheduler built; for any other order that session is the user's own conversation
  local -a sess=(--session-id $sid) builder=() bt=()
  local built=$([[ $(jq -r '.mode // ""' $of) == auto ]] && print 1)
  if [[ $phase == follow && -n $built ]]; then
    local b=$(jq -r '.builder // ""' $of)
    [[ -n $b && $(jq -r '.retry_cause // ""' $of) != context ]] && bt=( $HOME/.claude*/projects/*/$b.jsonl(N) )
    (( $#bt )) && sid=$b sess=(--resume $b)
  fi
  if [[ $phase == (cook|follow) && $sess[1] == --session-id ]]; then sess+=(--name $key); [[ -n $built ]] && builder=(builder=$sid); fi
  # the goal keeps the session going until it leaves the mark reap() reads as finished
  local met
  case $phase in
    cook) met="kitchen.zsh order get $key prints a status other than cooking" ;;
    follow) met="the session ran kitchen.zsh order pr, order verify, or order close for $key" ;;
    verify) met="kitchen.zsh order verdict $key printed a verdict" ;;
  esac
  # print mode stops background agents 10 minutes after the main loop goes idle; reap() is the limit instead
  ( cd $project && source $ALIASES && CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0 oc -p "/goal Run /kitchen $cmd $key and follow it to its end. The goal is met when $met, or when its claim of $key was refused." $sess $extra < /dev/null ) > $logf 2>&1 &!
  order_set $key status=$st pid=$! phase=$phase "log=$logf" "session=$sid" started=$EPOCHSECONDS stop_cause= stop_at=0 held_by= $builder
  log "$slug: $phase $key"
}

pr_state() { # PROJECT URL: "<OPEN|MERGED|CLOSED>\t<updated>|<approvals>", UNSUPPORTED for a host it cannot read, empty when the read failed
  case $2 in
    https://github.com/*)
      ( cd $1 && gh pr view $2 --json state,updatedAt,reviewDecision --jq '[.state, .updatedAt + "|" + (.reviewDecision // "")] | @tsv' < /dev/null 2>/dev/null ) ;;
    https://bitbucket.org/*)
      local ws=${${2#https://bitbucket.org/}%%/*} id=${${2##*/pull-requests/}%%/*}
      ( cd $1 && bb pr get $id -o json --profile $ws < /dev/null 2>/dev/null ) \
        | jq -r '[(if .state == "DECLINED" or .state == "SUPERSEDED" then "CLOSED" else .state end),
                  ((.updated_on // "") + "|" + ([.participants[]? | select(.approved) | .user.uuid // .user.account_id // ""] | sort | join(",")))] | @tsv' 2>/dev/null ;;
    https://code.amazon.com/reviews/CR-*)
      # the CR page's own JSON, read with the Midway cookie, per git-provider's crux mode (Get PR); an expired cookie reads as a failed read
      local cr=${${2#https://code.amazon.com/reviews/}%%/*}
      curl -sfL --max-time 30 --cookie $HOME/.midway/cookie -H 'Accept: application/json' "https://code.amazon.com/reviews/$cr.json" < /dev/null 2>/dev/null \
        | jq -r '.revision.cr_revision | [(if .status == "SHIPPED" then "MERGED" elif (.status | test("DISCARD|CANCEL|CLOSE|ABANDON")) then "CLOSED" else "OPEN" end),
                  ((.last_updated_at // "" | tostring) + "|" + ((.approved_by // []) | sort | join(",")))] | @tsv' 2>/dev/null ;;
    *) print -- UNSUPPORTED ;;
  esac
}

kill_tree() { # SIGNAL PID...: signal each process and everything under it, from one ps snapshot
  proc_table
  local -a tree=(${@:2}); local i=1 c
  (( $#tree )) || return 0
  while (( i <= $#tree )); do
    for c in ${(k)PROC_PARENT[(R)$tree[i]]}; do tree+=($c); done
    (( i++ ))
  done
  kill -$1 $tree 2>/dev/null
}

reap_orphans() { # DIR: kill every orphan working under DIR, and everything under it
  proc_table
  local l pid
  local -a orphans
  for l in ${(f)"$(lsof -d cwd -Fpn 2>/dev/null)"}; do
    case $l in
      p*) pid=${l#p} ;;
      n*) [[ ${PROC_PARENT[$pid]:-} == 1 && ${l#n} == $1(|/*) ]] && orphans+=($pid) ;;
    esac
  done
  kill_tree KILL $orphans
}

stop_cause() { # LOG: why a session ended early, read from the end of its log
  [[ -f $1 ]] || { print -- unknown; return; }
  local -a lines=( "${(@f)$(<$1)}" )
  lines=( "${(@)lines[$(( $#lines > 40 ? $#lines - 39 : 1 )),-1]}" )
  local l
  # a limit stop is never counted as a retry, so only the CLI's own line names one, never a session's words
  for l in ${(L)lines}; do
    [[ $l == (api\ error:\ (429|529)|usage\ limit\ reached|claude\ ai\ usage\ limit\ reached)* ]] && { print -- limit; return; }
  done
  case ${(L)${(F)lines}} in
    *(prompt\ is\ too\ long|context\ window|context\ length|maximum\ context|too\ many\ tokens)*) print -- context ;;
    *(econnreset|etimedout|socket\ hang\ up|fetch\ failed|network\ error|connection\ (reset|refused|error))*) print -- connection ;;
    *(api\ error|internal\ server\ error|invalid_request_error|tool_use)*) print -- tool ;;
    *) print -- unknown ;;
  esac
}

stopped() { # SLUG KEY PHASE LOG SESSION: a session ended without moving its order on; retry by cause
  local key=$2 phase=$3 logf=$4 back=ready f=$(order_file $2)
  [[ $phase == (follow|verify) ]] && back=pr-open
  [[ ${5:--} != - ]] && order_set $key "last_session=$5"
  local cause=$(stop_cause $logf)
  if [[ $cause == limit ]]; then
    order_set $key status=$back retry_after=$(( EPOCHSECONDS + LIMIT_WAIT ))
    # the limit holds for every session the line would start, so the whole line waits
    jq_write $BOOK/$1/line.json '.retry_after = $r' --argjson r $(( EPOCHSECONDS + LIMIT_WAIT ))
    log "$1: $key hit a usage limit; retrying after $(strftime '%H:%M' $(( EPOCHSECONDS + LIMIT_WAIT )))"
    return
  fi
  # the scheduler stopped a stuck session itself; that outranks what the log says
  [[ $(jq -r '.stop_cause // ""' $f) == stuck* ]] && cause=stuck
  # context: the next session keeps its own context small; connection: the same again;
  # a tool error or a stall: another model
  local -a extra=()
  if [[ $cause == (tool|stuck) ]]; then
    local cur=$(jq -r '.model // ""' $f)
    if [[ $cur == sonnet* ]]; then extra=(model=opus); else extra=(model=sonnet); fi
  fi
  local n=$(( $(jq -r .retries $f) + 1 ))
  if (( n >= MAX_RETRIES )); then
    order_set $key status=86 retries=$n retry_cause=$cause \
      "reason=parked: the $phase session stopped $n times without finishing, the last for $cause; kitchen.zsh order transcript $key shows it"
    log "$1: $key stopped $n times; parked"
  else
    order_set $key status=$back retries=$n retry_cause=$cause $extra
    log "$1: $key $phase session stopped ($cause); retry $n${extra:+ on ${extra[1]#model=}}"
  fi
}

reply_mtime() { # FILE: raises REPLY to FILE's mtime when that is later
  local -a m
  [[ -f $1 ]] && zstat -A m +mtime $1 2>/dev/null && (( m[1] > REPLY )) && REPLY=$m[1]
  return 0
}

progress() { # LINE-DIR KEY TOUCHED STARTED: when the session last left a side effect: an order update, or a commit or reset in its worktree, in any repo of it
  local row label rdir base
  REPLY=$(( $3 > $4 ? $3 : $4 ))
  if [[ -z $(ws_type $1) ]]; then
    reply_mtime "$(jq -r .project $1/line.json)"/.git/worktrees/$2/logs/HEAD
    return 0
  fi
  for row in ${(f)"$(ws_run $1 repos $1/orders/$2.json "$(wt_dir $1 $2)" 2>/dev/null)"}; do
    IFS=$'\x1f' read -r label rdir base <<< $row
    reply_mtime "$(git -C $rdir rev-parse --absolute-git-dir 2>/dev/null)"/logs/HEAD
  done
  return 0
}

reap() { # SLUG: settle every session that ended since the last pass; stop one past its time limit or stuck
  local slug=$1 line=$BOOK/$1/line.json
  local lim=$(jq -c --argjson d "$DEFAULT_MINUTES" '$d + (.max_minutes // {})' $line)
  local stall=$(jq -c --argjson d "$DEFAULT_STALL" '$d + (.stall_minutes // {})' $line)
  local key st pid phase user logf pr recipe started sid from limit handed sig alive touched stopat stallmin verified why
  local -a live
  proc_table
  orders_json $slug | jq -r --arg us $'\x1f' --argjson lim "$lim" --argjson stall "$stall" '.[] | select(.pid > 0)
      | [.key, .status, (.pid|tostring), (.phase // "-"), ((((.mode // "co-write") != "auto" or .stage == "skeleton" or .stage == "calls" or .held_by == "user") and .phase == "cook")|tostring), (.log // "-"), (if (.pr // "") == "" then "-" else .pr end),
         (.recipe // "-"), ((.started // 0)|tostring), (.session // "-"), (.claimed_from // "-"),
         (($lim[.phase // ""] // 0)|tostring), ((.handed // 0)|tostring), ((.touched // 0)|tostring),
         ((.stop_at // 0)|tostring), (($stall[.phase // ""] // 0)|tostring), ((.verified_at // 0)|tostring)] | join($us)' |
  while IFS=$'\x1f' read -r key st pid phase user logf pr recipe started sid from limit handed touched stopat stallmin verified; do
    # a fired session lives while its claude does, even after the subshell that started it is gone
    live=(); alive=0
    holds $pid && live=($pid)
    [[ $user != true && $sid != - ]] && live+=( ${(k)PROC_ARGS[(R)*--(session-id|resume) $sid*]} )
    (( $#live )) && alive=1
    if (( alive )); then
      # a session the user started holds the order only while it is cooking
      [[ $user == true && $st == cooking ]] && continue
      if [[ $user != true ]]; then
        why=
        if [[ $st == 86 ]]; then
          # a dropped order's session stops now, before it opens or merges the PR
          (( stopat > 0 && EPOCHSECONDS - stopat <= KILL_AFTER )) && continue
          sig=TERM; (( stopat > 0 )) && sig=KILL
        elif (( started > 0 && limit > 0 && EPOCHSECONDS - started > limit * 60 )); then
          sig=TERM; (( EPOCHSECONDS - started > limit * 60 + KILL_AFTER )) && sig=KILL
          why="ran past $limit minutes"
        elif (( stopat > 0 )); then
          # told to stop on an earlier pass and still running
          (( EPOCHSECONDS - stopat > KILL_AFTER )) || continue
          sig=KILL why="still running after TERM"
        else
          # judged by its side effects, never by what it says: no order update and no commit is no progress
          progress $BOOK/$slug $key $touched $started
          (( stallmin > 0 && EPOCHSECONDS - REPLY > stallmin * 60 )) || continue
          sig=TERM why="no progress in $stallmin minutes"
        fi
        kill_tree $sig $live
        if [[ $st == 86 ]]; then
          (( stopat > 0 )) || order_set $key stop_at=$EPOCHSECONDS
          log "$slug: $key was dropped; sent $sig to its $phase session"
        else
          (( stopat > 0 )) || order_set $key "stop_cause=stuck: $why" stop_at=$EPOCHSECONDS
          log "$slug: $key $phase session $why; sent $sig"
        fi
        continue  # settled on the pass that finds it dead
      fi
    fi
    case $user:$phase:$st in
      true:*:cooking)
        if [[ $recipe == catering ]]; then
          order_set $key pid=0 status=ready \
            "question=The catering session ended. Run /kitchen cook $key in a session to carry on."
        # a session that ended before intake finished leaves the ticket to intake
        elif [[ $recipe == - ]]; then order_set $key pid=0 status=new
        # the user resumed the order's session to review its PR and left without handing it back
        elif [[ $from == pr-open ]]; then order_set $key pid=0 status=pr-open
        else order_set $key pid=0 status=ready; fi ;;
      *:cook:cooking) order_set $key pid=0; stopped $slug $key $phase $logf $sid ;;
      *:follow:pr-open)
        # a follow-up that never recorded the PR again did not finish
        order_set $key pid=0
        if (( handed < started )); then stopped $slug $key $phase $logf $sid
        else order_set $key retries=0 last_session= retry_cause= model=; fi ;;
      *:verify:pr-open)
        # a verify session that never recorded a verdict did not finish
        order_set $key pid=0
        if (( verified < started )); then stopped $slug $key $phase $logf $sid
        else order_set $key retries=0 last_session= retry_cause= model=; fi ;;
      *) order_set $key pid=0 retries=0 last_session= retry_cause= model= ;;
    esac
    [[ $pr != - && $phase != verify ]] && order_set $key followed=$EPOCHSECONDS
  done
}

finish() { # SLUG KEY: the PR merged; close the order and clear its worktrees
  local said=$(close_order $2)
  local key epic st
  local f=$(need_order $2) project=$(jq -r .project $BOOK/$1/line.json)
  IFS=$'\x1f' read -r key epic st <<< "$(jq -r '[.key, (.epic // .key), .status] | join("\u001f")' $f)"
  # a catering order goes on after its design or its own deployment merged
  [[ $st == done ]] || { notice $BOOK/$1 "$said"; log "$1: $said"; return 0; }
  land_order $project $BOOK/$1 $key $epic $st "" >/dev/null
  log "$1: $2 merged and closed"
}

follow_prs() { # SLUG DRY: close merged PRs; wake the order's session when a PR changed
  local slug=$1 dry=$2 line=$BOOK/$1/line.json
  local project=$(jq -r .project $line) hours=$(jq -r .followup_hours $line)
  local key pr seen followed verify reviewing last check state st upd
  # a phased order is watched through the PR it merges next, and through its check while a phase waits on one
  orders_json $slug | jq -r --arg us $'\x1f' '.[] | select(.status == "pr-open" and .pid == 0 and (.pr // "") != "")
      | ((.phases // []) | map(select((.merged // false) | not))) as $left
      | (($left[0].pr // null) // .pr) as $cur
      | [.key, $cur, (if (.pr_seen // "") == "" then "-" else .pr_seen end), ((.followed // 0)|tostring),
         (.verify // false | tostring), ((.review_head // "") != "" | tostring), ($cur == .pr | tostring),
         (if (.gate_wait // "") == "" then "-" else (.phases[(.gate_wait | tonumber)].check // "-") end)] | join($us)' |
  while IFS=$'\x1f' read -r key pr seen followed verify reviewing last check; do
    if [[ $check != - ]]; then
      if [[ -n $dry ]]; then print -- "$slug: would check $key's next phase"
      elif check_passes $(wt_dir $BOOK/$slug $key) "$check"; then order_set $key gate_wait=; fire $slug $key follow pr-open ""; fi
      continue
    fi
    state=$(pr_state $project $pr)
    if [[ -z $state ]]; then log "$slug: could not read $pr; trying again next pass"; continue; fi
    st=${state%%$'\t'*} upd=${state#*$'\t'}
    # its commits are undone while the user reviews it in its worktree, so a session there would work on the base
    [[ $reviewing == true && $st == (OPEN|UNSUPPORTED) ]] && continue
    case $st in
      MERGED)
        # an earlier phase's merge wakes a session to record it and move the rest onto the base
        if [[ $last != true ]]; then [[ $upd == $seen ]] || fire $slug $key follow pr-open "$dry"
        elif [[ -n $dry ]]; then print -- "$slug: would close $key"
        else finish $slug $key; fi ;;
      CLOSED) [[ -n $dry ]] || order_set $key status=86 "reason=PR closed without merging: $pr" ;;
      OPEN)
        # a change waiting for its verdict gets a session that did not write it
        if [[ $verify == true ]]; then fire $slug $key verify pr-open "$dry"
        elif [[ $upd != $seen ]]; then fire $slug $key follow pr-open "$dry"; fi ;;
      UNSUPPORTED)
        # a host the scheduler cannot read: look in on a timer; the session closes the order when it sees the merge
        if [[ $verify == true ]]; then fire $slug $key verify pr-open "$dry"
        elif (( EPOCHSECONDS - followed > hours * 3600 )); then fire $slug $key follow pr-open "$dry"; fi ;;
    esac
  done
}

cook_next() { # SLUG DRY: start ready auto orders, oldest first, up to max_cooking
  local slug=$1 dry=$2 dir=$BOOK/$1 book=$(orders_json $1) key
  local max=$(jq -r .max_cooking $dir/line.json)
  local busy=$(jq -r 'map(select(.pid > 0)) | length' <<< $book)
  (( busy < max )) || return 0
  # a catering order is polished with the user, a skeleton is worked with them, and an order held for their calls waits on their answer, so none starts here; an order
  # waits until every order in its after list is done
  for key in ${(f)"$(jq -r --argjson now $EPOCHSECONDS --argjson free $(( max - busy )) '
    (map(select(.status == "done")) | map(.key)) as $done
    | map(select(.status == "ready" and .mode == "auto" and (.recipe != "catering" and .stage != "skeleton" and .stage != "calls") and .retry_after <= $now
        and (((.after // []) - $done) | length) == 0)) | sort_by(.created) | .[:$free][] | .key' <<< $book)"}; do
    fire $slug $key cook cooking "$dry"
  done
}

tick() { # [--dry-run]: one scheduler pass over every line
  local dry=${1:-} line slug
  mkdir -p $BOOK
  if ! mkdir $BOOK/.tick.lock 2>/dev/null; then
    # a lock older than 15 minutes belongs to a pass that died
    [[ -n $(find $BOOK/.tick.lock -maxdepth 0 -mmin +15 2>/dev/null) ]] || return 0
    rm -rf $BOOK/.tick.lock; mkdir $BOOK/.tick.lock
  fi
  trap "rmdir $BOOK/.tick.lock 2>/dev/null" EXIT
  for line in $BOOK/*/line.json(N); do
    slug=${line:h:t}
    [[ -d $(jq -r .project $line) ]] || { log "$slug: project is gone"; continue; }
    # pausing stops new work only: a running session keeps its time limit and stall check
    [[ -n $dry ]] || reap $slug
    [[ $(jq -r '.paused // false' $line) == true ]] && continue
    (( $(jq -r '.retry_after // 0' $line) > EPOCHSECONDS )) && continue  # waiting out a usage limit
    follow_prs $slug "$dry"
    # a project whose rules lack a review section takes no new work until /kitchen open sets it up
    if [[ -n $(house_missing $(jq -r .project $line)) ]]; then
      log "$slug: not set up, so no new work; run /kitchen open there"
      continue
    fi
    cook_next $slug "$dry"
  done
  # once a day, clear worktrees whose branch landed
  if [[ -z $dry ]]; then
    local stale=0
    for line in $BOOK/*/line.json(N); do [[ $(cat ${line:h}/.pruned 2>/dev/null) == $(today) ]] || stale=1; done
    (( stale )) && prune | while read -r l; do [[ $l == *removed* ]] && log "prune:$l"; done
  fi
  return 0
}

case ${1:-status} in
  status) status ;;
  review) shift; review "$@" ;;
  modes) modes ;;
  overrides) overrides ;;
  share) share ;;
  calls) calls ;;
  handoff) shift; handoff "$@" ;;
  stage) shift; stage "$@" ;;
  baseline) shift; baseline "$@" ;;
  draft) shift; draft "$@" ;;
  filed) shift; filed "$@" ;;
  files) shift; files_cmd "$@" ;;
  ticket) shift; ticket_cmd "$@" ;;
  signoff) shift; signoff "$@" ;;
  pickup) shift; pickup "$@" ;;
  line) shift; line_cmd "$@" ;;
  order) shift; order_cmd "$@" ;;
  decide) shift; decide "$@" ;;
  catch) shift; catch_cmd "$@" ;;
  classes) shift; classes "$@" ;;
  due) due ;;
  promoted) shift; promoted "$@" ;;
  sample) shift; sample "$@" ;;
  merge-check) shift; merge_check "$@" ;;
  house) shift; house_cmd "$@" ;;
  rules) shift; house_rules "${1:-$(project_root)}" ;;
  prune) shift; prune "$@" ;;
  tick) shift; tick "$@" ;;
  # workspace is the old name of repos, kept for sessions that read the old skill text; delete it in January 2027
  repos|workspace) shift; repos_cmd "$@" ;;
  each) shift; each_cmd "$@" ;;
  help) sed -n '/^# Usage:/,/^$/p' $0 ;;
  *) sed -n '/^# Usage:/,/^$/p' $0; exit 1 ;;
esac
