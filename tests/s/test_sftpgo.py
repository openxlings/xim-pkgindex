"""SFTPGo portable bundles: preserve assets and never start a listener."""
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

PKG = "sftpgo"
PKG_FILE = "pkgs/s/sftpgo.lua"
VERSION = "2.7.6"
ROOT = Path(__file__).resolve().parents[2]
DATA_FILES = (
    "sftpgo.json", "templates/common/base.html", "templates/webadmin/base.html",
    "templates/webclient/base.html", "templates/email/reset-password.html",
    "templates/email/password-expiration.html", "static/favicon.png",
    "static/assets/css/style.bundle.css", "static/assets/js/scripts.bundle.js",
    "static/locales/en/translation.json", "openapi/openapi.yaml",
    "openapi/httpfs.yaml", "openapi/swagger-ui/index.html",
)


def _lua(script, *args):
    executable = shutil.which("lua5.4") or shutil.which("lua")
    if not executable:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run(
        [executable, "-", *args], input=script, text=True, capture_output=True,
        check=True, cwd=ROOT,
    )


def _xlings(*args):
    native = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    executable = str(native) if native.is_file() else shutil.which("xlings")
    assert executable, "xlings is required"
    result = subprocess.run(
        [executable, *args, "--agent"], capture_output=True, text=True,
        encoding="utf-8", errors="replace", timeout=240,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        path = Path(xlings_home()) / "subos" / name / "bin" / (PKG + suffix)
        if path.is_file():
            return path
    pytest.fail("SFTPGo shim is missing")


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
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_complete_upstream_matrix(self):
        _lua('''
import = function() end
dofile(arg[1])
assert(package.repo == "https://github.com/drakkan/sftpgo")
assert(#package.archs == 2)
local auto = package.extensions.autoupdate
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true and not auto.resources.CN)
for _, plat in ipairs({"linux", "macosx", "windows"}) do
    local section = package.xpm[plat]
    assert(section.latest.ref == "2.7.6")
    assert(section.source:find("https://github.com/drakkan/sftpgo/releases/download/", 1, true) == 1)
    local version = section[section.latest.ref]
    for _, arch in ipairs({"x86_64", "aarch64"}) do
        local hash = version.sha256[arch]
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        assert(auto.resources.GLOBAL.url[plat][arch]:find("${tag}", 1, true))
    end
end
assert(package.xpm.windows["2.7.6"].sha256.x86_64 == package.xpm.windows["2.7.6"].sha256.aarch64)
assert(package.xpm.macosx.source:find("macOS", 1, true))
''', PKG_FILE)

    @pytest.mark.static
    @pytest.mark.parametrize("windows,arch,extracted", [
        (False, "x86_64", True), (False, "aarch64", True),
        (True, "x86_64", True), (True, "aarch64", True),
        (True, "x86_64", False), (True, "aarch64", False),
        (True, "unsupported", False),
    ])
    def test_payload_and_registration_contract(self, windows, arch, extracted):
        _lua('''
import = function() end
local windows, arch, extracted = arg[2] == "true", arg[3], arg[4] == "true"
local suffix = windows and ".exe" or ""
local files, moved = {}, {}
local data = {
    "sftpgo.json", "templates/common/base.html", "templates/webadmin/base.html",
    "templates/webclient/base.html", "templates/email/reset-password.html",
    "templates/email/password-expiration.html", "static/favicon.png",
    "static/assets/css/style.bundle.css", "static/assets/js/scripts.bundle.js",
    "static/locales/en/translation.json", "openapi/openapi.yaml",
    "openapi/httpfs.yaml", "openapi/swagger-ui/index.html",
}
data[#data + 1] = windows and "sftpgo.db" or "sqlite/sftpgo.db"
local function populate(base)
    files[base .. "/sftpgo" .. suffix] = "native"
    files[base .. "/arm64/sftpgo.exe"] = "arm64"
    for _, file in ipairs(data) do files[base .. "/" .. file] = "data" end
end
os.isfile = function(path) return files[path] ~= nil end
os.arch = nil
os.getenv = function(name)
    assert(name == "PROCESSOR_ARCHITECTURE")
    if arch == "aarch64" then return "ARM64" end
    if arch == "x86_64" then return "AMD64" end
    return arch
end
os.tryrm = function() end
os.mv = function(src, dst)
    moved[src:match("[^/]+$")] = true
    local changes = {}
    for path, content in pairs(files) do
        if path == src or path:sub(1, #src + 1) == src .. "/" then
            changes[dst .. path:sub(#src + 1)] = content
        end
    end
    for path, content in pairs(changes) do files[path] = content end
end
os.cp = function(src, dst) assert(files[src]); files[dst] = files[src] end
pkginfo = {
    install_dir = function() return "/payload" end,
    install_file = function() return "/cache/sftpgo" .. (windows and ".zip" or ".tar.xz") end,
    name = function() return "sftpgo" end,
}
fs = { mkdir_p = function() end }
log = {}
payload = dofile("libs/payload.lua")
local unpacked = false
payload.unpack = function() unpacked = true; populate("/payload") end
if extracted then populate("/cache") end
dofile(arg[1])
if arch == "unsupported" then
    local ok, err = pcall(install)
    assert(not ok and tostring(err):find("cannot select a portable Windows binary", 1, true))
    return
end
assert(install())
assert(installed())
if extracted then
    assert(moved.templates and moved.static and moved.openapi and moved["sftpgo.json"])
    assert(not unpacked)
else
    assert(unpacked)
end
assert(files["/payload/sftpgo" .. suffix] == ((windows and arch == "aarch64") and "arm64" or "native"))
for _, file in ipairs(data) do
    local path = "/payload/" .. file
    files[path] = nil
    assert(not installed(), "missing runtime file accepted: " .. file)
    local ok, err = pcall(payload.require, {file})
    assert(not ok and tostring(err):find(file, 1, true))
    files[path] = "data"
end
local registered, removed
xvm = {
    add = function(name, options) registered = {name, options} end,
    remove = function(name) removed = name end,
}
assert(config())
assert(registered[1] == "sftpgo" and registered[2].bindir == "/payload")
local env = registered[2].envs
assert(env.SFTPGO_HTTPD__TEMPLATES_PATH == "/payload/templates")
assert(env.SFTPGO_HTTPD__STATIC_FILES_PATH == "/payload/static")
assert(env.SFTPGO_HTTPD__OPENAPI_PATH == "/payload/openapi")
assert(env.SFTPGO_SMTP__TEMPLATES_PATH == "/payload/templates")
assert(not env.SFTPGO_CONFIG_DIR and not env.PATH)
assert(uninstall() and removed == "sftpgo")
''', PKG_FILE, str(windows).lower(), arch, str(extracted).lower())


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assert_no_bashrc_modification, assert_no_direct_path_modification,
        assert_no_direct_pkg_manager, assert_no_exec_xvm, assert_uses_new_api,
    ])
    def test_public_and_isolated_hooks(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_no_service_or_network_side_effects(self, meta):
        hooks = meta.raw_content.split('import("xim.libxpkg.fs")', 1)[1]
        assert not re.search(r"systemctl|launchctl|netsh|useradd|firewall|os\.exec|system\.exec", hooks)
        assert not re.search(r'"(?:serve|portable|service)"', hooks)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in _xlings("search", under_test(PKG))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_and_complete_payload(self):
        _xlings("install", under_test(PKG, os.environ.get("XLINGS_TEST_VERSION", VERSION)), "--yes")
        assert _shim().is_file()
        payloads = list((Path(xlings_home()) / "data" / "xpkgs").glob("*-x-sftpgo/*"))
        assert payloads
        for directory in payloads:
            for file in DATA_FILES:
                assert (directory / file).is_file(), f"Missing bundled runtime file: {file}"
            seed = "sftpgo.db" if os.name == "nt" else "sqlite/sftpgo.db"
            assert (directory / seed).is_file(), "Missing bundled SQLite seed database"


class TestVerify:
    @pytest.mark.verify
    def test_offline_commands(self, tmp_path):
        program = str(_shim())
        for args, expected in [
            (["--version"], "SFTPGo " + os.environ.get("XLINGS_TEST_VERSION", VERSION)),
            (["--help"], "Full-featured and highly configurable file transfer server"),
            (["gen", "completion", "bash"], "__start_sftpgo"),
        ]:
            result = subprocess.run(
                [program, *args], cwd=tmp_path, capture_output=True,
                text=True, encoding="utf-8", errors="replace", timeout=20,
            )
            assert result.returncode == 0, result.stdout + result.stderr
            assert expected in result.stdout
        assert not list(tmp_path.iterdir()), "Offline commands must not create server state"
