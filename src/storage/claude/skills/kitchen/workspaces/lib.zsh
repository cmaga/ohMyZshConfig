#!/usr/bin/env zsh
# What every workspace type shares: an order's worktree holds a git worktree of each repo the order's packages
# ({"<repo>": "<base>"}) list, each on a branch named after the order and tracking its own base. A type script sets
#
#     TYPE   its name, for messages and its lock
#     SUB    where a repo sits under the project and under a worktree: <project>/$SUB<repo>, <worktree>/$SUB<repo>
#     WTS    where the worktrees sit under the project: <project>/$WTS/<name>
#
# then sources this file, defines verb_root, verb_enter, and verb_remove, optionally check_note DIR STATUS-LINE...,
# and ends with `dispatch "$@"`. A repo row is label US dir US base (US = $'\x1f').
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

read_bases() {
  local l
  for l in ${(f)"$(jq -r '(.packages // {}) | to_entries[] | "\(.key)\t\(.value)"' $1)"}; do
    [[ $l == [A-Za-z0-9][A-Za-z0-9._-]#$'\t'[A-Za-z0-9][A-Za-z0-9._/-]# ]] || die "the order's packages maps each repo name to a branch, not [$l]"
    BASE[${l%%$'\t'*}]=${l#*$'\t'}
  done
}

wt_of() { # PROJECT NAME: the directory of worktree NAME
  print -r -- $1/$WTS/$2
}

rows() { # PROJECT ORDER-FILE NAME: one repo row per repo of worktree NAME; dies unless it holds exactly the order's repos
  local wt=$(wt_of $1 $3) key=$(jq -r .key $2) d p; local -a lacks=()
  [[ -d $wt/$SUB ]] || die "no worktree $3; kitchen.zsh workspace enter $key"
  read_bases $2
  for p in ${(ok)BASE}; do [[ -e $wt/$SUB$p/.git ]] || lacks+=($p); done
  (( $#lacks )) && die "worktree $3 lacks ${(j:, :)lacks}, which the order's packages list: kitchen.zsh workspace enter $key${${3:#$key}:+ $3} adds them"
  for d in $wt/$SUB*(/N); do
    [[ -e $d/.git ]] || continue
    [[ -n ${BASE[${d:t}]:-} ]] || die "${d:t} is in worktree $3 but not in the order's packages: kitchen.zsh order set $key packages=@<file>"
    print -r -- "${d:t}$US$d$US$BASE[${d:t}]"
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

settle() { # PROJECT KEY NAME: each repo of worktree NAME on its base, or for any NAME but KEY detached at the tip of KEY's branch
  local wt=$(wt_of $1 $3) pkg d tip
  for pkg in ${(ok)BASE}; do
    d=$wt/$SUB$pkg
    [[ -e $d/.git ]] || die "worktree $3 lacks repo $pkg"
    git -C $d fetch -q origin $BASE[$pkg] 2>/dev/null || die "$pkg has no branch $BASE[$pkg] on origin: fix the order's packages"
    if [[ $3 == $2 ]]; then
      align $d $BASE[$pkg] $2
    else
      tip=$(git -C $d rev-parse -q --verify "refs/heads/$2^{commit}") || die "$pkg has no branch $2: kitchen.zsh workspace enter $2 first"
      git -C $d checkout -q -f --detach $tip || die "could not check out $2 in $d"
    fi
  done
}

verb_path() { # PROJECT NAME: the directory worktree NAME has, whether or not it exists
  valid_name $2
  wt_of $1 $2
}

verb_repos() { # PROJECT ORDER-FILE DIR: one repo row per repo of the worktree DIR lies in, else of the order's own
  local name d=${3:A} all=$(wt_of $1 '')
  name=$(order_key $2) || exit 1
  [[ $d == $all?* ]] && name=${${d#$all}%%/*}
  rows $1 $2 $name
}

verb_bases() { # PROJECT ORDER-FILE: one repo<TAB>base row per repo of the order
  local p
  read_bases $2
  for p in ${(ok)BASE}; do printf '%s\t%s\n' $p $BASE[$p]; done
}

check_note() { : } # DIR STATUS-LINE...: a type's warning about a repo's dirty files

verb_check() { # PROJECT ORDER-FILE [NAME]: one status row per repo; exit 1 when a repo does not track its base
  local key name out row pkg d base up p def bad=; local -a st
  key=$(order_key $2) || exit 1
  name=${3:-$key}; valid_name $name
  out=$(rows $1 $2 $name) || exit 1
  for row in ${(f)out}; do
    IFS=$US read -r pkg d base <<< $row
    up=$(git -C $d rev-parse -q --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) || up=nothing
    st=( ${(f)"$(git -C $d status --porcelain)"} )
    printf '%s\t%s\ttracks %s\t%s ahead\t%s dirty\n' $pkg $base $up "$(git -C $d rev-list --count origin/$base..HEAD 2>/dev/null)" $#st
    [[ $up == origin/$base ]] || { warn "$pkg tracks $up, not origin/$base: kitchen.zsh workspace enter $key sets it"; bad=1; }
    check_note $d $st
    p=$1/$SUB$pkg
    def=$(git -C $p symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null)
    [[ -n $(git -C $p status --porcelain 2>/dev/null) ]] && warn "the project's checkout $p has uncommitted changes; an order never edits it"
    [[ -n $def && $(git -C $p branch --show-current 2>/dev/null) != ${def#origin/} ]] && warn "the project's checkout $p is off ${def#origin/}; an order never switches it"
  done
  [[ -z $bad ]]
}

dispatch() {
  case ${1:-} in
    root|path|repos|remove|bases|enter|check) local verb=$1; shift; verb_$verb "$@" ;;
    *) die "usage: $TYPE.zsh root PATH | path|repos|remove|bases|enter|check PROJECT ..." ;;
  esac
}
