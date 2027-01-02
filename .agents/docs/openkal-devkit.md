# openkal-devkit

The packages that are enough to write, build, run and pack a C++23 program (`import std`) for openkal, as one package
that holds no files.

- **Kind**: dependency-only (`spec = "2"`, no resource, `xvm` group). Maintained in this index; no upstream.
- **Platforms**: `openkal`, and `linux`, `macosx`, `windows` by inheritance: one list for every system, and each system
  takes a package from its own table where that package has one.
- **Versions**: dated. A kit version states `llvm`, `okld`, `okprof`, `libokrt-dev` and `mcpp` at one version each, because
  the openkal platform mcpp has built in names the releases it builds with. A raise of mcpp or of that platform is a new kit
  version. The other entries are not versioned. 2027.1.2 left `okld` and `okprof` to the index; a page that had the newest of
  them could not build, for it was asked for 0.10.10.
- **Not in the kit**: the translated modules of a web page. They are no part of a system: they are made from an image by what
  starts it, and the site of the kit keeps them as files.

## What the hooks do

- `install`: nothing; there is no payload.
- `config`: registers `openkal-devkit` as a group.
- `uninstall`: removes the group.
