"""OPA metadata, isolation, native registration and offline Rego evaluation."""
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
from tests.lib.platform_utils import under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "opa"
PKG_FILE = "pkgs/o/opa.lua"
VERSION = "1.23.0"
REPO = Path(__file__).resolve().parents[2]


def _run_xlings(*args, timeout=180):
    suffix = ".exe" if os.name == "nt" else ""
    binary = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=timeout,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_official_resource_matrix(self, meta):
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        subprocess.run(
            [lua, "-", PKG_FILE, VERSION], input='''
import = function() end
dofile(arg[1])
local version = arg[2]
local auto = assert(package.extensions.autoupdate)
assert(auto.source == package.repo .. "/releases")
assert(auto.resources.GLOBAL.required == true and auto.resources.CN == nil)
local matrix = {linux = {"x86_64", "aarch64"},
                macosx = {"x86_64", "aarch64"}, windows = {"x86_64"}}
for platform, archs in pairs(matrix) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == version)
    assert(p.deps == nil)
    local v = assert(p[version])
    local count = 0
    for _ in pairs(v.sha256) do count = count + 1 end
    assert(count == #archs)
    for _, arch in ipairs(archs) do
        local hash = assert(v.sha256[arch])
        assert(#hash == 64 and hash:match("^%x+$"))
        local url = p.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", assert(v.arch_alias[arch]))
        local update = assert(auto.resources.GLOBAL.url[platform][arch])
            :gsub("%${tag}", "v" .. version)
        assert(url == update, platform .. "/" .. arch)
    end
end
''', text=True, capture_output=True, check=True, cwd=REPO, timeout=15,
        )

    @pytest.mark.static
    @pytest.mark.skipif(os.name == "nt", reason="POSIX filesystem adapter exercises both binary suffixes")
    @pytest.mark.parametrize("suffix", ["", ".exe"])
    def test_reinstall_removes_obsolete_payload(self, tmp_path, suffix):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable")
        source = tmp_path / ("opa_download" + suffix)
        destination = tmp_path / "installed payload"
        subprocess.run([lua, "-", PKG_FILE, str(source), str(destination)], input=r'''
import = function() end
os.host = function() return "linux" end
local function execute(command)
    local ok = os.execute(command)
    assert(ok == true or ok == 0, command)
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
    install_file = function() return arg[2] end,
    install_dir = function() return arg[3] end,
    name = function() return "opa" end,
}
payload = assert(loadfile("libs/payload.lua"))()
dofile(arg[1])
for _, generation in ipairs({"first", "second"}) do
    local download = assert(io.open(arg[2], "wb"))
    download:write(generation)
    download:close()
    assert(install())
    assert(installed())
    if generation == "first" then
        local stale = assert(io.open(arg[3] .. "/obsolete-policy", "wb"))
        stale:write("must not survive reinstall")
        stale:close()
    end
end
''', text=True, capture_output=True, check=True, cwd=REPO, timeout=15)
        executable = destination / ("opa.exe" if suffix else "opa")
        assert executable.read_text(encoding="utf-8") == "second"
        assert not (destination / "obsolete-policy").exists()
        if not suffix:
            assert os.access(executable, os.X_OK)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolated_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(
            r'\b(?:path\.|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()',
            meta.raw_content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        _run_xlings("config", "--add-xpkg", str(REPO / PKG_FILE), "--agent", timeout=45)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        output = _run_xlings("install", under_test(PKG, version), "-y", "--agent")
        assert "installed" in output.lower(), output


class TestVerify:
    def _run(self, *args):
        base = Path(xlings_home()) / "subos"
        bindir = base / os.environ.get("XLINGS_TEST_SUBOS", "current") / "bin"
        if not bindir.is_dir():
            bindir = base / "default" / "bin"
        shim = bindir / ("opa.exe" if os.name == "nt" else "opa")
        assert shim.is_file(), f"OPA shim missing: {shim}"
        return subprocess.run(
            [str(shim), *args], capture_output=True, text=True,
            encoding="utf-8", check=True, timeout=30,
        ).stdout

    @pytest.mark.verify
    def test_version(self):
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in self._run("version")

    @pytest.mark.verify
    def test_payload(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-opa/{version}"))
        executable = "opa.exe" if os.name == "nt" else "opa"
        assert any((root / executable).is_file() for root in roots), roots

    @pytest.mark.verify
    def test_registration(self):
        base = Path(xlings_home()) / "subos"
        registry = base / os.environ.get("XLINGS_TEST_SUBOS", "current") / ".xlings.json"
        if not registry.is_file():
            registry = base / "default" / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8")).get("workspace") or {}
        node = workspace.get(PKG) or {}
        assert node.get("active") and node["active"] in node.get("installed", []), node

    @pytest.mark.verify
    def test_offline_rego_policy(self, tmp_path):
        policy = tmp_path / "policy.rego"
        policy.write_text(
            'package example\n'
            'default allow := false\n'
            'allow if { input.user == "alice"; input.action == "read" }\n',
            encoding="utf-8",
        )
        for user, expected in (("alice", True), ("bob", False)):
            input_file = tmp_path / "input.json"
            input_file.write_text(json.dumps({"user": user, "action": "read"}), encoding="utf-8")
            result = json.loads(self._run(
                "eval", "--format=json", "--data", str(policy),
                "--input", str(input_file), "data.example.allow",
            ))
            assert result["result"][0]["expressions"][0]["value"] is expected, result
