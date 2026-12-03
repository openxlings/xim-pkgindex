"""lua-language-server release matrix, lifecycle, and real diagnostics."""
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
from urllib.parse import unquote

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_no_exec_xvm,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xlings_client import XlingsClient
from tests.lib.xpkg_parser import parse_xpkg

PKG = "lua-language-server"
PKG_FILE = "pkgs/l/lua-language-server.lua"
VERSION = "3.19.2"
ROOT = Path(__file__).resolve().parents[2]


def _lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    subprocess.run([lua, "-"], input=script, text=True, cwd=ROOT,
                   capture_output=True, check=True, timeout=10)


@pytest.mark.static
def test_metadata_and_registration():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert set(meta.platforms) == {"linux", "macosx", "windows"}
    assert meta.programs == [PKG]
    assert 'licenses = {"MIT"}' in meta.raw_content


@pytest.mark.static
def test_official_release_matrix_and_digests():
    _lua(r'''
function import() end
dofile("pkgs/l/lua-language-server.lua")
local version = "3.19.2"
local expected = {
    linux = {
        x86_64 = { "linux-x64", "93ad326b10f6c00911dd8c450fa098332dbd8f9f45d1052f5636a2d54479b947" },
        aarch64 = { "linux-arm64", "17b8e401a874440adeb649e5024c364f2bb9d15156c74a40e56d1ae9a1b2e4f2" },
    },
    macosx = {
        x86_64 = { "darwin-x64", "6f2174ece5ec63bcd9d5b22b2c902445c1cd9045fafe48c62602448ebf4c09cc" },
        aarch64 = { "darwin-arm64", "79149584320a23bd5fcd5bc31f47a1975acd8a4560a0e89036bb1016fa61687f" },
    },
    windows = {
        x86_64 = { "win32-x64", "4a3dc851b3b31e7b75a23f645d1ba4a2137579a55f5fa4edbb17a3e2a6254044" },
    },
}
for platform, arches in pairs(expected) do
    local entry = assert(package.xpm[platform])
    assert(entry.latest.ref == version)
    for arch, resource in pairs(arches) do
        local item = assert(entry[version][arch])
        local asset = resource[1]
        assert(item.url == "https://github.com/LuaLS/lua-language-server/releases/download/" .. version .. "/lua-language-server-" .. version .. "-" .. asset .. (platform == "windows" and ".zip" or ".tar.gz"))
        assert(item.sha256 == resource[2])
        assert(#item.sha256 == 64 and item.sha256:match("^[0-9a-f]+$"))
        local update = package.extensions.autoupdate.resources.GLOBAL.url[platform][arch]
        assert(update == "https://github.com/LuaLS/lua-language-server/releases/download/${version}/lua-language-server-${version}-" .. asset .. (platform == "windows" and ".zip" or ".tar.gz"))
    end
end
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(package.xpm.windows[version].aarch64 == nil)
''')


@pytest.mark.static
def test_installed_requires_runtime_tree_and_routes_only_server():
    _lua(r'''
function import() end
local files = {}
pkginfo = { install_dir = function() return "/payload" end }
os.isfile = function(path) return files[path] == true end
payload = {
    present = function(manifest)
        for _, file in ipairs(manifest) do
            if not os.isfile("/payload/" .. file) then return false end
        end
        return true
    end,
    require = function(manifest)
        for _, file in ipairs(manifest) do
            assert(os.isfile("/payload/" .. file), "missing required file " .. file)
        end
        return true
    end,
}
local added, removed
xvm = {
    add = function(name, opt) added = { name, opt.bindir } end,
    remove = function(name) removed = name end,
}
dofile("pkgs/l/lua-language-server.lua")
local common = {
    "bin/main.lua", "main.lua", "debugger.lua", "changelog.md", "LICENSE",
    "locale/en-us/meta.lua", "locale/en-us/script.lua", "locale/en-us/setting.lua",
    "meta/template/basic.lua", "meta/template/package.lua",
    "meta/3rd/bee/config.json", "meta/3rd/bee/library/bee/filesystem.lua",
    "script/proto/define.lua", "script/core/definition.lua", "script/config/config.lua",
}
local unix_files = { "bin/lua-language-server" }
local windows_files = { "bin/lua-language-server.exe" }
for _, manifest in ipairs({ unix_files, windows_files }) do
    files = {}
    assert(not installed())
    for _, file in ipairs(common) do files["/payload/" .. file] = true end
    for _, file in ipairs(manifest) do files["/payload/" .. file] = true end
    assert(installed())
    for _, file in ipairs(manifest) do
        files["/payload/" .. file] = nil
        assert(not installed(), "accepted incomplete runtime: " .. file)
        files["/payload/" .. file] = true
    end
    for _, file in ipairs(common) do
        files["/payload/" .. file] = nil
        assert(not installed(), "accepted missing runtime resource: " .. file)
        files["/payload/" .. file] = true
    end
end
assert(config() and added[1] == "lua-language-server" and added[2] == "/payload/bin")
assert(uninstall() and removed == "lua-language-server")
''')


@pytest.mark.static
@pytest.mark.skipif(os.name == "nt", reason="POSIX tarball installation")
@pytest.mark.parametrize("name", [
    "user's home", "$HOME", "`printf expanded`", "$(printf expanded)", 'a "quoted" home',
])
def test_install_preserves_literal_shell_paths(tmp_path, name):
    root = tmp_path / name
    cache = root / "cache"
    cache.mkdir(parents=True)
    archive = cache / "luals.tar.gz"
    files = [
        "bin/main.lua", "main.lua", "debugger.lua", "changelog.md", "LICENSE",
        "locale/en-us/meta.lua", "locale/en-us/script.lua", "locale/en-us/setting.lua",
        "meta/template/basic.lua", "meta/template/package.lua",
        "meta/3rd/bee/config.json", "meta/3rd/bee/library/bee/filesystem.lua",
        "script/proto/define.lua", "script/core/definition.lua", "script/config/config.lua",
        "bin/lua-language-server",
    ]
    with tarfile.open(archive, "w:gz") as tar:
        for name in files:
            entry = tarfile.TarInfo(name)
            entry.size = len(b"runtime fixture\n")
            entry.mode = 0o644
            tar.addfile(entry, io.BytesIO(b"runtime fixture\n"))

    _lua("local root = " + json.dumps(root.as_posix(), ensure_ascii=False) + r'''
function import() end
os.host = function() return "linux" end
system = { exec = function(cmd)
    local ok = os.execute(cmd)
    assert(ok == true or ok == 0, cmd)
end }
shell = dofile("libs/shell.lua")
fs = { mkdir_p = function(dir) shell.exec({"mkdir", "-p", dir}) end }
os.tryrm = function(dir) shell.exec({"rm", "-rf", dir}) end
os.isfile = function(path)
    local file = io.open(path, "rb")
    if not file then return false end
    file:close()
    return true
end
pkginfo = {
    install_file = function() return root .. "/cache/luals.tar.gz" end,
    install_dir = function() return root .. "/installed" end,
    name = function() return "lua-language-server" end,
}
payload = dofile("libs/payload.lua")
dofile("pkgs/l/lua-language-server.lua")
assert(install())
assert(installed(), "tarball did not produce the complete runtime")
''')
    installed = root / "installed"
    for name in files:
        assert (installed / name).read_bytes() == b"runtime fixture\n"
    assert os.access(installed / "bin" / PKG, os.X_OK)
    assert set(root.iterdir()) == {cache, installed}


@pytest.mark.isolation
def test_no_host_environment_mutation():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)
    meta = parse_xpkg(PKG_FILE)
    assert all(name.startswith(("xim.libxpkg.", "xim.pkgindex."))
               for name in meta.imports)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.fixture(scope="module")
def installed_language_server():
    name = under_test(PKG, VERSION)
    ok, output = XlingsClient.install(name, timeout=600)
    assert ok, output

    home = Path(xlings_home())
    subos_root = home / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (subos_root / "current").exists() else "default"
    suffix = ".exe" if os.name == "nt" else ""
    shim = subos_root / subos / "bin" / (PKG + suffix)
    stores = home / "data" / "xpkgs"
    package_dirs = list(stores.glob(f"*-x-{PKG}"))
    payload_root = next((path / VERSION for path in package_dirs
                         if (path / VERSION).is_dir()), None)
    executable = (payload_root / "bin" / ("lua-language-server.exe" if suffix
                                           else "lua-language-server")) if payload_root else None
    registry = subos_root / subos / ".xlings.json"
    try:
        assert payload_root is not None, f"missing installed payload under {stores}"
        assert executable is not None and executable.is_file(), f"missing package executable: {executable}"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        assert PKG in workspace and workspace[PKG]["active"].rsplit(":", 1)[-1] == VERSION
        assert shim.is_file(), f"missing routed command: {shim}"
        yield shim, payload_root, registry
    finally:
        ok, output = XlingsClient.remove(name)
        assert ok, output
        assert payload_root is None or not payload_root.exists(), f"payload left behind: {payload_root}"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        assert PKG not in workspace, f"xvm registration left behind: {workspace.get(PKG)}"
        assert not os.path.lexists(shim), f"leftover command shim: {shim}"


@pytest.mark.lifecycle
def test_installed_server_preserves_complete_runtime(installed_language_server):
    executable, root, _ = installed_language_server
    required = [
        "bin/main.lua", "main.lua", "debugger.lua", "changelog.md", "LICENSE",
        "locale/en-us/meta.lua", "locale/en-us/script.lua", "locale/en-us/setting.lua",
        "meta/template/basic.lua", "meta/template/package.lua",
        "meta/3rd/bee/config.json", "meta/3rd/bee/library/bee/filesystem.lua",
        "script/proto/define.lua", "script/core/definition.lua", "script/config/config.lua",
    ]
    if os.name == "nt":
        required.extend("bin/" + name for name in (
            "concrt140.dll", "msvcp140.dll", "msvcp140_1.dll", "msvcp140_2.dll",
            "msvcp140_atomic_wait.dll", "msvcp140_codecvt_ids.dll",
            "vcruntime140.dll", "vcruntime140_1.dll", "vcruntime140_threads.dll",
        ))
    for relpath in required:
        assert (root / relpath).is_file(), f"missing runtime resource: {relpath}"
    assert executable.is_file()
    result = subprocess.run([str(executable), "--version"],
                            capture_output=True, text=True, check=True, timeout=20)
    assert VERSION in result.stdout + result.stderr


@pytest.mark.verify
def test_official_check_finds_lua_diagnostic(installed_language_server, tmp_path):
    executable, root, _ = installed_language_server
    source = tmp_path / "main.lua"
    source.write_text("local unused = 42\n", encoding="utf-8")
    result_path = tmp_path / "diagnostics.json"
    env = {
        **os.environ,
        "HOME": str(tmp_path / "home"),
        "XDG_CONFIG_HOME": str(tmp_path / "config"),
        "XDG_CACHE_HOME": str(tmp_path / "cache"),
    }
    for key in ("HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        Path(env[key]).mkdir(parents=True, exist_ok=True)
    result = subprocess.run(
        [
            str(executable),
            f"--check={tmp_path}",
            "--check_format=json",
            f"--check_out_path={result_path}",
            "--checklevel=Hint",
            "--locale=en-us",
            f"--logpath={tmp_path / 'logs'}",
        ],
        capture_output=True,
        text=True,
        cwd=root,
        env=env,
        timeout=60,
    )
    assert result.returncode == 1, result.stdout + result.stderr
    diagnostics = json.loads(result_path.read_text(encoding="utf-8"))
    expected_uri = os.path.normcase(unquote(source.as_uri()))
    found = next(items for uri, items in diagnostics.items()
                 if os.path.normcase(unquote(uri)) == expected_uri)
    assert any(item["code"] == "unused-local"
               and item["message"] == "Unused local `unused`."
               for item in found)
