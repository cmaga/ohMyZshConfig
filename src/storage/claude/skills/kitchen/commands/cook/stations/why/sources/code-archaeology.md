# Code Archaeology (git + in-repo)

## What this source contains

- Commit history (messages, dates, authors, diffs)
- PR descriptions, review comments, and discussion threads (through the `git-provider` skill)
- Inline code comments, TODOs, FIXMEs, deprecation notes
- High-level designs in the `Designs` folder the project rules name (`kitchen.zsh rules`), where the code wins when a design disagrees with it, and any ADRs (architectural decision records) the repo keeps
- Tests, whose names and assertions often encode the edge cases that motivated a change
- Related files modified in the same commits (co-change signal)
- CHANGELOG entries and release notes in the repo
- Issue/ticket IDs in commit messages and PR bodies

The most trustworthy source, tied directly to the code, and the most complete. Everything that went through the repo should be here.

## How to search it

Expand the seed commit list:

```bash
# History through renames
git --no-pager log --follow --oneline -- <file>

# Pickaxe: commits that added or removed this exact text
git --no-pager log -S '<exact_string_from_code>' -- <file>

# Or for patterns:
git --no-pager log -G '<regex>' -- <file>

# Who wrote each line and when
git --no-pager blame -L <start>,<end> <file>

# One commit's full diff
git --no-pager show <hash>

# Commits between two points affecting this file
git --no-pager log <old>..<new> -p -- <file>
```

Look for out-of-band docs:

```bash
# ADRs often live in docs/adr/ or similar
rg -l -i 'architecture.decision' --glob '*.md'

# TODOs and FIXMEs near the target
rg -n -C2 '(TODO|FIXME|HACK|XXX|NOTE)' <target_file>

# Related tests
rg -l '<symbol>' --glob '*test*'
```
