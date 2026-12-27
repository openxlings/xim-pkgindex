"""测试 node 包

node 的资源没有一条 URL 字面量: 每个资产由 `_asset()` 拼出一对
`{GLOBAL = nodejs.org/dist, CN = cdn.npmmirror.com}` 再配上 `_sha256` 表里的
per-arch 校验和。所以静态断言看两样东西 ——

* 那个构造器是唯一的 URL 来源 (谁也没法绕过 CN 单写一个 GLOBAL);
* `_sha256` 覆盖每一个被列出来的版本 (漏一个不会报错, 只会静默变成
  `sha256 = nil`, 那样 CN 镜像就没有任何东西证明它和上游同字节)。

再加一条真正求值配方的检查 (需要 lua, 没有就 skip, 同 tests/test_hostlib.py):
逐架构解析出来的 URL/hash 必须成对齐全。
"""
import os
import re
import shutil
import subprocess
from pathlib import Path

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not

PKG = "node"
PKG_FILE = "pkgs/n/node.lua"

REPO = Path(__file__).resolve().parent.parent.parent
HARNESS = REPO / "tests" / "lua" / "node_resources_harness.lua"

GLOBAL_HOST = "https://nodejs.org/dist"
CN_HOST = "https://cdn.npmmirror.com/binaries/node"

# builder -> (platform, the two `_sha256` keys that builder consumes)
BUILDERS = {
    "_win_url":   ("windows", ("win_x64", "win_arm64")),
    "_linux_url": ("linux",   ("linux_x64", "linux_arm64")),
    "_mac_url":   ("macosx",  ("darwin_x64", "darwin_arm64")),
}


def _code(content: str) -> str:
    """去掉 lua 行注释 — 注释里也写了这些 host 和版本号"""
    return "\n".join(
        line for line in content.splitlines() if not line.lstrip().startswith("--")
    )


def _listed_versions(content: str) -> dict:
    """{platform: {version, ...}}，兼容历史 builder 行和新增的字面资源块"""
    listed = {plat: set() for plat, _ in BUILDERS.values()}
    platform = None
    for line in _code(content).splitlines():
        plat = re.match(r'\s*(windows|linux|macosx)\s*=\s*\{', line)
        if plat:
            platform = plat.group(1)
            continue
        for key, builder, arg in re.findall(
                r'\["([^"]+)"\]\s*=\s*(_\w+_url)\("([^"]+)"\)', line):
            assert key == arg, f"version key {key} uses the resource of {builder}({arg})"
            listed[BUILDERS[builder][0]].add(key)
        literal = re.match(r'\s*\["([0-9][^"]*)"\]\s*=\s*\{', line)
        if literal and platform in listed:
            listed[platform].add(literal.group(1))
    return listed


def _literal_candidates(content: str) -> set:
    """xpm 里用字面资源块 (而不是 `_xxx_url()`) 列出的版本"""
    found = set()
    for line in _code(content).split("    xpm = {", 1)[1].splitlines():
        literal = re.match(r'\s*\["([0-9][^"]*)"\]\s*=\s*\{\s*$', line)
        if literal:
            found.add(literal.group(1))
    return found


def _latest_version() -> str:
    """文件里 latest 指向的版本; verify 测试装的就是它"""
    refs = set(re.findall(r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([^"]+)"\s*\}',
                          _code((REPO / PKG_FILE).read_text(encoding="utf-8"))))
    assert len(refs) == 1, f"latest points at several versions: {sorted(refs)}"
    return refs.pop()


def _sha_table(content: str) -> dict:
    """{version: {key: sha256}} — 解析 `local _sha256 = { ... }`"""
    body = re.search(r'local _sha256 = \{\n(.*?)\n\}\n', content, re.S)
    assert body, "the _sha256 table was not found"
    table, current = {}, None
    for line in body.group(1).splitlines():
        head = re.match(r'\s*\["([^"]+)"\]\s*=\s*\{', line)
        if head:
            current = table.setdefault(head.group(1), {})
            continue
        entry = re.match(r'\s*(\w+)\s*=\s*"([0-9a-f]{64})",', line)
        if entry and current is not None:
            current[entry.group(1)] = entry.group(2)
    return table


def _version_key(version: str) -> tuple:
    return tuple(int(part) for part in version.split("."))


def _windows_arm64_floor(content: str):
    """`since = { windows = { aarch64 = "19.9.0" } }` of the autoupdate block: the first
    version upstream published win-arm64 for, or None when none is declared"""
    found = re.search(r'since\s*=\s*\{\s*windows\s*=\s*\{\s*aarch64\s*=\s*"([0-9][^"]*)"',
                      _code(content))
    return _version_key(found.group(1)) if found else None


def _arches(content: str, platform: str, version: str) -> set:
    """The architectures a listed version is expected to name: both, except Windows below the
    win-arm64 floor, which names x86_64 alone"""
    floor = _windows_arm64_floor(content)
    if platform == "windows" and floor and _version_key(version) < floor:
        return {"x86_64"}
    return {"x86_64", "aarch64"}


@pytest.fixture(scope='module')
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_asset_builder_and_literal_candidate_are_the_only_url_sources(self, meta):
        """历史版本由 `_asset()` 成对拼 URL；新增候选必须是字面资源块

        xpkgindex-update 会读取 PR 新增候选的显式 URL/hash，不接受
        `_linux_url("26.13.0")` 这类动态表达式。这里允许这些字面
        候选出现，同时继续禁止其他绕开 `_asset()` 的写死 URL。
        """
        code = _code(meta.raw_content)
        # CI templates do not produce historical/runtime version resources.
        code = code.split("    extensions = {", 1)[0] + code.split("    xpm = {", 1)[1]
        builder = re.search(r'local function _asset\(.*?\nend\n', code, re.S)
        assert builder, "_asset() was not found"
        code_without_builder = code.replace(builder.group(0), "")
        global_lines = [line for line in code_without_builder.splitlines() if GLOBAL_HOST in line]
        cn_lines = [line for line in code_without_builder.splitlines() if CN_HOST in line]
        # 每个字面候选版本: 3 个平台 x 2 个 arch = 6 条 GLOBAL、6 条 CN。
        # win-arm64 下限 (`since`) 之前的版本只在 windows 以字面块出现 (其余平台由
        # builder 列出), 且只有 x86_64: 各 1 条。
        literal = _literal_candidates(meta.raw_content)
        assert literal, "no literal candidate version block was found"
        floor = _windows_arm64_floor(meta.raw_content)
        single = {v for v in literal if floor and _version_key(v) < floor}
        expected = 6 * (len(literal) - len(single)) + len(single)
        assert len(global_lines) == expected, \
            f"a GLOBAL URL can only come from the literal candidates {sorted(literal)}"
        assert len(cn_lines) == expected, \
            f"a CN URL can only come from the literal candidates {sorted(literal)}"
        for line in global_lines + cn_lines:
            assert any(f"v{v}/node-v{v}-" in line for v in literal), \
                "apart from the literal candidates, URLs of historical versions must be built by _asset()"
        assert GLOBAL_HOST in builder.group(0) and CN_HOST in builder.group(0), \
            "both hosts must be in _asset(), so that historical assets stay paired"

    @pytest.mark.static
    def test_sha256_covers_every_listed_version(self, meta):
        """每个列出来的版本, 在它那个平台需要的两个 arch 上都要有 hash

        `_asset()` 查不到就返回 `sha256 = nil` —— 装得上, 但没有任何东西
        保证 CN 那份和 nodejs.org 同字节。
        """
        shas = _sha_table(meta.raw_content)
        missing = [
            f"{plat}/{ver}/{key}"
            for builder, (plat, keys) in BUILDERS.items()
            for ver in _listed_versions(meta.raw_content)[plat]
            for key, arch in zip(keys, ("x86_64", "aarch64"))
            if arch in _arches(meta.raw_content, plat, ver) and key not in shas.get(ver, {})
        ]
        assert not missing, f"sha256 missing: {missing}"

    @pytest.mark.static
    def test_windows_arm64_floor_matches_the_listed_versions(self, meta):
        """`since` 声明上游从哪个版本起发布 win-arm64; 低于它的 windows 版本只写 x86_64 的
        hash, 不低于它的两个都写 (平台版本集合有意不同, 由 `divergence` 声明)"""
        code = _code(meta.raw_content)
        floor = _windows_arm64_floor(meta.raw_content)
        assert floor, "autoupdate has no since = { windows = { aarch64 = ... } }"
        assert 'divergence = "platform"' in code, "backfilling since needs divergence"
        shas = _sha_table(meta.raw_content)
        for ver in _listed_versions(meta.raw_content)["windows"]:
            if "win_x64" not in shas.get(ver, {}):
                continue  # a literal block carries its own hash
            has_arm64 = "win_arm64" in shas[ver]
            assert has_arm64 == (_version_key(ver) >= floor), \
                f"windows/{ver}: win_arm64 hash {'present' if has_arm64 else 'absent'}, floor {floor}"

    @pytest.mark.static
    def test_latest_agrees_across_platforms(self, meta):
        """三个平台的 latest 必须指向同一个版本, 且那个版本在各自表里列着"""
        refs = set(re.findall(r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([^"]+)"\s*\}',
                              _code(meta.raw_content)))
        assert len(refs) == 1, f"latest points at several versions: {sorted(refs)}"
        ref = refs.pop()
        for plat, versions in _listed_versions(meta.raw_content).items():
            assert ref in versions, f"latest -> {ref} of {plat} has no version block on that platform"


    @pytest.mark.static
    def test_lts_names_one_listed_version_on_every_platform(self, meta):
        """`node@lts` 是别名 (带 ref 的非版本键): 三个平台指向同一个已列出的版本"""
        refs = re.findall(r'\["lts"\]\s*=\s*\{\s*ref\s*=\s*"([^"]+)"\s*\}', _code(meta.raw_content))
        assert len(refs) == 3 and len(set(refs)) == 1, f"lts: {refs}"
        for plat, versions in _listed_versions(meta.raw_content).items():
            assert refs[0] in versions, f"lts -> {refs[0]} of {plat} has no version block on that platform"


@pytest.mark.skipif(
    shutil.which("lua5.4") is None and shutil.which("lua") is None,
    reason="no lua interpreter on this machine",
)
@pytest.mark.static
def test_every_resolved_asset_is_a_complete_mirror_pair():
    """求值配方, 逐平台逐架构检查解析结果 (静态断言看不到 `_asset()` 的输出)"""
    lua = shutil.which("lua5.4") or shutil.which("lua")
    out = subprocess.run([lua, str(HARNESS), str(REPO / PKG_FILE)],
                         capture_output=True, text=True, check=True).stdout

    assets = [line.split("\t")[1:] for line in out.splitlines() if line.startswith("ASSET")]
    listed = _listed_versions((REPO / PKG_FILE).read_text(encoding="utf-8"))
    content = (REPO / PKG_FILE).read_text(encoding="utf-8")
    expected = sum(len(_arches(content, plat, ver))
                   for plat, versions in listed.items() for ver in versions)
    assert len(assets) == expected, f"parsed {len(assets)} assets, expected {expected}"

    for platform, version, arch, global_url, cn_url, sha in assets:
        where = f"{platform}/{version}/{arch}"
        assert global_url.startswith(GLOBAL_HOST + "/v" + version + "/"), \
            f"{where}: GLOBAL is not this version's directory on nodejs.org ({global_url})"
        assert cn_url.startswith(CN_HOST + "/v" + version + "/"), \
            f"{where}: no CN mirror ({cn_url})"
        assert cn_url.rsplit("/", 1)[1] == global_url.rsplit("/", 1)[1], \
            f"{where}: CN and GLOBAL name different files"
        assert re.fullmatch(r"[0-9a-f]{64}", sha), f"{where}: sha256 missing or malformed ({sha})"

    # 每个版本必须两个 arch 都在 —— archs 声明了 x86_64 + aarch64; 只有 win-arm64 下限
    # 之前的 windows 版本是 x86_64 (上游没有 arm64 构建)
    per_version = {}
    for platform, version, arch, *_ in assets:
        per_version.setdefault((platform, version), set()).add(arch)
    for (platform, version), arches in sorted(per_version.items()):
        assert arches == _arches(content, platform, version), \
            f"{(platform, version)} parsed only {sorted(arches)}"


# ── xlings#605: glibc compat sonames preloaded into node ────────────────────
#
# config() runs a shell script against the real payload, so these run it too:
# a forged "our loader" layout (the host's own ld.so/libc reached through a
# private lib dir on node's RPATH, exactly the shape elfpatch produces), and
# assertions on the ELF that comes out. The dlopen differential itself needs our
# real glibc -- the host's ld.so.cache would serve the soname either way -- so
# that half lives in .github/workflows/node-native-modules.yml.

PRELOAD_HARNESS = REPO / "tests" / "lua" / "node_preload_harness.lua"
COMPAT = ["libresolv.so.2", "libutil.so.1", "librt.so.1", "libanl.so.1",
          "libdl.so.2", "libpthread.so.0"]


def _tool(*names):
    for n in names:
        if shutil.which(n):
            return shutil.which(n)
    return None


_LUA = _tool("lua5.4", "lua")
_CC = _tool("cc", "gcc")
_PATCHELF = _tool("patchelf")

needs_elf_tools = pytest.mark.skipif(
    not (_LUA and _CC and _PATCHELF) or not Path("/proc/self/exe").exists(),
    reason="needs lua, a C compiler and patchelf on a Linux host",
)


def _needed(exe):
    out = subprocess.run([_PATCHELF, "--print-needed", str(exe)],
                         capture_output=True, text=True, check=True).stdout
    return out.split()


def _forge(tmp_path, ours=True):
    """An install dir holding bin/node, on our loader or on the host's."""
    install = tmp_path / "node"
    (install / "bin").mkdir(parents=True)
    src = tmp_path / "main.c"
    src.write_text('#include <stdio.h>\nint main(void){puts("v0.0.0");return 0;}\n')
    exe = install / "bin" / "node"
    subprocess.run([_CC, str(src), "-o", str(exe)], check=True)
    # Set both halves explicitly, whatever the compiler stamped: a `cc` that is
    # itself an xlings shim already links onto an xlings loader, which turned
    # the host case below into a second copy of the "ours" case.
    if not ours:
        host_interp = subprocess.run([_PATCHELF, "--print-interpreter", "/bin/sh"],
                                     capture_output=True, text=True, check=True).stdout.strip()
        subprocess.run([_PATCHELF, "--set-interpreter", host_interp,
                        "--remove-rpath", str(exe)], check=True)
    else:
        libdir = tmp_path / "glibc" / "lib64"
        libdir.mkdir(parents=True)
        interp = subprocess.run([_PATCHELF, "--print-interpreter", str(exe)],
                                capture_output=True, text=True, check=True).stdout.strip()
        host_libc = Path(subprocess.run([_CC, "-print-file-name=libc.so.6"],
                                        capture_output=True, text=True,
                                        check=True).stdout.strip()).resolve()
        (libdir / Path(interp).name).symlink_to(Path(interp).resolve())
        (libdir / "libc.so.6").symlink_to(host_libc)
        for so in COMPAT:
            cand = host_libc.parent / so
            if cand.exists():
                (libdir / so).symlink_to(cand.resolve())
        subprocess.run([_PATCHELF, "--set-interpreter", str(libdir / Path(interp).name),
                        "--force-rpath", "--set-rpath", str(libdir), str(exe)], check=True)
    return install, exe


def _config(install, patchelf_dir=None, elf=False):
    args = [_LUA, str(PRELOAD_HARNESS), str(REPO / PKG_FILE), str(install)]
    if patchelf_dir or elf:
        args.append(str(patchelf_dir or ""))
    if elf:
        args.append("elf")
    r = subprocess.run(args, capture_output=True, text=True,
                       env={**os.environ, "PATH": f"{Path(_PATCHELF).parent}:/usr/bin:/bin"})
    assert "CONFIG true" in r.stdout, r.stdout + r.stderr
    return r


@needs_elf_tools
@pytest.mark.static
def test_preload_on_our_loader_adds_every_compat_soname_the_libdir_ships(tmp_path):
    install, exe = _forge(tmp_path)
    shipped = [so for so in COMPAT if (tmp_path / "glibc" / "lib64" / so).exists()]
    assert "libresolv.so.2" in shipped, "forged libdir lacks libresolv; the test would be vacuous"
    assert "libresolv.so.2" not in _needed(exe)

    _config(install)

    needed = _needed(exe)
    assert all(so in needed for so in shipped), f"missing from NEEDED: {needed}"
    assert len(needed) == len(set(needed)), f"duplicate NEEDED: {needed}"
    assert subprocess.run([str(exe)], capture_output=True).returncode == 0
    assert not list((install / "bin").glob("node.xlings-preload.*")), "candidate left behind"


@needs_elf_tools
@pytest.mark.static
def test_preload_through_the_host_elf_writer_adds_every_compat_soname(tmp_path):
    """With `xim.libxpkg.elf` the hook edits through the host's writer, not the shell and patchelf"""
    install, exe = _forge(tmp_path)
    shipped = [so for so in COMPAT if (tmp_path / "glibc" / "lib64" / so).exists()]
    assert "libresolv.so.2" in shipped, "forged libdir lacks libresolv; the test would be vacuous"

    r = _config(install, elf=True)

    needed = _needed(exe)
    assert all(so in needed for so in shipped), f"missing from NEEDED: {needed}"
    assert len(needed) == len(set(needed)), f"duplicate NEEDED: {needed}"
    assert subprocess.run([str(exe)], capture_output=True).returncode == 0
    assert "ELF-EDIT" in r.stdout, "the hook did not edit through the host's writer"
    assert "WARN" not in r.stdout, r.stdout
    assert not list((install / "bin").glob("node.xlings-preload.*")), "candidate left behind"


@needs_elf_tools
@pytest.mark.static
def test_preload_through_the_host_elf_writer_is_idempotent(tmp_path):
    install, exe = _forge(tmp_path)
    _config(install, elf=True)
    before = (exe.read_bytes(), exe.stat().st_ino)
    _config(install, elf=True)
    assert (exe.read_bytes(), exe.stat().st_ino) == before


@needs_elf_tools
@pytest.mark.static
def test_preload_through_the_host_elf_writer_leaves_a_host_loader_node_alone(tmp_path):
    install, exe = _forge(tmp_path, ours=False)
    before = exe.read_bytes()
    _config(install, elf=True)
    assert exe.read_bytes() == before


@needs_elf_tools
@pytest.mark.static
def test_preload_through_the_host_elf_writer_keeps_the_original_when_the_candidate_cannot_run(tmp_path):
    install, exe = _forge(tmp_path)
    bogus = tmp_path / "glibc" / "lib64" / "libresolv.so.2"
    bogus.unlink()
    bogus.write_bytes(b"not an ELF")
    before = exe.read_bytes()

    r = _config(install, elf=True)

    # The forged libresolv is not an ELF, so the loader refuses the candidate: the original stays.
    assert exe.read_bytes() == before, "a node that does not start replaced the working one"
    assert subprocess.run([str(exe)], capture_output=True).returncode == 0
    assert "xlings#605" in r.stdout, "the failure must be said, not swallowed"
    assert not list((install / "bin").glob("node.xlings-preload.*")), "candidate left behind"


@needs_elf_tools
@pytest.mark.static
def test_preload_is_idempotent(tmp_path):
    install, exe = _forge(tmp_path)
    _config(install)
    before = (exe.read_bytes(), exe.stat().st_ino)
    _config(install)
    assert (exe.read_bytes(), exe.stat().st_ino) == before


@needs_elf_tools
@pytest.mark.static
def test_preload_leaves_a_host_loader_node_alone(tmp_path):
    """On the host's loader ld.so.cache already serves these; nothing to add"""
    install, exe = _forge(tmp_path, ours=False)
    before = exe.read_bytes()
    _config(install)
    assert exe.read_bytes() == before


@needs_elf_tools
@pytest.mark.static
def test_preload_keeps_the_original_when_the_candidate_cannot_run(tmp_path):
    install, exe = _forge(tmp_path)
    bogus = tmp_path / "glibc" / "lib64" / "libresolv.so.2"
    bogus.unlink()
    bogus.write_bytes(b"not an ELF")
    before = exe.read_bytes()

    r = _config(install)

    assert exe.read_bytes() == before, "a node that does not start replaced the working one"
    assert subprocess.run([str(exe)], capture_output=True).returncode == 0
    assert "xlings#605" in r.stderr, "the failure must be said, not swallowed"
    assert not list((install / "bin").glob("node.xlings-preload.*")), "candidate left behind"


@needs_elf_tools
@pytest.mark.static
def test_preload_is_silent_about_a_node_that_never_started(tmp_path):
    """A broken install is not the preload's failure; do not claim it is"""
    install, exe = _forge(tmp_path)
    (tmp_path / "glibc" / "lib64" / "libc.so.6").unlink()
    (tmp_path / "glibc" / "lib64" / "libc.so.6").write_bytes(b"not an ELF")
    before = exe.read_bytes()
    r = _config(install)
    assert exe.read_bytes() == before
    assert "xlings#605" not in r.stderr, r.stderr


@needs_elf_tools
@pytest.mark.static
def test_preload_without_patchelf_is_a_no_op_not_a_failure(tmp_path):
    install, exe = _forge(tmp_path)
    before = exe.read_bytes()
    r = subprocess.run([_LUA, str(PRELOAD_HARNESS), str(REPO / PKG_FILE), str(install)],
                       capture_output=True, text=True, env={**os.environ, "PATH": "/nonexistent"})
    assert "CONFIG true" in r.stdout, r.stdout + r.stderr
    assert exe.read_bytes() == before


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_install(self):
        assert_install_succeeds(PKG)

    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_install_lts(self):
        assert_install_succeeds(PKG + "@lts")


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_node_version(self):
        assert_command_output("node --version", contains="v" + _latest_version())

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_npm_runs(self):
        assert_command_output("npm --version", regex=r"^\d+\.\d+\.\d+")

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_xvm_node(self):
        # `xvm info` prints runtime tips and exits 0 for any target on current
        # xlings, so assert the real shim landed instead (same as test_nvm.py).
        assert_xvm_shim_exists("node")
