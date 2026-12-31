# 添加一个包

[English](../10-adding-a-package.md) | **简体中文**

从一个 xpkg 到合入的 PR。精确规则见 [XPackage V2](../specs/xpackage-v2.md)；本章是路径。

## 流程

1. 创建一个 [Add XPackage](https://github.com/openxlings/xim-pkgindex/issues/new/choose)
   issue：包名、一句话介绍、主页、许可证。
2. 把[模板](../specs/xpackage-template.lua)复制为 `pkgs/<首字母>/<name>.lua`。
3. 填写 `package` 表和钩子（见下文）。
4. 添加 `tests/<首字母>/test_<name>.py`（[测试](20-testing.md)）。
5. 在隔离的 home 中安装它，覆盖它声明的每个平台和架构。
6. 发起 PR，并在 issue 中链接它。

## `package` 表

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

- `archs` 会与宿主比对，不匹配即失败：只声明测试过的架构。
- `programs` 列出包放到 PATH 上的每个命令；站点和路由表都读取它。
- `latest` 用 `ref` 指向一个真实版本，并且只向前移动。
- 没有网络资源的版本（脚本、配置）写空表：`["0.0.1"] = {}`。

### 资源的写法

资源先取自上游自己的发布或其官方仓库的 release，其次才是知名第三方的 release。只有存在知名
镜像（USTC、清华等）、且你核对过它的路径和字节时才加 CN 镜像；否则只声明 GLOBAL。没有 `xlings-res`
写权限时跳过 CN：有权限的维护者会在以后，或在同一个 PR 里补充 CN 资源。
优先选择该官方来源提供的静态（musl）产物，安装过程中绝不从源码构建。

保持 `platform -> version` 模型，按顺序选第一个适用的：

| 情形 | 写法 |
|---|---|
| URL 规则统一的 release（上游的，或知名第三方的） | `xpm.source = "<含 ${version} 的模板>"`，加每个架构的 `sha256` |
| 各架构 URL 不规则 | 按架构分别写资源表，每项 `{ url, sha256 }` |
| 单个特殊或历史版本 | 在该版本项写显式 `url` / 镜像表，覆盖 `source` |
| 维护者托管在 xlings-res 上的资源 | `xpm.source = "xlings-res"`，加每个架构的 `sha256`；由有权限的维护者添加，请在 issue 中申请 |
| 旧 xpkg | `"XLINGS_RES"`、`res = true`、单个 URL、单个 hash —— 仍然兼容 |

**镜像。** 镜像是可选的：只有 `GLOBAL` 的包就是完整的，客户端找不到 CN 副本时回退到 `GLOBAL`。
只有希望该包可以由维护者把 GLOBAL 资源复制到 xlings-res 时才声明 `ci = { mirror = true }`；合并本身不会
自动复制，用户只有在 `CN` 区域指向这份副本之后才会下载它。如果你在 `url` 中声明了知名 CN 镜像，则不要声明
`ci.mirror`：改动的包同时声明两者时 lint 会拒绝。镜像不会覆盖你写的 `url`、`ci` 或 `CN`。详见
[CI：镜像与自动更新](13-ci-mirror-and-update.md)。

**命名空间。** 由社区或第三方维护的新包，要在 `package` 里设置 `namespace`，这样它的 id 就是
`<namespace>:<name>@<version>`。命名空间写的是二进制的产出者：原样发布上游的 release 时用上游的所有者；
重新打包、打补丁或自己构建的用你自己的标识（资产由你自己托管，并在 PR 里写明可复现的过程）。由官方维护者
维护的包（所有者名单见 `.github/official-owners.txt`）可以不写，即 `xim`
（[分发规范](../specs/distribution-policy.md)）。

**二进制**在两个索引里只在本仓库发布：mcpp-index 只放源码或胶水代码，并引用这里的包（同一份规范）。
每个二进制都要写明来源、产出者、允许再分发的许可和 sha256。

每个架构都要有 sha256。没有权威 hash 时，先保留旧写法，等资源和它的 sidecar 都存在后
再迁移；不能发布没有 hash 的新官方二进制版本。

## 新包的自动更新

复制 [CI：镜像与自动更新](13-ci-mirror-and-update.md) 中的 `package.extensions.autoupdate`
固定模板，将来源和资产 URL 替换为已验证的真实项目路径，覆盖全部支持的平台/架构。
**建议上游 GitHub 仓库至少有 50 stars**；这是建议，不是强制门槛。包也可以继续人工维护。

索引每三天扫描一次，选择满足所有必需资源的最新版本并创建 PR 供 review，保留历史版本条目和 hooks。
没有镜像时只声明 GLOBAL；有已核实 CN 镜像时默认设为必需，也可经 review 显式设为可选。
按该章节完成本地检查；CI 从 xpkg 生成覆盖报告，人工维护的原因写入 xpkg 注释或 PR 说明。

## 钩子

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

- `install()` 放置文件；没有它时，安装目录恰好是归档中的条目。
- `config()` 注册命令、链接进 sysroot、声明环境变量 —— 每个 scope 运行一次，按
  revision 记录。
- `installed()` 是可选的。客户端只在 payload 缺失或记录显示上次安装未完成时调用，且只把
  非空版本字符串当作“已安装”（boolean 不算）。同一版本只改布局应提升 `revision`，
  不是写 `installed()` 的理由。
- 钩子只使用标准 Lua 和 `xim.libxpkg.*`：不调用宿主的包管理器，不改 `.bashrc`，不直接
  改 `PATH`（隔离测试会让这些失败）。
- `libs/` 下的共享模块替多个 xpkg 回答同一类问题：`xim.pkgindex.winpath`
  （Windows 程序接受的路径）、`xim.pkgindex.payload`（归档落地，再点名没落地的文件）、
  `xim.pkgindex.library`（`mcpp pack` 写出的库包、它的描述与映像的运行时，见
  [openkal 程序](14-openkal-programs.md)）、
  `xim.pkgindex.shortcut`（开始菜单/桌面快捷方式，按契约 best-effort）。
  import 它们而不是拷贝代码；各模块的文件头注释即参考文档。预构建的 MSVC 程序
  若导入表引用 VC++ 运行时 DLL，声明 `xim:vcruntime` 并把它的 `bin/` 拷到可执行
  文件旁（app-local 部署）——不要自行 vendor 这些 DLL。
- 配置类的包在 `config()` 中写配置，保留用户已有的配置，不输出 token。

## 依赖

```lua
deps = {
    runtime = { "xim:glibc", "xim:gtk3" },
    build   = { "xim:7zip@26.02" },
}
```

- `runtime` 会激活到用户的 workspace 并进入 RPATH 闭包；`build` 只在 `install()` 运行时
  存在，不在 PATH 上。
- 只在 `install()` 里用的工具（7zip、patchelf、cmake）是 `build` 依赖；用
  `pkginfo.build_dep("7zip")` 获取 —— **裸名**。
- 获取 runtime 依赖时，用声明时的坐标：`pkginfo.dep_install_dir("xim:glibc")`。不要自己
  拼载荷路径。
- 用分离的写法；不要在位置列表中混写 `build`（`tests/test_deps_shape.py`）。
- 自带共享库、靠 `$ORIGIN` 找到它们的载荷（xPack、部分 Electron 和 Bun 应用）**不要**
  声明 loader 依赖：声明了 `xim:glibc`，elfpatch 就会替换它的 `DT_RPATH`，自带的库全部
  失联，而安装仍然报告成功。依据实测的 `DT_NEEDED` 闭包判断
  （`LD_TRACE_LOADED_OBJECTS=1 <bin>`），并在测试中真正运行一次程序 —— `--version` 看不出来。
- 载荷以 `dlopen()` 加载的库同样是 runtime 依赖：xlings 按 runtime 依赖写出载荷的
  `DT_RUNPATH`，而带 `DT_RUNPATH` 的对象发起的 `dlopen()`，glibc 只在其中、`LD_LIBRARY_PATH`
  与系统目录中查找，不查找加载它的程序的 `DT_RPATH`（`slint`）。

### 约束、版本自己的依赖、绑定

需要 2026.12.14.1 及以上的客户端，下列写法的配方都以 `min_client` 声明这一点
（[规范 §4.8](https://github.com/openxlings/libxpkg/blob/main/docs/spec/xpkg.md)）。

- 依赖写作 `name` 或 `name@<约束>`：精确版本（`2.15.0.1`）、前缀（`15.1`）、`^`、`~`、
  比较，或以空格连接的几个比较（须全部成立，如 `>=1 <4`）。程序的 `runner` 用同一种文法。
  不带 `@` 的约束（`xim:okrun>=0.7.1`）仍然被读取，检查器给出警告（`constraint-without-at`）。
- 版本项可以写自己的 `deps`。它写出的每个字段（`runtime`、`build`）就是该版本这一字段的
  完整列表；没有写的字段取平台的。不做合并，所以失去了某个依赖的版本，写出不含它的字段即可。
- runtime 依赖绑定到依赖方安装时解析到的版本（`bound`，默认）。必须运行在用户所激活版本上的
  插件或包装器，写 `{ "plugin-host@^2", bind = "follow" }`：此后 `xlings use` 拒绝一次使它
  离开约束的切换，并说明三条出路。`build` 依赖上的 `bind` 是错误（`bind-on-build`）。
- 写了版本项的 `deps` 或表形依赖项的配方，`min_client` 不低于 `2026.12.14.1`
  （`deps-min-client`），旧客户端因此不会装出错误的依赖集合。

### ELF 字段

钩子要改 ELF 文件的解释器、搜索路径、soname 或所需的库时，调用模块 `elf`
（`elf.read`、`elf.edit`、`elf.edit_many`）：xlings 自己写文件，并在替换原文件之前校验它。
xlings 不再为配方安装 `xim:patchelf`：调用该程序的配方照旧自己声明。改用 `elf` 的配方
`min_client` 不低于 `2026.12.14.1`；在本索引的客户端下限升到该版本之前，调用 `patchelf`
的配方保持不变。

## 版本号

- 版本键是上游的版本，按上游的写法（`binutils` 2.47、`linux-headers` 6.18.64）。
- 同一上游版本的重新打包 —— 以其他依赖重建、修正归档、改变布局 —— 是该版本项的
  `revision`，配新的资源（`<版本>-r<N>`），不新增版本键
  （[XPackage V2](../specs/xpackage-v2.md#revision--a-packaging-change-under-an-unchanged-version)）。
- 提高 `revision` 时在其旁写 `floor`，即仍可使用的最旧已装 revision；索引 CI 要求写它。已装载荷
  需要这次修复时（加载器或重定位错误，导出目录、库名或 ABI 变化，依赖方现在需要某个文件）写新的
  revision，否则写版本项原有的 floor，原来没有则写 `0`
  （[何时提高 `floor`](../specs/xpackage-v2.md#when-to-raise-floor)）。
- 来自另一源码树的构建 —— 带有上游尚未发布的修正的上游版本 —— 使用自己的键，并带预发布
  标记（`ninja` 1.13.2-mcpp.1）。
- 已发布的键不改名、不删除。此规则之前的键保持原样（`binutils` 2.42.1，即 2.42 的载荷）；
  此后的版本遵循此规则。
- 包只由维护者移出索引：变更删除其配方，并在 `.github/removed-packages.txt` 中写明它和原因。
  包 CI 拒绝其他任何删除，更新器分支从不删除配方。
- 快照是以发布方的发布命名的预发布（`arm-mingw-gcc` 17.0.0-2026.12.19，即 Arm 的
  v2026.12.19）：破折号后八个以上的十六进制字符被读作提交，对更新器没有发布次序。
- **部分架构没有的版本，写成列出其余架构的条目。** 不写版本、写范围或 `latest` 的请求在宿主
  架构的版本中回答（xlings 2026.12.20.1，xpkg §4.4），所以配方在读取时从不删除另一架构没有
  的版本。没有自身制品的条目以空表写出它的架构（`["0.1.0"] = { x86_64 = {} }`）。

### 程序、版本与 flavor（xlings 2026.12.20.1）

注册的版本是一个程序名与一个版本，只属于一个包：xvm 拒绝注册同一对的第二个包
（`xvm-ownership-conflict`）。一个程序名有多个发行时：

- **汇总入口负责选择，具体包负责注册。** `xim:gcc` 在 Windows 上只以 `deps` 选择该架构的
  GCC，没有自身制品（`["16.2.0"] = { x86_64 = {}, deps = { runtime = { "xim:mingw-gcc@16.2.0" } } }`）；
  GCC 一组由 `mingw-gcc`、`mingw-w64` 与 `arm-mingw-gcc` 注册。汇总入口不注册程序。
- **汇总入口选中的那一线不带 flavor 注册；** 注册同名程序的其他包声明 flavor，
  `xvm.add(name, { flavor = "<词>" })`：以字母开头的小写词，版本为 `<版本>-<flavor>`
  （xpkg §7.2）。已在使用的词不改名：`musl`、`aarch64-musl`、`riscv64-musl`、`zulu`、
  `temurin`、`corretto`。`xvm.remove(name, { flavor = "<词>" })` 以同样方式指名。
- **带目标前缀的名字是独立的程序**（`x86_64-w64-mingw32-gcc`、`aarch64-linux-musl-gcc`），
  以包的版本、不带 flavor 注册。
- `tests/test_program_versions.py` 拒绝两个配方在同一平台与架构上注册同一程序名与版本。
  配方在代码里映射的版本它看不到：`mingw-w64` 13.0.0 把 `gcc` 注册为 15.1.0、带前缀的名字
  注册为 13.0.0，保持已安装用户的现状。

## 保证包正确的规则

- **库载荷不携带编译器的运行时。** 在 Windows 上即 `vcruntime140*.dll`、`msvcp140*.dll`、
  `concrt140.dll`、`vccorlib140.dll` 及 `Microsoft.VC*.CRT` 目录；只有工具集包（`msvc`）带它们
  （`tests/test_no_compiler_runtime_in_payloads.py`）。
- **目标 sysroot 不是宿主库。** 交叉或裸机 sysroot（`picolibc-riscv`）的头文件绝不进 SubOS 的
  `usr/include`，所有平台用同一个 sha256（它的字节与宿主无关），并且不设 `ci`。
- **钩子请宿主完成操作，不启动系统的程序。** `fs.chmod(path, "+x")`、
  `fs.extract(archive, dir [, { strip = n }])`、`fs.copy`、`fs.move`、`fs.symlink` 与 `fs.list`
  在每个系统上答复相同，按原样接受传入的值，在没有 `chmod`、`tar`、`unzip` 的系统上同样可用
  （`tests/test_hooks_use_the_host.py`）。放进 SubOS 的内容用声明，不用复制：
  `sysroot.declare_headers_tree`、`sysroot.declare_pkgconfig`。
- **钩子在版本项的资源之外还需要的文件，按摘要向 xlings 取。** `fs.download(url, { sha256 = "<h>" })`，或一组
  `{ url, sha256 = "<h>" }`，返回各文件的路径（libxpkg 0.0.80、xlings 2026.12.31.1）：多个文件同时下载，一个地址失败时
  换另一个，取过的来自缓存。本索引仍接受较早的 xlings 时，先判断 `if fs.download then`，并保留配方原来的做法。
- **钩子只写自己的位置，要写别处时声明出来。** 自己的位置是包在 store 中的目录、它所配置的 SubOS 和它的临时目录；从 xlings
  2026.12.31.1 起由内核把钩子限定在其中。下载的文件不在其中：归档解包在钩子自己的目录里；只有一个文件的资源用
  `payload.place("<name>")`（`xim.pkgindex.payload`）放进安装目录并设为可执行，下载的文件保持原样。写个人配置的包声明 `hook_access = {"user"}`，向操作系统登记内容的包声明
  `hook_access = {"system"}`；增加这项声明不提升 `revision`。必须不受限定时，用 `XLINGS_HOOK_BOUNDARY=off` 只对一条命令关闭。
- **config 的效果由 `revision` 标识。** 改变 `config()` 注册、链接、声明或写出的内容时，
  提高版本项的 `revision`，否则已经配置过的 scope 永远看不到变化；旧配方配置出的 scope 对依赖方
  是错的时，`floor` 一并提高。`config()` 不把 scope 相关的数据写进共享的载荷。
- **预编译的原生程序原样取来，不由脚本挑选。** 优先直接取平台归档（`esbuild`、`codex`）；只有包管理器一种分发方式时，
  关掉它的安装脚本、在 xpkg 里选定平台包（`bun`、`openclaw`）。运行自己下载的二进制的脚本，运行时 xlings 还没有改写它的
  loader：在没有 `/lib64/ld-linux-x86-64.so.2` 的宿主上（Alpine；Windows、macOS 上每一次安装都经过的 Luban host machine）
  这要到 xlings 2026.11.22.1 才可行，在 glibc 比二进制要求的旧的宿主上则始终不行。`native-binary-hosts.yml` 在这两种假设都
  不成立的地方安装这些 xpkg。
- **归档中的硬链接由客户端处理。** Android 应用沙箱、FAT 和 exFAT 会拒绝 `link(2)`；
  从本索引的最低版本 xlings 2026.10.10.2（`index-compat.json`）起，解包时被拒绝的硬链接改为复制。
  上游归档按原样镜像；本索引自建的载荷仍用 `tar --hard-dereference` 打包（`tools/res/build.sh`）。
- **钩子不从环境猜测架构**：2026.10.8.1 之前的客户端在钩子中没有 `os.arch()`，要从载荷
  内容判断（对它带的 loader 用 `os.isfile`）。
- **shell 补全用声明，不写进 profile。**
  `xvm.add("tool", { bindir = ..., completion = { bash = "share/completion/tool.bash", zsh = "share/completion/_tool", fish = "share/completion/tool.fish", pwsh = "share/completion/tool.ps1" } })`
  （libxpkg 0.0.68）：每个文件链接到对应 shell 查找的位置，随 `xlings use` 切换、随版本卸载，由 xlings 的 profile 加载。
  xlings 在每次升级时重写自己的 profile（`config/shell/xlings-profile.*`），`tests/test_no_recipe_profile_write.py`
  拒绝提到它的 recipe。

## 在本地测试

```bash
xpkgindex-update inspect
pytest tests/<letter>/test_<name>.py -m "static or isolation"
```

安装使用隔离的 home，不用你自己的：

```bash
TMP_HOME="$(mktemp -d)"
XLINGS_HOME="$TMP_HOME" xlings config --add-xpkg pkgs/<letter>/<name>.lua
XLINGS_HOME="$TMP_HOME" xlings install <name>@<version> -y
XLINGS_HOME="$TMP_HOME" xlings remove <name> -y
```

涉及多个架构时，检查 x86_64 和 aarch64 上的解析结果；涉及镜像时，检查 GLOBAL 和 CN 的
实际响应及其 sha256。

## PR

先在自己的 fork 上开 PR 跑通，再向本仓库开 PR，并附上 fork 的运行链接（命令见
[分发规范](../specs/distribution-policy.md#the-pull-request-g6)）。分支直接在本仓库的维护者和自动更新
bot 豁免。

描述中写明：

- 包是什么，支持的平台和架构；
- 资源：来源、版本、镜像 release、sha256；
- install、config、uninstall 是否改变用户环境；
- 运行了什么：命令、pytest、隔离安装；
- `latest` 移动时，它指向的已验证版本；
- 可选：使用了哪个 agent 和模型（PR 模板里有对应的行）。

标签只是由 workflow 补上的提示，不做检查。描述和日志都是公开的，而且编辑会在历史中保留旧文本，
所以发布前请去掉本地绝对路径、用户名、主机名、邮箱和 token。

提交遵循 `<type>(<scope>): <description>` —— `feat(pkg): add foo 1.2.0`、
`fix(index): add missing aarch64 checksums`。Linux、macOS、Windows 和索引检查都通过后合入。

## 职责边界

xlings 与 libxpkg 是 xpkg、兼容规则和资源解析的唯一实现；本索引只声明数据和钩子。
xpkg 不重新实现平台判断、资源服务器 URL 或模板展开。
