"""Coverage for RustDesk's Linux AppImage and user-session-only package."""
import re
import shutil
import subprocess
from pathlib import Path

import pytest

from tests.lib.assertions import (
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_xim_add_succeeds,
)
from tests.lib.xpkg_parser import parse_xpkg

PKG = "rustdesk"
PKG_FILE = "pkgs/r/rustdesk.lua"
VERSION = "1.5.3"
UPSTREAM = "https://github.com/rustdesk/rustdesk"
SHA256 = {
    "x86_64": "ff7fff208fed218fc9f895457a36cc2dd31fefbfae0461a27b54f3d391204506",
    "aarch64": "924c8dee36cbd7873ba222979ea1e3274c5537c382321504edf1be824e7cde37",
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def hook(content, name):
    match = re.search(rf"^function {name}\(\)\n(.*?)^end$", content, re.M | re.S)
    assert match, f"Missing {name} hook"
    return match.group(1)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.pkg_type == "package"
        assert meta.programs == [PKG]
        assert meta.has_xvm_enable
        assert set(meta.platforms) == {"linux"}
        assert 'licenses = {"AGPL-3.0"}' in meta.raw_content
        arches = re.search(r"\barchs\s*=\s*\{([^}]+)\}", meta.raw_content)
        assert arches
        assert set(re.findall(r'"([^\"]+)"', arches.group(1))) == set(SHA256)

    @pytest.mark.static
    def test_upstream_assets_and_hashes(self, meta):
        xpm = meta.raw_content.split("    xpm = {", 1)[1].split("\nimport(", 1)[0]
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in xpm
        assert f'source = "{UPSTREAM}/releases/download/${{version}}/rustdesk-${{version}}-${{arch}}.AppImage"' in xpm
        hashes = re.search(r"sha256\s*=\s*\{([^}]+)\}", xpm)
        assert hashes
        assert dict(re.findall(r'(\w+)\s*=\s*"([^\"]+)"', hashes.group(1))) == SHA256
        assert "XLINGS_RES" not in xpm
        assert "autoupdate" not in meta.raw_content

    @pytest.mark.static
    def test_launcher_preserves_paths_and_arguments(self, tmp_path):
        lua = shutil.which("lua")
        if not lua or not shutil.which("sh"):
            pytest.skip("Lua and a POSIX shell are required")
        archive = tmp_path / "input.AppImage"
        archive.write_text('#!/bin/sh\nprintf "<%s>\\n" "$@"\n')
        target = tmp_path / "RustDesk's installation folder"
        harness = r'''
local recipe, archive, target = arg[1], arg[2], arg[3]
local function q(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local function run(s) assert(os.execute(s)) end
os.mkdir = function(p) run("mkdir -p " .. q(p)) end
os.tryrm = function(p) run("rm -rf " .. q(p)) end
os.cp = function(a,b) run("cp " .. q(a) .. " " .. q(b)) end
os.isfile = function(p) return os.execute("test -f " .. q(p)) == true end
pkginfo = {
    install_dir = function() return target end,
    install_file = function() return archive end,
}
system = { exec = run }
import = function() end
dofile(recipe)
assert(not installed())
assert(install())
assert(installed())
os.remove(target .. "/rustdesk.AppImage")
assert(not installed(), "a launcher without its payload must not count as installed")
assert(install())
os.remove(target .. "/bin/rustdesk")
assert(not installed(), "a payload without its launcher must not count as installed")
assert(install())
'''
        result = subprocess.run(
            [lua, "-", str(Path(PKG_FILE).resolve()), str(archive), str(target)],
            input=harness, capture_output=True, text=True,
        )
        assert result.returncode == 0, result.stderr
        args = ["--version", "two words", "a'b", "$(exit 99)", ""]
        result = subprocess.run([str(target / "bin/rustdesk"), *args],
                                capture_output=True, text=True, check=True)
        assert result.stdout.splitlines() == [f"<{arg}>" for arg in ["--appimage-extract-and-run", *args]]


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm,
        assert_no_bashrc_modification,
        assert_no_direct_path_modification,
        assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation_compliance(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_user_session_only(self, meta):
        assert set(meta.imports) == {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.libxpkg.system", "xim.libxpkg.log",
        }
        for name in ("install", "config", "uninstall"):
            body = hook(meta.raw_content, name)
            assert not re.search(r"\b(?:sudo|pkexec|doas|setcap|systemctl|launchctl)\b", body)
        config = hook(meta.raw_content, "config")
        assert "does not install a service or change host permissions" in config


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)
