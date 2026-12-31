"""测试 mcppls-nvim 包（Neovim 插件，硬依赖 xim:mcppls；nvim 运行时探测 + pkgmanager 兜底）"""
import glob
import json
import os
import re
import subprocess
import tempfile

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_platform_supported, assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not, xlings_home

PKG = "mcppls-nvim"
PKG_FILE = "pkgs/m/mcppls-nvim.lua"
# The Neovim handling (site pack, probe, provisioning) the recipe imports.
LIB_FILE = "libs/nvim_plugin.lua"

# 同 test_mcppls.py：钉住 subos bin，宿主机上自带的旧 mcppls/nvim 不得应答
SUBOS_BIN = '$HOME/.xlings/subos/current/bin'


def nvim_pack_copy() -> str:
    """config() copies the plugin here: <nvim data>/site/pack/xim/start/mcppls"""
    if os.name == "nt":
        data = os.path.join(os.environ.get("LOCALAPPDATA", ""), "nvim-data")
    else:
        data = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    return os.path.join(data, "nvim", "site", "pack", "xim", "start", "mcppls")


@pytest.fixture(scope='module')
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope='module')
def lib():
    from tests.lib.platform_utils import project_root
    with open(os.path.join(project_root(), LIB_FILE), encoding="utf-8") as f:
        return f.read()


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
        for plat in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, plat)

    @pytest.mark.static
    def test_deps_qualified(self, meta):
        # The server is the one hard dep, namespaced so the closure resolves
        # even when several indexes provide it. Neovim is deliberately NOT a
        # dep: it is detected on PATH at install time (any install source
        # drives the same site-pack config), with a pkgmanager fallback.
        # (The parser records platforms as bare flags, so scan the recipe text.)
        import re
        deps_blocks = re.findall(r'deps\s*=\s*\{([^}]*)\}', meta.raw_content)
        assert len(deps_blocks) == 3, f"expected deps in 3 platform sections, got {len(deps_blocks)}"
        for block in deps_blocks:
            deps = re.findall(r'"([^"]+)"', block)
            assert "xim:mcppls" in deps, f"missing xim:mcppls in: {deps}"
            for d in deps:
                assert d.startswith("xim:"), f"unqualified dep: {d}"
            assert not any("nvim" in d for d in deps), \
                f"Neovim must stay a detected runtime, not a dep: {deps}"

    @pytest.mark.static
    def test_recipe_uses_the_lib(self, meta):
        # depend, never copy: the Neovim handling is libs/nvim_plugin.lua's,
        # shared by the Neovim plugin packages; the recipe calls it and keeps
        # none of it
        c = meta.raw_content
        assert 'import("xim.pkgindex.nvim_plugin")' in c, "the recipe must import the lib"
        assert 'nvim_plugin.provision()' in c, "install() provisions Neovim through the lib"
        assert 'nvim_plugin.copy_to_pack(' in c, "config() copies through the lib"
        assert 'nvim_plugin.remove_from_pack("mcppls")' in c, "uninstall() removes through the lib"
        assert 'pkgmanager.install' not in c and 'nvim --version' not in c, \
            "the probe and the fallback live in the lib, not in a recipe copy"

    @pytest.mark.static
    def test_nvim_detected_not_depended(self, lib):
        # the contract the lib implements: probe `nvim --version`, fall back
        # to xlings' editor package only when nothing answers, and never
        # trust that fallback — re-probe afterwards
        assert 'function nvim_plugin.version()' in lib, "missing the nvim detection helper"
        assert 'nvim --version' in lib, "missing the version probe"
        assert 'pcall(pkgmanager.install' in lib, "missing the pkgmanager fallback"
        body = lib[lib.index('function nvim_plugin.provision()'):]
        body = body[:body.index('\nend\n')]
        fallback = body.index('pcall(pkgmanager.install')
        assert body.index('nvim_plugin.version()') < fallback, \
            "detect FIRST, install only on absence"
        assert body.rindex('nvim_plugin.version()') > fallback, \
            "re-probe after the fallback attempt (never trust the install)"

    @pytest.mark.static
    def test_completion_left_to_nvim_defaults(self, meta):
        # the shim auto-starts the SERVER only: completion stays on Neovim's
        # default flow (omnifunc -> CTRL-X CTRL-O, or the user's own plugin).
        # An opt-IN snippet may exist as COMMENTED example code — so judge
        # active code only: strip Lua `--` comment lines, then assert.
        import re
        active = re.sub(r'(?m)^\s*--.*$', '', meta.raw_content)
        assert 'vim.lsp.completion.enable' not in active, \
            "the shim must not auto-trigger completions"
        assert 'mcppls_auto_complete' not in active

    @pytest.mark.static
    def test_version_gate(self, lib):
        # the plugin needs Neovim >= 0.10; the lib must compare, not assume
        assert 'function nvim_plugin.version_at_least(' in lib
        assert 'nvim_plugin.version_at_least(ver, MINIMUM)' in lib
        assert 'MINIMUM = "0.10.0"' in lib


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

    @pytest.mark.isolation
    def test_xvm_node_kinds(self, meta):
        # the group placeholder is the sanctioned kind for a package that
        # ships no program of its own
        assert_valid_xvm_node_kinds(meta)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_install(self):
        # pulls xim:nvim and xim:mcppls as deps on a fresh home
        assert_install_succeeds(PKG, timeout=600)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_deps_alive(self):
        assert_command_output(
            f'PATH="{SUBOS_BIN}:$PATH" nvim --version | head -1', contains="NVIM"
        )
        # the server's own recipe says which version is the present one
        server = parse_xpkg("pkgs/m/mcppls.lua").raw_content
        assert_command_output(
            f'PATH="{SUBOS_BIN}:$PATH" mcppls --version',
            contains=re.search(r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([^"]+)"', server).group(1),
        )

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_plugin_copy_on_nvim_site(self):
        pack = nvim_pack_copy()
        assert os.path.isfile(os.path.join(pack, "lua", "mcppls", "init.lua")), \
            f"plugin not installed into {pack}"
        assert os.path.isfile(os.path.join(pack, "lsp", "mcppls.lua")), \
            f"nvim-0.11 lsp config missing in {pack}"
        assert os.path.isfile(os.path.join(pack, "plugin", "xim-mcppls-auto.lua")), \
            f"auto-start shim missing in {pack}"

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_auto_start_without_setup(self):
        # the whole point of the xim packaging: NO init.lua, NO explicit
        # setup() — opening a C++ buffer alone must attach the server
        with tempfile.TemporaryDirectory() as td:
            cpp = os.path.join(td, "main.cpp")
            with open(cpp, "w") as f:
                f.write("int main() { return 0; }\n")
            lua = ("vim.wait(30000, function() "
                   "local get = vim.lsp.get_clients or vim.lsp.get_active_clients; "
                   "return #(get({bufnr = 0, name = [[mcppls]]})) > 0 end, 200)")
            cmd = (f'PATH="{SUBOS_BIN}:$PATH" nvim --headless {cpp} '
                   f'"+lua assert({lua}, \'mcppls did not auto-attach\')" +qa')
            assert_command_output(cmd)

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_plugin_loadable_by_nvim(self):
        # a plain headless run (no --clean): site pack start dirs are on the
        # default runtimepath, so require('mcppls') must answer
        assert_command_output(
            f'PATH="{SUBOS_BIN}:$PATH" '
            'nvim --headless \'+lua assert(require("mcppls"), "mcppls not on rtp")\' +qa'
        )

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_server_shim(self):
        # the plugin finds the server on PATH; that is the mcppls package's
        # shim, and its presence here closes the loop
        assert_xvm_shim_exists("mcppls")

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_group_node_registered(self, meta):
        # type = "group" registers the package name without a shim (no
        # program behind it), so the check reads the subos registry; a home
        # with no such registry file is an older layout — skip, not fail.
        registries = glob.glob(os.path.join(xlings_home(), "subos", "*", ".xlings.json"))
        if not registries:
            pytest.skip("no subos .xlings.json registry on this xlings layout")
        found = []
        for r in registries:
            with open(r, encoding="utf-8") as f:
                reg = json.load(f)
            ws = (reg.get("workspace") or {}).get(PKG)
            if ws:
                found.append((r, ws))
        assert found, f"group node '{PKG}' not in any subos workspace registry"


class TestUninstall:
    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_uninstall(self):
        # -y: a non-interactive shell has nobody to ask (xlings refuses
        # otherwise); XlingsClient.remove feeds stdin, which xlings ignores
        r = subprocess.run(
            ["bash", "-l", "-c", f"xlings remove {PKG} -y"],
            capture_output=True, text=True, timeout=120,
        )
        assert r.returncode == 0, f"uninstall failed: {(r.stdout + r.stderr)[-300:]}"

    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_no_plugin_residue(self):
        assert not os.path.exists(nvim_pack_copy()), \
            f"plugin copy left behind: {nvim_pack_copy()}"
