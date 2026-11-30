"""asdf manager metadata, isolation and offline version-file behavior."""
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import current_platform, under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "asdf"
PKG_FILE = "pkgs/a/asdf.lua"
ROOT = Path(__file__).resolve().parents[2]
SUPPORTED = pytest.mark.skipif(
    current_platform() not in ("linux", "macosx"),
    reason="upstream asdf binaries support Linux and macOS",
)


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx"}
        assert meta.has_installed and meta.has_install and meta.has_uninstall

    @pytest.mark.static
    def test_resource_matrix_matches_updater(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        result = subprocess.run(
            [lua, "-", PKG_FILE],
            input='''
import = function() end
assert(loadfile(arg[1]))()
local update = package.extensions.autoupdate
assert(update.source == "https://github.com/asdf-vm/asdf/releases")
local count = 0
for _, platform in ipairs({"linux", "macosx"}) do
    local matrix = package.xpm[platform]
    local version = matrix.latest.ref
    local entry = assert(matrix[version])
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local runtime = matrix.source.GLOBAL:gsub("%${version}", version)
            :gsub("%${arch_alias}", entry.arch_alias[arch])
        local future = update.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v" .. version)
        assert(runtime == future, platform .. "/" .. arch .. " URLs disagree")
        count = count + 1
    end
end
assert(count == 4)
''',
            text=True,
            capture_output=True,
            cwd=ROOT,
            timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)
        assert not re.search(r"LD_LIBRARY_PATH|XLINGS_(?:PROGRAM|EXTRA)_LIBPATH", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


@SUPPORTED
class TestVerify:
    @pytest.fixture
    def isolated(self, tmp_path):
        env = {key: value for key, value in os.environ.items() if not key.startswith("ASDF_")}
        home = tmp_path / "home"
        home.mkdir()
        env.update(HOME=str(home), ASDF_DATA_DIR=str(tmp_path / "data"),
                   ASDF_CONFIG_FILE=str(tmp_path / "asdfrc"))
        return tmp_path, env

    @pytest.mark.verify
    def test_version_and_help(self, isolated):
        root, env = isolated
        for args, expected in [
            (["version"], os.environ.get("XLINGS_TEST_VERSION", "0.20.2")),
            (["help"], "asdf plugin add"),
        ]:
            result = subprocess.run(["asdf", *args], cwd=root, env=env,
                                    capture_output=True, text=True, timeout=15)
            assert result.returncode == 0, result.stdout + result.stderr
            assert expected in result.stdout + result.stderr

    @pytest.mark.verify
    def test_offline_version_file_selection(self, isolated):
        root, env = isolated
        # set only edits version files; it neither downloads nor installs plugins.
        versions = root / ".tool-versions"
        versions.write_text("python system\n", encoding="utf-8")
        child = root / "project"
        child.mkdir()
        result = subprocess.run(["asdf", "set", "-p", "nodejs", "system"],
                                cwd=child, env=env, capture_output=True,
                                text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        assert set(versions.read_text(encoding="utf-8").splitlines()) == {
            "python system", "nodejs system",
        }
        assert not (child / ".tool-versions").exists()
        assert not (root / "data" / "plugins").exists()
        assert not (root / "data" / "installs").exists()
        assert not (root / "data" / "shims").exists()

    @pytest.mark.verify
    def test_xvm_registration(self):
        assert_xvm_registered(PKG)
