# Graphics and GTK 4 on both architectures: self-built resources, the WSL2 bridge, publishing through gitany

Status: design for review, third revision. D1-D13 are taken as recommended. A prerequisite is
added (section 1.4): the two inputs of a build that the ecosystem did not hold yet become its own.
Nothing here is implemented.
Date: 2026-12-09
Base: xim-pkgindex `main` at `333bdd4c`; xlings `main` at `f2bc20d1`; libxpkg `main` at
`700a72f`; gitany 2026.12.6.3.
Scope: xim-pkgindex: `libs/graphics.lua`, `pkgs/g/graphics.lua`, `pkgs/w/wsl-gl-host-link.lua`,
`tools/res/`, `.github/res-build-matrix.json`, `.github/workflows/res-build.yml`, the 33 recipes
of Appendix A, `pkgs/m/mesa.lua`, `pkgs/l/libdrm.lua`, `pkgs/d/directx-headers.lua`; the
prerequisite adds nine recipes (1.4). For the design, xlings, libxpkg, gitany and mcpp are used
as released. The prerequisite proposes one name in xlings (1.4, D15); nothing in the factory
waits for it.

| Issue | State at the base | Closed by |
|---|---|---|
| [#2091](https://github.com/openxlings/xim-pkgindex/issues/2091) WSL2: mesa cannot load `libd3d12.so` | open | section 3 |
| [#2023](https://github.com/openxlings/xim-pkgindex/issues/2023) graphics resource updates | 3 of 4 shipped in #2092; Intel Panther Lake remains in draft PR #2020 | section 5 |
| [#1521](https://github.com/openxlings/xim-pkgindex/issues/1521) GTK 4 runtime for linux/aarch64 | open; PR #1508 open and in conflict with `main` | section 4 |

How the facts were established:

- *verified*: run for this design. Assets were downloaded and hashed, ELF files were read,
  `patchelf --add-rpath` was tried, the recipes' `deps` tables were parsed.
- *from source*: read in the named repository at the base above, not exercised.
- *proposed*: this design.

---

## 0. Core points

1. **For the design, everything changes in xim-pkgindex.** Its factory builds the assets, gitany
   publishes them to `xlings-res`, its recipes name them. xlings, libxpkg, gitany and mcpp are
   used as released. The prerequisite adds nine recipes to the index and proposes one name in
   xlings (section 1.4).
2. **Three steps, in this order: build, mirror, index** (section 2.1). One build is the
   authority, every copy is compared with it, and a recipe names an asset only after it answers
   on both regions.
3. **A prerequisite comes first** (section 1.4). Two inputs of a build were held by nobody: the
   helper programs the factory takes from `apt`, and the clock during the build. Nine helper
   programs become packages of the index; the clock is fixed in the factory's containers and
   passes the sandbox boundary.
4. **The build machine is a closed list of inputs** (section 2.2): container image, bootstrap
   programs, xlings client, build tools and helpers, sources, paths, clock. Each is pinned,
   normalised or recorded.
5. **Reproducible becomes a measurement** (section 2.3). No step in the repository builds twice
   today. `build.sh --twice` builds a resource again in a fresh container and compares the
   digests; a CI artifact is compared with a local one when both exist; the result is in the
   batch record.
6. **No build machine in any payload** (section 2.4). The factory-path scan moves into `pack()`,
   so every resource gets it for every file, not three resources for their ELF files.
7. **#2091 needs no asset.** The assembler appends the bridge's `lib/` to mesa's `libgallium`
   RUNPATH and records it (section 3). It works on every released client. The claim the bridge
   recipe rests on is false on three counts.
8. **The GTK 4 stack moves into the factory** as tier `T6`, built after the prerequisite. 33
   recipes gain aarch64; their version keys and their published x86_64 bytes do not change
   (section 4).
9. **mesa 26.2.8 goes through the same factory**, on both architectures, replacing three digests
   from a contributor's machine (section 5).
10. **Packaging information is generated**: the sidecar, `README.provenance` with a builder block,
    release notes that name the source, and a batch record written from read-backs (section 2.5).
11. **D1-D13 stand as reviewed.** D14 and D15 are new, both about the prerequisite: the program
    behind the `pkg-config` name, and the sandbox boundary (section 7).

---

## 1. What changes where, and what comes first

The question this section answers: is it enough to build the assets, mirror them with gitany and
change xim-pkgindex? It is. No other repository changes for the design itself.

| Repository | Changed | Reason |
|---|---|---|
| xim-pkgindex | yes | the factory (`tools/res/`), the recipes, the tests, the batch records. The prerequisite adds nine recipes and their factory targets (1.4) |
| xlings | not for the design: five facts below. One name is proposed by the prerequisite (1.4, D15) | nothing in the factory waits for it |
| libxpkg | no | the wiring is `patchelf --add-rpath`; no ELF helper is added |
| gitany | no | `mirror --plan` (2026.12.6.3) ensures the releases, uploads against digests and verifies. Replacing a same-named asset takes an explicit option, which this design never uses |
| mcpp | no | not in the stack's dependency closure. It is a build dependency of `huxerui` and the tool the reporter of #2091 ran, so it benefits as a consumer |

### 1.1 Why #2091 needs no xlings change

Five facts, *from source* on xlings `main` unless marked:

1. **The hook runtime already has what the wiring needs.** `system.run` and `os.iorun` run a tool
   and return its output, `fs.list` and `fs.is_file` read directories, and
   `pkginfo.build_dep(name, version).bin` finds a declared build dependency when it is asked for
   the declared VERSION (`libs/graphics.lua:800-811`, `pkgs/n/nvidia-gl-host-link.lua:552-560`).
   An empty output is the one signal that a tool did not run
   (`nvidia-gl-host-link.lua:785-786`).
   Two corrections, measured on a fresh home 2026-12-10 (§3.8): a released client's hook sandbox
   has no `os.exec` (calling it fails the hook), and a name-only `build_dep` returns nil for a
   versioned declaration, because `config()` runs without the installer's
   `XLINGS_BUILDDEP_*` environment and the fallback scan needs the version.
2. **A `config()` hook runs after the seal.** The seal is applied once, when a payload is
   installed (xlings `src/core/xim/installer.cpp:4187-4222`). An edit made in `install()` does not
   survive it; one made in `config()` does. Measured in xlings#525 and recorded at
   `nvidia-gl-host-link.lua:732-752`. mesa is installed before `graphics` configures, so what
   `config()` appends stays.
3. **The record reader skips a line it does not know**
   (`modules/subos/src/sandbox/graphics.cpp:69-118`; *verified* with the installed client). No
   client can read a `bridge=` line into a pass.
4. **A mesa upgrade alone is already reported.** The reader compares the payload the GLX vendor
   link points at with the recorded one and prints `STALE` (`graphics.cppm:238-271`). The bridge
   line records the same payload, so it goes stale with the rest of the record.
5. **The install-time checks do not look at an extra search-path entry.** The closure check reads
   `DT_NEEDED` sonames and the loader and libc pair (`src/core/closure_check.cppm:21-35`);
   `elfcheck` asks which libc a RUNPATH directory holds (`src/core/elf_same_source.cppm`), and
   the bridge's directory holds none.

### 1.2 What a xlings change would add

| Would add | Until then |
|---|---|
| a `bridge` row in `xlings subos info` | the banner at install, and `grep ^bridge= <subos>/lib/glx-vendor/.wiring` |
| running a dependent's `config()` again when its dependency is upgraded | `xlings install graphics`, which the `STALE` row tells the user to run |

### 1.3 What the design assumes of released clients

Floors, not changes: the split `deps` form (libxpkg 0.0.52 on), `config()` after the seal (the
release that fixed xlings#525), and `xim:patchelf` installable.

### 1.4 Prerequisite: two inputs the ecosystem does not hold yet

Two rows of the list in 2.2 are held by nobody today. They are made the ecosystem's own before
the assets of this design are built, so that every asset of the batch has a closed input list
from its first build. #2091 does not depend on this section.

#### P1. The helper programs become packages of the index

*From source* today:

- `res.sh` installs 13 programs with `apt` in the container (`tools/res/graphics/res.sh:62-63`,
  marked `host-dep-ok`, as `tools/lint_host_deps.sh` requires of every such line). Ten of them
  work inside builds. Their versions are whatever Debian 12's repository serves that day.
- The index has `perl` 5.44.0 (linux x86_64 and aarch64, both regions). It has no recipe for the
  other nine.

| Helper | What a build uses it for | In the index today |
|---|---|---|
| bison, flex | the parsers that mesa and the X libraries generate | no recipe |
| m4, gperf | macro expansion, and the hash tables some generators emit | no recipe |
| gawk, perl | the scripts that generate sources and drive builds | gawk: no recipe. perl 5.44.0: both architectures |
| pkg-config | the `.pc` lookup of every configure | no recipe |
| patch | the patches `build-in-subos.sh` applies | no recipe |
| file | the type probe of the factory's own checks | no recipe |
| bzip2 | unpacking `.tar.bz2` archives | no recipe |

*Built* (this batch), and the differences from the proposal are the interesting part:

- The nine are **tier `TH` of the factory** (`tools/res/graphics/tiers.sh`), built from upstream's
  release with digests in `inputs.txt` at the start of **every** `res.sh` run, on both
  architectures. They are also published as packages with recipes (this PR), so the ecosystem
  holds them; but the build does not *install* them from the index.
- Why not installed, which was the proposal: a branch build's index is `main`, and `main` does
  not have them yet. `xlings install bison` inside the job would resolve against `main`, so the
  job's helpers would come from anywhere but the commit under test -- the exact class of input
  this section exists to remove. Built in-run, the job is self-contained at any commit.
- `gfx_tools` in `res.sh` therefore keeps `perl` (published for both architectures) and gains
  nothing else; the nine reach `PATH` through the SubOS's `usr/bin`, where `build-in-subos.sh`
  stages each finished payload for the next tier. The container's copies are behind both.
- What stays on `apt` is the **bootstrap set**: the three programs needed to fetch and unpack the
  client and cmake, `ca-certificates curl xz-utils`. Their versions are recorded in the builder
  block (2.5), and the `host-dep-ok` reason stays true for them: a pinned build container's
  recipe.
- **Stages.** A helper's build runs with the image's copy of what it needs to build itself:
  stage 0 is the image, stage 1 is the helper built from a pinned source. The builder block names
  the stage-0 versions. The direction is written in both repositories: "self-hosting" in
  `docs/11-official-resources.md`; "index built with index" in xlings
  `.agents/docs/2026-10-11-luban-aarch64-and-docs-i18n-design.md` §3.5, whose first step was gcc
  for aarch64.
- What the first TH run measured, and what the tier now carries: an archive is not an ELF, so
  bison's `lib/liby.a` kept its DWARF and named the build home (`strip --strip-debug` for
  archives, not `--strip-unneeded`); gawk installs a generated bug script with `CC=` baked in and
  a manual whose example is the build machine's passwd entry; pcre2's `pcre2-config` is not in
  the x86_64 payload. Each is a rule in `build-in-subos.sh`, with the measurement beside it.

What it buys:

- The helpers are pinned by recipe digests, on both architectures, for every target the factory
  builds through `res.sh`.
- The input check of 2.4 then covers the drivers as well as what they read. `check_build_inputs`
  already fails a build that used anything outside the home and the work tree, and the helpers
  are then inside the home. `build-in-subos.sh:863-870` records why the driver matters: it was
  the one build input nobody named or pinned.
- The other builders that use `apk` are untouched. The route continues per family; this
  prerequisite covers the family this design builds with.

#### P2. The clock

*From source* today:

- Nothing in the ecosystem fixes the clock of a build. `SOURCE_DATE_EPOCH` occurs nowhere in
  xlings or in libxpkg. In the factory it is set per command by three resources and used for the
  archive by all.
- The sandbox's base environment, the variables every sandbox starts from because they "name
  nothing about the host", passes `TZ` and `LANG` and has no clock
  (`modules/subos/src/policy/policy.cppm:138-143`). A neutral sandbox identity already shows its
  own time zone rather than the host's (`docs/11-sandbox-and-policy.md:148-151`).

*Proposed*, two halves:

- **The factory's containers** (xim-pkgindex, D11). `debian()` and `alpine()` export
  `SOURCE_DATE_EPOCH=0` for every resource.
- **The sandbox boundary** (xlings, D15). `SOURCE_DATE_EPOCH` joins `kBaseEnvPass`, next to
  `TZ`: a fixed build clock is a variable that names nothing about the host, so it passes. Today
  it is dropped at the boundary unless a policy names it
  (`modules/confine/src/common.cpp:116-124`). One name, one line of documentation, one test.

The factory does not wait for the second half: its builds run in the container, not inside a
xlings sandbox. The second half is what makes the clock a rule of the ecosystem instead of one
script's.

---

## 2. The pipeline: build, mirror, index

### 2.1 Three steps

```text
first    the prerequisite (1.4): nine helper packages published; the clock fixed in the containers
          |
          v
build   tools/res/build.sh <name> <version> <out> [--twice]
        locally in docker, or by res-build.yml on ubuntu-24.04 and ubuntu-24.04-arm:
        the same script, the same pinned container
        -> <name>-<version>-linux-<arch>.tar.gz, its .sha256, README.provenance inside
          |
          v
mirror  tools/res/publish.py <directory> --region all|global|cn
        writes one gitany mirror plan; gitany mirror --plan runs it:
        the release under xlings-res/<name> is ensured, the asset and its sidecar are
        uploaded against their digests, every copy is downloaded and compared
        -> the batch record, written from those read-backs
          |
          v
index   the recipes: url and sha256 per architecture, copied from the record; the tests
```

Three rules, each already in `docs/11-official-resources.md`:

- **One build is the authority** (gate 2). The digest is computed from it and every copy is
  compared with it.
- **A published resource never changes** (gate 5). Other bytes are a new version or a new
  revision.
- **A recipe names an asset after it answers on both regions**, and the entry is copied from the
  batch record, not typed.

Where a build runs. Locally or in CI: the same script in the same container. That the two give
the same digest is no longer assumed; section 2.3 compares them. A CI build on `main` publishes
through the existing protected job. A local build is for trying an entry and for acceptance;
publishing one is the same verb and the same gates, and the record says `local` (D6).

#2091 has no asset. It is a recipe change and reaches a user with the next index refresh.

### 2.2 The build machine is a closed list

A build may depend on the machine that runs it only through this list. Each row says where an
input comes from and what holds it.

| Input | Comes from | Held by | Today |
|---|---|---|---|
| container image | docker | a digest: `debian:12@sha256:2c037a04…`, `alpine:3.20@sha256:d9e853e8…` (`tools/res/build.sh:107-108`) | yes |
| bootstrap programs | `apt` in the container: ca-certificates, curl, xz-utils | the image, and Debian 12's repository; versions recorded in 2.5 | recorded by the prerequisite (P1) |
| build helpers | the index: bison, flex, gawk, m4, gperf, perl, pkg-config, patch, file, bzip2 | recipe digests; named in `gfx_tools` | **nine of ten do not exist**: the prerequisite (P1) |
| xlings client that makes the SubOS | GitHub release | its `.sha256`; `res.sh` names `2026.11.23.1` | yes |
| build tools | the index: glibc 2.44.3, gcc 16.2.0, gcc-runtime 15.1.0, binutils 2.47, ninja, python 3.13.12, patchelf 0.18.0, make; meson 1.8.2; cmake 4.5.1 | recipe digests; `MESON_PIN`; `inputs.txt` | yes |
| python modules mesa needs | pip, into the work tree | version pins: Mako 1.3.10, packaging 25.0, PyYAML 6.0.2 | version, not digest; build-time only, not shipped |
| sources | upstream release tarballs | `tools/res/inputs.txt` | yes, except 16 GTK entries (4.2) |
| paths | the host's work directory, mounted at `/w`: home `/w/xh`, work tree `/w/gfx` | it has no other name inside the container | yes |
| clock | — | `SOURCE_DATE_EPOCH=0`; archive mtime 0 | **no rule for the build**: the prerequisite (P2) |
| owner and order | — | `tar --sort=name --owner=0 --group=0 --numeric-owner`, `gzip -n` | yes |

The container gives a build nothing else of the host: no path, no user name, no environment
variable but `DEBIAN_FRONTEND`. Four things cannot be pinned and need no pinning, because section
2.3 shows they leave nothing: the kernel, the core count, the host name (the container's random
id), and Debian's repository between point releases, for the bootstrap set only.

`docs/11-official-resources.md` names the direction, "self-hosting": a factory whose tools are
installed from this index. This design moves the GTK 4 stack onto that path, the prerequisite
takes the next step on it, and section 2.3 gives the list above a proof.

**The same boundary at run time.** The ecosystem is host-independent by construction: a program
that installs a package from this index gets its libraries, headers, tools and `.pc` files out
of xlings payloads, and a build gets them out of the SubOS and its declared dependencies. The
host is an input to exactly two things, and both forward it as a package rather than reading it
directly: the closed-source GPU driver (`nvidia-gl-host-link`, and the `wsl-gl-host-link`
bridge of section 3) and the kernel's device nodes and loader. Nothing else in this stack
resolves a host path, a host library or a host program.

That rule is why a resolved input outside the SubOS fails a build instead of being documented
and tolerated: `-L/usr/lib` in a build record means the linker searched a directory that exists
on this machine and not on the user's, whether or not it found anything there. A `.pc` file in
the SubOS that names `/usr` sends the next build to the host root the same way: the payload
installs with `prefix=/usr` because that is what makes it relocatable into any SubOS, while the
copy staged into the build SubOS is rewritten to SubOS paths before the next package reads it.
The payload scan of section 2.4 then proves the build left no such name behind.

### 2.3 Reproducible means measured

**Definition.** Two builds of one `<name> <version> <arch>` from this repository at one commit,
in fresh containers, on any machine of that architecture, give the same sha256.

**Today.** The archive is normalised (order, owner, mtime, no gzip timestamp, no hard link) and
the paths are fixed. `docs/11-official-resources.md` states that two builds give one digest. No
step in the repository builds anything twice or compares two builds (*from source*: `build.sh`,
`res-build.yml`, `tools/res/*.py`), so nothing in the repository upholds the statement.

**Proof** (*proposed*):

| Level | What | Where it runs | Cost |
|---|---|---|---|
| same machine | `build.sh … --twice`: the build as today, then the same build again into a temporary directory, in a fresh container. The two `.sha256` must be equal. | locally and in CI | twice the build |
| other machine | the same `<name> <version>` built elsewhere at the same commit: a CI artifact against a local build, or two CI runs of one entry | wherever a second build exists | one more dispatch, or nothing |
| later | a published resource rebuilt against its sidecar | on demand | one build |

On a difference the build fails and names the first file whose bytes differ, and the offset. The
result is written beside the asset (`<out>/rebuild.json`) and into the batch record, never into
the payload: the first build cannot contain the result of the second.

Where it is required (D10): every new resource of this batch, in its own job, the nine helpers
of the prerequisite included; mesa 26.2.8 once more as a second CI run, which is the other-machine
level for the price of the same-machine one.

What a difference usually is, in the order to look: `__DATE__` or `__TIME__` in compiled code
(D11 ends this class); a timestamp in a generated file; a file assembled from parallel jobs; a
temporary name; an order that depends on the locale.

### 2.4 No build machine in any payload

**The rule.** A payload may name three kinds of absolute path: its own prefix, `/usr/...`, which
the recipe relocates at install; the run-time directories of a Linux system (`/etc`, `/var`,
`/run`, `/dev`, `/proc`, `/sys`, `/tmp`); and the standard loader of its architecture. Anything
else is the machine that built it.

| Gate | Where | Rejects | Runs for |
|---|---|---|---|
| inputs | `build-in-subos.sh` `check_build_inputs` | a build configured against anything outside the home and the work tree | graphics family |
| payload | `check_payload` | an RPATH that is not `$ORIGIN`; a `DT_NEEDED` that is a path; `/usr/lib`, the home or the work tree in a `.pc`, `.la` or `*-config` file | graphics family |
| DWARF | `CPPFLAGS=-ffile-prefix-map=$WORK/src=.`; `strip --strip-unneeded` | the source directory in debug information; debug information | graphics family |
| leftover strings | `scrub-builder-paths.py`, on the copy that is packaged | an interpreter naming the build home's loader; unreferenced `.dynstr` strings naming the home, the work tree or the user's directory; then any file that still names them | graphics family |
| factory paths | the path scan of `check_elf_hygiene`: `/w/…`, `/home/runner/…`, `/tmp/tmp.…`, `scratchpad`, `.xlings_data` | a factory or CI path | libaio, numactl, libcurl; ELF files only |
| machine | `res.sh` rule M | an ELF on the surface built for another architecture | graphics family |
| runtime | `res.sh` | a C++ or libgcc symbol version beyond gcc-runtime 15.1.0. Logs the newest `GLIBC_` version, which is the recipe's glibc floor | graphics family |
| archive | `pack()` | member order, owner and mtime not fixed; a gzip timestamp; a hard link | all |

**The change** (D13). The factory-path scan is split out of `check_elf_hygiene` and called by
`pack()` and `pack_data()` for every file of the payload. The 41 call sites of the two get it at
their next build. The seven builders that call `tar` directly keep their own checks. The RPATH and
DWARF rules stay with the three resources: mesa's family ships `$ORIGIN` paths on purpose.

Why the factory and not a developer machine: patchelf's layout depends on the length of the paths
it writes, so two builds agree only when the home and work paths have the same length (#2092). In
the container they are fixed.

### 2.5 Packaging information is generated

| Artefact | Content | Written by |
|---|---|---|
| `<asset>.sha256` | the digest | `build.sh` `seal` |
| `README.provenance` in the payload | the builder's sentence, as today: what, from which source and where its digest is recorded, with which tools, which checks passed. **New, the builder block:** the image with its digest, the bootstrap programs and their versions, the xlings client, the commit of this repository. For a helper's own first build, the stage-0 tools it was built with | `build.sh` `provenance` |
| release notes on `xlings-res/<name>` | built by `tools/res/build.sh` at `<commit>`; the source tarball and its digest; the patches applied | `publish.py` |
| `.agents/docs/<date>-<topic>-resource-admission.json` | `schema: 1`, the shape of `2026-10-08-llvm-2313-aarch64-resource-admission.json`: the commit and the run, `archives` with digests, `gates` (with `rebuild`), each asset's API digest, a mirror row per asset per region with the read-back digest | `publish.py --admission`, from its own read-backs |
| the recipe | `url.GLOBAL`, `url.CN`, `sha256` per architecture | the index change, copied from the record |

- The builder block holds no path, no time and no host name, so it is the same on every machine.
  A tree with uncommitted changes says `+dirty`; its builds are not comparable with another's.
- The source line is what the LGPL asks of a distributor of binaries: where the corresponding
  source is. The build scripts are the commit.
- Not added: an SBOM format, signatures (D9).

### 2.6 Publishing: one verb, one plan, two regions

Today:

| Publisher | GitHub | GitCode |
|---|---|---|
| `tools/res/publish.py`, run by the `res-build` publish job | a gitany plan; an asset is added, never replaced; the sidecar's digest is checked against the bytes | not written; "filled from a CN machine" |
| `tools/res/graphics/publish.sh` | `gh release upload --clobber` | gitany `asset upload`, retried with a pause; both regions downloaded and compared |

Gaps: `--clobber` against gate 5; no first-class verb for the GitCode half of a built resource;
recipe data and batch records typed by hand.

The design. `tools/res/publish.py` is the verb, and its plan is gitany's mirror plan, which
`tools/gitany_client.py` already writes (`plan_for`, `mirror_plan`). `gitany` authenticates with
`GITANY_TOKEN_GITHUB` and `GITANY_TOKEN_GITCODE`.

| Mode | Where it runs | What it does |
|---|---|---|
| `--runs "<ids>" --region global --execute` | the `res-build` publish job, `xlings-res-publish` environment | as today, plus: the check that a run is publishable moves from the workflow's inline script into the tool, so both regions apply the same check |
| `--runs "<ids>" --region cn --execute` | a machine in CN, with gitany | the same check on the run; each asset and sidecar downloaded from its GitHub release (the authority) when not on disk; `ensure_mirror_repos` (idempotent); one plan for GitCode; `gitany mirror --verify` |
| `<directory> --region all --execute` | a maintainer's machine | a local build (2.1) |
| `<directory> --admission <topic>` | anywhere | writes the batch record (2.5) from `published.json` and fresh reads |

Three properties, all from the plan: an asset needs its digest to be uploaded at all, verify is
part of the step, and a same-named asset with other bytes is a conflict, never a replacement.
GitCode's 401 after several uploads in a row (gitany#28) is why `--region cn` is re-runnable: a
step that already holds the right bytes reports `unchanged`.

Which GitCode organisation: `tools/mirror_orgs.py` decides, and the design does not change it. A
package that already has a project keeps its organisation, `xlings-res`. It is at GitCode's
project cap, so a new package goes to `xlings-res-1` to `-4`. Every package of the design already
has one; its `CN` URL is `gitcode.com/xlings-res/<name>`. The nine helpers are new packages: the
tool assigns each an organisation, and the recipe's `CN` URL follows what it resolved.

---

## 3. #2091: the assembler wires the WSL bridge

### 3.1 Principle

```text
app ──NEEDED──► libEGL / libGLX (glvnd) ──dlopen──► libEGL_mesa ──NEEDED──► libgallium
                                                                          │
                                                     dlopen("libd3d12.so")  │
                                                                          ▼
                             1. libgallium's own DT_RUNPATH   ← the bridge's lib/ is added here (A)
                             2. LD_LIBRARY_PATH               ← never (graphics-stack-spec §11)
                             3. ld.so.cache                   ← hermetic, does not contain it
                             4. default directories           ← does not contain it
```

- The lookup that fails belongs to `libgallium`, and `DT_RUNPATH` serves exactly the lookups of
  the object that carries it, its own `dlopen` included. So the bridge's directory goes on
  `libgallium`'s RUNPATH. The tag does not change: libraries keep `DT_RUNPATH`
  (xlings `.agents/docs/graphics-stack-spec.md` §5.1, §5.2).
- **What WSL itself does.** WSL puts `/usr/lib/wsl/lib` on `LD_LIBRARY_PATH` for every process it
  starts, which is what upstream mesa relies on; Microsoft's guide for WSLg in a container says
  to add that path to the variable
  ([microsoft/wslg, `samples/container/Containers.md`](https://github.com/microsoft/wslg/blob/main/samples/container/Containers.md)).
  This stack drops the variable, as it must. The wiring gives the same directory to the one
  object that needs it, and to nothing else.
- `graphics` is the only assembler (*from source*, spec §3). Wiring one package's payload to
  another's is its job, exactly as the GLX vendor directory is. `wsl-gl-host-link` stays the only
  answerer for the host fact: the assembler reads its `.wsl-host`, it does not probe.
- The directory appended is the sentinel's own `lib/`, not the host's. It is the curated set: ELF
  class checked, every library of the WSL directory, regenerated whenever the host changes.

### 3.2 Mechanics

A new function in `libs/graphics.lua`, next to `wire_glx_vendors` and with the same shape (a pure
step over directories, testable with fixtures):

```lua
-- graphics.wire_host_bridge{ bridge = <sentinel payload>, caller_dir = <mesa payload> }
--   -> a record line (section 3.3)
```

| Step | What it does | On failure |
|---|---|---|
| 1 | Read `<bridge>/.wsl-host`. First line `yes` or `no`. | not `yes`: return `state=absent`; no file is touched |
| 2 | Find the callers: `<caller_dir>/lib/libgallium-*.so`, through `fs.list`. | none: `state=unverified reason=no-caller` |
| 3 | Resolve patchelf from `pkginfo.build_dep(name, version)` with the coordinate `graphics` declares (`build = { PATCHELF }`, `PATCHELF = "xim:patchelf@0.18.0"`); the recipe passes it in. A name-only call returns nil in `config()` (measured). | not resolvable: `state=unverified reason=no-patchelf` |
| 4 | For each caller: `--print-rpath` through `system.run`; split on `:`. Append `<bridge>/lib` with `--add-rpath` through `system.run` only if it is not already an entry (the measured duplication). `os.exec` is not in a released client's sandbox (measured). | empty output: `state=unverified reason=tool-did-not-run` |
| 5 | Read the path back. It must contain the directory exactly once. | otherwise `state=broken reason=runpath-not-set` |
| 6 | Every name the driver opens must be in the directory: `libd3d12.so`, `libdxcore.so` (the two unversioned names measured in `libgallium` 25.0.7.3). | otherwise `state=broken missing=<names>` |
| 7 | Return the record line. | |

`pkgs/g/graphics.lua` calls it in `config()` after `__wire_glx_vendors()` and before
`graphics.record_wiring`, so the line is written with the rest of the record, by the one writer.

`--force-rpath` is never passed. The read-back in step 5 is the gate; the tag is not rewritten.

**What a failure costs the user** (D12). `config()` returns false only for what leaves the stack
unusable, as a failed vendor registration does. A bridge that is `broken` or `unverified` is an
error line and a truthful banner; GTK still renders with Cairo. A failed install would leave the
user with no stack at all.

### 3.3 The record line and its states

The record is plain `key=value` because another repository reads it (spec §6.1). One line is
added, in the existing grammar:

```text
dispatch=<libglvnd payload>
vendor=libGLX_mesa.so.0 state=native payload=<mesa payload>
bridge=wsl-gl-host-link state=wired payload=<mesa payload>
```

| State | Meaning |
|---|---|
| `wired` | `libgallium`'s RUNPATH names the bridge's `lib/`, and the names the driver opens are in it |
| `broken` | `reason=runpath-not-set`, `reason=no-caller`, `reason=no-patchelf`, or `missing=<names>` |
| `absent` | not a WSL2 host with the D3D12 userspace; nothing was touched |
| `unverified` | a tool did not run. Never written as `wired`: an absent observation is not a verdict |

`payload=` is the mesa payload that was patched, last on the line, whole rest (the existing rule
for paths with spaces).

**No reader change.** Current clients skip the line (section 1.1, fact 3). What a user sees:

- at install: the banner. Its WSL2 sentence is derived from the returned state, and says the GPU
  is used only when the state is `wired`. Today it says so unconditionally
  (`pkgs/g/graphics.lua:430`);
- any time: `grep ^bridge= <subos>/lib/glx-vendor/.wiring`;
- after a mesa upgrade alone: `xlings subos info` says `STALE` on mesa's vendor rows, which is
  the instruction to run `xlings install graphics` again.

A later xlings release may render the line as a row. Nothing here waits for it.

### 3.4 What runs the wiring again

| Event | What re-wires it | If nothing does |
|---|---|---|
| First install on WSL2 | `graphics.config()`; the assembler installs last | — |
| `xlings install graphics` again | `graphics.config()`, idempotent | — |
| Windows GPU driver update | Nothing needed. The entry names the sentinel's directory, which the sentinel's `config()` re-links on a changed `host_facts`. | — |
| Sentinel gets a new version | Its recipe change raises `graphics`' bound and key, as every earlier bump did | The directory of the old payload keeps working while the old payload is installed |
| mesa upgraded or reinstalled alone | Nothing. `install()` extracts a new payload and the seal writes a new RUNPATH. | `xlings subos info` reports `STALE`; GTK renders with Cairo until `graphics` is configured again |
| Sentinel uninstalled | Nothing needed. A RUNPATH entry that names a directory which is gone is not an error. | — |

The mesa row is this design's one known window. It is the same exposure every recorded vendor
verdict has, and the reader reports it.

### 3.5 Changes

| File | Change |
|---|---|
| `libs/graphics.lua` | `graphics.wire_host_bridge` |
| `pkgs/g/graphics.lua` | `build = { "xim:patchelf@0.18.0" }` in the split `deps` form; the call in `config()`; the banner; key `0.1.6` (`latest` is `0.1.5`) so an installed home runs `config()` again |
| `pkgs/w/wsl-gl-host-link.lua` | Comments at lines 54-60 and 263-266 corrected. Hooks unchanged, so no new key |
| `tools/res/graphics/verify-stack.sh` | The WSL2 cell (lines 278-291) asserts provenance: the probe reports which `libd3d12.so` it mapped, and it must be under the bridge's `lib/` |
| `tests/` | The rows of 3.6 |

### 3.6 Tests and acceptance

| Kind | Proves | Shape |
|---|---|---|
| static | not WSL2: no call to patchelf, line says `absent` | text fixtures and a Lua harness, as `tests/lua/graphics_vendor_form_harness.lua` and `tests/test_graphics_vendor_form.py` do |
| static | the directory is already on the path: no second `--add-rpath` | same |
| static | the read-back lacks the directory, or the tool printed nothing: `broken` or `unverified`, never `wired` | same; the invariant `test_caller_never_maps_a_missing_tool_to_a_pass` pins for `native` |
| static | `payload=` is last on the line | same |
| isolation | a library with a sealed RUNPATH cannot `dlopen` a stub from a directory it does not name, and can after the wiring | an isolated `XLINGS_HOME`, the subos's compiler, a stub `libd3d12.so` |
| real host | the reporter's case | WSL2, Ubuntu 24.04: `GSK_DEBUG=renderer mcpp run` prints `GskNglRenderer`; `GL_RENDERER=D3D12 (...)`; the `verify-stack.sh` cell is green with provenance |

### 3.7 Rejected

| Alternative | Why not |
|---|---|
| The sentinel patches mesa's payload in its own `config()` | A sentinel answers for the host; it does not edit another package's payload |
| `subos.env` sets `LD_LIBRARY_PATH` | Inherited by every child, host programs included; forbidden by spec §11; `verify-host-link.sh` check 3 asserts it is empty |
| Solve it at build time | The path is known only at install time, and every reinstall re-seals the payload |
| Symlink the bridge's libraries into mesa's `lib/` | On mesa's next `config()`, `sysroot.declare_libs` registers them under mesa's binding: two owners of `libd3d12.so` |
| Append the host directory (`/usr/lib/wsl/lib`) instead of the sentinel's | Bypasses the sentinel's curated set and writes a host path into a shared payload |
| A xlings change, so that `subos info` shows the bridge | The fix, its record and its staleness report need none; a row is display |

---

## 4. #1521: the GTK 4 stack in the factory

### 4.1 Principle

The GTK 4 stack is built the way mesa's closure already is: one tier list as data,
`build-in-subos.sh` per package, `tools/res/build.sh` as the only entry, the pinned Debian
container with a SubOS that a released xlings makes, the same gates. One list, two architectures.
It is built after the prerequisite (1.4), with the helpers from the index.

What this replaces: `tools/res/graphics/build-gtk4-stack.sh` runs on a developer machine in an
xlings home, x86_64 only, without digest-pinned sources (`docs/11-official-resources.md`). It is
retired; its entries move.

### 4.2 The gap

33 recipes, by what builds them today (the design added vulkan-headers as the 28th T6 entry):

| Built today by | Count | Members |
|---|---|---|
| `tiers.sh` (T2, T3) | 5 | libXcursor, libXi, libXrandr, libXrender, libxkbcommon |
| `build-gtk4-stack.sh` | 16 | cairo, gdk-pixbuf, glib, graphene, gtk4, harfbuzz, libXdamage, libXft, libdatrie, libepoxy, libpsl, libsoup, libthai, libtiff, nghttp2, sqlite |
| `repack-upstream-deb.sh` | 1 | libjpeg-turbo (amd64 `.deb`; the script names its output `-linux-x86_64`) |
| nothing in this repository | 11 | fribidi, graphite2, libXinerama, libpng, libselinux, pango, pcre2, pixman, util-linux, vulkan-headers, vulkan-loader |

All 33 recipes already point at `gitcode.com/xlings-res/<name>` for their x86_64 asset, and the
three sampled for #2092 answer 200 there. An aarch64 asset is added to those releases. No
repository is created; `ensure_mirror_repos` is idempotent if one is missing.

### 4.3 The tier

**One tier, `T6`, entered only on the path of its own members.** mesa's build time does not
change: a target in mesa's closure never reaches `T6`.

Order inside the tier. An entry's `deps` field names what it needs; `run_tier` already drops the
ones this run built and passes the rest to `--deps`.

| Group | Entries (version = the recipe's) |
|---|---|
| base | pcre2 10.42, pixman 0.42.2, libpng 1.6.43, libXinerama 1.1.5, libXdamage 1.1.7, libXft 2.3.9, fribidi 1.0.13, graphite2 1.3.14, libdatrie 0.2.14, libthai 0.1.30, nghttp2 1.70.0, libpsl 0.23.3, sqlite 3.53.4, libjpeg-turbo 3.2.0 |
| system | util-linux 2.40.2, libselinux 3.11 (its own Makefile; measured: no libsepol -- audit2why, the only file using it, is not in the library's source list, and the x86_64 payload's `DT_NEEDED` is libpcre2-8 and libc alone) |
| glib | glib 2.88.3 (the `-r1` sources and options: `-Dgio_module_dir` pointing at a directory that does not exist) |
| after glib | graphene 1.10.8, harfbuzz 14.4.0, cairo 1.18.4, libtiff 4.7.2 |
| pango | pango 1.52.1, with the features the recipe's `deps` declare: cairo, freetype, fontconfig, harfbuzz, fribidi, thai, Xft |
| application | gdk-pixbuf 2.44.8, libsoup 3.6.6, libepoxy 1.5.10, vulkan-headers 1.4.313, vulkan-loader 1.4.313 |
| gtk4 | gtk4 4.16.13, built as `-r1`: the two patches in `tools/res/graphics/patches/` apply by convention |

Before `T6`, the tiers that exist build the rest on both architectures (T0: freetype, fontconfig,
expat, libffi -- on x86_64 too for a T6 target, so both architectures compile against the same
inputs; T1-T4: the X and wayland libraries, libglvnd). `res.sh` no longer decides what to skip:
`tiers.sh` does, because only it knows the target's tier. A `T6` target skips mesa, libllvm,
`elfutils`/`glslang` (mesa's shader toolchain) and the JDK's `alsa-lib`/`libXtst`; it keeps
`libXi`, `libXcursor` and `libxkbcommon`, which gtk4 links. A mesa target never enters `T6`:
`run_tier` returns at `$TO` in `T5`.

Why `vulkan-headers` is an entry and not an index dependency: vulkan-loader's configure is
`find_package(VulkanHeaders CONFIG QUIET)`, the index's vulkan-headers is x86_64-only, and a
`--deps` on it would fail `SKIP: not installed` on the arm runner. Built first in the same tier,
its CMake config reaches the loader through `CMAKE_PREFIX_PATH=$subos/usr`, which
`build-in-subos.sh` now exports next to `PKG_CONFIG_LIBDIR`.

libjpeg-turbo stays a repack, and the tier says how: a `repack` entry whose URL carries
`@DEB_ARCH@` (the .deb's `amd64`/`arm64` name), whose digest is `inputs.txt`'s
`libjpeg-turbo-deb-<arch>`, and whose fifth field is the prefix to strip inside the archive.

Rules for an entry:

- **Source is the upstream release tarball, with a digest in `tools/res/inputs.txt`.** All 28
  entries get one; the 16 that moved from `build-gtk4-stack.sh` had none before. pixman has no
  release tarball for 0.42.2 on xorg's archive any more (404 measured), so its source is gitlab's
  tag archive of the same release.
- **`deps` names a package the index has for both architectures, or nothing.** Everything else is
  built earlier in the tier. That rule is what puts pcre2, util-linux, libselinux, libpng, pixman,
  fribidi, graphite2, libXinerama, libXdamage and libXft into the tier.
- **Options follow the recipe.** A recipe's `deps` are the feature contract of its payload; the
  build enables what they declare and disables what they do not, as the entries in
  `build-gtk4-stack.sh` already record with the reason next to each flag.
- **Patches by convention**: `tools/res/graphics/patches/<name>-<version>-<topic>.patch`, applied
  by `build-in-subos.sh`, fatal when one no longer applies.
- **Layout as every payload here**: `--prefix=/usr --libdir=lib`, a flat `lib/`, `.la` files
  dropped, `.pc` files left for the recipe's `sysroot.relocate_pkgconfig`.

### 4.4 One job per target

`res-build.yml` builds one resource per job, in one SubOS with everything the tiers put before it,
so no job needs another's artifact and what it publishes is what it built. That stays. A target
is dispatched once per architecture:

```bash
gh workflow run res-build.yml --ref main -f only=gtk4@4.16.13-r1
```

33 targets for aarch64 is 33 jobs, each building its own prerequisites and none building LLVM:
minutes to tens of minutes each, and twice that with `--twice` (D10). The timeout is 120 minutes
unless the resource is named in the workflow's list; gtk4 on the arm runner is the one to
measure.

### 4.5 Recipes

For each of the 33:

- `archs` gains `aarch64`.
- The version entry becomes the per-arch map (spec `xpackage-v2.md`, "Shape B"), the shape of
  `glibc.lua`'s `2.44.3` entry: `revision` and `floor` stay, as glib and gtk4 carry them, and each
  architecture has its `url` and `sha256`:

```lua
["1.52.1"] = {
    x86_64  = { url = { GLOBAL = "…/pango-1.52.1-linux-x86_64.tar.gz",  CN = "…" }, sha256 = "<unchanged>" },
    aarch64 = { url = { GLOBAL = "…/pango-1.52.1-linux-aarch64.tar.gz", CN = "…" }, sha256 = "<from the record>" },
},
```

- `extensions.autoupdate.resources.*.url.linux` gains the `aarch64` template, so a later bump
  has to land on both architectures (`tests/test_platform_version_parity.py`).
- Install hooks become arch-aware where they hard-code one (spec: "Install hooks must be
  arch-aware too"): the source directory and the library directory are derived, not typed.
- Consumers need no change to benefit: `huxerui` already declares aarch64 and will resolve;
  `dbpp` gets its linux/aarch64 `deps` back.

### 4.6 Tests and acceptance

| Kind | Proves |
|---|---|
| static | each of the 33 has an aarch64 resource with `GLOBAL`, `CN` and a digest, and the three equal the batch record. The check `tests/test_linux_aarch64_resources.py` makes for its eight routes, driven by the new record |
| static | every `T6` entry's source has a digest in `inputs.txt`; every `T6` member is in `.github/res-build-matrix.json` for aarch64; no entry's `deps` names a package the index lacks for aarch64 |
| static | `build-gtk4-stack.sh` is gone and `docs/11-official-resources.md` no longer names it |
| build | each aarch64 asset is reproducible on its runner: `--twice` (2.3) |
| native, arm64 | in an isolated `XLINGS_HOME`: `xlings install xim:gtk4 xim:libsoup xim:huxerui`, then every `DT_NEEDED` of the installed closure, walked from `libgtk-4.so.1`, resolves inside the store under the xlings loader with no host fallback. `verify-huxerui-closure.sh` already walks one root that way; it is generalised to take the root |
| native, arm64 | a real consumer starts and draws: `xim:dbpp` 0.4.2 (its aarch64 asset exists upstream), under `xvfb-run` and a dbus session, and it is removed afterwards. The shape of PR #1508's `gtk4-runtime.yml`, kept from that pull request |
| native, x86_64 | the same two legs on x86_64: the x86_64 assets did not change, and the leg guards that |

### 4.7 Not in this design

- **Rebuilding the 10 payloads that have no builder, for x86_64.** They stay as published. The
  next version bump of each goes through the factory; a rebuild under the same version is a new
  revision and its own change.
- **`graphics` on aarch64.** The assembler and the two sentinels are x86_64. GTK 4 on aarch64
  renders with Cairo until they are made arch-conditional; that is a separate change.
- **A conda-forge repack for aarch64.** It is how `gtk3` got its aarch64 payload
  (`.agents/tools/repack/repack.py`), so it is possible in one package. It is not chosen here: it
  brings a second glib, pango, cairo and harfbuzz universe next to the ones the index builds, and
  the recipes could not declare dependencies that match it.
- **The `apk` helpers of the other builders.** The prerequisite (1.4) covers the family this
  design builds with. The route continues per family.

---

## 5. #2023: mesa 26.2.8 in the factory

### 5.1 What PR #2020 establishes

*verified*: both upstream digests it adds; `0xb080` in `iris_pci_ids.h`; the `.pc` patch's target
lines exist in 26.2.8; the floors it cites. *From the PR*: ANV enabled, hardware EGL on Panther
Lake without `INTEL_FORCE_PROBE`. The diagnosis and the patch are kept.

### 5.2 What must change for it to land

| Problem in the draft | In the design |
|---|---|
| Platform-level `deps` (`xim:libdrm@>=2.4.133`, `xim:glibc@>=2.43`) and a `latest` with one architecture, in a recipe whose `archs` are two | libdrm 2.4.134 and mesa 26.2.8 are built for both architectures before the recipe changes; `latest` moves with both resources present |
| The glibc floor rises from 2.38 to 2.43, which the index can only satisfy with 2.44, for every package that depends on mesa | The floor is what the factory build measures (`res.sh` logs the newest `GLIBC_` symbol). It is set from that log, not carried over from a build on another machine |
| Three digests from a build on a contributor's machine | Replaced by the factory's digests. `docs/11-official-resources.md`, gate 2: one build is the authority |
| `xim:libllvm@20.1.7` is pinned because `libgallium` references `@LLVM_20.1` symbols | Re-measured on the 26.2.8 payload before the pin is kept |
| `mesa.lua:46` says ANV is not built | Updated |

### 5.3 The tiers

| Tier | Change |
|---|---|
| T1 | libdrm `2.4.123` → `2.4.134` |
| T4b | directx-headers `1.614.1` → `1.721.2` (`build-directx-headers.sh` takes the version as its argument) |
| T5 x86_64 | mesa `25.0.7` → `26.2.8`, `-Dvulkan-drivers=amd,intel`, the relocatable-`.pc` patch under `patches/` |
| T5 aarch64 | mesa `25.0.7` → `26.2.8`, the same source; parity, so one `latest` serves both |

Two measured traps, both found by the first runs rather than by reading the sources:

- T4b's script is not in the container's work tree. `res.sh` copies `tools/res/graphics` to
  `/w/graphics` and the build outputs go to `/w/gfx`; the tier asked for
  `/w/gfx/graphics/build-directx-headers.sh` and got "No such file or directory". It is
  `$HERE/build-directx-headers.sh`.
- aarch64's mesa must not see the x86_64 CLC chain. The published `spirv-tools` payload is
  x86_64; with its `SPIRV-Tools.pc` on the path (res.sh installed the group for every mesa job,
  not only the one whose line names d3d12), meson enabled it and `libgallium` linked the archive.
  ld said `Relocations in generic ELF (EM: 62) ... file in wrong format`. The group is now
  installed for x86_64 only, matching the driver line `tiers.sh` keeps per architecture.

The matrix has mesa and libdrm for aarch64 only today: the 26.2.8 entries are added for both
architectures. `mesa-25.0.7-glibc-2.42-c11-threads.patch` stays for a rebuild of 25.0.7; it is
named for that version. In 26.2.8 the d3d12 driver still calls `util_dl_open` in the driver's own
code (`src/gallium/drivers/d3d12/d3d12_screen.cpp:1425`), so the wiring of section 3 applies to it
unchanged.

### 5.4 Acceptance

- Panther Lake hardware: `GSK_DEBUG=renderer GDK_DEBUG=opengl` gives `GskNglRenderer` through
  `/dev/dri/renderD128`, with no `INTEL_FORCE_PROBE` and no `LIBGL_ALWAYS_SOFTWARE`.
- WSL2: the cell of section 3.5.
- The hosts `verify-stack.sh` already covers: AMD, Intel, NVIDIA.
- Two CI runs of one entry give one digest per architecture (2.3).

---

## 6. Industry conventions and this design

| Convention | Where it comes from | Here |
|---|---|---|
| Sorted members, fixed owner and mtime, no compression timestamp | reproducible-builds.org; Debian `dh_strip_nondeterminism`; Arch `makepkg --reproducible` | `pack()`, `build-in-subos.sh` |
| `SOURCE_DATE_EPOCH` for the build, not only the archive | reproducible-builds.org | the prerequisite, P2 (D11, D15) |
| No build path in debug information, no debug information shipped | Debian `blhc` | `-ffile-prefix-map`, `strip --strip-unneeded` |
| Rebuild and compare, on another machine; explain a difference | Debian and Fedora's reproducible-builds efforts, Nix | `--twice`, the other-machine level (2.3) |
| A record of what built a package, shipped with it | Debian `.buildinfo`; conda-forge puts the recipe in the package | `README.provenance`, the batch record |
| A fixed build directory and tools pinned by digest | Nix builds in `/build`; Bazel `http_archive` checks a sha256 | `/w`, `inputs.txt`, the image digest |
| Tools built with the tools they replace, in stages | Gentoo's stage 1 to 3, Nix's bootstrap, Linux From Scratch | the prerequisite, P1 |
| One publisher; a published artifact does not change | `docs/11-official-resources.md`, gate 5; container registries | one gitany plan; `--replace` is never passed |
| Release notes name the source | the LGPL's corresponding-source requirement | `publish.py` |

---

## 7. Decisions

### 7.1 Decided

D1-D9 were reviewed on 2026-12-09 and stand as recommended; D2 was narrowed by the second
revision. D10-D13 are taken as recommended by the third.

| # | Decision | Result |
|---|---|---|
| D1 | Which directory goes on `libgallium`'s RUNPATH | the sentinel's `lib/`: the curated set, and a Windows driver update needs no re-wiring |
| D2 | How the bridge is recorded | a new `bridge=` line. **No xlings change**: the record is written now; a reader that renders it is a later and separate choice |
| D3 | libjpeg-turbo for aarch64 | upstream's official arm64 `.deb` through `repack-upstream-deb.sh` with an architecture argument, as the x86_64 payload is |
| D4 | The 10 x86_64 payloads that have no builder | left as published; each goes through the factory at its next version |
| D5 | mesa 26.2.8 on aarch64 | the same batch: one `latest`, two architectures |
| D6 | May a locally built asset be published | CI by default. If a local publish is ever needed, it is the same verb and the same gates, and the record says `local` |
| D7 | How the 33 targets are built | one job per target, the existing model |
| D8 | GTK version on aarch64 | 4.16.13-r1, the x86_64 entry's sources and patches |
| D9 | Packaging information beyond 2.5 | as designed, now |
| D10 | Where the reproducibility proof runs | every new resource of this batch builds twice in its own job; mesa once more as a second CI run |
| D11 | The clock in every factory container | `SOURCE_DATE_EPOCH=0` exported by `debian()` and `alpine()` for every resource. An existing resource sees a difference only at its next rebuild |
| D12 | A bridge that cannot be wired | an error line and a truthful banner: the stack stays usable with Cairo |
| D13 | Where the factory-path scan runs | inside `pack()` and `pack_data()`, for every resource, and on `res.sh`'s payload (provenance included) before it is sealed: a payload that names the factory is not an asset, whoever built it |

### 7.2 For review

| # | Decision | Options | Recommendation |
|---|---|---|---|
| D14 | The program behind the `pkg-config` name | pkgconf, the maintained implementation, which answers to that name; pkg-config 0.29.2, unchanged since 2017 | pkgconf |
| D15 | Where the ecosystem's clock rule lives | the factory's containers only (D11); the containers and the sandbox boundary, where `SOURCE_DATE_EPOCH` joins `kBaseEnvPass` | both, in principle. **This batch takes the factory half only** (D11): it has no xlings change, so the sandbox half stays a proposal for a later, separate change |

---

## 8. Self-review

| Angle | Finding | Change |
|---|---|---|
| Reproducibility | The first revision said a local and a CI build "give the same digest". No step in the repository compares two builds, and `docs/11-official-resources.md` states the property without a check. | 2.3: the property is defined, measured and recorded; the sentence is gone |
| Build-machine inputs | The list was implicit. Two inputs were held by nobody. | 2.2: the list is written |
| Build-machine inputs, again | Recording the helper versions would have left the input unpinned: the next day's Debian could serve another. The ecosystem names the direction in two repositories, and `tools/lint_host_deps.sh` already forces every such line to justify itself. | P1: the helpers become packages of the index; only the bootstrap set stays on `apt` |
| The clock | Fixing it in the factory alone would leave the sandbox boundary dropping the variable for everyone else. | P2: one name in the sandbox's base environment (D15); the factory does not wait for it |
| Build-machine traces | The path scan was inconsistent: ELF files of three resources, a text scan under a flag, and three needles for the graphics family. | The scan runs in `pack()`, for every file (D13) |
| Scope | The second revision removed the one xlings change it had asked for: it was for a display row, and the fix never needed it. The prerequisite is the one place a line in xlings is worth proposing, and it is separated from everything the factory needs. | Section 1; D15 |
| Ecosystem: compatibility | An unknown record line is skipped by current clients (*verified*), so no client reads `wired` into a pass. A mesa-only upgrade still reports `STALE`. A `.deb` repack keeps libjpeg-turbo on upstream's bytes. | Nothing to change; recorded in 1.1 |
| Ecosystem: upstream | WSL gives every process `/usr/lib/wsl/lib` through `LD_LIBRARY_PATH`; the stack drops the variable on purpose. The wiring gives that one directory to the one object that needs it. | Stated in 3.1, with Microsoft's guide as the source |
| Ecosystem: compliance | LGPL libraries are redistributed as binaries; the release notes did not say where the source is. | `publish.py`'s notes name the source tarball, its digest, the patches and the commit (2.5) |
| Generality | The contract, the proof and the scan are per resource, not per family: any of the 107 matrix entries gets them at its next build without a change of its own. The tier is data in the format `tiers.sh` already reads. | Two exceptions stated, not hidden: the seven direct `tar` calls, and the `apk` helpers of the other builders |
| Usability: user | On WSL2 `xlings install graphics` is the whole action, and the banner is true in every state. On aarch64 `xlings install xim:huxerui` resolves. | D12: a broken bridge costs the GPU, not the stack |
| Usability: maintainer | Three commands (2.1). A failed gate names its rule and the file. A non-reproducible build names the first differing file. | 2.3, 2.4 |
| Safety | Only `DT_RUNPATH` is appended, and it is read back. The tool is the index's `patchelf`, digest-checked. No environment variable is set. The ELF's build id is not recomputed. | Nothing to change |
| Cost | 33 aarch64 targets build twice: minutes to tens of minutes each. mesa builds once more: hours. The prerequisite is nine targets on two architectures, each minutes. | D10 names the price; the other-machine level for mesa is a second CI run, not a longer job |
| Honesty | The proof tier (TH) has run and its failures are recorded in 1.4; the T6 chain is being measured on x86_64, and the aarch64 assets this design is for do not exist yet. WSL2 and Panther Lake are acceptance legs, not results. | 1.4, section 9 |

---

## 9. Risks and open questions

| Risk | Mitigation |
|---|---|
| A helper's first build depends on the image's copy of the tool that builds it (stage 0) | its builder block names the stage-0 versions; its next build uses the index's copy, and `--twice` with the other-machine level shows whether the two stages agree |
| The prerequisite delays the batch by nine targets on two architectures | each is minutes; they are built once and shared by every later target. #2091 needs none of them |
| gtk4 on the arm runner exceeds the 120-minute default, twice over with `--twice` | measured first; the resource is named in the workflow's timeout list |
| A resource of this family is not reproducible today and the batch did not know | that is what 2.3 is for: the build fails, names the file, and is not published until fixed |
| D11 changes an existing resource's bytes | only at its next rebuild, which is a new version or revision anyway |
| The scan in `pack()` rejects a resource that names a runtime path matching a factory prefix | the prefix list is corrected with its reason, as `check_elf_hygiene`'s comment already allows runtime home paths |
| GitCode refuses the upload host with 401 after several uploads (gitany#28) | `--region cn` is re-runnable; finished steps report `unchanged` |
| A Debian-built x86_64 payload and a source-built aarch64 one differ in enabled features for one version key | the recipe's `deps` are the contract; the closure walk and a drawing consumer on arm64 are the acceptance |
| util-linux and libselinux have not been built here for either architecture | they are the first two entries tried. libselinux needs no libsepol (measured on the x86_64 payload and its 3.11 sources: audit2why is not in the library's source list), so there is no second static input to pin |
| `res.sh` pins xlings `2026.11.23.1` for the container's SubOS | the rule that `deps` names only what the index has for both architectures keeps it from needing an unpublished resource |
| mesa upgraded alone on WSL2 returns to Cairo until `graphics` is configured again | `xlings subos info` reports `STALE`; the window is recorded in 3.4 |
| PR #2020 and PR #1508 are contributors' work | their diagnoses, patches and harness are kept and credited; both are closed as superseded once their assets are published |

Open questions:

1. D14 and D15 (7.2): the program behind the `pkg-config` name, and whether the sandbox boundary
   is changed now or after the batch.
2. `graphics` on aarch64: GTK 4 renders with Cairo there until the assembler is made
   architecture-conditional. A separate change; wanted next?

---

## Appendix A. The 33 recipes

Versions are the recipes' `latest` on `main`. Deps are the recipe's declared runtime and build
dependencies.

| Recipe | Version | Built today by | Deps |
|---|---|---|---|
| cairo | 1.18.4 | `build-gtk4-stack.sh` | glibc freetype fontconfig libpng pixman zlib glib libX11 libXext libXrender libxcb |
| fribidi | 1.0.13 | nothing | — |
| gdk-pixbuf | 2.44.8 | `build-gtk4-stack.sh` | glibc glib libpng libjpeg-turbo libtiff |
| glib | 2.88.3 (r1) | `build-gtk4-stack.sh` | glibc util-linux libselinux libffi zlib pcre2 |
| graphene | 1.10.8 | `build-gtk4-stack.sh` | glibc glib |
| graphite2 | 1.3.14 | nothing | glibc |
| gtk4 | 4.16.13 (r1) | `build-gtk4-stack.sh` | glibc glib cairo pango harfbuzz fribidi fontconfig gdk-pixbuf graphene libepoxy libpng libtiff libjpeg-turbo libX11 libXext libXi libXcursor libXdamage libXfixes libXrandr libXinerama libxkbcommon wayland |
| harfbuzz | 14.4.0 | `build-gtk4-stack.sh` | glibc freetype glib graphite2 libpng zlib |
| libXcursor | 1.2.3 | `tiers.sh` | libXrender libXfixes glibc libX11 |
| libXdamage | 1.1.7 | `build-gtk4-stack.sh` | glibc libX11 libXfixes |
| libXft | 2.3.9 | `build-gtk4-stack.sh` | glibc libX11 libXrender freetype fontconfig |
| libXi | 1.8.2 | `tiers.sh` | libXext libXfixes glibc libX11 |
| libXinerama | 1.1.5 | nothing | libX11 libXext glibc |
| libXrandr | 1.5.4 | `tiers.sh` | libXext libXrender glibc libX11 |
| libXrender | 0.9.11 | `tiers.sh` | libX11 glibc |
| libdatrie | 0.2.14 | `build-gtk4-stack.sh` | glibc |
| libepoxy | 1.5.10 | `build-gtk4-stack.sh` | glibc libglvnd libX11 |
| libjpeg-turbo | 3.2.0 | `repack-upstream-deb.sh` | glibc |
| libpng | 1.6.43 | nothing | zlib |
| libpsl | 0.23.3 | `build-gtk4-stack.sh` | glibc |
| libselinux | 3.11 | nothing | glibc pcre2 |
| libsoup | 3.6.6 | `build-gtk4-stack.sh` | glibc glib sqlite libpsl zlib nghttp2 |
| libthai | 0.1.30 | `build-gtk4-stack.sh` | glibc libdatrie |
| libtiff | 4.7.2 | `build-gtk4-stack.sh` | glibc libjpeg-turbo zlib |
| libxkbcommon | 1.7.0 | `tiers.sh` | glibc libxcb |
| nghttp2 | 1.70.0 | `build-gtk4-stack.sh` | glibc |
| pango | 1.52.1 | nothing | glibc glib harfbuzz fribidi cairo freetype fontconfig libthai libXft |
| pcre2 | 10.42 | nothing | — |
| pixman | 0.42.2 | nothing | — |
| sqlite | 3.53.4 | `build-gtk4-stack.sh` | glibc zlib |
| util-linux | 2.40.2 | nothing | glibc |
| vulkan-headers | 1.4.313 | nothing | — |
| vulkan-loader | 1.4.313 | nothing | libX11 libxcb libXrandr wayland vulkan-headers glibc |

## Appendix B. The `.wiring` record after this design

```text
dispatch=<libglvnd payload>
vendor=libGLX_mesa.so.0 state=native payload=<mesa payload>
vendor=libEGL_mesa.so.0 state=native payload=<mesa payload>
vendor=libGLX_nvidia.so.0 state=needs-transitive-consumer payload=<nvidia payload>
bridge=wsl-gl-host-link state=wired payload=<mesa payload>
```

Rules, unchanged except for the last line: one fact per line; plain `key=value`; a path is the
whole rest of its line and last; a key a reader does not know is skipped, never refused; the
reader never probes.
