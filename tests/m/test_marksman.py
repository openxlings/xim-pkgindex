"""Marksman metadata, isolated lifecycle and offline Markdown LSP behavior."""
import json
import os
from pathlib import Path
import queue
import subprocess
import threading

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

PKG_FILE = "pkgs/m/marksman.lua"
VERSION = "2026.02.08"
TAG = "2026-02-08"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert meta.name == "marksman"
    assert meta.programs == ["marksman"]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.isolation
def test_subos_isolation():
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
def marksman():
    name = under_test("marksman", VERSION)
    ok, output = XlingsClient.install(name, timeout=180)
    assert ok, output
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    if not subos:
        subos = "current" if (base / "current").exists() else "default"
    binary = base / subos / "bin" / ("marksman.exe" if os.name == "nt" else "marksman")
    try:
        assert binary.is_file(), f"missing xvm shim: {binary}"
        yield binary
    finally:
        ok, output = XlingsClient.remove(name)
        assert ok, output
        assert not os.path.lexists(binary), f"leftover shim: {binary}"
        config = json.loads((base / subos / ".xlings.json").read_text(encoding="utf-8"))
        assert "marksman" not in (config.get("workspace") or {})


@pytest.mark.lifecycle
def test_shim_version(marksman):
    result = subprocess.run([str(marksman), "--version"], capture_output=True,
                            text=True, check=True, timeout=15)
    assert result.stdout.strip() == TAG


def _read_messages(stream, messages):
    try:
        while True:
            headers = {}
            while True:
                line = stream.readline()
                if not line:
                    return
                if line == b"\r\n":
                    break
                key, value = line.decode("ascii").split(":", 1)
                headers[key.lower()] = value.strip()
            length = int(headers["content-length"])
            data = stream.read(length)
            if len(data) != length:
                raise ValueError("truncated LSP response")
            messages.put(json.loads(data))
    except Exception as exc:
        messages.put(exc)


@pytest.mark.verify
def test_offline_markdown_symbols_and_shutdown(marksman, tmp_path):
    text = "# Offline heading\n\nMarkdown body.\n"
    document = tmp_path / "note.md"
    document.write_text(text, encoding="utf-8")
    responses = queue.Queue()
    env = {**os.environ, "XDG_CONFIG_HOME": str(tmp_path / "config"),
           "XDG_CACHE_HOME": str(tmp_path / "cache")}
    with subprocess.Popen([str(marksman), "server"], stdin=subprocess.PIPE,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          cwd=tmp_path, env=env) as process:
        reader = threading.Thread(target=_read_messages,
                                  args=(process.stdout, responses), daemon=True)
        reader.start()

        def send(message):
            data = json.dumps({"jsonrpc": "2.0", **message}).encode("utf-8")
            process.stdin.write(f"Content-Length: {len(data)}\r\n\r\n".encode("ascii") + data)
            process.stdin.flush()

        def response(identifier):
            while True:
                message = responses.get(timeout=15)
                if isinstance(message, Exception):
                    raise message
                if message.get("id") == identifier:
                    assert "error" not in message, message
                    return message["result"]

        try:
            send({"id": 1, "method": "initialize", "params": {
                "processId": None, "rootUri": tmp_path.as_uri(), "capabilities": {},
            }})
            assert response(1)["capabilities"]["documentSymbolProvider"]
            send({"method": "initialized", "params": {}})
            send({"method": "textDocument/didOpen", "params": {"textDocument": {
                "uri": document.as_uri(), "languageId": "markdown", "version": 1, "text": text,
            }}})
            send({"id": 2, "method": "textDocument/documentSymbol", "params": {
                "textDocument": {"uri": document.as_uri()},
            }})
            symbols = response(2)
            assert any("Offline heading" in symbol["name"] for symbol in symbols), symbols
            send({"id": 3, "method": "shutdown", "params": None})
            assert response(3) is None
            send({"method": "exit"})
            assert process.wait(timeout=10) == 0
        finally:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=5)
            reader.join(timeout=5)
