# Multi-repo type: Brazil

A team's parent Brazil workspace, made by `brazil ws create`: one directory with no `.git` that holds the team's packages, each its own git repository. Nothing builds in it, so the version set it has or lacks never matters. Register it with `kitchen.zsh line add <ws> --multi-repo brazil`. Everything a project of several repos shares is in Projects of several repos in SKILL.md; this file is only what Brazil adds.

| Path | What it is |
| --- | --- |
| `<ws>` | The project root, such as `~/dev/amz/<Team>`. Holds the project rules, the tracker config, and the verify skills. |
| `<ws>/src/<Pkg>` | The project's checkout of each package, shared by every order. |
| `<ws>/worktrees/<KEY>` | The order's worktree, a `brazil worktree` pinned to the order's `version_set`. Its `src/<Pkg>` are git worktrees of the checkouts, each on a branch named `<KEY>` that tracks its base. |
| `<ws>/worktrees/<KEY>-<n>` | The worktree of a phase on another version set, pinned to the phase's `version_set`, each package on a branch named `<KEY>-<n>`. |
| `<ws>/worktrees/verify-<KEY>` | The verifier's worktree, each package detached at the head of the order's branch. |

## Repos

A package gets into the project with `brazil ws use -p <Pkg>` at `<ws>`. On a fresh workspace, open checks out the packages the team changes most before it reads them. The package's Brazil name is its name in `packages`.

## Bases

An order carries `version_set=<Group>/<Name>` besides `packages`, and a package's base is the branch its major version in that version set builds from. It differs between packages and between version sets: one package's 1.1 may build from `testing` while its 1.0 builds from `1.0`, and another package from `mainline`.

1. The package's release summary, `https://code.amazon.com/packages/<Pkg>/releases`, lists the version sets that consume each major version. Pick the one version set the ticket's product runs in.
2. `brazil vs print --versionSet <set>` gives the package's version in it.
3. That version's page, `https://code.amazon.com/packages/<Pkg>/releases/<version>`, read with `ReadInternalWebsites`, names the branch the build came from. That branch is the package's base, and the page's lines are the evidence intake sends.

A worktree is pinned to one version set, so an order whose packages need several is one order in phases ([multi-phase plan](../../commands/cook/recipes/multi-phase-plan.md)), a worktree per version set. The order's own `version_set` and `packages` are its first version set's. Each phase on another version set names in its `phases` entry its `worktree` (`<KEY>-<n>`), `version_set`, and `packages`. `kitchen.zsh repos enter <KEY>` makes every worktree, and `repos`, `each`, `check`, the gate's records, and prune cover them all, labelling a phase's package `<Pkg>@<worktree>`. Each version set's CR is its phase's PR, merged in the plan's order.

A catering deployment whose packages span version sets is one deployment order in phases the same way. The implementation plan lists the deployment's version sets in merge order, each naming its packages and the tasks it builds, with the skeleton split by package, and the deployment's order carries them as its phases. A plan whose only deployment needs a version set other than the catering order's still files an epic, since the catering worktree is made from the catering order's. At polish, add to the catering order only the packages of its own version set; read the others from the project's checkout at `origin/<base>`, and name each to the user with the docs it still needs. The PR description names the version set.

## Gate

The project's `Gate` is one package's checks, run from its directory, fastest first, ending in `brazil-build release`. Across an order it runs once, from the `src` directory of the worktree being checked (`<wt>/src`, or the verifier's), as `brazil-recursive-cmd --allPackages <the Gate command>`, which runs it in every package of the worktree in dependency order, each built against the worktree's copies of the others. A package on the wrong base fails there.

After any build, `brazil-build` has rewritten `package-lock.json` in an npm package, and the sweep, the fold, and cleanup refuse a dirty tree. Where `kitchen.zsh repos check <KEY>` warns of it, run `git -C <wt>/src/<Pkg> restore package-lock.json`, unless the order means to change that file.

## Limits

- Open sets `kitchen.zsh line set <slug> max_cooking=1`: whether two `brazil-build` runs in two worktrees at once share state outside their worktrees is unverified, so one order cooks until two have built at once without a failure.
- A PR is a CR, opened across the order's packages with the `git-provider` skill's crux mode, several packages in one worktree.
