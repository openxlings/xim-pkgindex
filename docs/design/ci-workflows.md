**English** | [简体中文](../zh/design/ci-workflows.md)

# CI workflow architecture

`CI` (`.github/workflows/ci.yml`) is the PR validation entry point. It also
validates main before publication. Feature-branch pushes do not run a second
copy of PR validation. Standalone manual, scheduled and protected publication
entry points retain their separate lifecycles.

## Plan before allocating runners

`ci-plan.py` compares explicit base/head commits and writes `ci-plan.json` and
a job summary. New, deleted and renamed xpkgs are included. Runtime-only
comparison uses the pinned updater's structural signature; opaque descriptors
fall back to testing rather than silently disappearing. Metadata-only edits
still receive static, registration, site and candidate-declaration checks.

The planner follows `xim.pkgindex.*` imports through shared modules and then
reverse package references using both source trees. It passes that expanded
file set to consumer fixtures. A reference is a package coordinate
(`<namespace>:<name>[@<version or range>]`) anywhere in an xpkg, which covers
dependency expressions, or a bare name inside a `deps` table; other bare strings
(keywords, categories, program names, paths) are not references. A name reaches
every xpkg of that name. A consumer pinned to an exact version is affected only
when that version's entry changed or the xpkg changed outside its version
entries; one that names a range or no version is affected by any change, and one
reached through another consumer counts as wholly changed. An appended version
therefore plans the package and its unpinned consumers: an mcpp bump plans 4
packages, where bare words planned 71 (#1094). Dynamically computed platform
tables fall back to the existing platform readers rather than claiming
unsupported precision.

Platform lifecycle jobs only exist when there are compatible files to install.
Literal latest resources and `package.archs` select a host through the same
validated runner policy as automatic candidates (`tools/ci_targets.py`). The
existing default host is preferred when compatible; Linux ARM64-only packages
use the validated ARM runner. macOS Intel and Windows ARM64 remain resource-only
targets, without pretending an incompatible native host can install them.
Opaque descriptors still fall back conservatively. Resource-validation routes
are unchanged, and resource-only files remain in the plan and platform overlay.
An x86_64 installation does not validate an ARM64 payload.

`.github/ci-profiles.json` owns routing. It lists each reusable workflow's own
file and local executors as well as the xpkgs it consumes. Routing changes
revalidate the profiles. Workflow execution remains in the existing files
with `workflow_call`: emulator, SDK, native-addon, GUI, bare-metal and Luban
acceptance criteria are retained. The resource builders and periodic sweep
are reusable as well as retaining their explicit manual/scheduled entry points.

Framework changes additionally install Eden's desktop and Android data
packages on the native desktop hosts and run its real CLI/APK smoke. This
small canary verifies actual payloads, routing and removal. The ncurses
closure regression is selected for relevant runtime changes and framework
changes, rather than appended to every unrelated package PR.

## One required result

The `required` job always runs and checks the plan's expected job ledger.
Failure or cancellation is an error; a planned job that is skipped or missing
is also an error. An intentionally unselected job may skip. A failed plan
cannot produce a passing result. The PR entry has no path filter, so even a
documentation-only PR produces the same required result.

Repository administrators should require the GitHub Actions `required` status
in the main ruleset after this workflow first passes. Keep the existing review,
signature and history rules. Branch rules are repository settings, not YAML.

Bot proposals explicitly dispatch this same entry with both base and expected
head SHA. If the branch moves before execution, validation fails. Candidate
validation is read-only; discovery and proposal creation stay in the scheduled
updater with their separate write permissions. No PR can run a publication step.

## Setup, resources and publication

The composite `setup-xlings` action shares the bootstrap used by platform
lifecycle, minimum-client registration and Eden smoke. Explicit client versions
preserve existing compatibility coverage rather than silently changing the
minimum supported client as part of this scheduling migration.

Resource builds filter `.github/res-build-matrix.json` in a plan job before
expanding the matrix; `only=sample-music` creates one build runner, not 64.
Toolchain smoke similarly selects each affected compiler on its relevant
platforms; GCC changes do not allocate a macOS LLVM-baseline runner.

Index, Pages and resource-mirror publication listen to successful main `CI`
push runs and check out the triggering run's exact SHA, rather than assuming
whatever main points at later was tested. Index publication also watches the
artifact builder/pointer publisher via its scope check. Scheduled and explicit
manual repair remain available. Main/sub-index pointer writes and rolling
backup are serialized; in-progress publication is not cancelled like stale PR
validation. Publication and validation use separate permission boundaries.

Only download/build artifacts with explicit content identities should be cached
in future. This migration deliberately does not introduce a mutable whole-home
cache that could bypass runtime-binding or installation regression checks.

## Maintenance

Run the scheduling/gate regression suite with:

```sh
python3 -m pytest tests/test_ci_architecture.py tests/test_autoupdate_dispatch.py -q
```

Run actionlint before changing workflow expressions. Regression fixtures cover
shared import/dependency expansion, deletion/rename, metadata-only scheduling,
platform selection, complete PR comparison, planned-job failure/skip handling,
resource filtering, compiler selection and source-pinned publication. Existing
static/isolation/index and specialized integration checks remain the executable
acceptance criteria.

Expired native Actions artifacts are transport failures, not permission to
change toolchain inputs. The ARM64 reuse path may recover only the existing
admitted archive hashes from immutable releases, after source-run, ancestry and
builder validation; glibc ledger/mirror checks and fresh native admission still
run. Recovery records its transport provenance. Scheduled/manual index or Pages
publication also checks successful main CI for its exact source SHA.
