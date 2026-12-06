"""Clipboard's complete Linux payload and isolated headless clipboard behavior."""
import json
import os
from pathlib import Path
import platform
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

PKG = "clipboard"
PKG_FILE = "pkgs/c/clipboard.lua"
ROOT = Path(__file__).resolve().parents[2]
NATIVE = pytest.mark.skipif(
    platform.system() != "Linux" or platform.machine() not in ("x86_64", "AMD64"),
    reason="Clipboard's packaged runtime closure supports Linux x86_64 only",
)


def run_xlings(*args):
    binary = Path(xlings_home()) / "bin" / "xlings"
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index/lifecycle checks"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def executable(name="cb"):
    base = Path(xlings_home()) / "subos"
    selected = os.environ.get("XLINGS_TEST_SUBOS")
    for subos in ([selected] if selected else ["current", "default"]):
        shim = base / subos / "bin" / name
        if shim.is_file():
            return shim
    pytest.fail(f"Missing installed {name} shim")


def clipboard_env(tmp_path):
    env = {k: v for k, v in os.environ.items() if not k.startswith("CLIPBOARD_")}
    env.update(CLIPBOARD_TMPDIR=str(tmp_path / "temporary"),
               CLIPBOARD_PERSISTDIR=str(tmp_path / "persistent"),
               CLIPBOARD_NOGUI="1", CLIPBOARD_NOAUDIO="1",
               CLIPBOARD_NOREMOTE="1", CLIPBOARD_SILENT="1", NO_COLOR="1", CI="1")
    return env


def run_cb(env, *args, data=None, name="cb"):
    result = subprocess.run([str(executable(name)), *args], env=env, input=data,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=15)
    assert result.returncode == 0, result.stderr.decode(errors="replace")
    return result.stdout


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
        assert meta.name == PKG
        assert meta.spec == "2"
        assert set(meta.platforms) == {"linux"}


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE), "--agent")
        assert PKG in run_xlings("search", under_test(PKG), "--agent")


@NATIVE
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        run_xlings("install", under_test(PKG), "--yes", "--agent")
        assert executable().is_file()
        assert executable("clipboard").is_file()


@NATIVE
class TestVerify:
    @pytest.mark.verify
    def test_binary_pipe_round_trip_and_alias(self, tmp_path):
        env = clipboard_env(tmp_path)
        data = b"Clipboard isolated pipe\x00\xff\nsecond line\n"
        run_cb(env, "copy", data=data)
        assert run_cb(env, "paste", name="clipboard") == data
        assert run_cb(env, "paste") == data

    @pytest.mark.verify
    def test_persistent_clipboard_and_note(self, tmp_path):
        env = clipboard_env(tmp_path)
        data = b"persistent clipboard content\n"
        run_cb(env, "copy_xlings", data=data)
        run_cb(env, "note_xlings", data=b"isolated note")
        assert run_cb(env, "paste_xlings") == data
        assert json.loads(run_cb(env, "info_xlings"))["note"] == "isolated note"

    @pytest.mark.verify
    def test_complete_payload_and_registration(self):
        registry = executable().parent.parent / ".xlings.json"
        workspace = json.loads(registry.read_text(encoding="utf-8"))["workspace"]
        for name in ("clipboard", "cb"):
            assert workspace[name]["active"] in workspace[name]["installed"]
        stores = Path(xlings_home()) / "data" / "xpkgs"
        payloads = list(stores.glob("*-x-clipboard/*/bin/cb"))
        assert payloads, "No installed Clipboard payload"
        for binary in payloads:
            for filename in ("libcbx11.so", "libcbwayland.so", "libgui.a"):
                assert (binary.parent.parent / "lib" / filename).is_file()
