"""RustScan: verified release resources, isolation, and loopback-only scanning."""
import os
from pathlib import Path
import re
import shutil
import socket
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

PKG = "rustscan"
VERSION = "2.4.1"
PKG_FILE = "pkgs/r/rustscan.lua"
ROOT = Path(__file__).resolve().parents[2]
RESOURCES = {
    ("linux", "x86_64"): ("x86_64-linux-rustscan.tar.gz.zip", "f3a4365d939e3b81f25ba8c37852ce9ac9e938c3cc882c5b3e6fff6152c740be"),
    ("linux", "aarch64"): ("aarch64-linux-rustscan.zip", "4f49103e2dfc9e9709a36da2cd61f1f81613f8d0a203307f750439fc3ce39eae"),
    ("macosx", "x86_64"): ("x86_64-macos-rustscan.tar.gz.zip", "fe31399b51c052279ac30038fb825947ed43dd81960ea3c97d4f201129e8553a"),
    ("macosx", "aarch64"): ("aarch64-macos-rustscan.tar.gz.zip", "0709b9120090101969434f79eb4913c335f08b13febaf405b863ebe0ce81aeec"),
    ("windows", "x86_64"): ("x86_64-windows-rustscan.exe.zip", "e26c16f3adccb3c9dd737068941d1de850939b80193c5156218079582f5a7685"),
}


def run_xlings(*args):
    native = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    command = str(native) if native.is_file() else shutil.which("xlings")
    assert command, "xlings is required for native package checks"
    result = subprocess.run([command, *args, "--agent"], capture_output=True,
                            text=True, encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def executable():
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        candidate = Path(xlings_home()) / "subos" / name / "bin" / ("rustscan.exe" if os.name == "nt" else PKG)
        if candidate.is_file():
            return str(candidate)
    pytest.fail("Installed rustscan shim is missing")


@pytest.mark.static
class TestStatic:
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall

    def test_verified_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate V2 resource declarations"
        script = r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.licenses[1] == "GPL-3.0-only")
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.39")
assert(package.xpm.linux.deps.runtime[2] == "xim:gcc-runtime@15.1.0")
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local p = package.xpm[platform]
    assert(p.latest.ref == "2.4.1")
    local entry = p[p.latest.ref]
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local resource = entry[arch] or entry
        local hash = resource.sha256
        if type(hash) == "table" then hash = hash[arch] end
        if hash then
            local url = resource.url or p.source
            url = url:gsub("%${version}", p.latest.ref):gsub("%${arch}", arch)
            print(platform .. "\t" .. arch .. "\t" .. url .. "\t" .. hash)
        end
    end
end
'''
        result = subprocess.run([lua, "-", PKG_FILE], input=script, cwd=ROOT,
                                capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        actual = {}
        for line in result.stdout.splitlines():
            platform, arch, url, digest = line.split("\t")
            assert re.fullmatch(r"[a-f0-9]{64}", digest)
            actual[platform, arch] = (url, digest)
        expected = {
            target: (f"https://github.com/bee-san/RustScan/releases/download/{VERSION}/{asset}", digest)
            for target, (asset, digest) in RESOURCES.items()
        }
        assert actual == expected

    def test_payload_assertions(self):
        source = (ROOT / PKG_FILE).read_text()
        assert 'payload.present(required_files())' in source
        assert 'payload.require(files)' in source
        assert 'local dlls = fs.files(crt .. "/bin")' in source
        assert 'assert(#dlls > 0' in source
        assert 'for i = 2, #files do' in source
        assert 'os.cp(crt .. "/bin/" .. files[i], dir)' in source
        assert 'payload.unpack()' in source
        assert 'xvm.remove("rustscan")' in source
        assert "tar -xzf" in source


@pytest.mark.isolation
class TestIsolation:
    @pytest.mark.parametrize("check", [assert_no_exec_xvm, assert_no_bashrc_modification,
                                      assert_no_direct_path_modification,
                                      assert_no_direct_pkg_manager, assert_uses_new_api])
    def test_subos_compliance(self, check):
        check(PKG_FILE)

    def test_runtime_api_boundary(self):
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^\"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)


@pytest.mark.index
class TestIndex:
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG))


@pytest.mark.lifecycle
class TestLifecycle:
    def test_install(self):
        run_xlings("install", under_test(PKG, VERSION), "--yes")
        assert Path(executable()).is_file()


@pytest.mark.verify
class TestVerify:
    def test_version(self):
        result = subprocess.run([executable(), "--version"], capture_output=True,
                                text=True, timeout=15)
        assert result.returncode == 0, result.stderr
        assert f"rustscan {VERSION}" in result.stdout

    def test_loopback_port_without_nmap(self):
        # Never scan a third-party host or a full port range during verification.
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as listener:
            listener.bind(("127.0.0.1", 0))
            listener.listen(2)
            port = listener.getsockname()[1]
            result = subprocess.run([
                executable(), "--addresses", "127.0.0.1", "--ports", str(port),
                "--greppable", "--no-config", "--no-banner", "--batch-size", "1",
                "--timeout", "500", "--tries", "1",
            ], capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        assert str(port) in result.stdout, result.stdout + result.stderr
