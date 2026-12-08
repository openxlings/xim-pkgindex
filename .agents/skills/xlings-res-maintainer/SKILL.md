---
name: xlings-res-maintainer
description: Maintainer procedure for the xlings-res mirror of xim-pkgindex. Use when a mirror run failed, when the tracking issue (label mirror-failed) lists packages, when a package must be mirrored by hand or retried, when a mirror is refused, or when a CN leg must be added after publication. Not for contributors: they only declare ci = { mirror = true } in their pull request.
---

# xlings-res mirror: maintainer procedure

The mirror copies a package's declared GLOBAL resources to the `xlings-res` organisation
(GitHub and GitCode). Read `docs/13-ci-mirror-and-update.md` for the policy; this file is
what you do when it needs you.

## How it runs

- `mirror-publish.yml` is manual (`workflow_dispatch`, `packages` + `execute`).
  It always checks out `main` and runs under the `xlings-res-publish` environment;
  it never checks out a pull request.
- A package whose mirror repo does not exist needs `mirror-provision.yml` first
  (the only repo-create scope). `mirror-publish` fails closed if a repo or its
  `main` branch is missing.
- The publisher is `gitany`: one plan covers GitHub and GitCode, creates the
  releases, uploads assets and verifies sha256. `xlings-res` is full; new
  packages go to `xlings-res-1` … `-4` through `tools/mirror_orgs.py`.
- The mirror is optional and nothing publishes by itself. `ci-xpkg-test.yml`'s `mirror-precheck`
  job (materialize and verify, no publish) runs only if the planner sets `mirror_precheck`, which it
  does not today; check a package by hand with `mirror-publish.yml` and `execute=false`. A CN address
  that answers 404 is a CI warning (`cn-mirror-check.py`), not a failure.
- Publication is immutable. A release that exists with different assets is
  refused, never overwritten.

## Triage by step

| Step | Usual cause | What to do |
|---|---|---|
| `materialize` | upstream URL or template wrong, or a package the tool cannot read (e.g. `URL/template missing`) | Fix the xpkg in a pull request; the package is retried after the merge |
| `verify` | sha256 mismatch, a missing architecture, or a download that changed | Compare the upstream bytes yourself (`sha256sum`) before changing any hash |
| `mirror` | `GitCode asset upload failed ... timed out` | Transient. The next run retries it; nothing to do |
| `mirror` | `immutable GitHub release ... exists with different assets` | Stop. An asset of that tag is not what the manifest says. Decide with the author; never overwrite |
| `mirror` | token or permission error | Ask the owner of the secret; never print a token |
| `internal` / `unknown` | the batch crashed or did not finish | Re-run the workflow for that package (below) |

A package that keeps failing is attempted on every run. Fix it, or remove `ci = { mirror = true }`
in a pull request, so it stops costing runner time.

## Retry one package

Run it on `main` with the package list (needs a maintainer account with write access):

```bash
gh workflow run mirror-publish.yml --ref main -f packages=<name> -f execute=true
```

The package must still declare `ci = { mirror = true }`. For a new package, run
`mirror-provision.yml` first.

## Check a package before it reaches main

```bash
TMP_WORK="$(mktemp -d)"
python3 tools/xpkg_ci.py --workspace . materialize <name> --output "$TMP_WORK/<name>"
python3 tools/xpkg_ci.py --workspace . verify "$TMP_WORK/<name>/manifest.json"
python3 tools/xpkg_ci.py --workspace . mirror "$TMP_WORK/<name>/manifest.json"   # dry run: prints the gitany plan
```

Without `--execute` nothing is published. Do not add `--execute` locally: publication belongs to the workflow,
which runs with the `xlings-res-publish` environment.

## Keep one issue

There must be one open tracking issue at a time. If you find two, keep the one with the most
recent state block, close the other with a comment that links to it. Never create an issue by hand
for a package failure; the workflow owns it.

## Add the CN leg after publication

A published mirror does not change the package. When both GitHub and GitCode assets are verified:

1. Edit the xpkg in a pull request: add `CN` beside `GLOBAL` in the `url` map, pointing at the
   GitCode release asset. Keep the sha256 unchanged. In the same change, remove
   `ci = { mirror = true }`: the lint rejects a package that declares both.
2. Follow the published-entry rule: a changed resource needs a new `revision`.
3. Run `tests/test_docs.py` and the package's own tests; the mirror does not run them for you.

## Never

- Edit the state block by hand, or delete the tracking issue to clear it. Fix the cause and re-run.
- Publish from a laptop, or add `--execute` to a local command.
- Put a token, a local path or a user name in an issue, a comment or a log you paste.
- Overwrite an immutable release. If its assets are wrong, the fix is a new tag or revision.
