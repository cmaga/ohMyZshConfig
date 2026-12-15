#!/usr/bin/env zsh
# The kitchen's Brazil multi-repo type. A project is a team's parent Brazil workspace: no version set, packages
# checked out into src/ as orders need them. An order works in `brazil worktree` <ws>/worktrees/<name>, pinned to the
# order's version_set, each package on its own base from the order's packages ({"<Package>": "<base>"}); a phase
# on another version set names a worktree of its own, with its own version_set and packages. The core
# finds this file from the line's `multi_repo` field and calls
#
#     brazil.zsh VERB PROJECT [ARG...]      rows and paths on stdout; a message on stderr and exit 1 on failure
TYPE=brazil SUB=src/ WTS=worktrees
source ${0:A:h:h}/lib.zsh

order_vs() { # ORDER-FILE NAME: the version set worktree NAME is pinned to: its phase's when a phase names the worktree it mirrors, else the order's
  local v=$(jq -r --arg n $(mirror $2) 'first((.phases // [])[] | select(.worktree == $n) | .version_set // empty) // .version_set // ""' $1)
  [[ $v == [A-Za-z0-9][A-Za-z0-9_.-]#/[A-Za-z0-9][A-Za-z0-9_.-]# ]] || die "the order needs version_set=<Group>/<Name>, not [$v]"
  print -r -- $v
}

is_root() { # DIR: a workspace, which `brazil ws create` leaves as a lone packageInfo, and not one of its worktrees
  [[ -f $1/packageInfo ]] && ! grep -qE '^[[:space:]]*worktree[[:space:]]*=[[:space:]]*"?true' $1/packageInfo
}

check_note() { # DIR STATUS-LINE...: brazil-build rewrites package-lock.json in an npm package
  (( $# == 2 )) && [[ $2 == ' M package-lock.json' ]] && warn "${1:t}: only package-lock.json changed, as brazil-build leaves it: git -C $1 restore package-lock.json"
}

verb_root() { # PATH: the project root PATH lies in, even from inside one of its worktrees; exit 1 when it lies in none
  local d=${1:A}
  while [[ $d != / ]] && ! is_root $d; do d=${d:h}; done
  [[ $d != / ]] || die "$1 is in no Brazil workspace"
  print -r -- $d
}

verb_remove() { # PROJECT NAME: delete worktree NAME and its branches, without questions; when brazil cannot, it stays
  valid_name $2
  [[ -e $(wt_of $1 $2) ]] || return 0
  lock $1
  brazil worktree delete --workspace $1 --name $2 --force > /dev/null || die "brazil could not delete worktree $2, so it stays"
}

enter_one() { # PROJECT ORDER-FILE NAME: make worktree NAME match the order, creating or repairing it; print its path
  local key name=$3 vs wt pkg pinned; local -a add
  key=$(order_key $2) || exit 1
  vs=$(order_vs $2 $name) || exit 1
  read_bases $2 $name
  (( $#BASE )) || die "order $key has no packages for worktree $name: kitchen.zsh order set $key packages=@<file>"
  wt=$(wt_of $1 $name)
  lock $1
  for pkg in ${(ok)BASE}; do [[ -e $wt/src/$pkg/.git ]] || add+=(-p $pkg); done
  if [[ -e $wt ]]; then
    pinned=$(sed -n 's/^[[:space:]]*versionSet[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' $wt/packageInfo 2>/dev/null | head -1)
    [[ $pinned == $vs ]] || die "worktree $name is pinned to [$pinned]; the order says $vs"
    if (( $#add )); then brazil worktree use --workspace $1 --name $name $add >&2 || die "brazil could not add ${(j:, :)${add:#-p}} to worktree $name"; fi
  else
    brazil worktree create --workspace $1 --name $name --versionSet $vs $add >&2 || die "brazil could not create worktree $name"
  fi
  unlock
  # brazil starts each package's branch at the parent checkout's HEAD, so settle puts it on its base
  settle $1 $2 $name
  print -r -- $wt
}

dispatch "$@"
