"""Official s5cmd archives, isolated routing, and offline wildcard listing."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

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
    assert_valid_xvm_node_kinds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "s5cmd"
PKG_FILE = "pkgs/s/s5cmd.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "2.3.0"


def run_lua(source):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required to evaluate the package declaration"
    return subprocess.run([lua, "-", PKG_FILE], input=source, cwd=ROOT,
                          text=True, capture_output=True, check=True, timeout=30)


def run_xlings(*args):
    # Avoid login-shell startup replacing an isolated XLINGS_HOME.
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for lifecycle checks"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim_path():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        directory = base / name / "bin"
        if directory.is_dir():
            return directory / (PKG + suffix)
    pytest.fail("Missing active subos bin directory")


def assert_offline_listing(tmp_path):
    files = tmp_path / "files"
    files.mkdir(exist_ok=True)
    (files / "sample.txt").write_text("offline payload\n", encoding="utf-8")
    (files / "ignored.log").write_text("not selected\n", encoding="utf-8")
    # Never read real AWS credentials, use metadata, or contact a bucket.
    env = {key: value for key, value in os.environ.items() if not key.startswith("AWS_")}
    env.update(AWS_EC2_METADATA_DISABLED="true",
               AWS_SHARED_CREDENTIALS_FILE=str(tmp_path / "no-credentials"),
               AWS_CONFIG_FILE=str(tmp_path / "no-config"))
    result = subprocess.run(
        [str(shim_path()), "--no-sign-request", "ls", "--show-fullpath",
         "--exclude", "*.log", str(files / "*")],
        cwd=tmp_path, env=env, capture_output=True, text=True, timeout=30,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert "sample.txt" in result.stdout, result.stdout
    assert "ignored.log" not in result.stdout, result.stdout
    assert (files / "sample.txt").read_text(encoding="utf-8") == "offline payload\n"


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_verified_resource_matrix(self):
        run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.spec == "2" and package.name == "s5cmd")
assert(package.licenses[1] == "MIT" and package.xvm_enable)
local expected = {
    linux = { os = "Linux", ext = ".tar.gz", hashes = {
        x86_64 = "de0fdbfa3aceae55e069ba81a0fc17b2026567637603734a387b2fca06c299b4",
        aarch64 = "1439f0d00ecedcd2a2f1f2c6749bbb0152b2257bf5086f29646ec8ae38798e24",
    } },
    macosx = { os = "macOS", ext = ".tar.gz", hashes = {
        x86_64 = "df6f76f6d317c4d051ad083219ed36eb8d8e5ebc55ceeeb91f5e66cdc3ac71fb",
        aarch64 = "ae007bc96276f498ae3c1fb017e57630cf93ef260cfe7e97b365522e240c973f",
    } },
    windows = { os = "Windows", ext = ".zip", hashes = {
        x86_64 = "9d8a98c1d9f6284c6d54aeec3daeb5f1412fd101850ae756c1e70dd8ffe52166",
        aarch64 = "0d99ce0cbf4a266e7fd9b3cd2682384fb7b432754eb52f17f9a9f7cbe6bcca55",
    } },
}
local count = 0
for platform, wanted in pairs(expected) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == "2.3.0")
    local entry = assert(p["2.3.0"])
    for arch, hash in pairs(wanted.hashes) do
        assert(entry.sha256[arch] == hash)
        local alias = arch == "aarch64" and "arm64" or "64bit"
        assert(entry.arch_alias[arch] == alias)
        local url = p.source:gsub("%${version}", "2.3.0"):gsub("%${arch_alias}", alias)
        assert(url == "https://github.com/peak/s5cmd/releases/download/v2.3.0/s5cmd_2.3.0_"
            .. wanted.os .. "-" .. alias .. wanted.ext)
        count = count + 1
    end
    for arch in pairs(entry.sha256) do assert(wanted.hashes[arch]) end
end
assert(count == 6)
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
''')

    @pytest.mark.static
    def test_installed_requires_complete_payload(self):
        run_lua(r'''
function import() end
assert(loadfile(arg[1]))()
pkginfo = { install_dir = function() return "/isolated/s5cmd" end }
payload = assert(loadfile("libs/payload.lua"))()
local files = {}
os.isfile = function(p) return files[p] == true end
for _, exe in ipairs({"s5cmd", "s5cmd.exe"}) do
    files = {}
    assert(not installed())
    local required = {exe, "LICENSE", "README.md", "CHANGELOG.md"}
    for _, file in ipairs(required) do files["/isolated/s5cmd/" .. file] = true end
    assert(installed())
    for _, file in ipairs(required) do
        files["/isolated/s5cmd/" .. file] = nil
        assert(not installed(), file .. " must be present")
        files["/isolated/s5cmd/" .. file] = true
    end
end
''')


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)
        assert "system.exec" not in source and "os.exec" not in source


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_reinstall_and_uninstall(self, tmp_path):
        target = under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", ""))
        run_xlings("install", target, "--yes", "--agent")
        assert shim_path().is_file()
        payloads = list((Path(xlings_home()) / "data" / "xpkgs").glob("*-x-s5cmd/*"))
        payloads = [p for p in payloads if (p / ("s5cmd.exe" if os.name == "nt" else "s5cmd")).is_file()]
        assert payloads, "Install must produce a real payload, not only a shim"
        for directory in payloads:
            for filename in ("LICENSE", "README.md", "CHANGELOG.md"):
                assert (directory / filename).is_file()
        assert_offline_listing(tmp_path)
        run_xlings("install", target, "--yes", "--agent")
        assert_offline_listing(tmp_path)
        shim = shim_path()
        run_xlings("remove", target, "--yes", "--agent")
        assert not shim.exists() and not shim.is_symlink(), "Uninstall must remove the shim"
        assert all(not p.exists() for p in payloads), "Uninstall must remove the payload"
        registry = json.loads((shim.parent.parent / ".xlings.json").read_text(encoding="utf-8"))
        assert not (registry.get("workspace") or {}).get(PKG), "Uninstall must remove the xvm binding"
        # Leave the package installed for the separate verify layer in CI.
        run_xlings("install", target, "--yes", "--agent")
        assert_offline_listing(tmp_path)


class TestVerify:
    @pytest.mark.verify
    def test_version_and_offline_listing(self, tmp_path):
        result = subprocess.run([str(shim_path()), "version"], capture_output=True,
                                text=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout
        assert_offline_listing(tmp_path)
