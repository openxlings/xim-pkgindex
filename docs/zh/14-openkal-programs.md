# openkal 程序

[English](../14-openkal-programs.md) | **简体中文**

为 ok 映像目标（`x86_64-openkal`、`aarch64-openkal`）构建的程序，每个架构一个映像；同一个映像经加载器
`okrun` 在 Linux、macOS、Windows 上运行。xpkg 因此只陈述一次：一个资产对应所有系统。参照的 xpkg 是
`pkgs/o/okrun.lua`（加载器）与 `pkgs/m/mcpp-ide.lua`（程序）。

## 资产

在 openkal-platform 上执行 `mcpp pack --target <arch>-openkal` 写出**通用包**
（[mcpp SPEC-014](https://github.com/mcpp-community/mcpp/blob/main/docs/specs/packaging.md)）：
一个归档，单一顶层目录，包含

| 路径 | 内容 |
|---|---|
| `lib/<arch>/<name>.oke` | 每个架构的映像 |
| `bin/<name>`、`bin/<name>.cmd` | 启动器：选择本机架构并启动 `okrun` |
| `libexec/okrun/<os>-<arch>/` | 每个系统的加载器，仅 `--mode self-contained` 的包携带 |
| `mcpp-package.json` | 包的描述：腿、系统、启动方式、每个文件及其 sha256 |

归档对每个系统都是同一个文件，因此 sha256 只有一个值。

## 所属的平台

映像不是某个系统的程序，配方如实写出：`openkal` 是 `xpm` 的一个平台，与 `linux`、`macosx`、`windows` 对等
（xpkg 规范第 4.10 节）。版本只写在这一个表中。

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

- 客户端先从自己的系统取包，其后才是 `openkal`；环境可以声明另一种顺序（`platforms = ["openkal", "host"]`），人也可以用
  `--platform openkal` 指名。一个包可以两者都有：`linux` 中是系统自己的程序，`openkal` 中是映像。
- 启动映像的程序写作 `deps.runner`，不写作 `openkal` 的依赖：自己启动映像的系统不取它。不写这个键时，运行器是
  `xim:okrun`，版本不限。
- 其下三行供 xlings 2027.1.2.1 之前的客户端使用，它们只查找自己系统的表。这三行不写 `latest`；较早的、每个系统一个归档的
  版本仍留在其中。索引的最低客户端（`index-compat.json`）能从 `openkal` 取包之后，这三行即可移除。版本写成局部表的配方，
  让每个平台引用这个局部表。
- `tests/test_openkal_platform.py` 检查以上各条。新版本只写入 `openkal`，由该包的发布流程或更新工具写出
  （`extensions.autoupdate` 的 `url` 按 `openkal` 声明）。

## xpkg

- `archs` 写出包中映像的架构。
- `openkal` 写出 URL 与它的 sha256，各系统读取这个表。
- 不携带加载器的包把它写作运行器；`--mode self-contained` 的包携带其所列每个系统的加载器，不写运行器。
- `install()` 把归档的唯一顶层目录移到安装目录；`config()` 以 xvm 注册启动器：`bindir` 为 `bin/`，
  Windows 上命令为 `.cmd` 启动器（`alias = "<name>.cmd"`）。

`mcpp emit xpkg --package <归档> --url <发布前缀>` 由 `mcpp-package.json` 写出以上部分；xpkg 补上索引陈述而包
不陈述的内容（作者、许可证、CN 镜像、版本历史）。

## 加载器

`okrun` 是每个系统与架构的加载器程序，由 openkal-image 的 `release binaries` 工作流在 openkal-platform
的托管安排上构建（Linux 为静态，macOS 不需要 SDK，Windows 不需要 MSVC 运行时）；ok 映像的链接与打包工具 `okld`
以同样方式构建与描述。每个 xpkg 按系统分表，每个架构一个资产与一个 sha256，覆盖工作流构建的行（`linux-x86_64`、
`linux-aarch64`、`macos-aarch64`、`windows-x86_64`），由 `mcpp emit xpkg --package` 从四个归档写出。

包不是通用包的程序（每个系统一个归档，例如 `mcppls`，其载荷携带一个系统的 clangd）保持按系统分表的 xpkg。

## 运行时

`libokrt` 是映像的 C 与 C++ 标准库，自身也是映像。以 `--mode system` 打包的程序不携带它：xpkg 依赖
`xim:libokrt@>=<版本>`，版本为其映像所需的版本，并在安装时把它置于映像旁：

```lua
import("xim.pkgindex.library")

function install()
    -- ... the archive's directory is moved to the install directory
    return library.run_time("lib/${arch}")
end
```

映像旁是指向 home 中运行时目录的链接，因此 `libokrt` 更新后各程序不必重新安装
（[运行时族](../specs/xpackage-v2.md#run-time-families-exportsruntimeabi)）。以 `--mode vendored` 或
`self-contained` 打包的程序携带它所用的部分，无此依赖。

## 库与插件

`mcpp pack` 写出的库包同样由 `mcpp emit xpkg --package` 描述，xpkg 只含数据与两次调用：

```lua
import("xim.pkgindex.library")

-- the leg whose .pc and .cps an environment of each system is shown
local legs = { ["linux-x86_64"] = "lib/x86_64-linux-gnu" }

function install() return library.install(legs) end
function config()  return library.config(legs) end
```

`install` 放置归档，把所取用的描述中的路径改为绝对路径，并把运行时置于由机器供给运行时的映像旁。`config`
把这些描述声明进环境，供 mcpp 以外的构建系统使用；并把每个插件登记在它所提供的接口之下，位置为
`lib/openkal/plugins/<接口>/<包>/`。只含映像的包各系统共用一个归档，`legs` 中没有条目。

## 资源

GLOBAL 为上游发布；CN 为 `gitcode.com/xlings-res/<package>` 上的相同字节（以 `gitany asset upload` 上传并经下载
校验），一个 sha256 同时服务两个区域。

## ok 包（`.okb`）与双客户端配方

`mcpp pack --pkg-format okb` 写出原始 ok 包：`okb.json` 清单与每个架构一个 `<arch>/<name>.oke` 映像。
一份 `spec = "1"` 配方可以把同一个资产用于所有系统，并以两种方式登记：

- 新客户端登记 `xvm.add(name, { file = "xlings.okb", format = "ok" })`；入口自带的 libokrun 经
  `@loader` 路径加载该包，不需要外部 `okrun` 包。
- 旧客户端（libxpkg 0.0.69，尚无 `file`/`format`）把包复制到 payload 根并登记
  `xvm.add(name, { bindir = install_dir })`，其中 payload 根带一个原生启动器。对 `xlings`，发布把四个
  宿主门追加在 `libexec/xlings/<os>-<arch>/xlings-door[.exe]`；旧客户端配方把宿主门解出为 payload 根的
  `xlings[.exe]`，旧客户端的 `use` 再把它复制为 home 入口。门读取活动登记所指的包。

配方按 xpkg 第 6.4 节的能力探测选择分支（新客户端上 `import("xim.libxpkg.elf").read` 是函数，旧客户端上是
table），不解析客户端版本号；`install()` 与 `config()` 按载荷分支（是否存在 `xlings.okb`）。
历史平台归档走原有归档分支。参照配方是 `pkgs/x/xlings.lua`。

## 开发套件

`openkal-devkit` 是编写、构建、运行并打包一个面向 openkal 的 C++23 程序所需的软件包清单：编译器、映像的链接器与剖析器、
构建用的标准库、`mcpp`、一个 shell 与常用命令、`curl`、`git`、一个编辑器、CA 证书与终端描述。它不含任何文件，其中每一项仍是
有自己版本的软件包。`llvm`、`libokrt-dev` 与 `mcpp` 各固定在一个版本，因为 mcpp 默认的 openkal 平台指定了编译器与库；
其中任何一个升版即是套件的新版本。

```bash
xlings install openkal-devkit
```
