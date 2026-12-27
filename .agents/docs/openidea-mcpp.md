# openidea-mcpp

OpenIDEA MCPP Edition 是 C++ 桌面编辑器。安装稳定版后，用 `openidea-mcpp` 打开窗口，用 `openidea-mcpp .` 打开当前项目。

- 上游为 https://github.com/simewei/openidea-mcpp ，采用 Apache-2.0 许可。
- 包名为 `xim:openidea-mcpp`。Linux 和 Windows 提供 x86_64、aarch64，macOS 提供 Apple Silicon 版。

## 来源

使用上游 GitHub Release，GLOBAL 地址为 `https://github.com/simewei/openidea-mcpp/releases/download/mcpp-v${version}/OpenIDEA-MCPP-${version}-` 加平台文件名。下载后逐个核对 GitHub 提供的 SHA256。当前没有 CN 镜像。手动更新时确认同一版本的五个文件均已发布。

## 运行环境

Linux 使用宿主系统的动态加载器。WebKitGTK 4.1 需要桌面的 GTK 3、WebKit 辅助进程和图形驱动配合。macOS 使用系统 WebKit。Windows 需要 WebView2，ARM64 版的桌面程序使用原生架构，两个内置服务通过 Windows 11 的 x64 模拟功能运行。构建 C++ 工程还需要用户安装 MCPP 和编译器。

## 安装与卸载

Linux 解开 tar.gz 后移动整个目录，并在 `$XDG_DATA_HOME`（默认 `~/.local/share`）下写入 `applications/openidea-mcpp.desktop` 与 `icons/hicolor/scalable/apps/openidea-mcpp.svg`。macOS 只读挂载 DMG，复制应用后卸载磁盘映像，并在 `~/Applications/OpenIDEA MCPP Edition.app` 创建指向包仓库 `.app` 的符号链接，再调用 `lsregister -f` 登记。Windows 通过构建依赖 `xim:7zip` 提取 NSIS 中的主程序和 mcpp 目录，并通过 `xim.pkgindex.shortcut` 创建开始菜单快捷方式。三端同时在当前子系统注册 `openidea-mcpp`（别名传入 `--cli`）。桌面入口均按归属检查 best-effort 维护，不覆盖用户手动安装的应用，卸载时仅清理当前版本创建的入口与命令。

## 验证

macOS ARM64 和 Linux 双架构在独立目录内注册、安装、重复安装、查询版本并卸载。Windows 11 ARM64 上解包后启动主程序，窗口可响应。Windows 两种架构在 Wine 中均能查询主程序版本，桌面窗口未能正常绘制。

## 变更记录

- 2026-12-25　首次加入 0.1.66。
- 2026-12-27　0.1.66 升至 revision 1，补充三端用户级桌面入口（macOS `~/Applications` 符号链接与 `lsregister`、Windows 开始菜单快捷方式、Linux `.desktop` 与 SVG 图标）。
