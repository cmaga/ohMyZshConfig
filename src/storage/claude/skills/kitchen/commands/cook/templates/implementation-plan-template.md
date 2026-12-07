<!--
Catering's implementation plan (recipes/catering/implementation-plan.md). Written to
<docs>/implementation-plan.md in the catering order's worktree, untracked.
Deployment sessions read it by its markup, and
`node ~/.claude/skills/kitchen/commands/cook/scripts/check-plan.mjs <this file> [<docs>/high-level-design.md]`
fails it when:
- a deployment lacks its Forced by, Proof, or Recipe line, or its Recipe is not
  feature, refactor, bug-fix, or perf;
- deployments, phases, or tasks are numbered out of order, or a task's id does
  not match the deployment and phase it sits under;
- a deployment's first phase not named "Remove ..." is not "Skeleton" with
  exactly one task;
- a task lacks its Depends on, Component, Files, Decisions, or Work line;
- a task's Files is not a comma-separated list of backticked paths, or its
  Depends on is not "none" or a comma-separated list of task ids, or its
  Component is not "none" or a comma-separated list of ids under Components;
- a task is not in the first phase after every task it depends on in its
  deployment;
- two tasks in one phase share a file, or a path and a directory holding it;
- a DEC is cited but not listed, or a table names a task that does not exist;
- a test proves a behavior id that no component lists;
- a behavior or test id under Components, or, given the HLD, an FR or NFR id,
  is missing from Coverage.
Ids: C-N for components, C-N.M for behaviors, C-N.TM for tests, DEC-N for
decisions, D<n>.P<n>.T<n> for tasks. Prose inside a section is free.
Cite code by path and symbol, never by line number: the build starts on a
newer tree than the one the plan was written from.
-->

# <KEY>: implementation plan

High level design: `<docs>/high-level-design.md`

## Components

<!-- One section per component the change touches: something you can point at
in production (a web app, server, worker, scheduled job, database), or an
outside service whose use changes. A component the change leaves alone gets
no section. Each section is what its owner builds from. Requirements are cited
by their HLD id, never restated. -->

### C-1: <component>

<What changes in it, in a sentence or two.>

**Contracts**

<!-- Every interface it offers another component, in full, so no builder
decides it alone. -->

- `<signature, endpoint, or message>`: <data shape, errors, what it guarantees>. Used by C-<n>.

**Behavior**

- **C-1.1:** <input, output, error, or edge case, stated so a test could fail
  on it>. Serves FR-<n>.

**Tests**

- **C-1.T1:** <the scenario>. Proves C-1.<m>, NFR-<n>.

**Starting values**

- `<setting>`: <value>, <why it works at low volume>.

## Decisions

<!-- Only a call two builders could make incompatibly that the HLD, the code,
and the Components above leave open, in the order the build meets them. Cite
what is settled; never restate it. A call that fixes an interface writes it
into the owning component's Contracts. -->

- **DEC-1:** <the call>. Why: <reason>. Beat: <what it was chosen over>. Settled by: <you | the code at `<path>` `<symbol>` | C-N.M>.

## Coverage

<!-- One row per FR and NFR in the HLD and per behavior and test above. A
test goes to the task that turns it green. -->

| Item | Task |
| ---- | ---- |
| FR-1 | D1.P2.T1 |

## Today's code the build changes

<!-- From the gather: every check today's code performs where the build
works, and every behavior in code it deletes or rewrites. Each keeps a fate on
purpose. -->

| Check or behavior | Where | Fate (moved / adapted / retired: why) | Task |
| ----------------- | ----- | ------------------------------------- | ---- |

## Deployment 1: <what goes live>

- **Forced by:** <coexistence | data first | outside the repo>: <the concrete reason> | none: the only deployment
- **Proof:** `<one check that fails before this deployment and passes after, on what ships>`
- **Recipe:** <feature | refactor | bug-fix | perf>

<!-- When the deployment deletes code, or moves code out of a tree it then
deletes, it opens with "### Phase N: Remove <what leaves>" phases, each task's
Work line naming the check that shows it done, and the skeleton follows,
depending on them. -->

### Phase 1: Skeleton

#### D1.P1.T1: <the skeleton>

- **Depends on:** none
- **Component:** <every component this deployment touches, such as C-1, C-2>
- **Files:** `<path>`, `<test path>`
- **Decisions:** DEC-1
- **Work:** <the modules, types, signatures and stubs with their behavior stated, every contract of the components this deployment touches, the pattern later tasks copy, the tests, and one real path end to end through those components, run by a test>

### Phase 2: <name>

#### D1.P2.T1: <task>

- **Depends on:** D1.P1.T1
- **Component:** C-1
- **Files:** `<path>`
- **Decisions:** DEC-1
- **Work:** <moves / adapts / new, from the gather; new code names the behavior id that forces it>

<!-- Repeat phases and deployments. A task's phase is the first after every
task it depends on in its deployment, so tasks that share no dependency and no
file run in one phase. A later task names one component, whose owner builds
it; a Remove task names the components it changes, or none. Work that crosses
components through a contract the skeleton cannot settle runs in sequence: the
consumer's task depends on the producer's. Files names the production files a
task owns; it may also change the tests, importers, and registries its change
forces. A
deployment after the first starts only once the one before it is live. -->
