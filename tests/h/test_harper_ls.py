"""Harper's portable payload and real stdio language-server behavior."""
import io
import json
import os
from pathlib import Path
import queue
import re
import shutil
import subprocess
import tarfile
import threading
import time

import pytest

from tests.lib.assertions import (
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "harper-ls"
PKG_FILE = "pkgs/h/harper-ls.lua"
VERSION = "3.3.0"
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_valid_xvm_node_kinds(meta)
    assert meta.spec == "2"
    assert meta.programs == [PKG]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_uses_new_api,
    assert_no_direct_pkg_manager,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_portable_recipe(meta):
    assert set(meta.imports) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|os\.arch\(|os\.curdir\(|raise\()", meta.raw_content)


@pytest.mark.static
@pytest.mark.skipif(os.name == "nt", reason="POSIX flat tarball extraction")
@pytest.mark.parametrize("has_executable", [True, False])
def test_flat_tarball_requires_executable(tmp_path, has_executable):
    """An archive extracting successfully is not enough: require the actual server."""
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    work = tmp_path / "payload with spaces"
    work.mkdir()
    archive = work / "harper-ls-x86_64-unknown-linux-musl.tar.gz"
    content = b"#!/bin/sh\necho harper-ls\n"
    with tarfile.open(archive, "w:gz") as tar:
        member = tarfile.TarInfo("harper-ls" if has_executable else "README")
        member.size = len(content)
        member.mode = 0o644
        tar.addfile(member, io.BytesIO(content))
    destination = work / "installed"
    result = subprocess.run(
        [lua, "-", str(ROOT), str(archive), str(destination)],
        input=r'''
local root, archive, destination = arg[1], arg[2], arg[3]
import = function() end
pkginfo = {
    install_file = function() return archive end,
    install_dir = function() return destination end,
    name = function() return "harper-ls" end,
}
os.host = function() return "linux" end
os.isfile = function(p)
    local f = io.open(p, "rb")
    if not f then return false end
    f:close()
    return true
end
shell = dofile(root .. "/libs/shell.lua")
system = { exec = function(cmd) assert(os.execute(cmd)) end }
fs = { mkdir_p = function(p) shell.exec({"mkdir", "-p", p}) end }
os.tryrm = function(p) shell.exec({"rm", "-rf", p}) end
payload = dofile(root .. "/libs/payload.lua")
dofile(root .. "/pkgs/h/harper-ls.lua")
assert(install())
''',
        text=True, capture_output=True, timeout=15,
    )
    if has_executable:
        assert result.returncode == 0, result.stdout + result.stderr
        executable = destination / PKG
        assert executable.read_bytes() == content
        assert os.access(executable, os.X_OK)
    else:
        assert result.returncode != 0
        assert "files missing" in result.stderr and PKG in result.stderr
        assert not (destination / PKG).exists()


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test(PKG), timeout=180)


def _shim():
    subos = Path(xlings_home()) / "subos"
    suffix = ".exe" if os.name == "nt" else ""
    for name in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        candidate = subos / name / "bin" / (PKG + suffix)
        if candidate.is_file():
            return str(candidate)
    pytest.fail(f"Missing installed {PKG} shim in {subos}")


@pytest.mark.verify
def test_version():
    result = subprocess.run([_shim(), "--version"], capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    assert f"harper-ls {expected}" in result.stdout


@pytest.mark.verify
def test_xvm_registration():
    assert_xvm_registered(PKG)


@pytest.mark.verify
def test_stdio_grammar_diagnostics(tmp_path):
    """Initialize an editor session, check misspelled text, and shut down cleanly."""
    env = os.environ.copy()
    # Keep the shim's home identity; isolate Harper's state separately.
    env.update(XDG_CONFIG_HOME=str(tmp_path / "config"),
               XDG_DATA_HOME=str(tmp_path / "data"))
    process = subprocess.Popen([_shim(), "--stdio"], stdin=subprocess.PIPE,
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                               env=env, cwd=tmp_path)
    messages = queue.Queue()

    def read_messages():
        try:
            while True:
                headers = {}
                while True:
                    line = process.stdout.readline()
                    if not line:
                        code = process.wait(timeout=5)
                        stderr = process.stderr.read().decode("utf-8", errors="replace")
                        raise EOFError(f"language server closed stdout (exit {code}): {stderr}")
                    if line in (b"\r\n", b"\n"):
                        break
                    key, value = line.decode("ascii").split(":", 1)
                    headers[key.lower()] = value.strip()
                messages.put(json.loads(process.stdout.read(int(headers["content-length"]))))
        except Exception as error:
            messages.put(error)

    reader = threading.Thread(target=read_messages, daemon=True)
    reader.start()

    def send(message):
        body = json.dumps({"jsonrpc": "2.0", **message}).encode("utf-8")
        process.stdin.write(f"Content-Length: {len(body)}\r\n\r\n".encode("ascii") + body)
        process.stdin.flush()

    def receive(predicate):
        deadline = time.monotonic() + 15
        while True:
            message = messages.get(timeout=max(0.01, deadline - time.monotonic()))
            if isinstance(message, Exception):
                raise message
            # Answer legitimate server requests without relying on any editor.
            if "method" in message and "id" in message:
                if message["method"] == "workspace/configuration":
                    settings = {key: str(tmp_path / value) for key, value in {
                        "userDictPath": "dictionary.txt",
                        "fileDictPath": "file-dictionaries",
                        "workspaceDictPath": "workspace-dictionary.txt",
                        "ignoredLintsPath": "ignored-lints",
                        "statsPath": "stats.txt",
                    }.items()}
                    result = [{"harper-ls": settings} for _ in message["params"]["items"]]
                else:
                    result = None
                send({"id": message["id"], "result": result})
            if predicate(message):
                return message
            if time.monotonic() >= deadline:
                pytest.fail("Timed out waiting for Harper's LSP response")

    try:
        send({"id": 1, "method": "initialize", "params": {
            "processId": None, "rootUri": tmp_path.as_uri(), "capabilities": {},
        }})
        initialized = receive(lambda msg: msg.get("id") == 1)
        assert "error" not in initialized, initialized
        assert "textDocumentSync" in initialized["result"]["capabilities"]
        send({"method": "initialized", "params": {}})
        document = (tmp_path / "sample.md").as_uri()
        send({"method": "textDocument/didOpen", "params": {"textDocument": {
            "uri": document, "languageId": "markdown", "version": 1,
            "text": "This is teh sentence.\n",
        }}})
        diagnostics = receive(lambda msg: msg.get("method") == "textDocument/publishDiagnostics"
                              and msg["params"]["uri"] == document
                              and bool(msg["params"]["diagnostics"]))
        assert any(item.get("source") == "Harper"
                   and item["range"]["start"] == {"line": 0, "character": 8}
                   and item["range"]["end"] == {"line": 0, "character": 11}
                   for item in diagnostics["params"]["diagnostics"]), diagnostics
        send({"id": 2, "method": "shutdown", "params": None})
        shutdown = receive(lambda msg: msg.get("id") == 2)
        assert "error" not in shutdown and shutdown["result"] is None, shutdown
        send({"method": "exit"})
        assert process.wait(timeout=10) == 0
    finally:
        if process.poll() is None:
            process.kill()
        process.wait(timeout=5)
        reader.join(timeout=5)
        process.stdin.close()
        process.stdout.close()
        process.stderr.close()
