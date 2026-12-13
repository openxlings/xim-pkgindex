"""Apache Answer payload, isolation and offline installation wizard checks."""
import json
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import time
from urllib.error import URLError
from urllib.request import urlopen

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
from tests.lib.platform_utils import current_platform, under_test, xlings_home, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

PKG = "answer"
VERSION = "2.0.3"
REPO = Path(__file__).resolve().parents[2]
PKG_FILE = str(REPO / "pkgs/a/answer.lua")


def _xlings(*args):
    binary = Path(xlings_home()) / "bin" / "xlings"
    command = str(binary) if binary.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args, "--agent"], capture_output=True, text=True, timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def _shim():
    executable = "answer.exe" if current_platform() == "windows" else "answer"
    for name in ("current", "default"):
        candidate = Path(xlings_home()) / "subos" / name / "bin" / executable
        if candidate.is_file():
            return str(candidate)
    pytest.fail("Answer shim is missing")


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert set(meta.platforms) == {"linux", "macosx", "windows"}


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        content = Path(PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', content)) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        assert not re.search(
            r'\b(?:path\.\w+\s*\(|is_host\(|os\.(?:host|arch|curdir|execv)\(|raise\()', content,
        )


class TestIndex:
    @pytest.mark.index
    def test_register_and_search(self):
        _xlings("config", "--add-xpkg", PKG_FILE)
        assert PKG in _xlings("search", PKG)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert "installed" in _xlings("install", under_test(PKG, VERSION), "--yes").lower()


class TestVerify:
    @pytest.mark.verify
    def test_payload(self):
        registry = Path(_shim()).parent.parent / ".xlings.json"
        node = json.loads(registry.read_text(encoding="utf-8"))["workspace"][PKG]
        assert node["active"] in node["installed"]
        assert node["active"].endswith(VERSION)
        roots = list(Path(xpkgs_dir()).glob(f"*-x-{PKG}/{VERSION}"))
        assert len(roots) == 1, roots
        binary = "answer.exe" if current_platform() == "windows" else "answer"
        for relative in (binary, "LICENSE", "NOTICE", "licenses/LICENSE-cznic-sqlite.txt"):
            assert (roots[0] / relative).is_file(), relative
        assert os.access(roots[0] / binary, os.X_OK)

    @pytest.mark.verify
    def test_version_and_help(self, tmp_path):
        for flag, expected in (("--version", f"answer version {VERSION}"), ("--help", "--data-path")):
            result = subprocess.run(
                [_shim(), flag], cwd=tmp_path, capture_output=True, text=True,
                check=True, timeout=15,
            )
            assert expected in result.stdout
        assert not list(tmp_path.iterdir()), "Read-only CLI commands must not initialize a site"

    @pytest.mark.verify
    def test_offline_installation_wizard(self, tmp_path):
        # Exercise the real embedded UI and translations, without an external
        # database, account creation or any access to the developer's HOME.
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        home = tmp_path / "home"
        home.mkdir()
        data = tmp_path / "data"
        env = {key: value for key, value in os.environ.items() if not key.startswith("AUTO_INSTALL_")}
        env.update(HOME=str(home), USERPROFILE=str(home), XDG_CONFIG_HOME=str(home), INSTALL_PORT=str(port))
        address = f"http://127.0.0.1:{port}"
        with (tmp_path / "server.log").open("w+") as log:
            process = subprocess.Popen(
                [_shim(), "init", "--data-path", str(data)], cwd=tmp_path,
                env=env, stdout=log, stderr=subprocess.STDOUT,
            )
            try:
                deadline = time.monotonic() + 15
                while True:
                    try:
                        with urlopen(address + "/healthz", timeout=0.5) as response:
                            assert response.read() == b"OK"
                        break
                    except (URLError, TimeoutError):
                        if process.poll() is not None or time.monotonic() >= deadline:
                            log.seek(0)
                            pytest.fail(log.read())
                        time.sleep(0.05)
                with urlopen(address + "/install", timeout=3) as response:
                    page = response.read().decode()
                    assert response.status == 200
                asset = re.search(r'(?:src|href)="([^\"]*/static/[^\"]+\.(?:js|css))"', page)
                assert asset, page
                with urlopen(address + asset.group(1), timeout=3) as response:
                    assert response.status == 200
                    assert response.headers.get("Content-Type", "").split(";")[0] in {
                        "application/javascript", "text/javascript", "text/css",
                    }
                    assert response.read(64), "Embedded UI asset is empty"
                assert (data / "uploads").is_dir()
                assert (data / "i18n" / "en_US.yaml").is_file()
                assert not (data / "conf" / "config.yaml").exists(), "Wizard must wait for user configuration"
            finally:
                if current_platform() == "windows" and process.poll() is None:
                    # The Windows xvm shim spawns the executable instead of
                    # replacing itself; kill the tree, not only the shim.
                    subprocess.run(
                        ["taskkill", "/PID", str(process.pid), "/T", "/F"],
                        capture_output=True, check=True, timeout=5,
                    )
                else:
                    process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait(timeout=5)
