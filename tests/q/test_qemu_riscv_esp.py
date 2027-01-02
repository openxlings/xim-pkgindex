"""qemu-riscv-esp"""
import glob
import os

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_shim_exists,
)
from tests.lib.platform_utils import project_root, skip_if_not, xlings_home

PKG = "qemu-riscv-esp"
PKG_FILE = "pkgs/q/qemu-riscv-esp.lua"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def source_text():
    with open(f"{project_root()}/{PKG_FILE}", encoding="utf-8") as handle:
        return handle.read()


def program():
    # `xim:qemu-riscv` registers the same name and keeps it where it was
    # installed first, so these checks run this package's own file.
    found = glob.glob(os.path.join(xlings_home(), "data", "xpkgs", f"*-x-{PKG}", "*",
                                   "bin", "qemu-system-riscv32"))
    assert found, "no qemu-riscv-esp payload is installed"
    return found[0]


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
        assert meta.programs == ["qemu-system-riscv32"]

    @pytest.mark.static
    def test_no_macos(self, source_text):
        # Upstream's macOS builds load libraries from Homebrew's directories.
        assert "macosx = {" not in source_text

    @pytest.mark.static
    def test_linux_declares_what_the_emulator_loads(self, source_text):
        for dep in ("glibc", "pixman", "libgcrypt", "zlib", "sdl2", "libslirp"):
            assert f'"xim:{dep}' in source_text, dep

    @pytest.mark.static
    def test_shared_name_has_a_flavor_and_no_binding(self, source_text):
        # `xim:qemu-riscv` registers the same name: a program bound to this
        # package's release would become active with it and take the name.
        assert 'local FLAVOR = "esp"' in source_text
        add = source_text.split("xvm.add(PROGRAM, {", 1)[1].split("})", 1)[0]
        assert "flavor = FLAVOR" in add
        assert "binding" not in add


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
        assert_command_output(f"{program()} -M help", contains="esp32c3 ")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_shim(self):
        assert_xvm_shim_exists("qemu-system-riscv32")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_rom_runs(self):
        # The C3's ROM image comes from share/qemu beside the emulator; it waits
        # for a flash image for ever, so `timeout` ends the run.
        assert_command_output(
            f"timeout 10 {program()} -machine esp32c3 -nographic "
            "-no-reboot 2>&1 | head -5",
            contains="ESP-ROM:esp32c3")
