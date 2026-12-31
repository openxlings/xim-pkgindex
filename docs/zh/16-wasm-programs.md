# WebAssembly 程序

[English](../16-wasm-programs.md) | **简体中文**

为 WASI 构建的程序（`wasm32-wasip1`，或 `wasm32-wasip2` 的组件）是一个文件，适用于每个系统与架构。
它的 xpkg 以 `format = "wasm"` 登记这个文件，xlings 以 `xim:wasmtime` 启动它；后者声明了这种格式如何运行。
参考配方是 `pkgs/w/wasmtime.lua`（运行器）与 `pkgs/q/qjs-wasi.lua`（程序）。

## xpkg

- `linux`、`macosx` 与 `windows` 写同一个 URL 与同一个 sha256。
- 运行器是每个表中的运行时依赖，程序以同样的约束指明它：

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

- 约束写明试过的最旧的运行器版本。
- `xlings info <package>` 显示程序的格式。

## 程序得到什么

| | |
|---|---|
| 名字与参数 | 命令的名字与参数，不作改动 |
| 标准输入、输出与退出状态 | 命令的 |
| 环境 | 调用者的变量 |
| 网络 | 调用者的（`wasm32-wasip2`；`wasm32-wasip1` 没有套接字） |
| 文件 | 命令启动时所在的目录及其下的内容 |

WASI 程序的相对路径与绝对路径由同一个根解析，因此不能同时给出启动时所在的目录与机器的根。绝对路径与以 `..`
开头的路径找不到文件。其他位置的文件，在它所在的目录中启动程序来取得，或直接启动运行器：
`wasmtime run --dir=<directory>::/ <file.wasm> <arguments>`。

## 不是 WASI 程序的

以 Emscripten 为浏览器或 Node.js 构建的模块导入它的 JavaScript 部分中的函数，这个运行器没有这些函数。
这类程序与它的 `.js` 文件一起打包，并依赖 `xim:node`。没有 `_start` 函数的库模块不是程序。
