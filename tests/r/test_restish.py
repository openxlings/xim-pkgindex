"""Restish's base CLI archives, isolated routing, and an offline HTTP request."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_exec_xvm,
    assert_no_direct_pkg_manager,
    assert_no_typos,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "restish"
PKG_FILE = "pkgs/r/restish.lua"
ROOT = Path(__file__).resolve().parents[2]


def run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def executable():
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in [subos] if subos else ["current", "default"]:
        shim = Path(xlings_home()) / "subos" / name / "bin" / (PKG + suffix)
        if shim.is_file():
            return str(shim)
    pytest.fail("Missing installed Restish shim")


@pytest.fixture
def tool_env(tmp_path):
    home = tmp_path / "home"
    home.mkdir()
    env = {key: value for key, value in os.environ.items()
           if not key.startswith("RSH_")}
    env.update(HOME=str(home), USERPROFILE=str(home),
               APPDATA=str(home / "appdata"), LOCALAPPDATA=str(home / "localappdata"),
               XDG_CONFIG_HOME=str(home / "config"), XDG_DATA_HOME=str(home / "data"),
               XDG_CACHE_HOME=str(home / "cache"), XDG_STATE_HOME=str(home / "state"),
               NO_PROXY="127.0.0.1,localhost", no_proxy="127.0.0.1,localhost")
    return env


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_base_cli_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to evaluate the declaration"
        result = subprocess.run([lua, "-", PKG_FILE], cwd=ROOT, text=True,
                                capture_output=True, timeout=30, input=r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.spec == "2" and package.name == "restish")
assert(package.repo == "https://github.com/rest-sh/restish")
assert(package.licenses[1] == "MIT")
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases" and auto.resources.CN == nil)
local count = 0
for platform, osname in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local p = assert(package.xpm[platform])
    local version = p.latest.ref
    local entry = assert(p[version])
    for arch, alias in pairs({x86_64="amd64", aarch64="arm64"}) do
        assert(entry.arch_alias[arch] == alias)
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^[a-f0-9]+$"))
        local ext = platform == "windows" and ".zip" or ".tar.gz"
        local expected = package.repo .. "/releases/download/v" .. version
            .. "/restish-" .. version .. "-" .. osname .. "-" .. alias .. ext
        assert(p.source:gsub("%${version}", version):gsub("%${arch_alias}", alias) == expected)
        assert(auto.resources.GLOBAL.url[platform][arch]
            :gsub("%${tag}", "v" .. version):gsub("%${version}", version) == expected)
        count = count + 1
    end
    for arch in pairs(entry.sha256) do assert(arch == "x86_64" or arch == "aarch64") end
end
assert(count == 6)
-- installed() must reject absent executables and incomplete archives.
local present = {}
payload = {present=function(files)
    for _, file in ipairs(files) do if not present[file] then return false end end
    return true
end}
for _, exe in ipairs({"restish", "restish.exe"}) do
    present = {[exe]=true, ["LICENSE.md"]=true, ["README.md"]=true}
    assert(installed())
    for _, file in ipairs({exe, "LICENSE.md", "README.md"}) do
        present[file] = nil
        assert(not installed())
        present[file] = true
    end
end
''')
        assert result.returncode == 0, result.stdout + result.stderr


class TestIsolation:
    @pytest.mark.isolation
    def test_no_host_configuration(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        imports = set(re.findall(r'import\("([^\"]+)"\)', source))
        assert imports == {"xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
                           "xim.libxpkg.xvm", "xim.pkgindex.payload"}
        assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)
        assert "os.getenv" not in source and "io." not in source


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        run_xlings("install", under_test(PKG), "--yes")
        assert Path(executable()).is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version_and_registration(self, tool_env):
        result = subprocess.run([executable(), "--version"], env=tool_env,
                                capture_output=True, text=True, timeout=30)
        assert result.returncode == 0, result.stdout + result.stderr
        version = re.search(r"restish version (\d+\.\d+\.\d+)\b", result.stdout)
        assert version, result.stdout
        if os.environ.get("XLINGS_TEST_VERSION"):
            assert version[1] == os.environ["XLINGS_TEST_VERSION"]
        registry = Path(executable()).parent.parent / ".xlings.json"
        node = json.loads(registry.read_text(encoding="utf-8"))["workspace"][PKG]
        assert node["active"] in node["installed"]

    @pytest.mark.verify
    def test_loopback_json_request(self, tool_env, tmp_path):
        requests = []

        class Handler(BaseHTTPRequestHandler):
            def do_GET(self):
                requests.append((self.path, self.headers.get("X-Package-Test")))
                body = b'{"package":"restish","ok":true}\n'
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *args):
                pass

        with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
            thread = Thread(target=server.serve_forever, daemon=True)
            thread.start()
            try:
                result = subprocess.run(
                    [executable(), "get", f"http://127.0.0.1:{server.server_port}/probe",
                     "--rsh-no-cache", "--rsh-retry", "0", "--rsh-no-paginate",
                     "--rsh-timeout", "5s", "-H", "X-Package-Test: restish",
                     "-o", "json", "--rsh-print", "b"],
                    cwd=tmp_path, env=tool_env, capture_output=True, text=True, timeout=15)
            finally:
                server.shutdown()
                thread.join(timeout=5)
        assert result.returncode == 0, result.stdout + result.stderr
        assert json.loads(result.stdout) == {"package": "restish", "ok": True}
        assert requests == [("/probe", "restish")]
