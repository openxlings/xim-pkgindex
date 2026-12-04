"""Contract, installation and offline consumer tests for mockery."""
import io
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

import pytest

from tests.lib import assertions
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/m/mockery.lua"
VERSION = "3.9.2"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    result = subprocess.run(
        [lua, "-", *map(str, args)], input=script, text=True,
        capture_output=True, cwd=ROOT, timeout=30,
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assertions.assert_required_fields(meta)
        assertions.assert_valid_spec(meta)
        assertions.assert_valid_type(meta)
        assertions.assert_no_typos(PKG_FILE)
        assertions.assert_config_registers_package_name(meta)
        assertions.assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == ["mockery"]

    @pytest.mark.static
    def test_complete_resource_and_updater_matrix(self):
        _lua('''
import = function() end
dofile(arg[1])
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/vektra/mockery/releases")
assert(auto.resources.GLOBAL.required)
assert(not auto.resources.CN)
local seen, count = {}, 0
for plat, upstream in pairs({linux="Linux", macosx="Darwin", windows="Windows"}) do
    local section = assert(package.xpm[plat])
    assert(section.latest.ref == arg[2])
    local version = assert(section[arg[2]])
    for arch, alias in pairs({x86_64="x86_64", aarch64="arm64"}) do
        local hash = assert(version.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$") and not seen[hash])
        seen[hash] = true
        assert(version.arch_alias[arch] == alias)
        local expected = "https://github.com/vektra/mockery/releases/download/v"
            .. arg[2] .. "/mockery_" .. arg[2] .. "_" .. upstream .. "_" .. alias .. ".tar.gz"
        local resolved = section.source:gsub("%${version}", arg[2]):gsub("%${arch_alias}", alias)
        assert(resolved == expected)
        local update = auto.resources.GLOBAL.url[plat][arch]
            :gsub("%${tag}", "v" .. arg[2]):gsub("%${version}", arg[2])
        assert(update == expected)
        count = count + 1
    end
end
assert(count == 6)
''', PKG_FILE, VERSION)

    @pytest.mark.static
    @pytest.mark.skipif(os.name == "nt", reason="POSIX hook fixture uses host tar")
    def test_install_lands_payload_preserves_license_and_rejects_missing_files(self, tmp_path):
        archive = tmp_path / "mockery_3.9.2_Linux_x86_64.tar.gz"
        content = {"mockery": b"#!/bin/sh\necho fixture\n", "LICENSE": b"license\n", "README.md": b"readme\n"}
        with tarfile.open(archive, "w:gz") as tar:
            for name, data in content.items():
                member = tarfile.TarInfo(name)
                member.size = len(data)
                tar.addfile(member, io.BytesIO(data))
        destination = tmp_path / "payload with spaces"
        _lua('''
import = function() end
local archive, dir = arg[2], arg[3]
pkginfo = {install_file=function() return archive end,
    install_dir=function() return dir end, name=function() return "mockery" end}
os.host = function() return "linux" end
os.isfile = function(p) local f=io.open(p,"rb"); if f then f:close(); return true end; return false end
system = {exec=function(cmd) assert(os.execute(cmd)) end}
shell = assert(loadfile("libs/shell.lua"))()
payload = assert(loadfile("libs/payload.lua"))()
fs = {mkdir_p=function(p) shell.exec({"mkdir", "-p", p}) end}
os.tryrm = function(p) shell.exec({"rm", "-rf", p}) end
os.mv = function(a,b) shell.exec({"mv", a, b}) end
dofile(arg[1])
assert(not installed())
assert(install() and installed())
assert(os.execute(shell.join({dir .. "/mockery"})))
assert(os.remove(dir .. "/LICENSE"))
assert(not installed(), "missing license was accepted")
assert(install() and installed())
-- Exercise the framework's already-extracted, archive-removed state as well.
local parent = archive:match("^(.*)/[^/]+$")
for _, name in ipairs({"mockery", "LICENSE", "README.md"}) do
    shell.exec({"cp", dir .. "/" .. name, parent .. "/" .. name})
end
assert(os.remove(archive))
assert(install() and installed())
assert(os.remove(dir .. "/mockery"))
assert(not installed(), "missing executable was accepted")
local ok, err = pcall(install)
assert(not ok and tostring(err):find("missing extracted file", 1, true))
''', PKG_FILE, archive, destination)
        assert (destination / "mockery").exists() is False


class TestIsolation:
    @pytest.mark.isolation
    @pytest.mark.parametrize("check", [
        assertions.assert_no_exec_xvm,
        assertions.assert_no_bashrc_modification,
        assertions.assert_no_direct_path_modification,
        assertions.assert_no_direct_pkg_manager,
        assertions.assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    @pytest.mark.isolation
    def test_portable_hook_api(self, meta):
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.shell", "xim.pkgindex.winpath",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assertions.assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assertions.assert_install_succeeds(under_test("mockery"), timeout=180)


def _shim():
    suffix = ".exe" if os.name == "nt" else ""
    base = Path(xlings_home()) / "subos"
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        path = base / name / "bin" / ("mockery" + suffix)
        if path.is_file():
            return path
    pytest.fail("mockery shim is missing from the isolated home")


def _run(*args, cwd, env=None):
    result = subprocess.run(
        [str(_shim()), *args], cwd=cwd, env=env, stdin=subprocess.DEVNULL,
        capture_output=True, text=True, encoding="utf-8", timeout=60,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert "v" + expected in _run("version", cwd=tmp_path)

    @pytest.mark.verify
    def test_init_and_showconfig_offline_without_go(self, tmp_path):
        env = dict(os.environ, PATH="", GOPROXY="off", GOSUMDB="off")
        _run("init", "example.com/mockery-smoke", cwd=tmp_path, env=env)
        config = tmp_path / ".mockery.yml"
        assert config.is_file()
        assert "example.com/mockery-smoke" in config.read_text(encoding="utf-8")
        assert "example.com/mockery-smoke" in _run("showconfig", cwd=tmp_path, env=env)

    @pytest.mark.verify
    def test_generate_and_execute_mock_offline(self, tmp_path):
        go = shutil.which("go")
        if not go:
            pytest.skip("Go project parsing/generation requires the user's Go SDK")
        env = dict(os.environ, GOPROXY="off", GOSUMDB="off", GOTOOLCHAIN="local",
                   GOWORK="off", GOCACHE=str(tmp_path / "go-cache"),
                   GOPATH=str(tmp_path / "go-path"), HOME=str(tmp_path), USERPROFILE=str(tmp_path))
        (tmp_path / "go.mod").write_text("module example.com/mockery-smoke\n\ngo 1.18\n", encoding="utf-8")
        (tmp_path / "greeter.go").write_text(
            "package smoke\n\ntype Greeter interface { Greet(name string) string }\n", encoding="utf-8")
        (tmp_path / ".mockery.yml").write_text(
            'template: matryer\nfilename: mocks_test.go\npackages:\n  example.com/mockery-smoke:\n    interfaces:\n      Greeter:\n',
            encoding="utf-8",
        )
        _run(cwd=tmp_path, env=env)
        generated = tmp_path / "mocks_test.go"
        assert generated.is_file()
        assert "type MockGreeter struct" in generated.read_text(encoding="utf-8")
        (tmp_path / "greeter_test.go").write_text(
            'package smoke\nimport "testing"\n'
            'func TestGeneratedMock(t *testing.T) {\n'
            ' m := &MockGreeter{GreetFunc: func(name string) string { return "hello " + name }}\n'
            ' var g Greeter = m\n'
            ' if got := g.Greet("xlings"); got != "hello xlings" { t.Fatal(got) }\n'
            ' if len(m.GreetCalls()) != 1 { t.Fatal("call was not recorded") }\n}\n', encoding="utf-8")
        result = subprocess.run([go, "test", "-count=1", "./..."], cwd=tmp_path, env=env,
                                capture_output=True, text=True, timeout=120)
        assert result.returncode == 0, result.stdout + result.stderr
