<!-- A passing plan whose Deployment 2 removes before its skeleton. -->

# Greeter: implementation plan

High level design: `docs/high-level-design.md`

## Components

### C-1: the greeter service

Greets by name.

**Behavior**

- **C-1.1:** An empty name greets the world. Serves FR-1.

**Tests**

- **C-1.T1:** Greet with an empty name. Proves C-1.1, NFR-1.

### C-2: the greeter cli

Prints a greeting.

**Behavior**

- **C-2.1:** The cli prints the greeting for its first argument.
  Serves FR-1.

**Tests**

- **C-2.T1:** Run the cli with no argument and with one. Proves C-1.1,
  C-2.1.

## Decisions

- **DEC-1:** Greetings are plain strings. Why: simplest. Beat: a struct. Settled by: you.

## Coverage

| Item   | Task |
| ------ | ---- |
| FR-1   | D1.P2.T1 |
| NFR-1  | D1.P2.T2 |
| C-1.1  | D1.P2.T1 |
| C-1.T1 | D1.P1.T1 |
| C-2.1  | D2.P3.T1 |
| C-2.T1 | D2.P2.T1 |

## Today's code the build changes

| Check or behavior | Where | Fate | Task |
| ----------------- | ----- | ---- | ---- |
| none empty | `src/a.ts` `greet` | moved | D1.P2.T1 |
| old guard | `src/a.ts` `guard` | retired: dead | - |
| legacy banner | `src/b.ts` `banner` | retired: unused | D2.P1.T1 |

## Deployment 1: greeter lib

- **Forced by:** none: the only reason
- **Proof:** `node test/greet.js`
- **Recipe:** feature

### Phase 1: Skeleton

#### D1.P1.T1: the skeleton

- **Depends on:** none
- **Component:** C-1
- **Files:** `src/greet.ts`, `test/greet.test.ts`
- **Decisions:** DEC-1
- **Work:** Stub greet and lock its tests.

### Phase 2: Behavior

#### D1.P2.T1: greet

- **Depends on:** D1.P1.T1
- **Component:** C-1
- **Files:** `src/a/greet.ts`
- **Decisions:** DEC-1
- **Work:** Implement greet.

#### D1.P2.T2: timing

- **Depends on:** D1.P1.T1
- **Component:** C-1
- **Files:** `src/b/`
- **Decisions:** DEC-1
- **Work:** Keep greet fast.

## Deployment 2: greeter cli

- **Forced by:** data first: the lib ships first
- **Proof:** `node cli.js`
- **Recipe:** refactor

### Phase 1: Remove the old banner

#### D2.P1.T1: delete the banner

- **Depends on:** none
- **Component:** none
- **Files:** `src/b.ts`
- **Decisions:** none
- **Work:** Delete the banner; done when nothing outside `src/b.ts` imports it and the Gate passes.

### Phase 2: Skeleton

#### D2.P2.T1: the cli skeleton

- **Depends on:** D1.P2.T1, D2.P1.T1
- **Component:** C-1, C-2
- **Files:** `src/cli.ts`
- **Decisions:** DEC-1
- **Work:** Stub the cli.

### Phase 3: Wiring

#### D2.P3.T1: wire

- **Depends on:** D2.P2.T1
- **Component:** C-2
- **Files:** `src/cli.ts`
- **Decisions:** none
- **Work:** Wire the cli.
