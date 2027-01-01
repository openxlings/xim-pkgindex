# Official Resources

**English** | [简体中文](zh/11-official-resources.md)

The binaries this index installs from its own servers: where they live, how they
are built, and the gates a release passes before an xpkg names it.

An xpkg does not start here. A package points at the upstream's own release, or a well-known
third party's, and `xlings-res` is where the maintainers host what that cannot serve: a repack,
a layout fix, a build the upstream does not publish, and the CN (GitCode) side of a package
whose upstream has no well-known mirror. Only maintainers with access write to it: contributors
skip CN or ask in an issue, and the gates below are the maintainers'.

## Where they live

`xpm.source = "xlings-res"` resolves to the official resource servers, one
organisation on two hosts with byte-identical content:

| Region | Server |
|---|---|
| `GLOBAL` | `https://github.com/xlings-res` |
| `CN` | `https://gitcode.com/xlings-res` |

A resource is `xlings-res/<package>`, a release per version, assets named
`<name>-<version>-<os>-<arch>.<ext>` with a `.sha256` sidecar. A client tries its
region first and keeps the other as a fallback; the sha256 in the xpkg decides
what is accepted, so a lagging mirror is refused, never trusted.

Index artefacts (`xlings-res/xim-index`) are a separate kind of resource with
their own pointers; a package's binaries never go there, and an index never goes
into a package's release.

## Mirrored or built

| Kind | Example | How it gets there |
|---|---|---|
| mirrored | a third-party release with `ci.mirror = true` | the mirror workflow verifies and copies it ([CI](13-ci-mirror-and-update.md)) |
| built here | bwrap, pasta, e2fsprogs, limine, qemu-system, gcc for aarch64 | the resource factory, `tools/res/` |

Not every built resource is a `res-build` target yet. `glibc` is built natively on both
architectures by `.github/workflows/glibc-build.yml` (dispatched with the revision it
names). `glib`, `gtk4` and the GTK 4 stack under them are `res-build` targets now: tier
`T6` of the graphics factory (`tools/res/graphics/tiers.sh`), built from upstream's
release on both architectures in a SubOS, with the helper programs of tier `TH` built
ahead of them from upstream's release too. `tools/res/graphics/build-gtk4-stack.sh` is
retired -- the tier holds its order and its options. All publish through the same gates
below.

## The resource factory

`tools/res/build.sh <what> <version> <out>` builds one resource on the
architecture it is for. The `res-build` workflow runs it on `ubuntu-24.04` and
`ubuntu-24.04-arm`:

- everything it needs runs in a container **pinned by digest** (Alpine for
  static musl builds, Debian for what links glibc); the runner needs only docker;
- every upstream input is checked against the digest in `tools/res/inputs.txt`;
- a program for every system is an image of openkal, the resource `<package>-openkal`: `tools/res/images/<package>` is
  laid over the upstream source and built by the pinned mcpp for both architectures into one `<package>-<version>.okb`
  ([openkal programs](14-openkal-programs.md)). Each architecture's machine builds the file and starts its own image;
  the second file is the same bytes or is refused. mcpp and the platform the images are for are inputs as the sources
  are (`tools/res/inputs.txt`);
- every build checks what it made — it runs, it is static where it says so, it
  needs only glibc where it links it, it holds no hard link — before it is an
  artifact;
- `libaio`, `numactl` and `libcurl` also reject unreadable ELF metadata,
  RPATH/RUNPATH, DWARF `.debug_*` sections and known factory/CI path prefixes.
  Ordinary runtime home paths are allowed; `--strict-tmp` additionally scans
  every payload file for temporary paths;
- every archive is reproducible (members sorted, mtime fixed, no gzip timestamp: two
  builds of one input give one digest), and the graphics builds and `glibc` keep the
  build machine out of what they publish: DWARF stripped, the unpack directory mapped
  out of the objects, what the link left behind cleared
  (`tools/res/graphics/scrub-builder-paths.py`), and the build fails on any file that
  still names the work tree, the xlings home or the user's directory;
- each payload carries a `README.provenance`: its inputs, their digests, the
  container, and the packages installed inside it; a tree with uncommitted changes
  says `+dirty` in it, and such an asset is not published;
- `build.sh <what> <version> <out> --twice` builds the resource twice in fresh
  containers and compares the two archives: it fails naming the first file that
  differs and writes `<out>/rebuild.json` beside the asset, so "reproducible" is a
  measurement of that build;
- the containers export `SOURCE_DATE_EPOCH=0` (`debian()` and `alpine()`), so
  `__DATE__`, archive stamps and the like are the epoch on every machine;
- every file of a packaged payload -- not only the ELF files -- is scanned for
  factory paths (`/w/…`, `/home/runner/…`, `scratchpad`, `.xlings_data`), and so is
  the graphics family's own payload after its `README.provenance` is written;
  nothing published is ever replaced: a new build means a new version or revision.

```bash
gh workflow run res-build.yml --ref <branch> -f only=qemu-system
gh workflow run res-build.yml --ref <branch> -f publish_runs="<run-id>" -f execute=true
```

The first builds one resource on a branch; the second publishes the artifacts of
runs already made, in the protected `xlings-res-publish` environment. `only` takes a
comma-separated list (`-f only="bison,flex,pkgconf"`), so a batch is one dispatch.

The same verb is available locally, against a directory of built artifacts:

```bash
python3 tools/res/publish.py <dir> --region all --execute   # seed and mirror, GLOBAL and CN
python3 tools/res/publish.py <dir> --admission <topic>      # write the batch record
```

`--region` is `global`, `cn` or `all`; the GitHub release is the seed and the
GitCode release the mirror, and the record's `mirror_verification` holds the digest
read back from each. Publishing from a branch is what a release candidate does --
CI's publish job runs on `main` only.

A corrective revision whose change is confined to the archive (its directory
renamed, a file added) is derived from the published archive of the revision
before it, by `tools/res/revision.py`: every file it does not name is that
archive's, byte for byte, and a zip comes out as the same bytes on every run.
The Windows payload of `llvm` 23.1.3-r4 and the FreeBSD bases 14.5-r3 are made
this way.

**Self-hosting is the direction, not yet the state.** Inside the factory's
containers, build tools come from the distribution's package manager (Alpine's
`apk`, Debian's `apt`). The goal is a factory whose tools are themselves
installed from this index by xlings, so that every resource is built only from
things this ecosystem publishes; until then the container digest and
`README.provenance` record exactly what was used.

## The gates

A resource is named by an xpkg only after all of these hold:

1. **Every platform and architecture** the xpkg claims has an asset on GitHub;
   when the xpkg names a CN address, on GitCode too, with the same name (the CN
   copy is optional, see 2).
2. **One build is the authority**: the sha256 is computed from it, then each copy
   (upstream, GitHub, GitCode) is downloaded and compared byte for byte. GitCode
   is verified with GET, not HEAD (it answers HEAD with 401).
   `tools/res/graphics/publish.sh` tries the GitCode half again with a pause
   (GitCode answers 401 to uploads after a few in a row) and exits 3, naming the
   package, when its copy does not read back. CI reads back the CN address of
   every version and architecture a change adds on the mirror
   (`check-revision.lua --cn-resources`, `.github/scripts/cn-mirror-check.py`):
   a 404 or a slow mirror host is a warning that names the entry, not a failure.
   The CN copy is optional: a client that does not find it falls back to `GLOBAL`.
3. **The `.sha256` sidecar exists** for every asset; `xpkgindex-update apply --plan plan.json`
   fails, changing nothing, when a supported architecture's hash is missing.
4. **`latest` moves only to a verified version**, and never backwards when an
   older version is added.
5. **A published resource never changes.** A rebuild (a patch, a prefix, a layout
   fix, a hard link removed) is published under a new tag and asset name,
   `<version>-r<N>`, and the version entry's `revision` becomes N. The old asset
   stays as it is: a client with a cached index still holds its hash.
   `.github/scripts/check-revision.lua` refuses a changed resource without a
   higher revision, and a raised revision without `floor`. A rebuild that fixes
   what an installed payload gets wrong for its dependents (a loader or
   relocation error, changed exported directories, library names or ABI, a
   missing file a dependent needs) states `floor = N`; one that does not (a hard
   link removed, a layout change for one platform) keeps the floor the entry
   had, `0` where it had none, and installed payloads keep working
   ([when to raise `floor`](specs/xpackage-v2.md#when-to-raise-floor)).

## The xlings release

A new xlings release is installable once `pkgs/x/xlings.lua` names it. The release
publishes a universal bundle (`xlings-<ver>-bundle.tar.gz`), the raw ok package
(`xlings-<ver>.okb`) and, during the transition, the four platform single-file
archives for older `quick_install` copies, each with a `.sha256` sidecar (12
assets). Both `xlings-res/xlings` on GitHub and GitCode hold the same 12 assets
(GitCode is filled with `gitany`); the index change merges after both are
verified.

`tools/bump_index.py <version>` writes the new version into every platform block
with the explicit GLOBAL and CN `.okb` URL templates and the same digest for each
architecture, and moves `latest`. Platform single-file archives are not written
into the index. The recipe (`docs/14-openkal-programs.md`) serves the `.okb` on
new clients and old clients alike.
