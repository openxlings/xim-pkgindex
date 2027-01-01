"""llvm-esp"""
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

PKG = "llvm-esp"
PKG_FILE = "pkgs/l/llvm-esp.lua"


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
    def test_names_have_a_flavor_and_no_binding(self, source_text):
        # `xim:llvm` registers the same names: a program bound to this
        # package's release would become active with it and take them.
        assert 'local FLAVOR = "esp"' in source_text
        assert "xvm.add(name, { bindir = bindir, flavor = FLAVOR," in source_text
        assert "binding =" not in source_text

    @pytest.mark.static
    def test_states_itself_as_an_mcpp_toolchain(self, source_text):
        assert '".mcpp-toolchain.json"' in source_text
        assert '{ "schema": 2, "family": "llvm" }' in source_text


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
        # About 430 MB to fetch and 2.7 GB unpacked.
        assert_install_succeeds(PKG, timeout=1800)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_targets(self):
        assert_command_output("clang --print-targets", contains="xtensa")
        assert_command_output("clang --print-targets", contains="riscv32")

    @pytest.mark.verify
    @skip_if_not("linux")
    @pytest.mark.parametrize("flags", [
        # The core is the user's to name: one triple serves both.
        "--target=xtensa-esp-elf -mcpu=esp32",
        "--target=xtensa-esp-elf -mcpu=esp32s3",
        "--target=riscv32-esp-elf -march=rv32imc -mabi=ilp32",
    ])
    def test_links_a_freestanding_program(self, flags, tmp_path):
        source = tmp_path / "start.cpp"
        source.write_text('extern "C" void _start() { for (;;) {} }\n')
        assert_command_output(
            f"clang++ {flags} -ffreestanding -nostdlib -fuse-ld=lld "
            f"{source} -o {tmp_path}/start.elf && llvm-readelf -h {tmp_path}/start.elf",
            contains="EXEC")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_shim(self):
        assert_xvm_shim_exists("clang++")
