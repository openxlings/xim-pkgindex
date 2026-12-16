"""gitany: one ok-image package for every system, the loader a dependency."""
import re

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_platform_supported, assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test

PKG = "gitany"
PKG_FILE = "pkgs/g/gitany.lua"


@pytest.fixture(scope="module")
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
    def test_platforms(self, meta):
        # one asset, one table: every system the package names
        for plat in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, plat)

    @pytest.mark.static
    def test_loader_is_pinned_below_the_openkal_0_27_surface(self):
        # Every published image imports `kal_process_channel`, which openkal
        # 0.27 removed; okrun 0.8.0 binds only the 0.27 surface and refuses
        # them at start. Left as `xim:okrun`, an install resolves the newest
        # loader and gitany does not run (every CI job that sets it up fails).
        text = open(PKG_FILE, encoding="utf-8").read()
        assert re.search(r'^\s*deps = \{ "xim:okrun@0\.7\.5" \},', text, re.M), \
            "gitany must name okrun 0.7.5 until an image built over openkal 0.27 is published"
        assert '"xim:okrun" }' not in text

    @pytest.mark.static
    def test_xvm_node_kinds(self, meta):
        assert_valid_xvm_node_kinds(meta)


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
    """TAB 补全：gitany 自己回答（`gitany __complete <words>`，mcpplibs.cmdline 的协议），
    配方在 xvm.add 上声明协议，适配器由 xlings 写、放进 SubOS、随 `xlings use` 移动
    （xlings 设计 2026-11-27 §22.3 第 8 条）。配方不碰任何 shell 配置。
    """

    @pytest.mark.static
    def test_declares_the_completion_protocol(self):
        active = _active_code()
        config = active[active.index("function config()"):active.index("function uninstall()")]
        assert 'completion = { protocol = "cmdline" }' in config
        for owned in ("xlings-profile", "shell_profile", "register_completion", "BASH_VERSION",
                      "system.exec", ".bashrc", "config.fish"):
            assert owned not in active, f"the recipe writes shell configuration: {owned}"


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        # the package and its loader (xim:okrun) come over the network
        assert_install_succeeds(under_test(PKG), timeout=600)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        # a date — the day of the release and its number that day
        assert_command_output("gitany version", regex=r"^\d{4}\.\d{1,2}\.\d{1,2}\.\d+\s*$")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_schema(self):
        # the command surface, read from the image itself: a broken loader or
        # a missing image fails here, where --version alone would not show it
        assert_command_output("gitany schema", regex=r"(?m)^repo\s+list\b")
        assert_command_output("gitany schema", regex=r"(?m)^release\s+create\b")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        assert_xvm_registered("gitany")
