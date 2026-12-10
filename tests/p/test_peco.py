"""Tests for the peco interactive terminal filter package."""
import errno
import os
import select
import shutil
import struct
import subprocess
import time

import pytest

from tests.lib.assertions import (
    assert_command_output,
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
from tests.lib.platform_utils import skip_if_not, under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "peco"
PKG_FILE = "pkgs/p/peco.lua"
VERSION = "0.6.0"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def source():
    with open(PKG_FILE, encoding="utf-8") as handle:
        return handle.read()


class TestStatic:
    @pytest.mark.static
    def test_recipe_shape(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_release_matrix_uses_official_assets_and_checksums(self, source):
        assets = (
            "peco_${version}_linux_${arch_alias}.tar.gz",
            "peco_${version}_darwin_${arch_alias}.zip",
            "peco_${version}_windows_${arch_alias}.zip",
        )
        checksums = (
            "93d4418ab1261eb723a1f614c2e652c9e912885cff7d969f913c0686459c62e8",
            "035184a97026f79dbc6571a3bf5f74586c523e4485c034322e93820e3f135494",
            "89db4861044958f0ebe349b5009137fa8323390b6ff5c19f2ccbb578a6b03e54",
            "778a4ed7b254294451b5ec1695097e72ce0c70b2e753ee32bfde2158a72c4ed7",
            "5bd9aa4bc02338a6ec8ab1ef212c7b2e54c23e2416254c7681f03e9fa6857863",
        )
        for asset in assets:
            assert asset in source
        for checksum in checksums:
            assert checksum in source
        assert source.count('["latest"] = { ref = "0.6.0" }') == 3
        assert source.count("arch_alias =") == 3
        assert "https://github.com/peco/peco/releases/download/v${version}/" in source

    @pytest.mark.static
    def test_flat_archives_use_native_windows_extractor(self, source):
        install = source[source.index("function install()"):source.index("function config()")]
        assert "payload.unpack{}" in install
        assert "unzip -q -o" in install
        assert "tar -xzf" in install
        assert "payload.require({executable})" in install
        assert "os.mv(pre_extracted" in install


class TestIsolation:
    @pytest.mark.isolation
    def test_no_xvm_exec(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_shell_profile_or_path_mutation(self):
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_host_package_manager(self):
        assert_no_direct_pkg_manager(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))



@pytest.mark.verify
@skip_if_not("linux")
class TestVerify:
    def test_version(self):
        assert_command_output("peco --version", contains=os.environ.get("XLINGS_TEST_VERSION", VERSION))

    def test_help(self):
        assert_command_output("peco --help", contains="--query")

    def test_interactive_selection_writes_selected_line(self, tmp_path):
        """Peco has no non-interactive filter mode: drive its real terminal UI."""
        import fcntl
        import pty
        import termios

        binary = shutil.which("peco")
        assert binary, "peco shim is not on PATH"
        input_file = tmp_path / "choices.txt"
        input_file.write_text("alpha\nbeta\ngamma\n", encoding="utf-8")

        master, slave = pty.openpty()
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 20, 80, 0, 0))

        def controlling_terminal():
            fcntl.ioctl(0, termios.TIOCSCTTY, 0)

        process = None
        try:
            process = subprocess.Popen(
                [binary, str(input_file)],
                stdin=slave,
                stdout=subprocess.PIPE,
                stderr=slave,
                env={**os.environ, "TERM": "xterm-256color"},
                start_new_session=True,
                preexec_fn=controlling_terminal,
            )
            os.close(slave)
            slave = None

            screen = bytearray()
            deadline = time.monotonic() + 15
            while time.monotonic() < deadline:
                ready, _, _ = select.select([master], [], [], 0.1)
                if not ready:
                    continue
                try:
                    screen.extend(os.read(master, 65536))
                except OSError as error:
                    if error.errno == errno.EIO:
                        break
                    raise
                rendered = screen.decode("utf-8", errors="replace")
                if all(choice in rendered for choice in ("alpha", "beta", "gamma")):
                    break
            else:
                pytest.fail("peco did not render the complete input list")

            time.sleep(0.2)
            os.write(master, b"\x1b[B")
            time.sleep(0.2)
            os.write(master, b"\r")
            stdout, _ = process.communicate(timeout=15)
            assert process.returncode == 0
            assert stdout.decode("utf-8").replace("\r\n", "\n") == "beta\n"
        finally:
            if process is not None and process.poll() is None:
                process.terminate()
                process.wait(timeout=5)
            if slave is not None:
                os.close(slave)
            os.close(master)
