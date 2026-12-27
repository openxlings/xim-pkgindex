"""测试 probe-rs 包"""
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

PKG = "probe-rs"
PKG_FILE = "pkgs/p/probe-rs.lua"

# 上游的资产名是 Rust 目标三元组, 与 xlings 的 linux/macosx/windows 没有任何
# 重叠 —— 所以配方把整条三元组直接写进 `arch_alias`, 而不是派生. 把它们钉在
# 这里, 是为了让一次静默改名(或掉一个平台)变成测试失败, 而不是变成某台 CI
# 手里没有的机器上的一个 404.
EXPECTED_TRIPLE = {
    "linux":   {"x86_64": "x86_64-unknown-linux-gnu",
                "aarch64": "aarch64-unknown-linux-gnu"},
    "macosx":  {"x86_64": "x86_64-apple-darwin",
                "aarch64": "aarch64-apple-darwin"},
    "windows": {"x86_64": "x86_64-pc-windows-msvc"},
}


@pytest.fixture(scope='module')
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope='module')
def source_text():
    from tests.lib.platform_utils import project_root
    import os
    with open(os.path.join(project_root(), PKG_FILE), encoding="utf-8") as handle:
        text = handle.read()
    # These assertions concern runtime sources, independently of CI resource templates.
    return text.split("    xpm = {", 1)[0].split("    extensions = {", 1)[0] + "    xpm = {" + text.split("    xpm = {", 1)[1]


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
    def test_every_host_target_has_its_rust_triple(self, source_text):
        """五个宿主目标各自的 Rust 三元组都必须出现在 arch_alias 里.

        少一个 = 那个平台的 ${arch_alias} 展开为空, source 变成
        `probe-rs-tools-.tar.xz`, 而只有那台机器会看到 404 —— CI 只跑
        Linux/x86_64 一格, 所以另外四格只能靠断言守.
        """
        for platform, by_arch in EXPECTED_TRIPLE.items():
            for arch, triple in by_arch.items():
                assert f'"{triple}"' in source_text, (
                    f"triple {triple} of {platform}/{arch} is not in arch_alias")

    @pytest.mark.static
    def test_each_platform_carries_its_own_source(self, source_text):
        """⚠️ 三个平台各有一份 source, 因为归档扩展名随平台变.

        Linux/macOS 是 `.tar.xz`, Windows 是 `.zip`。写一份根 source 会让
        Windows 静默 404 —— 而 CI 的 Windows 那格只测安装, 测不到 URL 拼装。
        """
        assert source_text.count("GLOBAL = ") == 3, "one GLOBAL for each of the three platforms"
        assert source_text.count("CN = ") == 3, "one CN for each of the three platforms"
        assert source_text.count(".zip") >= 2, "the windows section does not use .zip"

    @pytest.mark.static
    def test_windows_declares_no_arm64_asset(self, source_text):
        """上游不发 win32-arm64. 声明它 = 把 x64 归档喂给 arm64 主机."""
        windows_block = source_text.split("windows = {", 1)[1].split("},\n    },", 1)[0]
        assert "aarch64" not in windows_block, (
            "the windows section declares aarch64, but upstream has no win32-arm64 asset")

    @pytest.mark.static
    def test_install_moves_programs_into_bin(self, source_text):
        """⭐⭐ 程序必须落到 bin/ 下, 而上游把它们放在归档根上.

        mcpp 的 runner 查找先看 `<payload>/bin`, 再看 PATH. 板级包写
        `mcpp::runner("probe-rs")` 就是要从这份载荷里解析到它 —— 这正是「写
        程序名而不是拼路径」买到的东西. 载荷若按解包原样留着, 查找会静默落到
        PATH, 捡到那里恰好有的 shim 或系统副本.
        """
        assert 'os.mkdir(bindir)' in source_text, "install does not create bin/"
        assert 'path.join(bindir, prog .. exe)' in source_text, \
            "install does not move the program into bin/"
        assert 'raise("probe-rs payload is missing bin/probe-rs"' in source_text, \
            "install does not assert that bin/probe-rs exists, so a layout change would surface much later"

    @pytest.mark.static
    def test_install_handles_the_flat_windows_archive(self, source_text):
        """⚠️⚠️ 两种归档形状不同, 而只有 Windows 那台机器看得见.

        `.tar.xz` 解到 `probe-rs-tools-<triple>/` 下; Windows 的 `.zip` 是
        **平的** —— `probe-rs.exe` 直接躺在解包目录里, 没有外层目录. 按 tar
        形状写的 install 在 Windows 上死于
        `no directory contains probe-rs.exe`, CI 只有 Windows runner 报得出来.

        所以 payload_root 回答的是「哪个目录**装着**这个程序」—— 两种形状都有
        答案 —— 而 install 搬**文件**不搬目录: 平形状下那个目录是共享的解包根,
        搬走它会连别的包的文件一起搬走.
        """
        assert 'if os.isfile(path.join(base, exe)) then' in source_text, \
            "payload_root does not recognise the flat Windows archive"
        assert 'os.mv(from, path.join(bindir, prog .. exe))' in source_text, \
            "install moves a directory rather than the files; with a flat archive that drags the shared unpack root along"

    @pytest.mark.static
    def test_mirror_tag_prefix(self, source_text):
        """上游 tag 带 `v`, xlings-res tag 是裸版本号 —— 两边不能抄错.

        抄错的后果是 CN 用户 404, 而 CI 只跑 GLOBAL, 永远看不到.
        """
        for line in source_text.splitlines():
            stripped = line.strip()
            if stripped.startswith("GLOBAL ="):
                assert "/releases/download/v${version}/" in stripped, \
                    f"the upstream tag lacks its v prefix: {stripped}"
            if stripped.startswith("CN ="):
                assert "/releases/download/${version}/" in stripped, \
                    f"the mirror tag should not have a v prefix: {stripped}"

    @pytest.mark.static
    def test_only_probe_rs_is_registered(self, meta):
        """归档还带 cargo-embed / cargo-flash, 它们是 Cargo 子命令.

        注册它们等于把两个 cargo-* 名字放到 PATH 上, 而这个索引里没有任何
        东西能驱动它们.
        """
        assert meta.programs == ["probe-rs"], (
            f"programs should be probe-rs only, found {meta.programs}")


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
        assert_install_succeeds(PKG, timeout=600)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_version(self):
        assert_command_output("probe-rs --version", contains="probe-rs")

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_shim(self):
        assert_xvm_shim_exists("probe-rs")
