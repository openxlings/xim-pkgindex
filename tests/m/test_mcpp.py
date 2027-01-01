"""测试 mcpp 包"""
import re
import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not, under_test

PKG = "mcpp"
INSTALL_VERSION = "0.0.56"
PKG_FILE = "pkgs/m/mcpp.lua"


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
    def test_latest_names_every_architecture(self, meta):
        # The release is one okb for every system: `xpm.openkal` names it for each architecture, with its GLOBAL and CN url
        # and the one digest, and linux, macosx and windows read that table (docs/14-openkal-programs.md).
        xpm = meta.raw_content[meta.raw_content.index("    xpm = {"):]
        images = xpm[xpm.index("        openkal = {"):xpm.index("        linux = {")]
        latest = re.search(r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([0-9.]+)"\s*\}', images).group(1)
        entry = images[images.index(f'["{latest}"] = {{'):]
        entry = entry[:entry.index("\n            },\n")]
        assert set(re.findall(r'\b(x86_64|aarch64)\s*=\s*\{', entry)) == {"x86_64", "aarch64"}, latest
        for host in ("github", "gitcode"):
            assert entry.count(f'"https://{host}.com/xlings-res/mcpp/releases/download/{latest}/mcpp-{latest}.okb"') == 2, host
        assert len(set(re.findall(r'sha256\s*=\s*"([0-9a-f]{64})"', entry))) == 1, "one okb has one digest"
        for system in ("linux", "macosx", "windows"):
            table = xpm[xpm.index(f"        {system} = {{"):]
            table = table[:table.index("\n        },\n")]
            assert 'inherits = "openkal"' in table and '["latest"]' not in table and ".okb" not in table, system

        assert re.search(r'\bxpm\s*=\s*\{\s*source\s*=\s*"xlings-res"', meta.raw_content)

    @pytest.mark.static
    def test_install_uses_runtime_dir(self, meta):
        assert "path.directory(archive)" in meta.raw_content
        assert "path.filename(mcpp_dir)" in meta.raw_content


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


def _active_code():
    """去掉 `--` 行注释后的配方正文。

    注释可以解释"为什么不动 .bashrc"；判断代码行为时只看注释之外的部分。
    """
    with open(PKG_FILE, "r", encoding="utf-8") as f:
        return re.sub(r'(?m)^\s*--.*$', '', f.read())


class TestCompletion:
    """TAB 补全：mcpp 2026.11.27.1 起自己回答（`mcpp __complete <words>`，mcpplibs.cmdline
    的协议），配方在 xvm.add 上声明协议，适配器由 xlings 写、放进 SubOS、随 `xlings use`
    移动（xlings 设计 2026-11-27 §22.3 第 8 条）；更早的版本没有这个入口，不声明。
    """

    @pytest.mark.static
    def test_declares_the_completion_protocol_for_the_versions_that_answer(self):
        active = _active_code()
        config = active[active.index("function config()"):active.index("function uninstall()")]
        # One declaration for both forms (an okb from 2026.12.19.1, a platform archive before).
        assert 'answers_completion(pkginfo.version()) and { protocol = "cmdline" }' in config
        assert config.count("completion = completion") == 2
        for owned in ("xlings-profile", "shell_profile", "register_completion", "BASH_VERSION",
                      "system.exec", ".bashrc", "bash_profile", "config.fish", "PowerShell_profile",
                      "zshrc", "append_to_shell_profile"):
            assert owned not in active, f"the recipe writes shell configuration: {owned}"


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_install(self):
        assert_install_succeeds(under_test(PKG, INSTALL_VERSION), timeout=420)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_mcpp(self):
        # Whichever version this run installed: the lifecycle job installs
        # the version this module pins, a candidate job only the candidate.
        assert_command_output("mcpp --version", regex=r"mcpp \d+(\.\d+)+")

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_mcpp_shim(self):
        assert_xvm_shim_exists("mcpp")
