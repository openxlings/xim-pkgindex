"""Air recipe contracts and installed CLI smoke tests."""
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import tarfile
import time
import tomllib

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
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/a/air.lua"
VERSION = "1.67.4"
ROOT = Path(__file__).resolve().parents[2]
DOCUMENTS = ("LICENSE", "README.md", "README-ja.md", "README-zh_cn.md", "README-zh_tw.md")


def run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    return subprocess.run(
        [lua, "-", *map(str, args)], input=script, cwd=ROOT,
        text=True, capture_output=True, check=True, timeout=15,
    ).stdout


def air_shim():
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        shim = subos / name / "bin" / ("air" + suffix)
        if shim.is_file():
            return shim
    pytest.fail(f"Air shim missing in {subos}")


def run_air(*args, cwd=None):
    result = subprocess.run(
        [str(air_shim()), *args], cwd=cwd, stdin=subprocess.DEVNULL,
        capture_output=True, text=True, encoding="utf-8", timeout=15,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == ["air"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_complete_resource_resolution(self):
        output = run_lua('''
import = function() end
dofile(arg[1])
local version = arg[2]
assert(package.licenses[1] == "GPL-3.0")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/air-verse/air/releases")
assert(not auto.resources.CN)
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local section = assert(package.xpm[platform])
    assert(not section.deps, "Air binaries have no external runtime dependency")
    assert(section.latest.ref == version)
    local entry = assert(section[version])
    local count = 0
    for arch, hash in pairs(entry.sha256) do
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = section.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", assert(entry.arch_alias[arch]))
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
            :gsub("%${tag}", "v" .. version):gsub("%${version}", version)
        assert(url == update, "updater and client resolve different assets")
        print(platform .. " " .. arch .. " " .. url .. " " .. hash)
        count = count + 1
    end
    assert(count == 2)
end
''', PKG_FILE, VERSION)
        rows = [line.split() for line in output.splitlines()]
        assert len(rows) == 6
        assert len({row[3] for row in rows}) == 6
        for platform, arch, url, _ in rows:
            upstream_os = {"macosx": "darwin"}.get(platform, platform)
            upstream_arch = {"x86_64": "amd64", "aarch64": "arm64"}[arch]
            assert url == (
                f"https://github.com/air-verse/air/releases/download/v{VERSION}/"
                f"air_{VERSION}_{upstream_os}_{upstream_arch}.tar.gz"
            )

    @pytest.mark.static
    @pytest.mark.skipif(os.name == "nt", reason="POSIX hook harness uses host tar and chmod")
    @pytest.mark.parametrize("mode", ["archive", "preextracted", "missing-license"])
    def test_payload_installation(self, tmp_path, mode):
        cache = tmp_path / "download cache"
        cache.mkdir()
        files = ("air", *DOCUMENTS)
        for name in files:
            (cache / name).write_text("#!/bin/sh\nexit 0\n" if name == "air" else name)
        if mode == "missing-license":
            (cache / "LICENSE").unlink()
        archive = cache / "air.tar.gz"
        if mode != "preextracted":
            with tarfile.open(archive, "w:gz") as tar:
                for name in files:
                    if (cache / name).exists():
                        tar.add(cache / name, arcname=name)
            for name in files:
                (cache / name).unlink(missing_ok=True)
        (cache / "unrelated").write_text("must not be installed")
        destination = tmp_path / "installed payload"
        run_lua('''
import = function() end
local archive, destination, mode = arg[2], arg[3], arg[4]
os.host = function() return "linux" end
local function execute(cmd)
    local ok = os.execute(cmd)
    assert(ok == true or ok == 0, cmd)
end
system = {exec = execute}
shell = assert(loadfile("libs/shell.lua"))()
os.isfile = function(path)
    local file = io.open(path, "rb")
    if file then file:close(); return true end
    return false
end
os.tryrm = function(path) execute("rm -rf " .. shell.quote(path)) end
os.mv = function(src, dst) execute("mv " .. shell.quote(src) .. " " .. shell.quote(dst)) end
fs = {mkdir_p = function(path) execute("mkdir -p " .. shell.quote(path)) end}
pkginfo = {
    install_dir = function() return destination end,
    install_file = function() return archive end,
    name = function() return "air" end,
}
payload = assert(loadfile("libs/payload.lua"))()
local added, removed
xvm = {
    add = function(name, opts) added = {name, opts.bindir} end,
    remove = function(name) removed = name end,
}
dofile(arg[1])
assert(not installed())
local ok, err = pcall(install)
if mode == "missing-license" then
    assert(not ok and tostring(err):find("LICENSE", 1, true), tostring(err))
    assert(not installed())
else
    assert(ok, err)
    assert(installed())
    assert(not os.isfile(destination .. "/unrelated"))
    assert(config() and added[1] == "air" and added[2] == destination)
    assert(uninstall() and removed == "air")
    os.remove(destination .. "/LICENSE")
    assert(not installed(), "missing redistribution license must invalidate payload")
end
''', PKG_FILE, archive, destination, mode)
        if mode != "missing-license":
            subprocess.run([str(destination / "air")], check=True, timeout=5)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation_contract(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell", "xim.pkgindex.winpath",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|os\.arch\(|raise\(|try\s*\{)", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("air"), timeout=180)


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        assert expected in run_air("-v")

    @pytest.mark.verify
    def test_init_writes_valid_configuration_without_go(self, tmp_path):
        run_air("init", cwd=tmp_path)
        config = tomllib.loads((tmp_path / ".air.toml").read_text(encoding="utf-8"))
        assert config["root"] == "."
        binary = "main.exe" if os.name == "nt" else "main"
        assert config["build"]["cmd"] == f"go build -o ./tmp/{binary} ."
        assert "go" in config["build"]["include_ext"]
        assert not (tmp_path / "tmp").exists(), "init must not start a watcher or build"

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="POSIX process-group shutdown harness")
    def test_rebuilds_go_project_after_edit(self, tmp_path):
        if not shutil.which("go"):
            pytest.skip("Go SDK is a user project prerequisite, not an Air runtime dependency")
        project = tmp_path / "project"
        project.mkdir()
        (project / "go.mod").write_text("module example.com/air-smoke\n\ngo 1.22\n")
        main = project / "main.go"
        marker = project / "result.txt"

        def source(value):
            return ('package main\nimport "os"\nfunc main() {'
                    f' if err := os.WriteFile("result.txt", []byte("{value}"), 0600); err != nil {{ panic(err) }}'
                    ' }\n')

        main.write_text(source("first"))
        home = tmp_path / "home"
        home.mkdir()
        environment = dict(os.environ, HOME=str(home), XLINGS_HOME=xlings_home(),
                           GOPROXY="off", GOTOOLCHAIN="local",
                           GOWORK="off", GOCACHE=str(tmp_path / "gocache"), GOPATH=str(tmp_path / "gopath"))
        log = project / "air.log"
        with log.open("w") as output:
            process = subprocess.Popen(
                [str(air_shim()), "-color", "never", "-build.delay", "100", "-misc.clean_on_exit", "true"],
                cwd=project, env=environment, stdin=subprocess.DEVNULL,
                stdout=output, stderr=subprocess.STDOUT, start_new_session=True,
            )
            try:
                for value in ("first", "second"):
                    if value == "second":
                        main.write_text(source(value))
                    deadline = time.monotonic() + 45
                    while time.monotonic() < deadline:
                        assert process.poll() is None, log.read_text()
                        if marker.exists() and marker.read_text() == value:
                            break
                        time.sleep(0.1)
                    else:
                        pytest.fail(f"Air did not build/run {value}: {log.read_text()}")
            finally:
                if process.poll() is None:
                    os.killpg(process.pid, signal.SIGINT)
                    try:
                        process.wait(timeout=10)
                    except subprocess.TimeoutExpired:
                        os.killpg(process.pid, signal.SIGKILL)
                        process.wait(timeout=5)
        assert not (project / "tmp").exists(), log.read_text()
