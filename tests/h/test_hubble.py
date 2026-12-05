"""Hubble CLI resources, isolation, and offline flow-filter generation."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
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

PKG = "hubble"
VERSION = "1.20.4"
PKG_FILE = "pkgs/h/hubble.lua"
ROOT = Path(__file__).resolve().parents[2]
# Official v1.20.4 .sha256sum sidecars, checked against all six archives.
RESOURCES = {
    "linux": ("linux", {
        "x86_64": "78ed68bd56d244bf2691ae4ba186d78e87e6814df58573d6de6089d0e5d7ddd8",
        "aarch64": "cccecf20e204c0bcbb2635c5efc9672fea0e33a58d01f04e94324caddb572250",
    }),
    "macosx": ("darwin", {
        "x86_64": "c921ac12e36efaaa87c47c48a01c3532ff34520d6c04671971e59d491009b42b",
        "aarch64": "f84c46cf861804b4269e5cc4b6aaf138c742c5bc09b06e49840fc99b58b72e25",
    }),
    "windows": ("windows", {
        "x86_64": "edf1dd07944b472c83a428439c018901485d2f27c59587bda13da803dc4fa2af",
        "aarch64": "14d64aded38e6ac1cb77580bb921cb5dd11a606bcaeb2d864a33e1a10cc29673",
    }),
}


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    result = subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE), *args], input=script,
        capture_output=True, text=True, timeout=10,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for native checks"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    return Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)


def _hubble(tmp_path, *args):
    shim = _shim()
    assert shim.is_file(), f"Missing installed Hubble shim: {shim}"
    home = tmp_path / "home"
    home.mkdir(exist_ok=True)
    config = home / "config"
    config.mkdir(exist_ok=True)
    env = {**os.environ, "HOME": str(home), "USERPROFILE": str(home),
           "XDG_CONFIG_HOME": str(config), "XDG_CACHE_HOME": str(home / "cache")}
    # An explicit empty config avoids inheriting any real Hubble server settings.
    empty_config = config / "hubble.yaml"
    empty_config.write_text("{}\n", encoding="utf-8")
    result = subprocess.run(
        [str(shim), "--config", str(empty_config), *args], cwd=tmp_path,
        env=env, capture_output=True, text=True, timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG and meta.spec == "2"
        assert meta.programs == [PKG]

    @pytest.mark.static
    def test_complete_resources_and_updater(self):
        output = _lua(r'''
function import() end
dofile(arg[1])
assert(#package.archs == 2)
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.licenses[1] == "Apache-2.0")
assert(package.ci.mirror == true and not package.ci.update)
assert(not package.xpm.deps)
local update = package.extensions.autoupdate
assert(update.source == "https://github.com/cilium/hubble/releases")
assert(not update.resources.CN)
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local matrix = package.xpm[platform]
    assert(matrix.latest.ref == "1.20.4" and not matrix.deps)
    local entry = matrix[matrix.latest.ref]
    for _, arch in ipairs(package.archs) do
        local url = matrix.source:gsub("%${version}", matrix.latest.ref)
            :gsub("%${arch_alias}", entry.arch_alias[arch])
        local next_url = update.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v" .. matrix.latest.ref)
        assert(next_url == url)
        print(platform .. " " .. arch .. " " .. url .. " " .. entry.sha256[arch])
    end
end
''')
        actual = {(p, arch): (url, sha) for p, arch, url, sha in
                  (line.split() for line in output.splitlines())}
        expected = {
            (p, arch): (f"https://github.com/cilium/hubble/releases/download/v{VERSION}/"
                        f"hubble-{os_name}-{'amd64' if arch == 'x86_64' else 'arm64'}.tar.gz", sha)
            for p, (os_name, hashes) in RESOURCES.items() for arch, sha in hashes.items()
        }
        assert actual == expected

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_flat_archive_install_and_missing_payload(self, windows):
        _lua(r'''
function import() end
dofile(arg[1])
local exe = arg[2] == "windows" and "hubble.exe" or "hubble"
local source = "/cache/" .. exe
local target = "/installed/" .. exe
local files = {[source] = true}
local removed = false
os.isfile = function(p) return files[p] or false end
os.tryrm = function(p) assert(p == "/installed"); removed = true end
os.mv = function(a, b)
    assert(a == source and b == target and removed)
    files[a] = nil; files[b] = true
end
fs = {mkdir_p = function(p) assert(p == "/installed") end}
pkginfo = {
    install_file = function() return "/cache/hubble-" .. arg[2] .. "-amd64.tar.gz" end,
    install_dir = function() return "/installed" end,
}
local chmod = 0
system = {exec = function(cmd)
    assert(cmd == 'chmod +x "/installed/hubble"'); chmod = chmod + 1
end}
payload = {
    require = function(paths) assert(files["/installed/" .. paths[1]]) end,
    present = function(paths) return files["/installed/" .. paths[1]] or false end,
}
assert(not installed())
assert(install() and installed())
assert(chmod == (arg[2] == "windows" and 0 or 1))
local ok, err = pcall(install)
assert(not ok and err:find("extracted executable missing", 1, true))
''', "windows" if windows else "linux")


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        meta = parse_xpkg(PKG_FILE)
        assert all(module.startswith("xim.libxpkg.") or module == "xim.pkgindex.payload"
                   for module in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.arch\(|is_host\(|try\s*\{|raise\()",
                             meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        local_index = Path(xlings_home()) / "data" / "xim-pkgindex-local"
        shutil.copytree(ROOT / "libs", local_index / "libs", dirs_exist_ok=True)
        output = _xlings("search", PKG)
        assert re.search(r"\b(?:local|xim):hubble\b", output), output


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG, VERSION), "-y")
        assert _shim().is_file()
        registry = _shim().parent.parent / ".xlings.json"
        node = json.loads(registry.read_text(encoding="utf-8"))["workspace"][PKG]
        assert node["active"] in node["installed"]
        assert node["active"] in (VERSION, "local:" + VERSION)


class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        assert VERSION in _hubble(tmp_path, "version")

    @pytest.mark.verify
    def test_offline_flow_filters(self, tmp_path):
        output = _hubble(tmp_path, "observe", "--print-raw-filters",
                         "--namespace", "kube-system", "--protocol", "tcp")
        assert output.startswith("allowlist:\n")
        filters = [json.loads(line.strip()[3:-1]) for line in output.splitlines()
                   if line.strip().startswith("- '")]
        assert filters == [
            {"source_pod": ["kube-system/"], "protocol": ["tcp"]},
            {"destination_pod": ["kube-system/"], "protocol": ["tcp"]},
        ]

    @pytest.mark.verify
    def test_offline_bash_completion(self, tmp_path):
        output = _hubble(tmp_path, "completion", "bash")
        assert "bash completion V2 for hubble" in output
        assert "__start_hubble" in output


class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove(self):
        _xlings("remove", under_test(PKG, VERSION), "-y")
        shim = _shim()
        assert not shim.exists() and not shim.is_symlink(), f"Leftover shim: {shim}"
        registry = shim.parent.parent / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8")).get("workspace") or {}
        assert PKG not in workspace
