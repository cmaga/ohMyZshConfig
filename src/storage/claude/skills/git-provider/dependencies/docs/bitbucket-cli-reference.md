# Bitbucket CLI notes

What `bb <command> --help` does not tell you about `bb` (gildas/bitbucket-cli). Add `-p {workspace}` to every command here, as the skill's pre-flight says.

## Install

```bash
brew trust --formula gildas/tap/bitbucket-cli
brew install gildas/tap/bitbucket-cli
```

Homebrew refuses a third-party tap's formula until it is trusted; `brew upgrade gildas/tap/bitbucket-cli` needs the same trust.

## Pull requests

- **Default merge strategy**: set only in the web UI. No REST endpoint sets it at the repository, project, or workspace level, and `bb repo update` has no flag for it.
- **Work that landed by a direct push**: close its PR with `bb pr decline {pr-id}`. A grafted squash commit shares no ancestry with the PR branch, so Bitbucket never marks the PR merged and it stays open.
- **Updating right after a push** can fail with `source: not a branch head: <old commit>`: the CLI sends back the PR as it fetched it, and Bitbucket names the pre-push head for a few seconds. Rerun it, then confirm the description landed with `bb pr get {pr-id} -o json`.
- **Comments**: `bb pr comment list --pullrequest {pr-id}` (0.18.7) rejects any PR number above the newest open PR's with `Flag value "<id>" is invalid`, so it fails on a PR merged after that one. Read those from `bb pr activities {pr-id} -o json`: the entries with a `comment` key.
- **`--reviewer default`** on `bb pr create` adds the repository's default reviewers.

## Repositories and commits

- `bb repo get` needs the repo slug as an argument; it has no current-repo default.
- Bound `bb commit list --include {branch} --exclude {older-commit} -o json` with `--exclude`: without it, it fetches the branch's whole history and runs for minutes.

## Pipelines

- Pass `--limit 50` to `bb pipeline list -o json`. Without it, it fetches every build the repository ever ran, over a minute for 2,000. Sort by `build_number` descending before reading the first rows.
- A pull-request build's `target` has no `ref_name`, so filtering on a branch name silently matches nothing. Its `selector.type` is `pull-requests`. Find it by commit: the build whose `target.commit.hash` starts with the PR's head.
- `bb pipeline step logs` takes the step's UUID with its braces, quoted. A step name or a bare UUID fails with `not a valid uuid`, whatever its usage line says:

  ```bash
  bb pipeline step list --pipeline {n} --show-logs-command | grep -oE '\{[0-9a-f-]+\}'
  bb pipeline step logs --pipeline {n} '{04b12b5e-...}'
  ```
