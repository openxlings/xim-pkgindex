"""Install the CLI suite only; verify URL conversion and key generation offline."""
import base64
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from urllib.parse import urlsplit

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
from tests.lib.xvm_client import XvmClient

PKG = "shadowsocks-rust"
PKG_FILE = "pkgs/s/shadowsocks-rust.lua"
VERSION = "1.25.0"
REPO = Path(__file__).resolve().parents[2]
COMMON = ("sslocal", "ssserver", "ssurl", "ssmanager", "ssservice")
PROGRAMS = COMMON + (("sswinservice",) if os.name == "nt" else ())
SUFFIX = ".exe" if os.name == "nt" else ""


def _environment() -> dict[str, str]:
    # An inherited XLINGS_BIN or XLINGS_SUBOS_LIB can otherwise route a shim
    # into the developer's real home despite a temporary XLINGS_HOME.
    environment = {
        key: value for key, value in os.environ.items()
        if not key.startswith(("XLINGS_", "XVM_", "XIM_"))
    }
    environment["XLINGS_HOME"] = xlings_home()
    return environment


def _xlings(*args: str) -> str:
    native = Path(xlings_home()) / "bin" / ("xlings" + SUFFIX)
    command = str(native) if native.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle tests"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=240, env=_environment(),
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim(program: str) -> Path:
    root = Path(xlings_home()) / "subos"
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        candidate = root / name / "bin" / (program + SUFFIX)
        if candidate.exists() or candidate.is_symlink():
            return candidate
    return root / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin" / (program + SUFFIX)


def _run(program: str, *args: str, cwd: Path) -> str:
    command = _shim(program)
    assert command.is_file(), f"Missing shim: {command}"
    result = subprocess.run(
        [str(command), *args], cwd=cwd, capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=20, env=_environment(),
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout.strip()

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
        assert meta.spec == "2"
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.programs == list(COMMON)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    @pytest.mark.skipif(not (shutil.which("lua5.4") or shutil.which("lua")), reason="Lua unavailable")
    def test_hooks_cover_every_platform_binary(self):
        # Execute the real hooks with a forged filesystem, not source-string
        # assertions. No host process, proxy, service, or network is started.
        script = r'''
local recipe = arg[1]
for _, mode in ipairs({"posix", "windows", "windows-zip"}) do
    local windows = mode ~= "posix"
    local names = {"sslocal", "ssserver", "ssurl", "ssmanager", "ssservice"}
    if windows then names[#names + 1] = "sswinservice" end
    local files, present, registered, removed = {}, {}, {}, {}
    local chmod, unpacked = 0, false
    for _, name in ipairs(names) do
        local file = name .. (windows and ".exe" or "")
        files[#files + 1] = file
        if mode ~= "windows-zip" then present["/cache/" .. file] = true end
    end
    local env = setmetatable({}, {__index = _G})
    env.import = function(module)
        assert(module:match("^xim%.libxpkg%.") or module == "xim.pkgindex.payload"
               or module == "xim.pkgindex.shell", "unexpected import: " .. module)
    end
    env.pkginfo = {
        install_dir = function() return "/install" end,
        install_file = function() return windows and "/cache/release.zip" or "/cache/release.tar.xz" end,
    }
    env.os = {
        isfile = function(path) return present[path] == true end,
        tryrm = function(path)
            assert(path == "/install")
            for _, file in ipairs(files) do present[path .. "/" .. file] = nil end
        end,
        mv = function(source, target)
            assert(present[source], "missing: " .. source)
            present[source], present[target] = nil, true
        end,
    }
    env.fs = {mkdir_p = function(path) assert(path == "/install") end}
    env.shell = {exec = function(command)
        assert(not windows and command[1] == "chmod" and command[2] == "+x")
        assert(present[command[3]])
        chmod = chmod + 1
    end}
    env.payload = {
        present = function(wanted)
            for _, file in ipairs(wanted) do
                if not present["/install/" .. file] then return false end
            end
            return true
        end,
        require = function(wanted)
            for _, file in ipairs(wanted) do
                assert(present["/install/" .. file], "missing: " .. file)
            end
            return true
        end,
        unpack = function()
            assert(mode == "windows-zip")
            unpacked = true
            for _, file in ipairs(files) do present["/install/" .. file] = true end
        end,
    }
    env.xvm = {
        add = function(name, options)
            assert(not registered[name], "duplicate registration: " .. name)
            if name == "shadowsocks-rust" then assert(options.type == "group")
            else assert(options.bindir == "/install") end
            registered[name] = true
        end,
        remove = function(name)
            assert(registered[name], "removal of unregistered name: " .. name)
            removed[name] = true
        end,
    }
    assert(loadfile(recipe, "t", env))()
    for platform, arches in pairs({linux = {"x86_64", "aarch64"}, macosx = {"x86_64", "aarch64"}, windows = {"x86_64"}}) do
        local matrix = env.package.xpm[platform]
        assert(matrix.latest.ref == "1.25.0")
        local hashes = matrix["1.25.0"].sha256
        local count = 0
        for arch, hash in pairs(hashes) do
            count = count + 1
            assert(#hash == 64 and hash:match("^[a-f0-9]+$"))
        end
        assert(count == #arches)
        for _, arch in ipairs(arches) do assert(hashes[arch]) end
    end
    assert(not env.installed())
    assert(env.install() and env.installed())
    assert(chmod == (windows and 0 or #files))
    assert(unpacked == (mode == "windows-zip"))
    for _, file in ipairs(files) do
        present["/install/" .. file] = nil
        assert(not env.installed(), "installed ignored missing " .. file)
        local ok = pcall(env.config)
        assert(not ok, "config accepted incomplete payload: " .. file)
        present["/install/" .. file] = true
    end
    assert(env.config())
    for _, name in ipairs(names) do assert(registered[name]) end
    assert(registered["shadowsocks-rust"])
    assert(env.uninstall())
    for name in pairs(registered) do assert(removed[name], "not removed: " .. name) end
end
print("PASS: all binaries installed, checked, registered, and removed")
'''
        result = subprocess.run(
            [shutil.which("lua5.4") or shutil.which("lua"), "-", str(REPO / PKG_FILE)],
            input=script, capture_output=True, text=True, timeout=10,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert "PASS:" in result.stdout


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _xlings("config", "--add-xpkg", str(REPO / PKG_FILE))

    @pytest.mark.index
    def test_search(self):
        assert PKG in _xlings("search", PKG)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)), "-y")
        for program in PROGRAMS:
            assert _shim(program).is_file(), f"Missing {program} shim"
        assert not _shim(PKG).exists(), "Package group must not create an unusable program shim"


class TestVerify:
    @pytest.mark.verify
    @pytest.mark.parametrize("program", COMMON)
    def test_version(self, program, tmp_path):
        output = _run(program, "--version", cwd=tmp_path)
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert re.search(r"\b" + re.escape(version) + r"\b", output), output
        assert not list(tmp_path.iterdir()), "Version query must not create state"

    @pytest.mark.verify
    @pytest.mark.skipif(os.name != "nt", reason="Windows-only service adapter")
    def test_windows_service_payload_without_starting_service(self):
        # sswinservice immediately enters the Windows service dispatcher, even
        # for --version. Assert the actual PE payload without executing it.
        namespace = under_test(PKG).split(":", 1)[0]
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        executable = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version / "sswinservice.exe"
        with executable.open("rb") as stream:
            assert stream.read(2) == b"MZ", "Windows service payload must be a PE executable"

    @pytest.mark.verify
    def test_offline_url_roundtrip(self, tmp_path):
        config = {
            "server": "127.0.0.1", "server_port": 8388,
            "method": "aes-256-gcm", "password": "offline-roundtrip",
        }
        source = tmp_path / "server.json"
        source.write_text(json.dumps(config), encoding="utf-8")
        url = _run("ssurl", "--encode", str(source), cwd=tmp_path)
        parsed = urlsplit(url)
        assert (parsed.scheme, parsed.hostname, parsed.port) == ("ss", "127.0.0.1", 8388)
        credentials = parsed.username
        assert credentials is not None
        assert base64.urlsafe_b64decode(credentials + "=" * (-len(credentials) % 4)).decode() == "aes-256-gcm:offline-roundtrip"
        decoded = _run("ssurl", "--decode", url, cwd=tmp_path)
        # ssurl renders JSON5 (unquoted object keys), not strict JSON.
        for key, value in config.items():
            assert re.search(r"\b" + key + r":\s*" + re.escape(json.dumps(value)) + r"\s*[,}]", decoded), decoded
        assert set(tmp_path.iterdir()) == {source}, "URL conversion must not create service state"
        assert json.loads(source.read_text(encoding="utf-8")) == config

    @pytest.mark.verify
    @pytest.mark.parametrize("method,length", [
        ("2022-blake3-aes-128-gcm", 16), ("2022-blake3-aes-256-gcm", 32),
    ])
    def test_offline_key_generation(self, tmp_path, method, length):
        key = _run("ssservice", "genkey", "-m", method, cwd=tmp_path)
        assert len(base64.b64decode(key, validate=True)) == length
        assert not list(tmp_path.iterdir()), "Key generation must not create service state"

    @pytest.mark.verify
    def test_all_commands_registered(self):
        for name in (*PROGRAMS, PKG):
            assert XvmClient.is_registered(name), f"Missing registration: {name}"


class TestUninstall:
    @pytest.mark.lifecycle
    def test_remove(self):
        shims = [_shim(name) for name in PROGRAMS]
        namespace = under_test(PKG).split(":", 1)[0]
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        payload = Path(xlings_home()) / "data" / "xpkgs" / f"{namespace}-x-{PKG}" / version
        assert payload.is_dir(), f"Missing installed payload: {payload}"
        _xlings("remove", under_test(PKG), "-y")
        for shim in shims:
            assert not shim.exists() and not shim.is_symlink(), f"Shim survived uninstall: {shim}"
        for name in (*PROGRAMS, PKG):
            assert not XvmClient.is_registered(name), f"Registration survived uninstall: {name}"
        assert not payload.exists(), "Payload survived uninstall"
