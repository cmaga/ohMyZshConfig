# Look It Up

Apply when you choose a stack, library, architecture, or pattern, rely on how an outside tool, API, or platform behaves, or change, remove, or override something that exists. What you know stops at your training cutoff and does not feel dated, so a confident default is where stale knowledge does the most harm.

- **Search before you choose, not after it breaks.** Read the current docs and changelog of what you will build on, how similar projects solved the same problem, and recent comparisons for this problem's needs.
- **Weigh what you find against your default.** Keep the default only when the search shows it still fits, and say what the search changed or confirmed.
- **Find out why before you change what exists.** Before changing, removing, or overriding behavior, a test, or a library default, read why it is that way: the design that covers it, its ticket and introducing commit, and the maintainers' changelog and issues, then the [why](../../commands/cook/stations/why.md) station when they do not settle it. Call it a bug or a quirk only when a source shows it unintended. Present a change to intended behavior as a change: what it undoes, why it was built, and keeping it as an option.
- **Cite it.** Put the sources in the decision you record, so a reviewer checks the premise instead of trusting your memory. End a recommendation to the user with its basis in a few words, such as `(checked: ATR-102 and its commit)` or `(unverified)`, and offer an unresearched idea only as unverified.
- **The repo's precedent wins.** What the project already uses stays unless the order is to change it: look up how to use it well, not what to replace it with.

You skipped this when a decision names a library, version, API, or practice with no source behind it, when its only evidence is what you remembered, or when a change undoes existing behavior with no source for why it was built.

For a design with no precedent in the repo, the [architect](../../commands/cook/stations/architect.md) station's Phase A runs this as research before any sketch.
