"""Official ZLS payload, Zig compatibility and bounded offline LSP behavior."""
import json
import os
from pathlib import Path
import shutil
import subprocess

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
from tests.lib.xvm_client import XvmClient

PKG_FILE = "pkgs/z/zls.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.17.0"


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
    assert meta.programs == ["zls"]


@pytest.mark.static
def test_matrix_uses_available_compatible_zig():
    _lua(r'''
function import() end
dofile("pkgs/z/zig.lua")
local zig = package
dofile("pkgs/z/zls.lua")
for _, platform in ipairs({ "linux", "macosx", "windows" }) do
    local entry = package.xpm[platform]
    local version = entry.latest.ref
    local dependency = assert(entry.deps.runtime[1]:match("^xim:zig@(.+)$"))
    assert(zig.xpm[platform][dependency], "dependency absent from index")
    assert(version:match("^(%d+%.%d+)%." ) == dependency:match("^(%d+%.%d+)%."))
    for _, arch in ipairs(package.archs) do
        local hash = entry[version].sha256[arch]
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        assert(zig.xpm[platform][dependency].sha256[arch])
    end
end
''')


@pytest.mark.static
def test_installed_requires_entire_payload_and_routes_only_zls():
    _lua(r'''
function import() end
local files = {}
pkginfo = { install_dir = function() return "/payload" end,
            name = function() return "zls" end }
os.isfile = function(path) return files[path] == true end
payload = dofile("libs/payload.lua")
local added, removed
xvm = {
    add = function(name, opt) added = { name, opt.bindir } end,
    remove = function(name) removed = name end,
}
dofile("pkgs/z/zls.lua")
for _, manifest in ipairs({
    { "zls", "LICENSE", "README.md" },
    { "zls.exe", "zls.pdb", "LICENSE", "README.md" },
}) do
    files = {}
    assert(not installed())
    for _, file in ipairs(manifest) do files["/payload/" .. file] = true end
    assert(installed())
    for _, file in ipairs(manifest) do
        files["/payload/" .. file] = nil
        assert(not installed(), "missing file was accepted: " .. file)
        local ok, err = pcall(payload.require, manifest)
        assert(not ok and err:find(file, 1, true))
        files["/payload/" .. file] = true
    end
end
assert(config() and added[1] == "zls" and added[2] == "/payload")
assert(uninstall() and removed == "zls")
''')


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
def installed_zls():
    name = under_test("zls", VERSION)
    ok, output = XlingsClient.install(name, timeout=600)
    assert ok, output
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (base / "current").exists() else "default"
    suffix = ".exe" if os.name == "nt" else ""
    binary = base / subos / "bin" / ("zls" + suffix)
    zig = base / subos / "bin" / ("zig" + suffix)
    try:
        assert binary.is_file(), f"missing package-owned shim: {binary}"
        assert zig.is_file(), f"missing declared dependency shim: {zig}"
        yield binary, zig
    finally:
        ok, output = XlingsClient.remove(name)
        assert ok, output
        assert not os.path.lexists(binary), f"leftover shim: {binary}"
        if os.environ.get("XLINGS_TEST_SUBOS"):
            assert XvmClient.info("zls") is None


@pytest.mark.lifecycle
def test_version_and_declared_dependency(installed_zls):
    binary, zig = installed_zls
    result = subprocess.run([str(binary), "--version"], capture_output=True,
                            text=True, check=True, timeout=15)
    assert result.stdout.strip() == VERSION
    result = subprocess.run([str(zig), "version"], capture_output=True,
                            text=True, check=True, timeout=15)
    assert result.stdout.strip() == "0.17.1"
    if os.environ.get("XLINGS_TEST_SUBOS"):
        assert XvmClient.info("zls") is not None


def _frame(message):
    data = json.dumps(message).encode("utf-8")
    return f"Content-Length: {len(data)}\r\n\r\n".encode("ascii") + data


def _responses(output):
    messages = []
    while output:
        header, output = output.split(b"\r\n\r\n", 1)
        lengths = [line.split(b":", 1)[1] for line in header.split(b"\r\n")
                   if line.lower().startswith(b"content-length:")]
        assert len(lengths) == 1, header
        length = int(lengths[0])
        assert len(output) >= length
        messages.append(json.loads(output[:length]))
        output = output[length:]
    return {message["id"]: message for message in messages if "id" in message}


@pytest.mark.verify
def test_offline_lsp_initialize_symbols_shutdown(installed_zls, tmp_path):
    binary, zig = installed_zls
    source = tmp_path / "main.zig"
    text = "const answer: u32 = 42;\npub fn main() void {}\n"
    source.write_text(text, encoding="utf-8")
    uri = source.as_uri()
    messages = [
        {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
            "processId": None, "rootUri": None, "capabilities": {},
            "initializationOptions": {"zig_exe_path": str(zig)},
        }},
        {"jsonrpc": "2.0", "method": "initialized", "params": {}},
        {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": uri, "languageId": "zig", "version": 1,
                             "text": text},
        }},
        {"jsonrpc": "2.0", "id": 2, "method": "textDocument/documentSymbol",
         "params": {"textDocument": {"uri": uri}}},
        {"jsonrpc": "2.0", "id": 3, "method": "shutdown", "params": None},
        {"jsonrpc": "2.0", "method": "exit"},
    ]
    env = {**os.environ, "XDG_CONFIG_HOME": str(tmp_path / "config"),
           "XDG_CACHE_HOME": str(tmp_path / "cache"),
           "LOCALAPPDATA": str(tmp_path / "local")}
    result = subprocess.run([str(binary)], input=b"".join(map(_frame, messages)),
                            capture_output=True, timeout=30, env=env, cwd=tmp_path)
    assert result.returncode == 0, result.stderr.decode(errors="replace")
    responses = _responses(result.stdout)
    assert responses[1]["result"]["capabilities"]["documentSymbolProvider"]
    assert {symbol["name"] for symbol in responses[2]["result"]} >= {"answer", "main"}
    assert responses[3]["result"] is None
