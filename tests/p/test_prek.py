"""prek: standalone installation and offline local-system hook execution."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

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
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "prek"
PKG_FILE = "pkgs/p/prek.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == ["prek"]
        assert set(meta.platforms) == {"linux", "windows"}
        assert meta.has_installed

    @pytest.mark.static
    def test_resource_matrix_and_hooks(self, meta):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        script = r'''
import = function() end
assert(loadfile(arg[1]))()
local expected = {
    linux = {"x86_64", "aarch64"},
    windows = {"x86_64"},
}
for platform, archs in pairs(expected) do
    local entry = package.xpm[platform]
    local version = entry.latest.ref
    local resources = package.extensions.autoupdate.resources.GLOBAL.url[platform]
    local count = 0
    for _ in pairs(resources) do count = count + 1 end
    assert(count == #archs)
    for _, arch in ipairs(archs) do
        -- the template form keeps a digest table; the updater's explicit form a url and a digest per architecture
        local hash = entry[version].sha256 and entry[version].sha256[arch] or entry[version][arch].sha256
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        local url = entry.source:gsub("%${version}", version):gsub("%${arch}", arch)
        assert(url == resources[arch]:gsub("%${tag}", "v" .. version))
    end
end
assert(package.xpm.windows.deps.runtime[1] == "xim:git")
assert(package.xpm.windows.deps.runtime[2] == "xim:vcruntime")
assert(package.xpm.linux.deps.runtime[1] == "xim:git")
assert(not package.xpm.macosx)
local archive, landed, required, registered, removed
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return "/payload" end,
    dep_install_dir = function(name) assert(name == "xim:vcruntime"); return "/crt" end,
}
payload = {
    unpack = function(opt) landed = opt.extracted end,
    require = function(files) required = table.concat(files, ",") end,
    present = function(files) return table.concat(files, ",") == required end,
}
fs = { files = function(dir) assert(dir == "/crt/bin"); return {"/crt/bin/vcruntime140.dll"} end }
local copied = false
os.isfile = function(file)
    assert(file == "/payload/prek.exe")
    return archive and archive:match("%.zip$") and required ~= "missing"
end
os.cp = function(src, dst)
    assert(src == "/crt/bin/vcruntime140.dll" and dst == "/payload")
    copied = true
end
xvm = {
    add = function(name, opt) assert(name == "prek" and opt.bindir == "/payload"); registered = true end,
    remove = function(name) assert(name == "prek"); removed = true end,
}
for _, target in ipairs({"x86_64-unknown-linux-musl", "aarch64-unknown-linux-musl"}) do
    archive = "/download/prek-" .. target .. ".tar.gz"
    assert(install() and landed == "prek-" .. target and required == "prek")
    assert(installed())
end
archive = "C:\\download\\prek-x86_64-pc-windows-msvc.zip"
assert(install() and landed == nil and copied and required == "prek.exe,vcruntime140.dll")
assert(installed())
required = "missing"
assert(not installed())
assert(config() and registered)
assert(uninstall() and removed)
'''
        result = subprocess.run(
            [lua, "-", meta.filepath], input=script,
            capture_output=True, text=True, timeout=10,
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
        assert set(meta.imports) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|os\.(?:host|arch|curdir|exists|execv)\(|raise\(|try\s*\{)", meta.raw_content)
        assert "system.exec" not in meta.raw_content
        assert "os.exec" not in meta.raw_content


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG))


class TestVerify:
    def _run(self, tmp_path, *args):
        suffix = ".exe" if os.name == "nt" else ""
        subos = Path(xlings_home()) / "subos"
        bindir = subos / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = subos / "default" / "bin"
        shim = bindir / (PKG + suffix)
        assert shim.is_file(), f"Missing installed shim: {shim}"
        home = tmp_path / "home"
        home.mkdir(exist_ok=True)
        env = {
            **os.environ, "HOME": str(home), "USERPROFILE": str(home),
            "XDG_CONFIG_HOME": str(home / "config"),
            "XDG_CACHE_HOME": str(home / "cache"),
            "PREK_HOME": str(home / "prek"), "PREK_COLOR": "never",
            "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1",
        }
        result = subprocess.run(
            [str(shim), *args], cwd=tmp_path, env=env,
            capture_output=True, text=True, encoding="utf-8", timeout=20,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    @pytest.mark.verify
    def test_version(self, tmp_path):
        expected = os.environ.get("XLINGS_TEST_VERSION", "0.6.0")
        assert expected in self._run(tmp_path, "--version")

    @pytest.mark.verify
    def test_registration(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    def test_offline_local_hook(self, tmp_path):
        # No Git hook installation, environment download, or real checkout writes.
        result = subprocess.run(
            ["git", "-c", "init.templateDir=", "init", str(tmp_path)],
            capture_output=True, text=True, timeout=10,
            env={**os.environ, "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"},
        )
        assert result.returncode == 0, result.stdout + result.stderr
        hook = tmp_path / "local_hook.py"
        hook.write_text(
            "from pathlib import Path\nPath('hook-ran.txt').write_text('prek-local-ok', encoding='utf-8')\n",
            encoding="utf-8",
        )
        entry = json.dumps(f'"{sys.executable}" "{hook}"')
        config = tmp_path / ".pre-commit-config.yaml"
        config.write_text(
            "repos:\n  - repo: local\n    hooks:\n      - id: local-smoke\n"
            "        name: local-smoke\n        language: system\n"
            f"        entry: {entry}\n"
            "        always_run: true\n        pass_filenames: false\n",
            encoding="utf-8",
        )
        self._run(tmp_path, "validate-config", str(config))
        output = self._run(tmp_path, "run", "--all-files")
        assert "Passed" in output, output
        assert (tmp_path / "hook-ran.txt").read_text(encoding="utf-8") == "prek-local-ok"
        assert not (tmp_path / ".git" / "hooks" / "pre-commit").exists()
