# Export plan

Adds the export in two phases.

## How to read this

One box is one unit of work. Every box names the evidence that checks it. Check a box only when its evidence exists, such as a log line. Each phase section is one PR of this ticket's one order.

Tests alone are not sufficient verification. A PR is verified only when its unit, live, and perf boxes are all checked.

## Program checklist

### Set the phases

- [ ] Run `kitchen.zsh order set KEY recipe=feature phases=@/tmp/phases.json`.
- [ ] Merge the phases in this order.
- [ ] Each later PR merges once `kitchen.zsh sample KEY` finds its check passing.

### PR mechanics, for every PR

- [ ] Push with hooks on.

### Verdict and merge, for every PR

- [ ] One session verifies the finished change.

### Boot recipe, for the verify session

- [ ] Start the app.

## Add the export (PR-1)

**Phase check.** None.

**Files.**

- [ ] Edit `src/export.ts`.

**Build.**

- [ ] Add `exportRows`.

**You see.**

- [ ] A file downloads.

**Verify, unit.** Tests alone are not sufficient verification. A PR is verified only when its unit, live, and perf boxes are all checked.

- [ ] Run `npm test`.

**Verify, live.** Tests alone are not sufficient verification. A PR is verified only when its unit, live, and perf boxes are all checked. The verify session drives these, per the boot recipe.

- [ ] Regression against trunk. Open the report page at trunk and head. Save `report.png`. Pass when both match.
- [ ] Export an empty report. Save `empty.png`. Pass when the file has only a header.

**Verify, perf.** Tests alone are not sufficient verification. A PR is verified only when its unit, live, and perf boxes are all checked.

- [ ] Metric. Export time.
- [ ] Probe. Run `bench.sh` at trunk and head.
- [ ] Baseline. Record trunk first.
- [ ] Rule. Fails above 2 seconds.

**Review gate.** None. PR-1 is not review-gated.

**Merge.**

- [ ] A clean verdict at the exact head SHA.

## Close the program

- [ ] Every box above is checked with its evidence.

## Appendix A. Prototype evidence

None.
