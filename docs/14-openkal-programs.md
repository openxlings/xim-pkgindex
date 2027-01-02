# openkal Programs

**English** | [简体中文](zh/14-openkal-programs.md)

A program built for an ok-image target (`x86_64-openkal`, `aarch64-openkal`) is
one image per architecture, and the same image runs on Linux, macOS and Windows
through a loader, `okrun`. Its xpkg states that once: one asset for every
system. The xpkgs `pkgs/o/okrun.lua` (the loader) and `pkgs/m/mcpp-ide.lua`
(a program) are the reference.

## What the asset is

`mcpp pack --target <arch>-openkal` over openkal-platform writes a **universal
package** ([mcpp SPEC-014](https://github.com/mcpp-community/mcpp/blob/main/docs/specs/packaging.md)):
one archive with one top-level directory holding

| Path | What |
|---|---|
| `lib/<arch>/<name>.oke` | the image of each architecture |
| `bin/<name>`, `bin/<name>.cmd` | launchers: they pick this machine's architecture and start `okrun` |
| `libexec/okrun/<os>-<arch>/` | the loader of each system, only in a `--mode self-contained` package |
| `mcpp-package.json` | the package's description: legs, systems, how it starts, every file with its sha256 |

The archive is the same file for every system, so its sha256 is one value.

## Its platform

An image is no system's program, and its recipe says so: `openkal` is a platform of `xpm`, equal to `linux`, `macosx`
and `windows` (xpkg spec, section 4.10). The versions are in that table alone.

```lua
xpm = {
    openkal = {
        deps = { runner = "xim:okrun@>=0.10.0" },
        ["latest"] = { ref = "5.5.1" },
        ["5.5.1"] = { url = { GLOBAL = "...", CN = "..." }, sha256 = { x86_64 = "<h>", aarch64 = "<h>" } },
    },
    linux   = { inherits = "openkal", deps = { "xim:okrun@>=0.10.0" } },
    macosx  = { inherits = "openkal", deps = { "xim:okrun@>=0.10.0" } },
    windows = { inherits = "openkal", deps = { "xim:okrun@>=0.10.0" } },
}
```

- A client takes a package from its own system first and from `openkal` after it, or in the order an environment states
  (`platforms = ["openkal", "host"]`), and a person names one with `--platform openkal`. A package may have both: the
  system's own program in `linux`, the image in `openkal`.
- What starts the image is `deps.runner` and no dependency of `openkal`: a system that starts images itself takes none.
  Without the key the runner is `xim:okrun`, whichever version.
- The three rows below it are for clients before xlings 2027.1.2.1, which look their own system up. They hold no
  `latest`; versions of an earlier form, one archive a system, stay in them. They go when the index's lowest client takes
  packages from `openkal` itself (`index-compat.json`). A recipe whose versions are a local table names that table for each
  platform instead.
- `tests/test_openkal_platform.py` checks these. A new version is written into `openkal` alone, by the package's release
  or by the updater (`extensions.autoupdate`, whose `url` is declared for `openkal`).

## The xpkg

- `archs` names the architectures whose images the package holds.
- `openkal` names the URL and its sha256, and the systems read that table.
- A package that does not carry its loader states it as the runner. A
  `--mode self-contained` package carries the loader of each system it names and
  states none.
- `install()` moves the archive's one top-level directory to the install
  directory; `config()` registers the launcher with xvm: `bindir` is `bin/`,
  and on Windows the command is the `.cmd` launcher (`alias = "<name>.cmd"`).

`mcpp emit xpkg --package <archive> --url <release prefix>` writes these parts
from `mcpp-package.json`; the xpkg adds what an index states and a package
does not (authors, licenses, the CN mirror, the version history).

## The loader

`okrun` is the loader as a program of each system and architecture, built
by openkal-image's `release binaries` workflow over openkal-platform's hosted
arrangement (static on Linux, no SDK on macOS, no MSVC run-time on Windows);
`okld`, the linker and bundler of ok images, is built and described the same
way. Each xpkg is per system, one asset and one sha256 per architecture of
the rows the workflow builds (`linux-x86_64`, `linux-aarch64`,
`macos-aarch64`, `windows-x86_64`), and is written by
`mcpp emit xpkg --package` from the four archives.

A program whose package is not universal (one archive per system, such as
`mcppls`, whose payload carries a system's clangd) keeps an xpkg per system.

## The run-time

`libokrt` is the C and C++ standard library of images as an image of its own.
A program packed with `--mode system` does not carry it. Its xpkg depends on
`xim:libokrt@>=<version>`, the version its images need, and places it beside
them when it is installed:

```lua
import("xim.pkgindex.library")

function install()
    -- ... the archive's directory is moved to the install directory
    return library.run_time("lib/${arch}")
end
```

The images keep a link to the home's own directory of the run-time, so an update
of `libokrt` reaches every program without another install
([run-time families](specs/xpackage-v2.md#run-time-families-exportsruntimeabi)).
A program packed with `--mode vendored` or `self-contained` carries the part of
the run-time it uses and depends on nothing.

## Libraries and plugins

A library `mcpp pack` wrote is described by `mcpp emit xpkg --package` as well.
The xpkg holds data and two calls:

```lua
import("xim.pkgindex.library")

-- the leg whose .pc and .cps an environment of each system is shown
local legs = { ["linux-x86_64"] = "lib/x86_64-linux-gnu" }

function install() return library.install(legs) end
function config()  return library.config(legs) end
```

`install` places the archive, makes the paths of the shown descriptions
absolute and places the run-time beside images that take it from the machine.
`config` declares those descriptions into the environment, for build systems
other than mcpp, and registers each plugin under the interface it provides,
`lib/openkal/plugins/<interface>/<package>/`. A package of images alone is one
archive for every system and has no entry in `legs`.

## Resources

GLOBAL is the upstream release; CN is the same bytes on
`gitcode.com/xlings-res/<package>` (uploaded with `gitany asset upload` and
verified by download), so one sha256 serves both regions.

## The ok package (`.okb`) and a recipe with two clients

`mcpp pack --pkg-format okb` writes a raw ok package: the `okb.json` manifest and
one `<arch>/<name>.oke` image per architecture. A recipe can publish it as one
asset for every system and register it in two ways from the same `spec = "1"`
file:

- A new client registers `xvm.add(name, { file = "xlings.okb", format = "ok" })`;
  the entry's built-in libokrun loads the package through the `@loader` path and
  no external `okrun` package is needed.
- An old client (libxpkg 0.0.69, before `file`/`format`) copies the package to
  the payload root and registers `xvm.add(name, { bindir = install_dir })`, where
  the payload root carries a native launcher. For `xlings` the release appends
  the four host doors under `libexec/xlings/<os>-<arch>/xlings-door[.exe]`; the old
  client's recipe extracts the host door as the payload root's `xlings[.exe]`,
  and the old client's `use` copies it over the home entry. The door reads the
  active registration's package.

The recipe chooses the branch by the capability probe of xpkg section 6.4
(`import("xim.libxpkg.elf").read` is a function on the new client, a table on
the old one), not by parsing client versions; `install()` and `config()` branch
on the payload (`xlings.okb` present or not). Historical platform archives take
the existing archive branch. The reference is `pkgs/x/xlings.lua`.

## The development kit

`openkal-devkit` is the list of packages that is enough to write, build, run and pack a C++23 program for openkal: the
compiler, the linker and profiler of images, the standard library for builds, `mcpp`, a shell and the common commands,
`curl`, `git`, an editor, the CA bundle and the terminal descriptions. It holds no files, and every entry stays a
package with its own versions. `llvm`, `libokrt-dev` and `mcpp` are stated at one version each, because mcpp's default
openkal platform names the compiler and the library; a raise of any of them is a new version of the kit.

```bash
xlings install openkal-devkit
```
