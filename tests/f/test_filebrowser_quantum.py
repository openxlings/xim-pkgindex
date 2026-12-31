"""FileBrowser Quantum package contracts and isolated loopback file download."""
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import time
import urllib.error
import urllib.request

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

PKG = "filebrowser-quantum"
PKG_FILE = "pkgs/f/filebrowser-quantum.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "2.1.0"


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
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        subprocess.run(
            [lua, "-", str(ROOT / PKG_FILE)],
            input=r'''
import = function() end
assert(loadfile(arg[1]))()
local au = package.extensions.autoupdate
assert(au.tag == "v${version}-stable")
local matrix = {
    linux = {x86_64 = "amd64", aarch64 = "arm64"},
    macosx = {x86_64 = "amd64", aarch64 = "arm64"},
    windows = {x86_64 = "amd64"},
}
for platform, arches in pairs(matrix) do
    local section = package.xpm[platform]
    local version = section.latest.ref
    local entry = section[version]
    local count = 0
    for arch, alias in pairs(arches) do
        local digest = assert(entry.sha256[arch])
        assert(#digest == 64 and digest:match("^[0-9a-f]+$"))
        local url = section.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local update = au.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v" .. version .. "-stable")
        assert(url == update, "install and updater disagree: " .. platform .. "/" .. arch)
        count = count + 1
    end
    for _ in pairs(entry.sha256) do count = count - 1 end
    assert(count == 0, "unexpected architectures")
end
''',
            text=True, capture_output=True, check=True, timeout=10, cwd=ROOT,
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_contract(self):
        for assertion in (
            assert_no_exec_xvm,
            assert_no_bashrc_modification,
            assert_no_direct_path_modification,
            assert_no_direct_pkg_manager,
            assert_uses_new_api,
        ):
            assertion(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\()", source)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


def _shim(command):
    suffix = ".exe" if os.name == "nt" else ""
    subos = Path(xlings_home()) / "subos"
    names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else ["current", "default"]
    for name in names:
        candidate = subos / name / "bin" / (command + suffix)
        if candidate.is_file():
            return str(candidate)
    pytest.fail(f"Missing installed {command} shim under {subos}")


def _isolated_env(directory):
    env = {key: value for key, value in os.environ.items() if not key.startswith("FILEBROWSER_")}
    for key in ("HOME", "USERPROFILE", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
        env[key] = str(directory)
    return env


class TestVerify:
    @pytest.mark.verify
    def test_commands_do_not_create_configuration(self, tmp_path):
        env = _isolated_env(tmp_path)
        expected = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        for command in ("filebrowser", "filebrowser-quantum"):
            for args in (["--help"], ["version"]):
                result = subprocess.run(
                    [_shim(command), *args], cwd=tmp_path, env=env,
                    capture_output=True, text=True, timeout=15, check=True,
                )
                output = result.stdout + result.stderr
                assert "FileBrowser Quantum" in output, output
                if args == ["version"]:
                    assert expected in output, output
        # Upstream's Go imports can create an empty goimports cache directory; the entry that starts the command keeps
        # its runtime's state there.
        written = [path for path in tmp_path.rglob("*")
                   if path.is_file() and not {"openkal", "okrun"} & set(path.relative_to(tmp_path).parts)]
        assert not written, f"help/version wrote user state: {written}"

    @pytest.mark.verify
    def test_loopback_file_download(self, tmp_path):
        # No default startup: upstream defaults to all interfaces and creates a DB/cache.
        # Every path, the source tree, and the HTTP listener are explicitly isolated.
        source = tmp_path / "files"
        source.mkdir()
        content = b"FileBrowser Quantum isolated download\n"
        (source / "smoke.txt").write_bytes(content)
        with socket.socket() as reservation:
            reservation.bind(("127.0.0.1", 0))
            port = reservation.getsockname()[1]
        config = {
            "http": {"listen": "127.0.0.1", "port": port},
            "server": {
                "disableUpdateCheck": True,
                "disablePreviews": True,
                "cacheDir": str(tmp_path / "cache"),
                "database": {"path": str(tmp_path / "state.sqlite")},
                "sources": [{"path": str(source), "name": "smoke", "config": {
                    "defaultEnabled": True,
                    "readOnly": True,
                    "defaultPermissions": {"view": True, "download": True},
                }}],
            },
            "auth": {"methods": {"noauth": True}},
        }
        config_file = tmp_path / "config.yaml"
        config_file.write_text(json.dumps(config), encoding="utf-8")
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        base = f"http://127.0.0.1:{port}"
        with (tmp_path / "server.log").open("w+", encoding="utf-8") as log:
            process = subprocess.Popen(
                [_shim("filebrowser"), "--config", str(config_file), "--no-input"],
                cwd=tmp_path, env=_isolated_env(tmp_path), stdin=subprocess.DEVNULL,
                stdout=log, stderr=subprocess.STDOUT,
            )
            try:
                deadline = time.monotonic() + 25
                error = None
                while time.monotonic() < deadline and process.poll() is None:
                    try:
                        with opener.open(base + "/api/raw?source=smoke&file=/smoke.txt", timeout=2) as response:
                            assert response.read() == content
                        break
                    except (OSError, urllib.error.URLError) as exc:
                        error = exc
                        time.sleep(0.1)
                else:
                    log.seek(0)
                    pytest.fail(f"File download failed: {error}\n{log.read()}")
                with opener.open(base + "/health", timeout=2) as response:
                    assert json.load(response)["message"] == "ok"
                with opener.open(base + "/", timeout=2) as response:
                    assert b"<html" in response.read().lower()
                assert (tmp_path / "state.sqlite").is_file()
            finally:
                process.terminate()
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
