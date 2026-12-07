"""Official Delve resources, complete payload checks, and the dlv version command."""
import os
from pathlib import Path
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_no_exec_xvm, assert_no_typos, assert_required_fields,
    assert_uses_new_api, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds, assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/d/delve.lua"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run([lua, "-", PKG_FILE, *args], input=script,
                            capture_output=True, text=True, cwd=REPO, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr


def _xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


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
        assert meta.programs == ["dlv"]

    @pytest.mark.static
    @pytest.mark.parametrize("arch", ["x86_64", "aarch64", "arm64"])
    def test_resources_and_runtime(self, meta, arch):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        _lua('''
import = function() end
os.arch = function() return arg[2] end
dofile(arg[1])
local expected = {linux = "linux", macosx = "darwin", windows = "windows"}
for platform, upstream in pairs(expected) do
    local section = package.xpm[platform]
    local version = section.latest.ref
    local entry = assert(section[version])
    local count = 0
    for arch, hash in pairs(entry.sha256) do
        assert(arch == "x86_64" or (platform ~= "windows" and arch == "aarch64"))
        assert(#hash == 64 and hash:match("^%x+$"))
        local alias = assert(entry.arch_alias[arch])
        assert(alias == (arch == "x86_64" and "amd64" or "arm64"))
        local url = section.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", alias)
        local ext = platform == "windows" and ".zip" or ".tar.gz"
        assert(url == package.repo .. "/releases/download/v" .. version
            .. "/dlv_" .. version .. "_" .. upstream .. "_" .. alias .. ext)
        count = count + 1
    end
    assert(count == (platform == "windows" and 1 or 2))
end
if arg[2] == "x86_64" then
    assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.34")
else
    assert(package.xpm.linux.deps == nil)
end
assert(package.xpm.macosx.deps == nil and package.xpm.windows.deps == nil)
''', arch)

    @pytest.mark.static
    @pytest.mark.parametrize("windows", [False, True])
    def test_missing_payload_is_not_installed(self, windows):
        _lua('''
import = function() end
os.getenv = function(name)
    if name == "OS" and arg[2] == "windows" then return "Windows_NT" end
end
local dir = "/payload"
local available = {}
os.isfile = function(path) return available[path] == true end
pkginfo = {install_dir = function() return dir end, name = function() return "delve" end}
payload = dofile("libs/payload.lua")
dofile(arg[1])
local exe = arg[2] == "windows" and "dlv.exe" or "dlv"
local files = {exe, "LICENSE", "README.md", "CHANGELOG.md"}
assert(not installed())
for _, file in ipairs(files) do available[dir .. "/" .. file] = true end
assert(installed())
for _, file in ipairs(files) do
    available[dir .. "/" .. file] = nil
    assert(not installed(), "missing payload accepted: " .. file)
    available[dir .. "/" .. file] = true
end
''', "windows" if windows else "posix")


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test("delve"), "-y")
        suffix = ".exe" if os.name == "nt" else ""
        store = Path(xlings_home()) / "data" / "xpkgs"
        payloads = list(store.glob("*-x-delve/*/dlv" + suffix))
        assert payloads, "Installation did not produce dlv"
        assert any(all((p.parent / name).is_file()
                       for name in ("LICENSE", "README.md", "CHANGELOG.md"))
                   for p in payloads)


class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        suffix = ".exe" if os.name == "nt" else ""
        subos = Path(xlings_home()) / "subos"
        candidates = [subos / scope / "bin" / ("dlv" + suffix)
                      for scope in ("current", "default")]
        program = next((p for p in candidates if p.is_file()), None)
        assert program is not None, "dlv shim was not created"
        env = dict(os.environ, HOME=str(tmp_path), USERPROFILE=str(tmp_path),
                   XDG_CONFIG_HOME=str(tmp_path / "config"))
        result = subprocess.run([str(program), "version"], env=env,
                                capture_output=True, text=True, timeout=30)
        details = [result.stdout, result.stderr]
        if result.returncode != 0:
            details.append(f"shim={program}; executable={program.resolve()}")
            details.append(str({key: env.get(key) for key in
                                ("XLINGS_HOME", "XLINGS_SUBOS", "XLINGS_TEST_SUBOS",
                                 "HOME", "XDG_CONFIG_HOME", "LD_LIBRARY_PATH")}))
            store = Path(xlings_home()) / "data" / "xpkgs"
            for payload in store.glob("*-x-delve/*/dlv" + suffix):
                direct = subprocess.run([str(payload), "version"], env=env,
                                        capture_output=True, text=True, timeout=30)
                details.append(f"payload={payload}; exit={direct.returncode}; "
                               + direct.stdout + direct.stderr)
                if shutil.which("readelf"):
                    elf = subprocess.run(["readelf", "--wide", "-l", "-d", str(payload)],
                                         env=env, capture_output=True, text=True,
                                         timeout=15)
                    details.extend(line for line in elf.stdout.splitlines()
                                   if any(word in line for word in
                                          ("interpreter", "NEEDED", "RPATH", "RUNPATH")))
                    interp = next((line.split(": ", 1)[1].rstrip("]")
                                   for line in elf.stdout.splitlines()
                                   if "Requesting program interpreter: " in line), None)
                    if interp:
                        loader = Path(interp)
                        details.append(f"loader={loader}; resolved={loader.resolve()}")
                        closure = subprocess.run([interp, "--list", str(payload)],
                                                 env=env, capture_output=True,
                                                 text=True, timeout=15)
                        details.append(f"loader --list exit={closure.returncode}; "
                                       + closure.stdout + closure.stderr)
                        control = Path("/usr/bin/true")
                        if control.is_file():
                            baseline = subprocess.run(
                                [interp, "--library-path", str(loader.parent), str(control)],
                                env=env, capture_output=True, text=True, timeout=15)
                            details.append(f"same-loader control={control}; "
                                           f"exit={baseline.returncode}; "
                                           + baseline.stdout + baseline.stderr)
                        # Differential diagnosis only: verify the original bytes
                        # before comparing them with the relocated installation.
                        import hashlib
                        import tarfile
                        import urllib.request

                        version = payload.parent.name
                        asset = f"dlv_{version}_linux_amd64.tar.gz"
                        base = "https://github.com/go-delve/delve/releases/download/v" + version
                        with urllib.request.urlopen(base + "/checksums.txt", timeout=30) as response:
                            hashes = dict(line.split()[::-1]
                                          for line in response.read().decode().splitlines())
                        archive = tmp_path / asset
                        urllib.request.urlretrieve(base + "/" + asset, archive)
                        with archive.open("rb") as source:
                            digest = hashlib.file_digest(source, "sha256").hexdigest()
                        assert digest == hashes[asset], "Original diagnostic asset failed SHA256"
                        original = tmp_path / "dlv-original"
                        with tarfile.open(archive) as source:
                            with source.extractfile("dlv") as binary, original.open("wb") as dest:
                                shutil.copyfileobj(binary, dest)
                        original.chmod(0o755)
                        for command in ([str(original), "version"],
                                        [interp, "--library-path", str(loader.parent),
                                         str(original), "version"]):
                            upstream = subprocess.run(command, env=env, capture_output=True,
                                                      text=True, timeout=30)
                            details.append(f"verified original command={command}; "
                                           f"exit={upstream.returncode}; "
                                           + upstream.stdout + upstream.stderr)
                    traced = subprocess.run([str(payload), "version"],
                                            env=dict(env, LD_DEBUG="libs,versions"),
                                            capture_output=True, text=True, timeout=15)
                    details.append(f"loader trace exit={traced.returncode}; "
                                   + traced.stdout + traced.stderr)
        assert result.returncode == 0, "\n".join(details)
        assert "Delve Debugger" in result.stdout
        assert "Version:" in result.stdout

    @pytest.mark.verify
    def test_registered(self):
        assert_xvm_registered("dlv")
