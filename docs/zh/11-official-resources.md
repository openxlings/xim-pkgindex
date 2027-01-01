# 官方资源

[English](../11-official-resources.md) | **简体中文**

本索引从自己的服务器安装的二进制：它们在哪里、怎样构建，以及 xpkg 引用它们之前要通过
的门禁。

xpkg 并不从这里开始。包指向上游自己的发布，或知名第三方的发布；`xlings-res` 是维护者托管
上游无法提供之物的地方：重新打包、布局修正、上游不发布的构建，以及上游没有知名镜像的包的 CN
（GitCode）一侧。只有有权限的维护者才能写入：贡献者跳过 CN 或在 issue 中申请，下面的门禁由维护者执行。

## 在哪里

`xpm.source = "xlings-res"` 解析到官方资源服务器：一个组织、两个主机，内容逐字节相同：

| 区域 | 服务器 |
|---|---|
| `GLOBAL` | `https://github.com/xlings-res` |
| `CN` | `https://gitcode.com/xlings-res` |

一个资源是 `xlings-res/<package>`，每个版本一个 release，资产名为
`<name>-<version>-<os>-<arch>.<ext>`，旁边有 `.sha256` sidecar。客户端先试自己的区域，
另一个作为后备；接受与否由 xpkg 中的 sha256 决定，所以滞后的镜像会被拒绝，而不是被信任。

索引工件（`xlings-res/xim-index`）是另一类资源，有自己的指针；包的二进制不放在那里，
索引也不放进包的 release。

## 镜像的还是构建的

| 类别 | 例子 | 怎样到那里 |
|---|---|---|
| 镜像 | 设了 `ci.mirror = true` 的第三方 release | 镜像 workflow 校验后复制（[CI](13-ci-mirror-and-update.md)） |
| 在这里构建 | bwrap、pasta、e2fsprogs、limine、qemu-system、aarch64 的 gcc | 资源工厂 `tools/res/` |

并非每个自建资源都已是 `res-build` 目标。`glibc` 由 `.github/workflows/glibc-build.yml` 在两种架构上
原生构建（派发时给出 revision）。`glib`、`gtk4` 以及它们下面的 GTK 4 栈现在是 `res-build` 目标：
图形工厂的 `T6` 层（`tools/res/graphics/tiers.sh`），在 SubOS 里从上游 release 在两种架构上构建，
它前面的 `TH` 层辅助程序同样从上游 release 构建。`tools/res/graphics/build-gtk4-stack.sh` 已退役
—— 层里保留了它的顺序与选项。它们都经过下面同一套门禁发布。

## 资源工厂

`tools/res/build.sh <what> <version> <out>` 在目标架构上构建一个资源。`res-build` workflow
在 `ubuntu-24.04` 和 `ubuntu-24.04-arm` 上运行它：

- 它需要的一切都在**按 digest 固定**的容器中运行（静态 musl 构建用 Alpine，链接 glibc 的
  用 Debian）；runner 只需要 docker；
- 每个上游输入都按 `tools/res/inputs.txt` 中的 digest 校验；
- 供每个系统使用的程序是 openkal 映像，资源名为 `<package>-openkal`：把 `tools/res/images/<package>` 放到上游源码之上，
  由固定版本的 mcpp 为两种架构构建，得到一个 `<package>-<version>.okb`（[openkal 程序](14-openkal-programs.md)）。两种架构的
  机器各构建一次并启动自己的映像；两次得到的文件逐字节相同，否则拒绝。mcpp 与映像的平台同源码一样是固定的输入
  （`tools/res/inputs.txt`）；
- 每次构建在成为 artifact 之前检查产物 —— 能运行、声称静态的确实是静态、链接 glibc 的只
  依赖 glibc、没有硬链接；
- `libaio`、`numactl` 和 `libcurl` 还拒绝无法解析的 ELF 元数据、RPATH/RUNPATH、
  DWARF `.debug_*` 节以及已知的工厂/CI 路径前缀。普通的运行时用户主目录路径不视为
  构建路径；`--strict-tmp` 另外扫描载荷中的所有文件，拒绝残留的临时目录路径；
- 每个归档都可复现（成员排序、mtime 固定、无 gzip 时间戳：同一输入两次构建得到同一个
  digest）；图形栈与 `glibc` 的构建还把构建机留在发布物之外：去掉 DWARF、把解包目录从目标
  文件里映射掉、清理链接留下的痕迹（`tools/res/graphics/scrub-builder-paths.py`），并且
  任何文件仍然出现工作目录、xlings home 或用户目录就让构建失败；
- 每个载荷带一份 `README.provenance`：输入、它们的 digest、容器，以及容器内安装的包；
  工作树有未提交改动时记为 `+dirty`，这样的产物不会被发布；
- `build.sh <what> <version> <out> --twice` 在全新的容器里把同一个资源构建两次并比较两个归档：
  有差异就失败，指出第一个不同的文件，并把 `rebuild.json` 写在产物旁边——“可复现”是这次
  构建的实测结果；
- 容器导出 `SOURCE_DATE_EPOCH=0`（`debian()` 与 `alpine()`），所以 `__DATE__`、归档时间戳
  之类的值在任何机器上都是 epoch；
- 打包载荷里的每个文件（不只是 ELF）都扫描工厂路径（`/w/…`、`/home/runner/…`、
  `scratchpad`、`.xlings_data`）；图形栈自己的载荷在写入 `README.provenance` 之后也会再扫
  一遍；已发布的资源从不替换：新的构建意味着新的版本或修正修订。

```bash
gh workflow run res-build.yml --ref <branch> -f only=qemu-system
gh workflow run res-build.yml --ref <branch> -f publish_runs="<run-id>" -f execute=true
```

前者在一个分支上构建一个资源；后者在受保护的 `xlings-res-publish` 环境中发布已有运行的
artifact。`only` 接受逗号分隔的列表（`-f only="bison,flex,pkgconf"`），因此一批是一次派发。

同一个发布动词也可以在本地对着一批已构建的产物运行：

```bash
python3 tools/res/publish.py <dir> --region all --execute   # seed and mirror, GLOBAL and CN
python3 tools/res/publish.py <dir> --admission <topic>      # write the batch record
```

`--region` 取 `global`、`cn` 或 `all`；GitHub release 是种子、GitCode release 是镜像，记录里的
`mirror_verification` 保存每个区域读回的 digest。从分支发布是候选发布做的事 —— CI 的发布
job 只在 `main` 上运行。

改动只在归档本身的修正修订（目录改名、增加一个文件），由 `tools/res/revision.py` 从上一个
修订已发布的归档派生：它未点名的每个文件都与那个归档逐字节相同，zip 每次生成相同的字节。
`llvm` 23.1.3-r4 的 Windows 载荷与 FreeBSD 基座 14.5-r3 即如此得到。

**自举是方向，还不是现状。** 在工厂的容器里，构建工具来自发行版的包管理器（Alpine 的
`apk`、Debian 的 `apt`）。目标是工厂所用的工具本身也由 xlings 从本索引安装，使每个资源都
只由本生态发布的东西构建；在那之前，容器 digest 和 `README.provenance` 精确记录了用到的
东西。

## 门禁

xpkg 只有在以下各项都成立后才引用一个资源：

1. **它声明的每个平台和架构**都有资产，GitHub 上有；xpkg 写了 CN 地址时，GitCode 上也同名（CN 副本可选，见第 2 条）。
2. **以一次构建为准**：sha256 从它计算，然后分别从上游、GitHub、GitCode 下载并逐字节比较。
   GitCode 用 GET 而不是 HEAD 验证（它对 HEAD 返回 401）。
   `tools/res/graphics/publish.sh` 会间隔一段时间重试 GitCode 一侧（GitCode 在连续几次上传后
   返回 401），副本仍读不回来时以退出码 3 结束并列出包名。CI 会读回一次改动在镜像上新增的每个
   版本、每个架构的 CN 地址（`check-revision.lua --cn-resources`、
   `.github/scripts/cn-mirror-check.py`）：404 或镜像主机响应慢都只给出指明条目的警告，不使改动失败。
   CN 副本是可选的：客户端找不到它时回退到 `GLOBAL`。
3. **每个资产都有 `.sha256` sidecar**；缺少某个受支持架构的 hash 时，
   `xpkgindex-update apply --plan plan.json` 失败且不做任何修改。
4. **`latest` 只移到已验证的版本**，补发旧版本时绝不后退。
5. **已发布的资源永不改变。** 重新构建（补丁、前缀、布局修正、去掉硬链接）以新的 tag 和
   资产名 `<version>-r<N>` 发布，版本项的 `revision` 改为 N。旧资产原样保留：缓存了索引的
   客户端仍持有它的 hash。`.github/scripts/check-revision.lua` 拒绝资源变化而 revision 未提高
   的改动，也拒绝提高 revision 而不写 `floor` 的改动。重新构建修复的是已装载荷对依赖方的错误
   （加载器或重定位错误，导出目录、库名或 ABI 的变化，依赖方需要而缺失的文件）时，写
   `floor = N`；不是这种情况（去掉硬链接、只为某个平台调整布局）时保持版本项原有的 floor
   （原来没有则写 `0`），已装的载荷继续可用
   （[何时提高 `floor`](../specs/xpackage-v2.md#when-to-raise-floor)）。

## xlings 的发布

xlings 的新版本在 `pkgs/x/xlings.lua` 引用它之后才可安装。发布包含通用 bundle
（`xlings-<ver>-bundle.tar.gz`）、原始 ok 包（`xlings-<ver>.okb`）以及过渡期给旧
`quick_install` 副本使用的四个平台单文件归档，各带 `.sha256` sidecar（共 12 个资产）。
GitHub 与 GitCode 上的 `xlings-res/xlings` 持有相同的 12 个资产（GitCode 由 `gitany` 补齐）；
两边都验证过之后，索引的改动才合入。

`tools/bump_index.py <version>` 为每个平台块写入新版本的显式 GLOBAL/CN `.okb` URL 模板与
各架构同一摘要，并移动 `latest`；平台单文件归档不写入索引。配方（`docs/14-openkal-programs.md`）
在新旧客户端上都服务该 `.okb`。
