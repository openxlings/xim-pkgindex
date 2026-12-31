# Adding a Package

**English** | [简体中文](zh/10-adding-a-package.md)

From an xpkg to a merged pull request. The exact rules are
[XPackage V2](specs/xpackage-v2.md); this chapter is the path.

## The procedure

1. Open an [Add XPackage](https://github.com/openxlings/xim-pkgindex/issues/new/choose)
   issue: the name, one sentence, the home page, the license.
2. Copy [the template](specs/xpackage-template.lua) to `pkgs/<first letter>/<name>.lua`.
3. Fill in the `package` table and the hooks (below).
4. Add `tests/<first letter>/test_<name>.py` ([Testing](20-testing.md)).
5. Install it in an isolated home, on every platform and architecture it claims.
6. Open the pull request, and link it from the issue.

## The `package` table

```lua
package = {
    spec = "2",
    name = "demo",
    description = "One sentence on what it is",
    type = "package",
    licenses = {"MIT"},
    repo = "https://github.com/acme/demo",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    programs = {"demo"},
    xvm_enable = true,

    xpm = {
        source = "https://github.com/acme/demo/releases/download/v${version}/demo-${os}-${arch_alias}.${ext}",
        linux = {
            ["latest"] = { ref = "1.0.0" },
            ["1.0.0"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = { x86_64 = "<amd64-sha256>", aarch64 = "<arm64-sha256>" },
            },
        },
    },
}
```

- `archs` is checked against the host and fails closed: claim only what you
  tested.
- `programs` names every command the package puts on PATH; the site and the
  routing table read it.
- `latest` is a `ref` to a real version, and only ever moves forward.
- A version without network resources (a script, a config) is an empty table:
  `["0.0.1"] = {}`.

### Choosing how a resource is written

Take the resource from the upstream's own release or its official repository first, then
from a well-known third-party release. Add a CN mirror (USTC, Tsinghua, ...) only when a
well-known one exists and you checked its path and bytes; otherwise declare GLOBAL alone. Without
write access to `xlings-res` you skip CN: a maintainer who has it adds the CN resource later, or
in the same pull request.
Prefer a static (musl) artifact from that official source, and never build from source while
installing.

Keep the `platform -> version` model and pick the first that fits:

| Case | Write |
|---|---|
| a release with regular URLs (the upstream's, or a well-known third party's) | `xpm.source = "<template with ${version}>"` and a per-architecture `sha256` |
| irregular URLs per architecture | a per-architecture map, each `{ url, sha256 }` |
| one special or historical version | an explicit `url` / mirror table in that entry, which overrides `source` |
| a resource the maintainers host on xlings-res | `xpm.source = "xlings-res"` and a per-architecture `sha256`; maintainers with access add it, so ask in an issue |
| an older xpkg | `"XLINGS_RES"`, `res = true`, a single URL, a single hash — still accepted |

**Mirror.** A mirror is optional: a package with `GLOBAL` only is complete, and a client that finds no CN
copy falls back to `GLOBAL`. Declare `ci = { mirror = true }` only if you want the package to be eligible
for a maintainer's copy of the GLOBAL resources to xlings-res; nothing is copied after a merge by itself, and
users fetch that copy only once a `CN` leg points to it. Leave `ci.mirror` out if you declare a well-known
CN mirror in `url`: the lint rejects a changed package that declares both. A mirror never overwrites a
`url`, `ci` or `CN` you wrote. Details: [CI: Mirror and Update](13-ci-mirror-and-update.md).

**Namespace.** A new package that the community or a third party maintains sets
`namespace` in `package`, so its id is `<namespace>:<name>@<version>`. The namespace names
who produced the binaries: an upstream's release published as it is takes the upstream's owner;
a repack, a patched build or a build of your own takes your handle (host the asset yourself and
give its reproducible process in the pull request). A package the official maintainers keep
(owners in `.github/official-owners.txt`) may leave it out, and is then `xim`
([Distribution policy](specs/distribution-policy.md)).

**Binaries** are published here and nowhere else in the two indexes: mcpp-index holds source or
glue and refers to the package (the same policy). State where each binary comes from, who
produced it, the licence that permits redistributing it, and its sha256.

Every architecture has its sha256. Without an authoritative hash, keep the old
form until the resource and its sidecar exist; never publish a new official
binary without one.

## Automatic updates for new packages

Copy the `package.extensions.autoupdate` template from
[CI: Mirror and Update](13-ci-mirror-and-update.md), then replace its source and
asset URLs with verified project paths and cover every supported platform/architecture.
We recommend this for upstream GitHub repositories with **at least 50 stars**;
this is guidance, not an enforced threshold. Packages can remain manually maintained.

The index scans every three days, selects the newest version satisfying all required
resources, and opens a PR for review. Existing version entries and hooks are preserved.
GLOBAL works alone; add a verified CN mirror as required by default, or explicitly
optional after review. Follow that chapter's local checks; CI generates coverage
from the xpkgs. Keep manual-maintenance reasons in an xpkg comment or the PR.

## The hooks

```lua
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")

function install()
    os.tryrm(pkginfo.install_dir())
    os.mv(pkginfo.install_file():replace(".tar.gz", ""), pkginfo.install_dir())
    return true
end

function config()
    xvm.add("demo", { bindir = path.join(pkginfo.install_dir(), "bin") })
    return true
end

function uninstall()
    xvm.remove("demo")
    return true
end
```

- `install()` places the files; without one, the install directory holds exactly
  the archive's entries.
- `config()` registers commands, links into the sysroot, declares environment —
  once per scope, recorded by revision.
- `installed()` is optional. The client asks it only when the payload is missing or the
  records say the install did not finish, and reads "installed" only from a non-empty
  version string (not a boolean). A layout change at an unchanged version is a
  `revision` bump, not a reason to write it.
- Hooks use standard Lua and `xim.libxpkg.*` only: never a host package manager,
  never `.bashrc`, never `PATH` directly (the isolation tests fail them).
- Shared modules under `libs/` answer what several xpkgs would otherwise spell
  each its own way: `xim.pkgindex.winpath` (a path a Windows program accepts),
  `xim.pkgindex.payload` (landing the archive, then naming any file that did not
  land), `xim.pkgindex.library` (a library `mcpp pack` wrote, its descriptions
  and the run-time of its images: [openkal programs](14-openkal-programs.md))
  and `xim.pkgindex.shortcut` (a Start Menu or Desktop entry, best-effort
  by contract). Import one instead of copying the code; the modules' headers are
  the reference. A prebuilt MSVC program whose import tables name the VC++
  runtime DLLs declares `xim:vcruntime` and copies its `bin/` beside the
  executables (app-local deployment) -- it never vendors the DLLs itself.
- A configuration package writes in `config()`, keeps what the user already has,
  and never prints a token.

## Dependencies

```lua
deps = {
    runtime = { "xim:glibc", "xim:gtk3" },
    build   = { "xim:7zip@26.02" },
}
```

- `runtime` is activated in the user's workspace and enters the RPATH closure;
  `build` exists only while `install()` runs and is not on PATH.
- A tool only `install()` uses (7zip, patchelf, cmake) is a `build` dependency;
  ask for it with `pkginfo.build_dep("7zip")` — the **bare** name.
- Ask for a runtime dependency with the coordinate you declared:
  `pkginfo.dep_install_dir("xim:glibc")`. Never rebuild a payload path yourself.
- Use the split form; do not mix a positional list with `build`
  (`tests/test_deps_shape.py`).
- A payload that carries its own libraries and finds them through
  `$ORIGIN` (xPack, some Electron and Bun apps) declares **no** loader
  dependency: declaring `xim:glibc` makes elfpatch replace its `DT_RPATH`, and
  its own libraries stop being found while the install reports success. Decide
  from the measured `DT_NEEDED` closure (`LD_TRACE_LOADED_OBJECTS=1 <bin>`), and
  run the program once in its test — `--version` does not show it.
- A library the payload loads with `dlopen()` is a runtime dependency too:
  xlings writes the payload's `DT_RUNPATH` from its runtime dependencies, and
  glibc resolves a `dlopen()` issued by an object that has `DT_RUNPATH` only
  there, in `LD_LIBRARY_PATH` and in the system directories — never in the
  `DT_RPATH` of the program that loaded it (`slint`).

### Constraints, a version's own dependencies, binding

Needs a client of 2026.12.14.1 or newer, which every recipe below states as `min_client`
([spec §4.8](https://github.com/openxlings/libxpkg/blob/main/docs/spec/xpkg.md)).

- A dependency is `name` or `name@<constraint>`: an exact version (`2.15.0.1`), a prefix
  (`15.1`), `^`, `~`, a comparison, or comparisons joined by a space, all of which
  must hold (`>=1 <4`). The same grammar names a program's `runner`. A constraint without
  the `@` (`xim:okrun>=0.7.1`) is still read; the checker warns (`constraint-without-at`).
- A version entry may write its own `deps`. Each field it writes (`runtime`, `build`)
  is the version's whole list for that field; a field it omits is the platform's. Nothing
  is merged, so a version that lost a dependency writes the field without it.
- A runtime dependency is bound to the version it resolved to when the dependent was
  installed (`bound`, the default). A plugin or a wrapper that has to run on what the user
  keeps active writes `{ "plugin-host@^2", bind = "follow" }`: `xlings use` then refuses a
  switch that leaves the constraint, and says the three ways on. `bind` on a `build`
  dependency is an error (`bind-on-build`).
- A recipe that writes an entry's `deps` or a table item states `min_client = "2026.12.14.1"`
  or newer (`deps-min-client`), so an older client does not install the wrong set.

### ELF fields

A hook that changes an ELF file's interpreter, search path, soname or needed libraries
calls the module `elf` (`elf.read`, `elf.edit`, `elf.edit_many`); xlings writes the file
itself and checks it before it replaces the original. xlings no longer installs `xim:patchelf`
for a recipe: one that calls the program declares it, as before. A recipe that moves to `elf`
states `min_client = "2026.12.14.1"` or newer, and until the client floor of this index is
that version, recipes that call `patchelf` stay as they are.

## Versions

- A version key is the upstream version, as upstream writes it (`binutils`
  2.47, `linux-headers` 6.18.64).
- A repackaging of the same upstream version — a rebuild against other
  dependencies, a corrected archive, a changed layout — is a `revision` of that
  version entry with a new asset (`<version>-r<N>`), never a new version key
  ([XPackage V2](specs/xpackage-v2.md#revision--a-packaging-change-under-an-unchanged-version)).
- A raised `revision` states `floor` beside it, the oldest installed revision
  still usable; the index CI asks for it. It is the new revision after a repair
  an installed payload needs (a loader or relocation error, changed exported
  directories, library names or ABI, a file a dependent now needs), and
  otherwise the floor the entry had, `0` where it had none
  ([when to raise `floor`](specs/xpackage-v2.md#when-to-raise-floor)).
- A build from another source tree — an upstream version with a correction
  upstream has not released — is a key of its own with a prerelease marker
  (`ninja` 1.13.2-mcpp.1).
- A published key is never renamed or removed. Keys made before this rule
  stay as they are (`binutils` 2.42.1, the 2.42 payload); later versions
  follow it.
- A package leaves the index only by the maintainers: the change deletes its
  recipe and names it, with the reason, in `.github/removed-packages.txt`.
  Package CI refuses any other deletion, and an updater branch never deletes.
- A snapshot is a prerelease named by its publisher's release (`arm-mingw-gcc`
  17.0.0-2026.12.19, Arm's v2026.12.19): eight or more hex digits after a dash
  read as a commit, which has no release order for the updater.
- **A version some architectures lack is an entry that lists the others.** A
  request with no version, a range or `latest` is answered among the versions
  of the host's architecture (xlings 2026.12.20.1, xpkg §4.4), so a recipe
  never deletes, when it is read, the versions another architecture lacks.
  An entry with no artifact of its own states its architectures with empty
  tables (`["0.1.0"] = { x86_64 = {} }`).

### Programs, versions and flavors (xlings 2026.12.20.1)

A registered version is a program name and a version, and one package holds
it: xvm refuses a second package that registers the same pair
(`xvm-ownership-conflict`). One program name, several distributions:

- **An aggregate entry chooses; the concrete package registers.** `xim:gcc`
  on Windows only chooses the GCC of the architecture by `deps`, with no
  artifact of its own (`["16.2.0"] = { x86_64 = {}, deps = { runtime = {
  "xim:mingw-gcc@16.2.0" } } }`); `mingw-gcc`, `mingw-w64` and `arm-mingw-gcc`
  register the GCC group. An aggregate entry registers no program.
- **The line an aggregate entry chooses registers with no flavor;** every
  other package that registers the same names states a flavor,
  `xvm.add(name, { flavor = "<word>" })`: a lowercase word that begins with a
  letter, the version then `<version>-<flavor>` (xpkg §7.2). The words in use
  are not renamed: `musl`, `aarch64-musl`, `riscv64-musl`, `zulu`, `temurin`,
  `corretto`. `xvm.remove(name, { flavor = "<word>" })` names it the same way.
- **A target-prefixed name is its own program** (`x86_64-w64-mingw32-gcc`,
  `aarch64-linux-musl-gcc`), registered at the package's version with no
  flavor.
- `tests/test_program_versions.py` refuses a program name and version that two
  recipes register on one platform and architecture. A version a recipe maps
  in code is not seen by it: `mingw-w64` 13.0.0 registers `gcc` as 15.1.0 and
  its prefixed names as 13.0.0, kept as installed users have them.

## Rules that keep packages correct

- **A library payload does not carry the compiler's runtime.** On Windows that is
  `vcruntime140*.dll`, `msvcp140*.dll`, `concrt140.dll`, `vccorlib140.dll` and the
  `Microsoft.VC*.CRT` directory; only the toolset package (`msvc`) has them
  (`tests/test_no_compiler_runtime_in_payloads.py`).
- **A target sysroot is not a host library.** A cross or bare-metal sysroot
  (`picolibc-riscv`) never puts its headers into the SubOS's `usr/include`, uses
  one sha256 for every platform (its bytes do not depend on the host), and sets
  no `ci`.
- **A hook asks the host, not a program of the system.** `fs.chmod(path, "+x")`,
  `fs.extract(archive, dir [, { strip = n }])`, `fs.copy`, `fs.move`, `fs.symlink` and
  `fs.list` answer alike on every system, take a value as it is, and work where there is
  no `chmod`, `tar` or `unzip` (`tests/test_hooks_use_the_host.py`). What a SubOS is
  given is declared, not copied: `sysroot.declare_headers_tree`,
  `sysroot.declare_pkgconfig`.
- **A file a hook needs besides the entry's resource is asked of xlings by its digest.**
  `fs.download(url, { sha256 = "<h>" })`, or a list of `{ url, sha256 = "<h>" }`, answers with
  the paths of the files (libxpkg 0.0.80, xlings 2026.12.31.1): several come at once, another
  address is asked where one fails, and what was fetched before is taken from the cache. While
  this index accepts an earlier xlings, ask `if fs.download then` and keep what the recipe did.
- **A hook writes its own places, and says what else it writes.** Its own places are the
  package's directory in the store, the SubOS it configures and its temporary directory; from
  xlings 2026.12.31.1 the kernel holds a hook to them. The download is not among them: an archive
  is unpacked in a directory of the hook's own, and a resource that is one file is put into the
  install directory by `payload.place("<name>")` (`xim.pkgindex.payload`), executable, and the
  download left as it is. A package that writes the person's
  configuration declares `hook_access = {"user"}`, one that registers something with the
  operating system `hook_access = {"system"}`; declaring it raises no `revision`. A person who
  has to do without the boundary turns it off for one command with `XLINGS_HOOK_BOUNDARY=off`.
- **What config does is versioned by `revision`.** A change to what `config()`
  registers, links, declares or writes raises the version entry's `revision`, or
  scopes that already configured it never see the change; `floor` rises with it
  where the scope the earlier recipe configured is wrong for a dependent.
  `config()` never writes scope-specific data into the shared payload.
- **A prebuilt native program is fetched as it is, not picked by a script.** Prefer
  a platform archive taken directly (`esbuild`, `codex`); where a package manager
  is the only distribution, install with its install scripts off and choose the
  platform package in the xpkg (`bun`, `openclaw`). A script that runs the
  binary it downloads does so before xlings rewrites its loader: on a host without
  `/lib64/ld-linux-x86-64.so.2` (Alpine; the Luban host machine every Windows and
  macOS install goes through) that worked only since xlings 2026.11.22.1, and on a
  host whose glibc is older than the binary needs it never does.
  `native-binary-hosts.yml` installs these xpkgs where both assumptions fail.
- **Hard links in an archive are the client's to handle.** Android's app
  sandbox, FAT and exFAT refuse `link(2)`; from xlings 2026.10.10.2, this
  index's floor (`index-compat.json`), extraction copies a refused hard link.
  An upstream archive is mirrored as published. Payloads this index builds
  still pack with `tar --hard-dereference` (`tools/res/build.sh`).
- **A hook does not guess the architecture from its environment** on clients
  before 2026.10.8.1, where `os.arch()` is absent in hooks: detect from the
  payload's content (`os.isfile` on the loader it ships).
- **Shell completion is declared, not written into a profile.**
  `xvm.add("tool", { bindir = ..., completion = { bash = "share/completion/tool.bash", zsh = "share/completion/_tool", fish = "share/completion/tool.fish", pwsh = "share/completion/tool.ps1" } })`
  (libxpkg 0.0.68): each file is linked where its shell looks, follows
  `xlings use` and goes with the version, and xlings' profile loads it. xlings
  rewrites its profile (`config/shell/xlings-profile.*`) at each upgrade, and
  `tests/test_no_recipe_profile_write.py` refuses a recipe that names it.

## Test it locally

```bash
xpkgindex-update inspect
pytest tests/<letter>/test_<name>.py -m "static or isolation"
```

Installs use an isolated home, never your own:

```bash
TMP_HOME="$(mktemp -d)"
XLINGS_HOME="$TMP_HOME" xlings config --add-xpkg pkgs/<letter>/<name>.lua
XLINGS_HOME="$TMP_HOME" xlings install <name>@<version> -y
XLINGS_HOME="$TMP_HOME" xlings remove <name> -y
```

For several architectures, check the resolution on x86_64 and aarch64; for
mirrors, the real GLOBAL and CN responses and their sha256s.

## The pull request

Open it on your fork first, let it pass, then open it here and link the fork's run
([Distribution policy](specs/distribution-policy.md#the-pull-request-g6) has the commands).
Maintainers whose branch is in this repository, and the update bot, are exempt.

The description gives:

- what the package is, and its platforms and architectures;
- the resources: source, version, mirror release, sha256s;
- whether install, config or uninstall change the user's environment;
- what you ran: commands, pytest, the isolated install;
- when `latest` moves, the verified version it points to;
- optionally, which agent and model you used (the pull request template has the lines).

Labels are hints that a workflow adds; nothing checks them. Descriptions and logs are public and
an edit keeps the old text in the history, so remove local absolute paths, user names, host
names, e-mail addresses and tokens before you post.

Commits follow `<type>(<scope>): <description>` — `feat(pkg): add foo 1.2.0`,
`fix(index): add missing aarch64 checksums`. A pull request merges once Linux,
macOS, Windows and the index checks pass.

## Where the boundaries are

xlings and libxpkg are the only parser of an xpkg, its compatibility rules and
its resource resolution; this index declares data and hooks. An xpkg never
re-implements platform detection, resource-server URLs or template expansion.
