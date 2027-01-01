# openkal-devkit

The packages that are enough to write, build, run and pack a C++23 program (`import std`) for openkal, as one package
that holds no files.

- **Kind**: dependency-only (`spec = "2"`, no resource, `xvm` group). Maintained in this index; no upstream.
- **Platforms**: `openkal`, and `linux`, `macosx`, `windows` by inheritance: one list for every system, and each system
  takes a package from its own table where that package has one.
- **Versions**: dated. A kit version states `llvm`, `libokrt-dev` and `mcpp` at one version each, because mcpp's default
  openkal platform names the compiler and the library. A raise of mcpp or of that platform is a new kit version. The
  other entries are not versioned.
- **Not in the kit**: the translated modules of a web page (`openkal-devkit-web`), which need a command `okbc` has not
  released.

## What the hooks do

- `install`: nothing; there is no payload.
- `config`: registers `openkal-devkit` as a group.
- `uninstall`: removes the group.
