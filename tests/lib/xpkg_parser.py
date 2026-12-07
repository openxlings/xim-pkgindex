"""lua 包文件解析器 — 通过正则提取元数据，不依赖 lua 运行时"""
import re
import os
from dataclasses import dataclass, field


@dataclass
class XpkgMeta:
    filepath: str = ""
    name: str = ""
    spec: str = ""
    description: str = ""
    pkg_type: str = ""
    namespace: str = ""
    programs: list = field(default_factory=list)
    platforms: dict = field(default_factory=dict)
    is_ref: bool = False
    ref_target: str = ""
    imports: list = field(default_factory=list)
    has_install: bool = False
    has_config: bool = False
    has_uninstall: bool = False
    has_installed: bool = False
    has_xvm_enable: bool = False
    # `ci = { install = false, why = "..." }`: the install test does not install
    # it (a hosted runner cannot take what its install does); `why` says why.
    ci_install: bool = True
    ci_why: str = ""
    raw_content: str = ""


def parse_xpkg(lua_path: str) -> XpkgMeta:
    """解析 .lua 包文件，提取元数据"""
    if not os.path.isabs(lua_path):
        from tests.lib.platform_utils import project_root
        lua_path = os.path.join(project_root(), lua_path)

    with open(lua_path, "r", encoding="utf-8") as f:
        content = f.read()

    meta = XpkgMeta(filepath=lua_path, raw_content=content)

    # ref 包检测
    ref_match = re.search(r'package\s*=\s*\{[^}]*\bref\s*=\s*"([^"]+)"', content)
    if ref_match:
        meta.is_ref = True
        meta.ref_target = ref_match.group(1)
        meta.spec = _extract_field(content, "spec") or ""
        meta.pkg_type = _extract_field(content, "type") or ""
        return meta

    meta.name = _extract_field(content, "name") or ""
    meta.spec = _extract_field(content, "spec") or ""
    meta.description = _extract_field(content, "description") or ""
    meta.pkg_type = _extract_field(content, "type") or ""
    meta.namespace = _extract_field(content, "namespace") or ""
    meta.has_xvm_enable = "xvm_enable = true" in content
    meta.ci_install, meta.ci_why = ci_install(content)

    # programs 列表
    # `--` 行注释要先剥掉再扫引号字符串,否则注释里被注释掉的程序名会被当作
    # declared (e.g. musl-gcc.lua 里 `-- "musl-gcc-static", "musl-g++-static"`).
    prog_match = re.search(r'programs\s*=\s*\{([^}]+)\}', content)
    if prog_match:
        prog_body = re.sub(r'--[^\n]*', '', prog_match.group(1))
        meta.programs = re.findall(r'"([^"]+)"', prog_body)

    # 平台支持
    for plat in ["linux", "windows", "macosx", "ubuntu", "debian", "archlinux", "manjaro"]:
        if re.search(rf'^\s*{plat}\s*=', content, re.MULTILINE):
            meta.platforms[plat] = True
        elif re.search(rf'^\s*\["{plat}"\]\s*=', content, re.MULTILINE):
            meta.platforms[plat] = True

    # import 语句
    meta.imports = re.findall(r'import\("([^"]+)"\)', content)

    # hook 函数
    meta.has_install = bool(re.search(r'^function\s+install\s*\(', content, re.MULTILINE))
    meta.has_config = bool(re.search(r'^function\s+config\s*\(', content, re.MULTILINE))
    meta.has_uninstall = bool(re.search(r'^function\s+uninstall\s*\(', content, re.MULTILINE))
    meta.has_installed = bool(re.search(r'^function\s+installed\s*\(', content, re.MULTILINE))

    return meta


def ci_install(content: str) -> tuple[bool, str]:
    """`ci.install` and `ci.why` of a recipe: (False, why) for `install = false`.

    The table is the `ci = {` that starts a line (a comment that mentions it
    starts with `--`); its body is read to the brace that closes it.
    """
    marker = re.search(r'^[ \t]*ci\s*=\s*\{', content, re.MULTILINE)
    if not marker:
        return True, ""
    depth, index = 1, marker.end()
    while index < len(content) and depth:
        depth += {"{": 1, "}": -1}.get(content[index], 0)
        index += 1
    body = content[marker.end():index - 1]
    if not re.search(r'\binstall\s*=\s*false\b', body):
        return True, ""
    why = re.search(r'\bwhy\s*=\s*"([^"]*)"', body)
    return False, why.group(1) if why else ""


def _extract_field(content: str, field_name: str) -> str | None:
    match = re.search(rf'{field_name}\s*=\s*"([^"]*)"', content)
    if match:
        return match.group(1)
    match = re.search(rf'{field_name}\s*=\s*\[\[(.*?)\]\]', content, re.DOTALL)
    return match.group(1).strip() if match else None


def payload_entries(pkg_file: str) -> list[dict]:
    """解析 recipe 里的 payload 表: {name, sha256, urls[]}。

    只有自己下载「一组」payload 的 recipe 需要它 —— msvc / windows-sdk。
    框架的单 url + sha256 校验覆盖不到那种形状, 所以这些条目的完整性
    只能由测试来钉。

    地址是**列表**: 一个条目可以有 `url = "..."` 或
    `urls = { "镜像", "官方" }`。sha256 仍然只有一个, 这正是镜像成立的
    前提 —— 从哪个地址取到都按同一个摘要校验。
    """
    src = open(pkg_file, encoding='utf-8').read()
    entries = []
    for m in re.finditer(
            r'\{\s*name\s*=\s*"([^"]+)"\s*,'          # name
            r'(?:\s*msi\s*=\s*\w+\s*,)?'              # optional msi flag
            r'\s*sha256\s*=\s*"([0-9a-fA-F]{64})"\s*,'  # sha256
            r'\s*(url\s*=\s*"[^"]+"|urls\s*=\s*\{.*?\})',  # one address or many
            src, re.DOTALL):
        name, sha, addr = m.group(1), m.group(2), m.group(3)
        entries.append({
            "name": name,
            "sha256": sha,
            "urls": re.findall(r'"(https?://[^"]+)"', addr),
        })
    return entries


def toolset_payloads(pkg_file: str) -> dict:
    """按 TOOLSETS 表分组的 payload —— 位置也要对, 不只是"文件里有"。

    `payload_entries` 扫的是整个文件, 所以一个插错地方的条目(比如掉进
    `package.xpm` 里)照样被它数到 —— 而 recipe 运行时根本看不见。这个
    函数只在 `local TOOLSETS = {` ... 对应的收尾 `}` 之间找, 并按
    `["<toolset>"] = {` 分组。

    这条来自真实事故: 补 clui.dll 的那个条目被插进了 package 表,
    静态测试全绿, Windows 上只取了 5 个 payload。
    """
    src = open(pkg_file, encoding='utf-8').read()
    start = src.index("local TOOLSETS = {")
    end = src.index("\n}\n", start)
    body = src[start:end]

    groups, cur = {}, None
    for line in body.splitlines():
        m = re.match(r'\s*\["([0-9][^"]*)"\]\s*=\s*\{', line)
        if m:
            cur = m.group(1); groups[cur] = []
            continue
        n = re.search(r'\{\s*name\s*=\s*"([^"]+)"', line)
        if n and cur:
            groups[cur].append(n.group(1))
    return groups
