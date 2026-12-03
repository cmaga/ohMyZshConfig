# The polyrepo workspace type's cases. scheduler.zsh sources this file and runs each function below the "# --- cases"
# marker as a case; the helpers above it are not cases. The type needs only git, so it has no stubs.

prremote() { # REPO: the repo's origin, a copy of the case's origin that gains a testing branch, which main then moves past
  local s=$CASE/seed-$1
  cp -R $CASE/origin.git $CASE/remotes/$1.git
  git clone -q $CASE/remotes/$1.git $s 2>/dev/null
  git -C $s checkout -q -b testing; print testing > $s/src/b.txt
  git -C $s add -A; git -C $s commit -q -m testing
  git -C $s checkout -q main; print main > $s/src/m.txt
  git -C $s add -A; git -C $s commit -q -m main
  git -C $s push -q origin main testing 2>/dev/null
}
# a project of two repos side by side, A merging into main and B into testing, and its line
prws() {
  WS=$CASE/team BOOKDIR=$KITCHEN_BOOK/team
  mkdir -p $CASE/remotes $WS/.claude/kitchen
  cp $PROJ/.claude/kitchen/house.md $WS/.claude/kitchen/house.md
  prremote A; prremote B
  git clone -q $CASE/remotes/A.git $WS/A 2>/dev/null; git clone -q $CASE/remotes/B.git $WS/B 2>/dev/null
  kw $WS line add $WS --workspace polyrepo > /dev/null 2>&1
  kw $WS line set team guided_after=0 auto_after=0 > /dev/null 2>&1
}
prorder() { # KEY [field=value...]: an auto order, A on main and B on testing
  kw $WS order new $1 status=ready recipe=feature mode=auto 'packages={"A":"main","B":"testing"}' 'station=["A/src/","B/"]' "${@:2}" > /dev/null 2>&1
}
prrepo() { print -r -- $WS/.claude/worktrees/$1/$2 } # NAME REPO
prcommit() { # NAME REPO FILE LINE
  mkdir -p $(prrepo $1 $2)/${3:h}; print -r -- $4 >> $(prrepo $1 $2)/$3
  git -C $(prrepo $1 $2) add -A; git -C $(prrepo $1 $2) commit -q -m "change $3"
}
prtip() { git -C $CASE/remotes/$1.git rev-parse $2 } # REPO BRANCH: the branch's tip on origin

# --- cases

polyrepo_line_add_registers_the_project_from_itself_a_repo_or_a_worktree_and_refuses_a_directory_of_no_repos() {
  prws; prorder K1
  kw $WS workspace enter K1 > /dev/null 2>&1
  local d
  for d in $WS $WS/A/src $WS/.claude/worktrees/K1 $(prrepo K1 B); do
    eq "$(kw $d line add $d --workspace polyrepo 2>&1)" team "from ${d#$CASE/}"
  done
  mkdir -p $CASE/empty
  OUT=$(kw $CASE/empty line add $CASE/empty --workspace polyrepo 2>&1); RC=$?
  eq $RC 1 'a directory that holds no repository'
  eq "$(ls $KITCHEN_BOOK 2>/dev/null)" team 'one line for the project, none for the others'
}

polyrepo_enter_puts_each_repo_on_its_own_base_and_leaves_the_projects_checkouts_alone() {
  prws; prorder K1
  eq "$(kw $WS workspace enter K1 2>/dev/null)" $WS/.claude/worktrees/K1 'prints the worktree'
  eq "$(git -C $(prrepo K1 A) rev-parse HEAD 2>&1) $(git -C $(prrepo K1 A) rev-parse --abbrev-ref '@{u}' 2>&1)" "$(prtip A main) origin/main" 'A starts at main, tracking it'
  eq "$(git -C $(prrepo K1 B) rev-parse HEAD 2>&1) $(git -C $(prrepo K1 B) rev-parse --abbrev-ref '@{u}' 2>&1)" "$(prtip B testing) origin/testing" 'B starts at testing, tracking it'
  eq "$(git -C $(prrepo K1 B) branch --show-current 2>&1)" K1 'on a branch named after the order'
  eq "$(git -C $WS/B branch --show-current 2>&1) [$(git -C $WS/B status --porcelain 2>&1)]" 'main []' 'the project'"'"'s checkout is untouched'
  eq "$(kw $WS workspace check K1 2>/dev/null | cut -f1-3)" $'A\tmain\ttracks origin/main\nB\ttesting\ttracks origin/testing' 'check prints a row per repo'
  eq "$(kw $WS workspace path K1 2>&1)" $WS/.claude/worktrees/K1 'path names the same worktree'
}

polyrepo_enter_again_keeps_committed_work_moves_an_unchanged_repo_onto_a_fixed_base_and_adds_a_repo() {
  prws; prorder K1
  kw $WS workspace enter K1 > /dev/null 2>&1
  prcommit K1 A src/a.txt two
  local a=$(git -C $(prrepo K1 A) rev-parse HEAD)
  kw $WS order set K1 'packages={"A":"testing","B":"main"}' > /dev/null 2>&1
  OUT=$(kw $WS workspace enter K1 2>&1 > /dev/null)
  eq "$(git -C $(prrepo K1 A) rev-parse HEAD)" $a 'A holds work, so it stays'
  has "$OUT" 'holds work' 'and enter says so'
  eq "$(git -C $(prrepo K1 B) rev-parse HEAD 2>&1) $(git -C $(prrepo K1 B) rev-parse --abbrev-ref '@{u}' 2>&1)" "$(prtip B main) origin/main" 'B, unchanged, moves onto its fixed base'
  prremote C; git clone -q $CASE/remotes/C.git $WS/C 2>/dev/null
  kw $WS order set K1 'packages={"A":"testing","B":"main","C":"testing"}' > /dev/null 2>&1
  kw $WS workspace enter K1 > /dev/null 2>&1
  eq "$(git -C $(prrepo K1 C) rev-parse HEAD 2>&1)" "$(prtip C testing)" 'the repo the order gained is added on its base'
  eq "$(git -C $(prrepo K1 A) rev-parse HEAD)" $a 'and A still holds its work'
}

polyrepo_enter_refuses_a_repo_the_project_lacks_and_a_base_origin_lacks() {
  prws; prorder K1 'packages={"A":"main","Z":"main"}' 'station=["A/"]'
  OUT=$(kw $WS workspace enter K1 2>&1); RC=$?
  eq $RC 1 'a repo not cloned into the project'
  has "$OUT" 'Z is not a repository' 'is named'
  prorder K2 'packages={"A":"nosuchbranch"}' 'station=["A/"]'
  OUT=$(kw $WS workspace enter K2 2>&1); RC=$?
  eq $RC 1 'a base origin lacks'
  has "$OUT" nosuchbranch 'is named'
}

polyrepo_the_verify_worktree_holds_each_repo_detached_at_the_orders_head() {
  prws; prorder K1
  kw $WS workspace enter K1 > /dev/null 2>&1
  prcommit K1 A src/a.txt two
  eq "$(kw $WS workspace enter K1 verify-K1 2>/dev/null)" $WS/.claude/worktrees/verify-K1 'prints the verify worktree'
  eq "$(git -C $(prrepo verify-K1 A) rev-parse HEAD 2>&1) [$(git -C $(prrepo verify-K1 A) branch --show-current 2>&1)]" "$(git -C $(prrepo K1 A) rev-parse HEAD) []" 'A detached at the order'"'"'s head'
  prcommit K1 A src/a.txt three
  kw $WS workspace enter K1 verify-K1 > /dev/null 2>&1
  eq "$(git -C $(prrepo verify-K1 A) rev-parse HEAD 2>&1)" "$(git -C $(prrepo K1 A) rev-parse HEAD)" 'entering again moves it to the new head'
}

polyrepo_each_runs_once_in_each_repo_of_the_orders_worktree_with_its_base() {
  prws; prorder K1; mkprobe
  kw $WS workspace enter K1 > /dev/null 2>&1
  eq "$(kw $WS each K1 -- probe '$BASE' 2>&1)" "== A"$'\n'"$(prrepo K1 A) main main"$'\n'"== B"$'\n'"$(prrepo K1 B) testing testing" 'one run per repo, from its directory'
}

polyrepo_prune_removes_each_repos_worktree_and_branch_then_the_verify_worktree_and_keeps_a_dirty_repo() {
  prws; prorder K1; prorder K2
  kw $WS workspace enter K1 > /dev/null 2>&1; kw $WS workspace enter K2 > /dev/null 2>&1
  prcommit K1 A src/a.txt two
  kw $WS workspace enter K1 verify-K1 > /dev/null 2>&1
  print x > $(prrepo K2 A)/loose.txt
  kw $WS order set K1 status=done > /dev/null 2>&1; kw $WS order set K2 status=done > /dev/null 2>&1
  OUT=$(kw $WS prune 2>&1)
  has "$OUT" 'removed A (K1)' 'repo A'; has "$OUT" 'removed B (K1)' 'repo B'
  has "$OUT" 'removed verify-K1' 'the verify worktree'
  has "$OUT" 'kept A: uncommitted changes' 'a dirty repo is kept'
  isyes "[[ ! -e $WS/.claude/worktrees/K1 && ! -e $WS/.claude/worktrees/verify-K1 && -d $(prrepo K2 A) ]]" 'the clean worktrees are gone and the dirty repo stays'
  eq "$(git -C $WS/A branch --list K1 verify-K1)" '' 'their branches are gone'
  lacks "$(git -C $WS/A worktree list)" /worktrees/K1 'git no longer lists the order'"'"'s worktree'
}
