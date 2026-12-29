# CI: Mirror and Update

**English** | [简体中文](zh/13-ci-mirror-and-update.md)

Automatic version updates use the pinned upstream [xpkgindex-update](https://github.com/openxlings/xpkgindex-update).
Declare updates only through `package.extensions.autoupdate`; `xpm.source` remains runtime configuration.

```lua
extensions = {
    autoupdate = {
        source = "https://github.com/acme/foo/releases",
        resources = {
            GLOBAL = "https://github.com/acme/foo/releases/download/${tag}/foo-${version}.zip",
            -- When a verified mirror exists, both targets are required by default:
            -- CN = "https://verified-mirror.example/foo/${tag}/foo-${version}.zip",
        },
    },
},
```

New packages can opt in using the template above, inside the `package` table.
We recommend automatic updates for projects whose upstream GitHub repository has
**at least 50 stars**. This is contributor guidance, not a CI or tool threshold;
stars alone do not establish resource integrity or mirror availability.
Replace the example owner, project and asset paths with verified values. If all
platforms share one artifact, use the string form; otherwise use an explicit
platform/architecture URL matrix matching the package's full supported matrix.
`${tag}` is the original release tag and `${version}` is the extracted version;
ordinary numeric and `v`-prefixed tags need no extra tag template. These templates
are independent of `xpm.source` and do not implicitly expand runtime placeholders
such as `${os}`, `${arch_alias}` or `${ext}`.

Without a verified mirror, declare only GLOBAL. Add CN only after checking the
actual project path, complete candidate assets and identical SHA256s. Targets are
required by default; set `required = false` explicitly for an optional mirror after
review. At least one target must remain required. Use `latest = "keep"` for an LTS
or pinned default. Before opening the PR, run `inspect` and a package-specific
`check` with the pinned tool below and review the plan. Keep configuration in the
xpkg itself; document manual-maintenance reasons in an xpkg comment or the PR.
Initial package versions use normal package CI; the updater candidate checks apply
to added versions in existing xpkgs. CI validates current xpkgs and generates `coverage.json`, uploaded as an
Actions artifact. Generated audit snapshots do not belong in the PR.

A version older than every existing one is a historical backfill: the updater
never appends it, so CI checks the URLs its entry declares instead of the release
template, with the same platform, architecture, required-region and SHA256 rules,
and installs it natively. An updater proposal (`auto/bump-*`) must not change
dependencies, other metadata or hooks; any other PR is reviewed and may correct
them. Published versions and the latest policy hold for both. Automatic updates are
append-only; a reviewed PR may also promote `latest` to an already-listed newer version
(a line promotion, such as LLVM moving to its published 23.1.3 entries): the target
must be strictly newer, present on every platform that names it as `latest`, keep its
published entry intact (or only a corrective revision, floor change or gained
architecture), and pass verification of its complete declared matrix and resources.

A backfill names every architecture the autoupdate declaration lists, unless upstream had
not yet published one at that version. `since = { windows = { aarch64 = "19.9.0" } }` beside
`resources` says where upstream began to publish a cell: a historical backfill may then leave
out exactly the cells whose floor is above its version, and what it does name is verified as
usual. Show the evidence in the pull request (the cell's URL answers 404 below the floor and
200 at it). An update candidate still covers the whole matrix. `divergence = "platform"` is
the separate declaration for a package whose platforms list different versions, as node's do.

`latest = "advance"` and each resource target's `required = true` are defaults.
Use `latest = "keep"` for a pinned/LTS default. A target can expand to
`{ required = true, url = { linux = { x86_64 = "..." } } }`.
Source URLs recognize GitHub releases/tags and public HTTPS Sparkle RSS appcasts ending in `.xml`; download templates can use
any public HTTPS source. Select the newest candidate satisfying every required
region across the complete platform/architecture matrix, using a true intersection.
Targets can explicitly opt into optional availability through review of the package declaration.

For official appcasts, set `source = "https://vendor.example/appcast.xml"` and use
`${version}` download templates without a GitHub repository or `tag` declaration.
The numeric Sparkle short version identifies releases; delta and channel-marked
entries are excluded. A required template must match the full enclosure URL and
length. All required platforms must be ready before latest advances. ChatGPT uses
this mode for official Linux x86_64 DEB and macOS ARM64 ZIP resources: macOS-only
releases wait for Linux instead of changing the platform matrix. Historical helper
entries remain intact; new versions use explicit URL/SHA256 tables. Independent
per-platform advancement is not supported. Vendor sources do not need GitHub stars.
Plans pin the selected appcast item's metadata digest and artifact hashes; changes
to that item invalidate the plan, while unrelated new feed entries are allowed.
Sparkle signatures are not verified by the updater; ChatGPT retains its native
macOS bundle version and codesign checks during installation.

This migration configures every reviewed target as required by default.
Existing xlings-res pairs are consumed; institutional mirrors replace them only
when their paths and artifact identity match. CN redirects to GitHub do not count
as available CN assets. A package currently using xlings-res can use newer original
upstream assets and a verified institutional mirror for future versions. Point
`source` at the actual upstream version directory as well, so an old resource
repository does not cap discovery. Repacked/split payloads need layout and install
validation before such a migration. Historical resources, manual entries and hooks stay intact.

The workflow scans every three days at 02:17 UTC / 11:17 JST. A lightweight daily
trigger checks UTC days from 2026-10-23 and skips scheduled scans between due dates,
including across month/year boundaries. PR checks and manual triggers bypass this
cadence gate. A due run scans sequential batches and proposes from the same fixed plan. It never executes Lua,
rewrites published versions, repairs conflicting historical entries, builds payloads, or merges PRs.
A candidate must pass actual installation, verification and removal on its supported runners.
The central configuration is `.github/xpkgindex-update.yml`. `max_packages: 50` is the
scan batch size. A run scans up to 20 batches under a shared 500-request / 16 GiB
budget. Each package also has a 50-request / 8 GiB allowance: reaching that local
quota defers the package and advances the cursor, so it cannot starve the rest.
Global exhaustion leaves the interrupted package first in line for the next run.

Verified updates enter a persistent FIFO, independently of scan order.
`max_prs: 20` limits proposal attempts, including creates and refreshes, per run.
Remaining candidates stay queued without requiring rediscovery. A newer candidate
keeps its queue position; failures move behind other candidates with 1-hour to
24-hour backoff. Changed descriptors invalidate cached candidates, and proposal
creation rechecks source identity and resource bytes. Individual package failures
remain visible in the final result while other verified candidates can proceed.

The cursor and queue are stored on the operational `auto/update-state` branch.
The initial rollout can migrate the old Actions cache, but durable state takes
precedence thereafter. The final persistence job saves post-proposal state with
compare-and-swap; on proposal failure it preserves the latest available checkpoint.
A concurrent writer is rejected instead of overwriting newer progress. This state
branch publishes no package changes and is not automatically merged. The state
store and the CI dispatch reach GitHub through gitany (`tools/gitany_client.py`):
`file get` and `file put --expect-sha` on the state branch; `run list`,
`run cancel` and `workflow start` for candidate CI.

Candidate platform concurrency is four per workflow, and dispatch is capped at
20 new workflows per invocation. Successful or active CI for the same head,
including ordinary PR-triggered CI, is not duplicated; a PR-triggered run that
GitHub holds for approval (`action_required`) never ran and does not count. A
refreshed head gets new validation; obsolete runs are cancelled only after
rechecking the PR head.
`autoupdate-dispatch.py --retry-failed` explicitly retries unchanged failed heads,
retaining bot/repository/base checks. Partial proposal failure still dispatches
successful proposals and remains a failure in the final gate.

A manual `xpkgindex-update.yml` run accepts `max_batches` (1..20), an optional
`package`, and `dry_run: true`. Dry runs scan real upstream resources and upload
`unified-update-plan`, but create no PRs and dispatch no candidate CI. Dry runs,
single-package scans and feature-branch scans neither restore nor save the
production cursor. Proposal creation remains restricted to the default branch.
For example, validate an integration branch before rollout:

```sh
gitany -R github.com/openxlings/xim-pkgindex workflow start xpkgindex-update.yml \
  --ref fix/autoupdate-batching-ci --yes dry_run=true max_batches=20
```

A project's release requests the proposal of its new version with a
`repository_dispatch` of type `xpkgindex-update` and
`client_payload.package = "xim:<name>"`, which a token with Contents: write on
this repository may send. `xpkgindex-update-request.yml` passes it on as the
single-package `workflow_dispatch` above, on the default branch, with this
repository's token; a project's token needs no Actions permission here.

```sh
gitany -R github.com/openxlings/xim-pkgindex api -X POST 'repos/{owner}/{repo}/dispatches' \
  -f event_type=xpkgindex-update -F 'client_payload={"package":"xim:mcpp"}'
```

Candidate installers are fetched from the pinned xlings release tag. Native
installation jobs cover Linux x86_64/ARM64, macOS ARM64 and Windows x86_64.
macOS Intel and Windows ARM64 are resource-only targets: every added resource is
still verified, but no installation job is created. The job summary and
`coverage.json` explicitly report this boundary; resource verification does not
count as installation validation. Unknown targets still fail admission.
DPCPP's RUNPATH verification remains a real upgrade gate.

Scan limits and a rotating cursor prevent request exhaustion without a multi-day failure throttle. Ordinary updates select the newest
stable release. Historical backfill is separate and is not enabled.

With the workflow's pinned tool installed:

```sh
xpkgindex-update inspect
xpkgindex-update check --package xim:foo --output plan.json
xpkgindex-update apply --plan plan.json --package xim:foo
```

`propose --plan plan.json` requires repository write credentials and creates per-package PRs.
Branches are fixed per package, for example `auto/bump-xim-nvim`. Newer verified
candidates update the same bot PR, including its title and resource evidence.
Ordinary fast-forward commits replace unpublished candidate changes while
preserving published versions. Manual edits and concurrent updates are rejected;
no force push is used. A legacy versioned bot PR is closed only after its fixed
branch replacement exists. Manual package PRs continue to block automation.
Failed PR creation after a push can be resumed. Plans are rejected when the base
commit, descriptor, tag commit or resource bytes change.

## Mirror publication

The mirror is **optional**. A package is complete with `GLOBAL` alone: a client
that finds no CN copy falls back to `GLOBAL` (verified with xlings 2026.12.5.2:
with the mirror set to CN it asks `gitcode.com` first, then `github.com`, and the
install succeeds), and the sha256 in the xpkg decides what is accepted. CI never
fails a change for a missing CN copy: `cn-mirror-check.py` reads the CN address of
every entry a change adds and reports a 404 as a warning.

`ci = { mirror = true }` marks a package as **eligible** for the `xlings-res`
mirror; it does not publish anything by itself, and declaring it is optional.
Publication is a manual, reviewed batch a maintainer starts when a CN copy is
wanted; nothing publishes after a merge or a version bump:

- `mirror-publish.yml` (`workflow_dispatch`) takes a package list and an
  `execute` flag (default false). It always checks out `main`; it never checks
  out a pull request, because the job holds release tokens. The
  `xlings-res-publish` environment is the approval gate.
- `mirror-provision.yml` is the only workflow with repository-create scope. Run
  it first for a package whose GitHub or GitCode mirror repo does not exist.
  `mirror-publish` fails closed when a repo or its `main` branch is missing.
- The publisher is `gitany`: it creates the releases, uploads the assets and
  verifies their sha256 from one plan that names both GitHub and GitCode.
- GitCode project placement: `xlings-res` is at its 500-project cap. Existing
  packages keep their URL; a new package goes to `xlings-res-1` ... `-4` by a
  deterministic allocator (`tools/mirror_orgs.py`), with a 480-project guard.
  `gitany` is pinned in `xlings-res-1` and is the only pinned exception.
- Nothing is published from a pull request. The `mirror-precheck` job in
  `ci-xpkg-test.yml` (materialize and verify, no publish) runs only when the
  planner sets `mirror_precheck`, which it does not do today: it is not a merge
  gate. A maintainer verifies a package by hand with `mirror-publish.yml` and
  `execute=false`.
- Publication is immutable: a release that exists with different assets is
  refused, never overwritten. The version tag is the package version.

The mirror does not rewrite the package's `url`: a `CN` leg that points at the
mirror is a separate reviewed change. On a published version it keeps every URL
and the sha256 the entry had, adds only https addresses, raises `revision`, and
states the `floor` the entry had (`0` where it had none);
the revision gate names such an entry `mirrored` (it reads the entry in the
recipe sandbox, so a URL the recipe computes compares too), and the
published-version guard accepts it in a reviewed change only. Clients fall back between `GLOBAL` and
`CN`, so a mirror published after the index, or never, is a slower path, not a
broken install. When an updater bump adds a version whose `CN` address is not
published yet, the pull request still passes and the check warns. A package with a well-known CN mirror in `url` must not also declare
`ci = { mirror = true }`; the lint rejects both.

Self-built/repacked payloads need their own resource production workflow. The
updater can consume those assets once available; it does not create them.
Published resource changes require the existing reviewed revision procedure,
not an updater refresh.

The old update fields and workflows have been removed. There is no legacy update
fallback. CI derives the complete package inventory from xpkgs on each run; it
does not read a committed audit snapshot.
