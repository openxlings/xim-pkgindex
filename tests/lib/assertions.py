"""通用断言函数 — 覆盖静态分析、隔离合规、生命周期、功能验证"""
import json
import re
import os
import subprocess
import pytest
from tests.lib.xpkg_parser import XpkgMeta, parse_xpkg
from tests.lib.xvm_client import XvmClient
from tests.lib.xlings_client import XlingsClient
from tests.lib.platform_utils import subos_sysroot_pkgconfig_dir

# ═══════════════════════════════════════════
#  L0: 静态分析
# ═══════════════════════════════════════════

KNOWN_TYPOS = {
    r"\bdebain\b": "debian",
}


def assert_required_fields(meta: XpkgMeta):
    """检查包必填字段: name, description, type, spec"""
    if meta.is_ref:
        return
    missing = []
    if not meta.name:
        missing.append("name")
    if not meta.description:
        missing.append("description")
    if not meta.pkg_type:
        missing.append("type")
    if not meta.spec:
        missing.append("spec")
    assert not missing, f"required fields are missing: {', '.join(missing)}"


def assert_valid_spec(meta: XpkgMeta):
    """spec 版本必须是已知值"""
    if meta.is_ref:
        return
    # "3": the hook interface without the compatibility layer, the host landing
    # the download (libxpkg 0.0.68, xlings design 2026-11-27 §9.6).
    assert meta.spec in ("0", "1", "2", "3"), f"unknown spec version: {meta.spec}"


def assert_valid_type(meta: XpkgMeta):
    """type 必须是已知值"""
    if meta.is_ref:
        return
    valid = {"package", "script", "config", "template", "bugfix", "subos", "subos-policy"}
    assert meta.pkg_type in valid, f"unknown type: {meta.pkg_type}, expected one of {valid}"


def _has_xvm_add_calls(content: str) -> bool:
    """文件中是否存在任何 xvm.add / xvm:add 调用"""
    return bool(re.search(r'xvm[.:]\s*add\s*\(', content))


def _name_registered_directly(content: str, pkg_name: str) -> bool:
    """检测 package.name 是否通过直接调用注册

    匹配模式:
      xvm.add(package.name ...)
      xvm.add("pkg-name" ...)
    """
    if re.search(r'xvm[.:]\s*add\s*\(\s*package\.name', content):
        return True
    if re.search(
        rf'xvm[.:]\s*add\s*\(\s*["\']' + re.escape(pkg_name) + r'["\']',
        content
    ):
        return True
    return False


def _name_registered_via_list(content: str, pkg_name: str) -> bool:
    """检测 package.name 是否通过列表/table 被动态注册

    检测逻辑:
    1. 扫描所有 lua table literal: local xxx = { "a", "b", ... }
    2. 如果某个 table 中包含 "pkg_name" 字符串
    3. 且该 table 的元素通过以下任一方式传入 xvm.add():
       a) for _, v in ipairs(var) 迭代        (gcc, musl-gcc)
       b) for i = N, #var 数值循环             (syslinux)
       c) var[N] 直接索引                      (syslinux)
    则认为 package.name 被动态注册
    """
    table_pattern = re.compile(
        r'local\s+(\w+)\s*=\s*\{([^}]*)\}', re.DOTALL
    )
    for m in table_pattern.finditer(content):
        var_name = m.group(1)
        table_body = m.group(2)
        # 检查 table 中是否包含 pkg_name 字符串
        if not re.search(rf'["\']' + re.escape(pkg_name) + r'["\']', table_body):
            continue
        var_esc = re.escape(var_name)
        # (a) for _, v in ipairs(var)
        if re.search(
            rf'for\s+\w+\s*,\s*\w+\s+in\s+ipairs\s*\(\s*{var_esc}\s*\)',
            content
        ):
            return True
        # (b) for i = N, #var (numeric loop over table length)
        if re.search(
            rf'for\s+\w+\s*=\s*\d+\s*,\s*#{var_esc}\b',
            content
        ):
            return True
        # (c) var[N] used as xvm.add argument
        if re.search(
            rf'xvm[.:]\s*add\s*\(\s*{var_esc}\s*\[',
            content
        ):
            return True
    return False


def assert_config_registers_package_name(meta: XpkgMeta):
    """[Spec D1] config hook 必须通过 xvm.add() 注册 package.name

    检测策略 (任一通过即合规):
    1. 直接注册: xvm.add(package.name) 或 xvm.add("pkg-name", ...)
    2. 动态注册: package.name 出现在某个 table 中，该 table 通过 for 循环传入 xvm.add()

    豁免条件:
    - ref 包 (无 config hook)
    - 有自定义 installed() hook 的包
    - type 为 script/config/bugfix/template/subos 的包（subos 类型由 xlings 的默认
      config 注册为 subos-base；自己写 config 反而会跳过它）
    """
    if meta.is_ref:
        return
    if meta.has_installed:
        return
    if meta.pkg_type in ("script", "config", "bugfix", "template", "subos", "subos-policy"):
        return
    if not meta.has_config:
        pytest.fail(
            f"[Spec D3] '{meta.name}': an ordinary package must define a config hook "
            f"and register the package name in it with xvm.add()"
        )

    content = meta.raw_content

    # 策略 0: config 交给 libs/luban_component.lua 或 libs/library.lua，它们注册
    # package.name (pkginfo.name()) 及其程序与文件
    if re.search(r'\b(?:luban_component|library)\.config\s*\(', content):
        return

    # 无任何 xvm.add 调用 — 必定未注册
    if not _has_xvm_add_calls(content):
        pytest.fail(
            f"[Spec D1] '{meta.name}': config calls no xvm.add(), "
            f"so package.name is not registered."
            f"\n  fix: add xvm.add(package.name) in config()"
        )

    # 策略 1: 直接注册
    if _name_registered_directly(content, meta.name):
        return

    # 策略 2: 通过列表迭代动态注册
    if _name_registered_via_list(content, meta.name):
        return

    pytest.fail(
        f"[Spec D1] '{meta.name}': config calls xvm.add(), "
        f"but no registration of package.name was found.\n"
        f"  Patterns looked for:\n"
        f"    1. xvm.add(package.name) or xvm.add(\"{meta.name}\", ...)\n"
        f"    2. \"{meta.name}\" listed in a table that a for loop passes to xvm.add()\n"
        f"  fix: add xvm.add(package.name) explicitly in config()"
    )


def assert_no_typos(lua_path: str):
    """检查已知拼写错误"""
    if not os.path.isabs(lua_path):
        from tests.lib.platform_utils import project_root
        lua_path = os.path.join(project_root(), lua_path)
    with open(lua_path, "r", encoding="utf-8") as f:
        content = f.read()
    for pattern, correct in KNOWN_TYPOS.items():
        match = re.search(pattern, content)
        assert not match, f"misspelled: '{match.group()}' should be '{correct}'"


# ═══════════════════════════════════════════
#  L2: 隔离合规
# ═══════════════════════════════════════════

def _read_lua(lua_path: str) -> str:
    if not os.path.isabs(lua_path):
        from tests.lib.platform_utils import project_root
        lua_path = os.path.join(project_root(), lua_path)
    with open(lua_path, "r", encoding="utf-8") as f:
        return f.read()


def assert_no_exec_xvm(lua_path: str):
    """不应通过 os.exec 直接调用 xvm add/remove，应使用 xvm.add() API"""
    content = _read_lua(lua_path)
    assert not re.search(r'os\.exec\(.*xvm\s+add', content), \
        "uses os.exec(\"xvm add ...\"); use the xvm.add() API"


def assert_no_bashrc_modification(lua_path: str):
    """不应修改用户 shell 配置文件"""
    content = _read_lua(lua_path)
    assert not re.search(r'append_bashrc|append_to_shell_profile', content), \
        "edits the user's shell configuration (bashrc/profile), which breaks subos isolation"


def assert_no_direct_path_modification(lua_path: str):
    """不应直接操作 PATH 环境变量"""
    content = _read_lua(lua_path)
    assert not re.search(r'os\.addenv\(.*PATH|os\.setenv\(.*PATH', content), \
        "changes the PATH environment variable directly; route through xvm shims"


def assert_uses_new_api(lua_path: str):
    """应使用新版 API (xim.libxpkg.*)，不使用旧版 (xim.base.runtime 等)"""
    content = _read_lua(lua_path)
    old_apis = []
    if 'import("xim.base.runtime")' in content:
        old_apis.append("xim.base.runtime")
    if 'import("common")' in content:
        old_apis.append("common")
    if 'import("platform")' in content:
        old_apis.append("platform")
    assert not old_apis, f"uses the old API: {', '.join(old_apis)}; move to xim.libxpkg.*"


def assert_no_direct_pkg_manager(lua_path: str):
    """不应直接调用系统包管理器"""
    content = _read_lua(lua_path)
    patterns = [
        (r'(?<!")brew\s+install\b', "brew install"),
        (r'apt\s+install\b', "apt install"),
        (r'pacman\s+-S\b', "pacman -S"),
    ]
    for pat, name in patterns:
        assert not re.search(pat, content), \
            f"calls {name} directly; declare it in deps or use pkgmanager"


# ═══════════════════════════════════════════
#  L1: 索引注册
# ═══════════════════════════════════════════

def _reserved_namespaces() -> set:
    """The namespaces this index keeps for itself (index-compat.json)."""
    from tests.lib.platform_utils import project_root
    try:
        with open(os.path.join(project_root(), "index-compat.json"), encoding="utf-8") as f:
            return set(json.load(f).get("namespaces", {}).get("reserved", []))
    except FileNotFoundError:
        return set()


def assert_xim_add_succeeds(lua_path: str):
    """xlings config --add-xpkg 能成功注册。

    A recipe in a namespace this index reserves (`config`, `subos`, ...) is the
    index's own: a client refuses to take it into the local overlay (xlings
    2026.12.5.1, #750) and says why, which is what is asserted for it. One
    identical to the index's copy is not taken either: the client says there is
    nothing to add before it reads the namespace.
    """
    if not os.path.isabs(lua_path):
        from tests.lib.platform_utils import project_root
        lua_path = os.path.join(project_root(), lua_path)
    ok, out = XlingsClient.xim_add_xpkg(lua_path)
    namespace = parse_xpkg(lua_path).namespace
    if namespace in _reserved_namespaces():
        refused = not ok and f"the namespace '{namespace}'" in out
        identical = ok and "nothing to add" in out
        assert refused or identical, \
            f"--add-xpkg of a recipe in the reserved namespace '{namespace}' was not refused: {out}"
        return
    assert ok, f"xlings config --add-xpkg failed: {out}"


# ═══════════════════════════════════════════
#  L3: 生命周期
# ═══════════════════════════════════════════

def assert_install_succeeds(pkg_name: str, timeout: int = 180):
    """xlings install 成功"""
    ok, out = XlingsClient.install(pkg_name, timeout=timeout)
    assert ok, f"install failed: {out[-200:]}"


def assert_uninstall_succeeds(pkg_name: str):
    """xlings remove 成功.

    A removal the client refuses because installed packages still need the
    package ("is required by N installed package(s)") is its truthful answer,
    not a failure of the recipe: the install job's harness leaves such a
    package in place the same way (posix-test.sh, "uninstall not asserted").
    """
    ok, out = XlingsClient.remove(pkg_name)
    if not ok and re.search(r"is required by \d+ installed package", out):
        pytest.skip(f"{pkg_name} is still required by installed packages: {out[-300:]}")
    assert ok, f"uninstall failed: {out[-200:]}"


# ═══════════════════════════════════════════
#  L4: 功能验证
# ═══════════════════════════════════════════

def assert_command_available(cmd: str):
    """命令可执行"""
    r = subprocess.run(
        ["bash", "-l", "-c", f"which {cmd}"],
        capture_output=True, text=True, timeout=5
    )
    assert r.returncode == 0, f"command not available: {cmd}"


def assert_command_output(cmd: str, contains: str = None, regex: str = None):
    """命令输出包含指定内容"""
    r = subprocess.run(
        ["bash", "-l", "-c", cmd],
        capture_output=True, text=True, timeout=15
    )
    out = r.stdout + r.stderr
    assert r.returncode == 0, f"command failed (exit={r.returncode}): {out[:200]}"
    if contains:
        assert contains in out, f"'{contains}' not found in the output, which was: {out[:200]}"
    if regex:
        assert re.search(regex, out), f"the output does not match the regex '{regex}', it was: {out[:200]}"


def assert_xvm_registered(target: str):
    """目标已在 xvm 中注册"""
    assert XvmClient.is_registered(target), f"not registered in xvm: {target}"


def assert_xvm_shim_exists(target: str):
    """subos/current/bin 中存在对应 shim"""
    assert XvmClient.shim_exists(target), f"the shim does not exist: {target}"


def assert_platform_supported(meta: XpkgMeta, platform: str):
    """包支持指定平台"""
    assert platform in meta.platforms, f"unsupported platform: {platform}, supported: {list(meta.platforms.keys())}"


# xlings validates the registration node kind in src/core/xvm/registration.cppm
# and rejects anything outside this set with "unsupported registration node
# kind '<x>'", which aborts the whole config hook -- taking every registration
# made before it down too. An empty type is fine: it defaults to "program".
#
# This check exists because six packages (mingw-w64, rust, e2fsprogs, ripgrep,
# rustup, vcstool) shipped invented kinds -- "binding" and "marker" -- and were
# completely uninstallable as a result. Nothing caught it: the kind is only
# validated on the user's machine, at install time.
VALID_XVM_NODE_KINDS = {"program", "lib", "group", "files"}


def assert_valid_xvm_node_kinds(meta: XpkgMeta):
    """xvm.add() 的 type 必须是 xlings 支持的注册节点类型

    用 "group" 表示"包名占位符"(umbrella / marker) —— 它不指向任何要分发的
    产物, 正是这个用途需要的类型。
    """
    if meta.is_ref:
        return
    bad = [
        kind for kind in re.findall(
            r'xvm[.:]\s*add\s*\([^)]*?\btype\s*=\s*["\']([^"\']+)["\']',
            meta.raw_content,
        )
        if kind not in VALID_XVM_NODE_KINDS
    ]
    assert not bad, (
        f"xvm.add() uses a node kind xlings does not support: {sorted(set(bad))}; "
        f"the valid values are {sorted(VALID_XVM_NODE_KINDS)}. "
        f"For a placeholder that carries the package name use \"group\""
    )


def assert_pkgconfig_resolves(*pc_names: str):
    """`pkg-config --cflags --libs <name>` succeeds against the subos alone.

    For a LIBRARY package this is the assertion that means something. "xvm
    registered the node" says the recipe ran; it says nothing about whether a
    consumer can actually use the payload, and the two come apart badly:

      * the published glib payload shipped gmodule-2.0.pc without the
        gmodule-no-export-2.0.pc it names in `Requires:`. pkg-config resolves
        Requires transitively before it answers anything, so gmodule-2.0,
        gio-2.0, gdk-pixbuf-2.0 and libsoup-3.0 ALL failed to resolve -- while
        every one of those packages installed cleanly and registered its xvm
        node.
      * zlib.pc carried the absolute prefix of the machine that built it, and
        took cairo, pango and gio down with it for the same reason.

    Neither was visible to any test in this repo until this one existed.

    PKG_CONFIG_LIBDIR, not PKG_CONFIG_PATH: LIBDIR REPLACES the default search
    path instead of prepending to it. With PATH, a name missing from the subos
    is quietly answered by the host's /usr/lib/pkgconfig and the assertion
    passes on a machine that happens to have the dev package installed --
    which is the exact failure mode being tested for.
    """
    pcdir = subos_sysroot_pkgconfig_dir()
    if not os.path.isdir(pcdir):
        pytest.skip(f"no subos pkgconfig dir: {pcdir}")
    env = {**os.environ, "PKG_CONFIG_LIBDIR": pcdir}
    for name in pc_names:
        r = subprocess.run(
            ["pkg-config", "--print-errors", "--cflags", "--libs", name],
            capture_output=True, text=True, env=env, timeout=60,
        )
        assert r.returncode == 0, (
            f"pkg-config cannot resolve '{name}' (searching only the subos path {pcdir}):\n"
            f"{(r.stderr or r.stdout).strip()[:400]}"
        )
