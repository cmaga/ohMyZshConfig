#!/usr/bin/env zsh
# The kitchen's polyrepo workspace type. A project is a directory that holds several git repositories side by side,
# <root>/<repo>, and is in no repository itself. An order works in <root>/.claude/worktrees/<name>, which holds a git
# worktree of each repo the order's packages ({"<repo>": "<base>"}) list, each on its own base. The core finds this
# file from the line's `workspace` field and calls
#
#     polyrepo.zsh VERB PROJECT [ARG...]    rows and paths on stdout; a message on stderr and exit 1 on failure
TYPE=polyrepo SUB= WTS=.claude/worktrees
source ${0:A:h:h}/lib.zsh

holds_repos() { # DIR: some directory right under DIR is a repository's own checkout, not a worktree of one
  local -a own=( $1/*/.git(N/) )
  (( $#own ))
}

verb_root() { # PATH: the project root PATH lies in, even from inside one of its worktrees; exit 1 when it lies in none
  local d=${1:A} common
  if common=$(git -C $d rev-parse --path-format=absolute --git-common-dir 2>/dev/null); then
    # a repo or a worktree of one: the project is the directory its own checkout sits in
    [[ ${common:t} == .git ]] || die "$1 is in a repository whose git directory is not a .git inside it"
    d=${common:h:h}
  elif [[ $d == */.claude(|/*) ]]; then
    d=${d%%/.claude(|/*)}
  fi
  holds_repos $d || die "$1 is in no directory of repositories"
  print -r -- $d
}

verb_remove() { # PROJECT NAME: delete worktree NAME and its branches, without questions
  local wt d
  valid_name $2
  wt=$(wt_of $1 $2)
  [[ -e $wt ]] || return 0
  lock $1
  for d in $wt/*(/N); do
    [[ -e $1/${d:t}/.git ]] || continue
    git -C $1/${d:t} worktree remove --force $d 2>/dev/null
    git -C $1/${d:t} branch -q -D $2 2>/dev/null
  done
  for d in $wt/*(/N); do [[ -e $d/.git ]] && die "could not remove ${d:t} from worktree $2, so it stays"; done
  rm -rf ${wt:?}
}

verb_enter() { # PROJECT ORDER-FILE [NAME]: make worktree NAME (the order's key by default) match the order, creating or repairing it; print its path
  local key name wt pkg own d
  key=$(order_key $2) || exit 1
  name=${3:-$key}; valid_name $name
  read_bases $2
  (( $#BASE )) || die "order $key has no packages: kitchen.zsh order set $key packages=@<file>"
  wt=$(wt_of $1 $name)
  lock $1
  for pkg in ${(ok)BASE}; do
    own=$1/$pkg d=$wt/$pkg
    [[ -e $d/.git ]] && continue
    [[ -d $own/.git ]] || die "$pkg is not a repository in $1: clone it there first"
    git -C $own fetch -q origin $BASE[$pkg] 2>/dev/null || die "$pkg has no branch $BASE[$pkg] on origin: fix the order's packages"
    if [[ $name != $key ]]; then
      git -C $own rev-parse -q --verify "refs/heads/$key^{commit}" > /dev/null || die "$pkg has no branch $key: kitchen.zsh workspace enter $key first"
      git -C $own worktree add -q --detach $d $key 2>/dev/null || die "could not add $pkg to worktree $name"
    elif git -C $own show-ref -q --verify refs/heads/$key; then
      git -C $own worktree add -q $d $key 2>/dev/null || die "could not add $pkg to worktree $name on its branch $key"
    else
      git -C $own worktree add -q -b $key $d origin/$BASE[$pkg] 2>/dev/null || die "could not add $pkg to worktree $name"
    fi
  done
  unlock
  settle $1 $key $name
  print -r -- $wt
}

dispatch "$@"
