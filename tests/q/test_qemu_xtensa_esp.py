"""qemu-xtensa-esp"""
import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_shim_exists,
)
from tests.lib.platform_utils import project_root, skip_if_not

PKG = "qemu-xtensa-esp"
PKG_FILE = "pkgs/q/qemu-xtensa-esp.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def source_text():
    with open(f"{project_root()}/{PKG_FILE}", encoding="utf-8") as handle:
        return handle.read()


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_registers_its_emulator(self, meta):
        assert meta.programs == ["qemu-system-xtensa"]

    @pytest.mark.static
    def test_no_macos(self, source_text):
        # Upstream's macOS builds load libraries from Homebrew's directories.
        assert "macosx = {" not in source_text

    @pytest.mark.static
    def test_linux_declares_what_the_emulator_loads(self, source_text):
        for dep in ("glibc", "pixman", "libgcrypt", "zlib", "sdl2", "libslirp"):
            assert f'"xim:{dep}' in source_text, dep


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(PKG, timeout=900)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_machines(self):
        assert_command_output("qemu-system-xtensa -M help",
                              contains="esp32 ")
        assert_command_output("qemu-system-xtensa -M help",
                              contains="esp32s3 ")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_shim(self):
        assert_xvm_shim_exists("qemu-system-xtensa")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_rom_runs(self):
        # The S3's ROM image comes from share/qemu beside the emulator; it waits
        # for a flash image for ever, so `timeout` ends the run.
        assert_command_output(
            "timeout 10 qemu-system-xtensa -machine esp32s3 -nographic "
            "-no-reboot 2>&1 | head -5",
            contains="ESP-ROM:esp32s3")
