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
    """TAB 补全注册契约（gitany 的 `completion <shell>`）。

    配方只声明意图：`register_completion{ name, bin, args }` 与
    `unregister_completion(name)`。生成脚本、校验、放置、写入 xlings 自己的 profile
    的行为契约在 tests/test_shell_profile.py，配方不重复。
    """

    @pytest.mark.static
    def test_declares_intent_through_the_shared_module(self):
        active = _active_code()
        assert "lib.register_completion{" in active
        assert "lib.unregister_completion(" in active
        assert '"completion", "{shell}"' in active
        for owned in ("xlings-profile", "# >>>", "# <<<", "BASH_VERSION",
                      "gitany.bash", "gitany.zsh", "system.exec"):
            assert owned not in active, f"completion machinery duplicated in the recipe: {owned}"

    @pytest.mark.static
    def test_the_module_is_imported_inside_the_hooks(self):
        active = _active_code()
        top_level = [l for l in active.splitlines() if l.startswith("import(")]
        assert not any("shell_profile" in l for l in top_level), \
            "import xim.pkgindex.shell_profile inside the hook, not at the top of the file"
        assert 'local lib = import("xim.pkgindex.shell_profile")' in active
        assert 'type(lib.register_completion) ~= "function"' in active, \
            "a stub module must be refused"

    @pytest.mark.static
    def test_both_hooks_use_it(self):
        active = _active_code()
        config = active[active.index("function config()"):active.index("function uninstall()")]
        uninstall = active[active.index("function uninstall()"):]
        assert "register_completion" in config and "unregister_completion" not in config
        assert "unregister_completion" in uninstall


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
