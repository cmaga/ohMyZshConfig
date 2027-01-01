#!/usr/bin/env zsh
# Runs check-plan.mjs over the fixtures: the passing pairs are silent, each failing
# fixture names its rule's problem, and the multi-phase format is unchanged.
set -u
here="${0:A:h}"
script="$here/../../../commands/cook/scripts/check-plan.mjs"
failures=0

check() {
	print -u2 -- "FAIL: $1"
	failures=$((failures + 1))
}

for plan in plan.md fixtures/remove-first.md; do
	out="$(node "$script" "$here/$plan" "$here/hld.md" 2>&1)"
	rc=$?
	[[ $rc -eq 0 && -z "$out" ]] || check "passing pair $plan: rc=$rc output=$out"
done

# plan | high level design | message the check must print
cases=(
	"fixtures/rule1-no-proof.md|hld.md|Deployment 2 lacks a \"- **Proof:**\" line"
	"fixtures/rule2-skeleton-name.md|hld.md|Deployment 1 Phase 1 is neither a Remove phase nor the Skeleton"
	"fixtures/rule2-remove-then-setup.md|hld.md|Deployment 2 Phase 2 is neither a Remove phase nor the Skeleton"
	"fixtures/rule3-no-work.md|hld.md|D1.P2.T2 lacks a \"- **Work:**\" line"
	"fixtures/rule4-same-phase.md|hld.md|D1.P2.T2 depends on D1.P2.T1, in its own phase or a later one"
	"fixtures/rule5-shared-dir.md|hld.md|D1.P2.T1 and D1.P2.T2 share a file in one phase"
	"fixtures/rule8-unlisted-dec.md|hld.md|D1.P2.T2 cites DEC-9, which is not listed under Decisions"
	"fixtures/rule9-unknown-table-task.md|hld.md|row names task \"D9.P1.T1\", which does not exist"
	"plan.md|fixtures/rule10-hld.md|FR-2 is missing from the Coverage table"
	"fixtures/rule11-late-task.md|hld.md|D1.P3.T1 belongs in Phase 2, the first after every task it depends on"
	"fixtures/rule12-unknown-proves.md|hld.md|C-1.T1 proves C-1.9, which no component lists"
	"fixtures/rule13-component-not-covered.md|hld.md|C-2.T1 is missing from the Coverage table"
	"fixtures/rule14-task-number.md|hld.md|D1.P2.T3 is task 2 of its phase"
	"fixtures/rule15-no-component.md|hld.md|D1.P2.T1 lacks a \"- **Component:**\" line"
	"fixtures/rule16-unknown-component.md|hld.md|D1.P2.T1 names component C-9, which is not under Components"
)
for entry in $cases; do
	parts=("${(@s:|:)entry}")
	out="$(node "$script" "$here/$parts[1]" "$here/$parts[2]" 2>&1)"
	rc=$?
	want=$parts[3] name=$parts[1]
	[[ $rc -ne 0 && "$out" == *"$want"* ]] || check "$name: rc=$rc want [$want] got [$out]"
done

# A multi-phase plan: the fixture passes, and each edit to it fails with its message.
# sed edit | message the check must print; an empty message means it must pass
scratch="$(mktemp -d)"
edits=(
	"|"
	"/Regression against trunk/d|no live scenario opens with"
	"s/Save .empty.png.\\. //|live scenario names no screenshot"
	"s/ Pass when the file has only a header\\.//|live scenario has no pass predicate"
)
for entry in $edits; do
	parts=("${(@s:|:)entry}")
	sed "$parts[1]" "$here/fixtures/multi-phase.md" > "$scratch/plan.md"
	out="$(node "$script" "$scratch/plan.md" 2>&1)"
	rc=$?
	if [[ -z $parts[2] ]]; then
		[[ $rc -eq 0 ]] || check "multi-phase fixture: rc=$rc output=$out"
	else
		[[ $rc -ne 0 && "$out" == *"$parts[2]"* ]] || check "multi-phase [$parts[1]]: rc=$rc want [$parts[2]] got [$out]"
	fi
done
rm -rf "${scratch:?}"

# The multi-phase path must print what it printed before the implementation checks existed.
legacy="$(mktemp -d)"
trap 'rm -rf "${legacy:?}"' EXIT
cat > "$legacy/plan.md" <<'PLAN'
# Demo plan

Short intro.

## How to read this

Nothing here.

## Program checklist

### Open the orders

- [ ] Nothing.

## Close the program

- [ ] Done: now.
PLAN
git -C "$here" show HEAD:src/storage/claude/skills/kitchen/commands/cook/scripts/check-plan.mjs > "$legacy/old.mjs"
old="$(node "$legacy/old.mjs" "$legacy/plan.md" 2>&1 | sed "s#$legacy/#X/#")"
new="$(node "$script" "$legacy/plan.md" 2>&1 | sed "s#$legacy/#X/#")"
[[ -n "$old" && "$old" == "$new" ]] || check "multi-phase output changed"$'\n'"old: $old"$'\n'"new: $new"

(( failures == 0 )) && print "check-plan: all passed" || { print -u2 "check-plan: $failures failed"; exit 1; }
