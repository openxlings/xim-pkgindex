# WebAssembly Programs

**English** | [简体中文](zh/16-wasm-programs.md)

A program built for WASI (`wasm32-wasip1`, or a component for `wasm32-wasip2`)
is one file for every system and architecture. Its xpkg registers that file with
`format = "wasm"`, and xlings starts it with `xim:wasmtime`, the package that
declares how the format is run. The xpkgs `pkgs/w/wasmtime.lua` (the runner) and
`pkgs/q/qjs-wasi.lua` (a program) are the reference.

## The xpkg

- `linux`, `macosx` and `windows` each name the same URL and the same sha256.
- The runner is a runtime dependency in each table, and the program names it with
  the same constraint:

```lua
deps = { runtime = { "xim:wasmtime@>=52" } },
```

```lua
function install()
    fs.mkdir(pkginfo.install_dir())
    fs.copy(pkginfo.install_file(), path.join(pkginfo.install_dir(), "tool.wasm"))
    return true
end

function config()
    xvm.add("tool", { file = "tool.wasm", format = "wasm", runner = "xim:wasmtime@>=52" })
    return true
end
```

- The constraint states the oldest runner the program was tried on.
- `xlings info <package>` shows the format.

## What the program gets

| | |
|---|---|
| Name and arguments | those of the command, unchanged |
| Standard input, output and the exit status | the command's |
| Environment | the caller's variables |
| Network | the caller's (`wasm32-wasip2`; `wasm32-wasip1` has no sockets) |
| Files | the directory the command is started in, and what is beneath it |

A WASI program resolves its relative and its absolute names from one root, so the
directory it is started in and the machine's root are not both given. An absolute
path or one that begins with `..` is not found. A file elsewhere is reached from
its own directory, or by starting the runner by hand:
`wasmtime run --dir=<directory>::/ <file.wasm> <arguments>`.

## What is not a WASI program

A module built with Emscripten for a browser or for Node.js imports functions of
its JavaScript part, which this runner does not have. Such a program is packaged
with its `.js` file and depends on `xim:node`. A library module without a
`_start` function is not a program.
