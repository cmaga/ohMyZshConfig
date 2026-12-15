#!/usr/bin/env zsh
# What every multi-repo type shares: an order's worktree holds a git worktree of each repo the order's packages
# ({"<repo>": "<base>"}) list, each on a branch named after the order and tracking its own base. A type script sets
#
#     TYPE   its name, for messages and its lock
#     SUB    where a repo sits under the project and under a worktree: <project>/$SUB<repo>, <worktree>/$SUB<repo>
#     WTS    where the worktrees sit under the project: <project>/$WTS/<name>
#
# then sources this file, defines verb_root, enter_one, and verb_remove, optionally check_note DIR STATUS-LINE...,
# and ends with `dispatch "$@"`. A repo row is label US dir US base (US = $'\x1f').
#
# An order in phases can work in more than one worktree: a phase that names a `worktree` of its own (with its own
# `packages`, and whatever else the type pins, such as Brazil's `version_set`) is worked there, each repo on a branch
# named after that worktree. The order's own worktrees are its key's and every one its phases name; a row from one
# its phases name is labelled <repo>@<worktree>.
set -uo pipefail
setopt extendedglob

US=$'\x1f'
LOCK=
LOCK_STALE_MINUTES=15
typeset -A BASE

die() { print -u2 -- "$TYPE: $*"; exit 1; }
warn() { print -u2 -- "$TYPE: $*"; }

unlock() { [[ -n $LOCK ]] && rmdir $LOCK 2>/dev/null; LOCK=; }
trap unlock EXIT

lock() { # PROJECT: one worktree change at a time in the project
  local l=$1/.kitchen-$TYPE.lock
  until mkdir $l 2>/dev/null; do
    [[ -d $l ]] || die "cannot lock $1"
    [[ -n $(find $l -maxdepth 0 -mmin +$LOCK_STALE_MINUTES 2>/dev/null) ]] && rmdir $l 2>/dev/null
    sleep 1
  done
  LOCK=$l
}

valid_name() {
  [[ $1 == [A-Za-z0-9][A-Za-z0-9._-]# ]] || die "bad worktree name [$1]"
}

order_key() {
  local k=$(jq -r '.key // ""' $1)
  valid_name $k
  print -r -- $k
}

own_names() { # ORDER-FILE: the order's key, then each other worktree its phases name
  local k n
  k=$(order_key $1) || exit 1
  print -r -- $k
  for n in ${(f)"$(jq -r '[(.phases // [])[] | .worktree // empty] | unique | .[]' $1)"}; do
    valid_name $n
    [[ $n == $k ]] || print -r -- $n
  done
}

is_own() { # ORDER-FILE NAME: the order works in worktree NAME itself, rather than mirroring one
  [[ $'\n'$(own_names $1)$'\n' == *$'\n'$2$'\n'* ]]
}

mirror() { # NAME: the worktree a verify or review worktree mirrors; NAME itself for any other
  print -r -- ${${1#verify-}#review-}
}

phase_field() { # ORDER-FILE NAME FIELD: FIELD of the first phase that names worktree NAME; empty when none does
  jq -c --arg n $2 --arg f $3 'first((.phases // [])[] | select(.worktree == $n) | .[$f] // empty) // empty' $1
}

read_bases() { # ORDER-FILE [NAME]: the packages of worktree NAME, or of the worktree it mirrors: its phase's own when a phase names it, else the order's
  local l src=
  BASE=()
  [[ -n ${2:-} ]] && src=$(phase_field $1 $(mirror $2) packages)
  [[ -n $src ]] || src=$(jq -c '.packages // {}' $1)
  for l in ${(f)"$(jq -r 'to_entries[] | "\(.key)\t\(.value)"' <<< $src)"}; do
    [[ $l == [A-Za-z0-9][A-Za-z0-9._-]#$'\t'[A-Za-z0-9][A-Za-z0-9._/-]# ]] || die "the order's packages maps each repo name to a branch, not [$l]"
    BASE[${l%%$'\t'*}]=${l#*$'\t'}
  done
}

wt_of() { # PROJECT NAME: the directory of worktree NAME
  print -r -- $1/$WTS/$2
}

rows() { # PROJECT ORDER-FILE NAME: one repo row per repo of worktree NAME; dies unless it holds exactly the repos it is for
  local wt=$(wt_of $1 $3) key=$(jq -r .key $2) d p at=; local -a lacks=()
  [[ -d $wt/$SUB ]] || die "no worktree $3; kitchen.zsh repos enter $key"
  read_bases $2 $3
  [[ $(mirror $3) == $key ]] || at=@$(mirror $3)
  for p in ${(ok)BASE}; do [[ -e $wt/$SUB$p/.git ]] || lacks+=($p); done
  (( $#lacks )) && die "worktree $3 lacks ${(j:, :)lacks}, which the order's packages list: kitchen.zsh repos enter $key${${3:#$key}:+ $3} adds them"
  for d in $wt/$SUB*(/N); do
    [[ -e $d/.git ]] || continue
    [[ -n ${BASE[${d:t}]:-} ]] || die "${d:t} is in worktree $3 but not in the order's packages: kitchen.zsh order set $key packages=@<file>"
    print -r -- "${d:t}$at$US$d$US$BASE[${d:t}]"
  done
}

aligned_base() { # DIR BRANCH: the base settle last put the branch on, recorded as its kitchenbase; empty before the first
  git -C $1 config branch.$2.kitchenbase
}

fresh() { # DIR BRANCH: the branch was just made and nothing has moved it or changed its tree since
  (( $(git -C $1 reflog show --format=%h refs/heads/$2 | wc -l) == 1 )) && [[ -z $(git -C $1 status --porcelain) ]]
}

no_work_past() { # DIR BRANCH BASE: a clean tree, and git counts no commit on the branch past origin/BASE
  local n
  [[ -z $(git -C $1 status --porcelain) ]] && n=$(git -C $1 rev-list --count origin/$3..refs/heads/$2 2>/dev/null) && (( n == 0 ))
}

align() { # DIR BASE BRANCH: put the branch on its base unless it holds work, since the order's base can change
  local d=$1 base=$2 br=$3 was
  git -C $d branch -q --set-upstream-to=origin/$base $br || die "could not make ${d:t}'s $br track origin/$base"
  was=$(aligned_base $d $br)
  [[ $was == $base ]] && return 0
  if { [[ -z $was ]] && fresh $d $br } || { [[ -n $was ]] && no_work_past $d $br $was }; then
    git -C $d reset -q --hard origin/$base || die "could not move ${d:t} onto origin/$base"
  else
    warn "${d:t}: $br holds work, so it stays where it is instead of moving onto origin/$base"
  fi
  git -C $d config branch.$br.kitchenbase $base
}

settle() { # PROJECT ORDER-FILE NAME: each repo of a worktree the order works in on its base, on a branch named after the worktree; any other detached at the tip of the branch of the worktree it mirrors
  local wt=$(wt_of $1 $3) key=$(order_key $2) br=$(mirror $3) pkg d tip own=
  is_own $2 $3 && own=1
  for pkg in ${(ok)BASE}; do
    d=$wt/$SUB$pkg
    [[ -e $d/.git ]] || die "worktree $3 lacks repo $pkg"
    git -C $d fetch -q origin $BASE[$pkg] 2>/dev/null || die "$pkg has no branch $BASE[$pkg] on origin: fix the order's packages"
    if [[ -n $own ]]; then
      align $d $BASE[$pkg] $3
    else
      tip=$(git -C $d rev-parse -q --verify "refs/heads/$br^{commit}") || die "$pkg has no branch $br: kitchen.zsh repos enter $key first"
      git -C $d checkout -q -f --detach $tip || die "could not check out $br in $d"
    fi
  done
}

verb_path() { # PROJECT NAME: the directory worktree NAME has, whether or not it exists
  valid_name $2
  wt_of $1 $2
}

verb_repos() { # PROJECT ORDER-FILE DIR: one repo row per repo of every worktree the order works in, or of the other worktree DIR lies in
  local name n d=${3:A} all=$(wt_of $1 '')
  name=$(order_key $2) || exit 1
  [[ $d == $all?* ]] && name=${${d#$all}%%/*}
  if ! is_own $2 $name; then rows $1 $2 $name; return; fi
  for n in ${(f)"$(own_names $2)"}; do rows $1 $2 $n || exit 1; done
}

verb_names() { # PROJECT ORDER-FILE: every worktree the order works in, its key's first
  own_names $2
}

verb_bases() { # PROJECT ORDER-FILE: one repo<TAB>base row per repo of every worktree the order works in
  local key n p at
  key=$(order_key $2) || exit 1
  for n in ${(f)"$(own_names $2)"}; do
    read_bases $2 $n
    at=; [[ $n == $key ]] || at=@$n
    for p in ${(ok)BASE}; do printf '%s\t%s\n' $p$at $BASE[$p]; done
  done
}

verb_enter() { # PROJECT ORDER-FILE [NAME]: make worktree NAME match the order, creating or repairing it, and print its path; with no NAME, every worktree the order works in, printing its key's
  local key n
  key=$(order_key $2) || exit 1
  if [[ -n ${3:-} ]]; then valid_name $3; enter_one $1 $2 $3; return; fi
  for n in ${(f)"$(own_names $2)"}; do
    if [[ $n == $key ]]; then enter_one $1 $2 $n || exit 1; else enter_one $1 $2 $n > /dev/null || exit 1; fi
  done
}

check_note() { : } # DIR STATUS-LINE...: a type's warning about a repo's dirty files

verb_check() { # PROJECT ORDER-FILE [NAME]: one status row per repo of worktree NAME, else of every worktree the order works in; exit 1 when a repo does not track its base
  local key name n out= row pkg d base up p def bad=; local -a st
  key=$(order_key $2) || exit 1
  if [[ -n ${3:-} ]]; then valid_name $3; out=$(rows $1 $2 $3) || exit 1
  else
    local r
    for n in ${(f)"$(own_names $2)"}; do r=$(rows $1 $2 $n) || exit 1; out+=$r$'\n'; done
  fi
  for row in ${(f)out}; do
    IFS=$US read -r pkg d base <<< $row
    up=$(git -C $d rev-parse -q --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) || up=nothing
    st=( ${(f)"$(git -C $d status --porcelain)"} )
    printf '%s\t%s\ttracks %s\t%s ahead\t%s dirty\n' $pkg $base $up "$(git -C $d rev-list --count origin/$base..HEAD 2>/dev/null)" $#st
    [[ $up == origin/$base ]] || { warn "$pkg tracks $up, not origin/$base: kitchen.zsh repos enter $key sets it"; bad=1; }
    check_note $d $st
    p=$1/$SUB${pkg%@*}
    def=$(git -C $p symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)
    [[ -n $(git -C $p status --porcelain 2>/dev/null) ]] && warn "the project's checkout $p has uncommitted changes; an order never edits it"
    [[ -n $def && $(git -C $p branch --show-current 2>/dev/null) != ${def#origin/} ]] && warn "the project's checkout $p is off ${def#origin/}; an order never switches it"
  done
  [[ -z $bad ]]
}

dispatch() {
  case ${1:-} in
    root|path|repos|remove|bases|enter|check|names) local verb=$1; shift; verb_$verb "$@" ;;
    *) die "usage: $TYPE.zsh root PATH | path|repos|remove|bases|enter|check|names PROJECT ..." ;;
  esac
}
