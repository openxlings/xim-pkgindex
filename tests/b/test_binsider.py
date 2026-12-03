"""Binsider: verified multi-platform payloads and safe ELF inspection."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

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

PKG_FILE = "pkgs/b/binsider.lua"
ROOT = Path(__file__).resolve().parents[2]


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

    @pytest.mark.static
    def test_resource_matrix(self):
        lua = shutil.which("lua") or shutil.which("lua5.4")
        if not lua:
            pytest.skip("Lua is needed to evaluate the V2 resource matrix")
        # Evaluate metadata rather than regex-matching nested tables. Every updater
        # target must resolve to the same pinned upstream URL and have a checksum.
        script = r'''
            import = function() end
            dofile(arg[1])
            local expected = { linux = 2, macosx = 2, windows = 1 }
            for platform, count in pairs(expected) do
                local matrix = package.xpm[platform]
                local version = matrix.latest.ref
                local entry = matrix[version]
                local targets = package.extensions.autoupdate.resources.GLOBAL.url[platform]
                local seen = 0
                for arch, hash in pairs(entry.sha256) do
                    assert(arch == "x86_64" or arch == "aarch64")
                    assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
                    local function resolve(url)
                        return (url:gsub("%${version}", version)
                                   :gsub("%${tag}", "v" .. version)
                                   :gsub("%${arch}", arch))
                    end
                    assert(resolve(matrix.source) == resolve(assert(targets[arch])))
                    seen = seen + 1
                end
                for arch in pairs(targets) do assert(entry.sha256[arch]) end
                assert(seen == count)
            end
        '''
        subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=script,
                       text=True, capture_output=True, check=True, timeout=10)


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)

    @pytest.mark.isolation
    def test_runtime_api_boundary(self, meta):
        assert all(name.startswith("xim.libxpkg.") or name in {
            "xim.pkgindex.payload", "xim.pkgindex.shell"
        } for name in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)",
                             meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("binsider"))


@pytest.fixture
def binsider():
    name = "binsider.exe" if os.name == "nt" else "binsider"
    home = Path(xlings_home())
    shim = home / "subos/current/bin" / name
    if not shim.is_file():
        shim = home / "subos/default/bin" / name
    assert shim.is_file(), f"binsider shim missing: {shim}"
    payloads = list((home / "data/xpkgs").glob(f"*-x-binsider/*/{name}"))
    assert len(payloads) == 1, f"expected one installed binsider payload: {payloads}"
    payload = payloads[0]
    for sidecar in ("LICENSE-MIT", "LICENSE-APACHE", "README.md"):
        assert (payload.parent / sidecar).is_file()
    if os.name == "nt":
        assert (payload.parent / "vcruntime140.dll").is_file()
    return shim


class TestVerify:
    @pytest.mark.verify
    def test_version(self, binsider):
        result = subprocess.run([str(binsider), "--version"], capture_output=True,
                                text=True, timeout=10, check=True)
        assert re.fullmatch(r"binsider \d+\.\d+\.\d+\s*", result.stdout)

    @pytest.mark.verify
    def test_noninteractive_invalid_input(self, binsider, tmp_path):
        source = tmp_path / "not-an-elf.txt"
        source.write_text("This is not an ELF file.\n", encoding="utf-8")
        result = subprocess.run([str(binsider), "--accent-color", "white", str(source)],
                                stdin=subprocess.DEVNULL, capture_output=True,
                                text=True, timeout=10)
        assert result.returncode != 0
        assert "elf" in (result.stdout + result.stderr).lower()
        assert source.read_text(encoding="utf-8") == "This is not an ELF file.\n"

    @pytest.mark.verify
    @pytest.mark.skipif(sys.platform != "linux", reason="known host ELF fixture and POSIX PTY")
    def test_safe_elf_tui(self, binsider, tmp_path):
        import fcntl
        import pty
        import select
        import struct
        import termios

        # Copy a harmless known host ELF. Only binsider runs; never execute the
        # analyzed file or enter dynamic analysis (the 'r' trace command).
        source = Path(shutil.which("true"))
        fixture = tmp_path / "known-true.elf"
        original = source.read_bytes()
        assert original.startswith(b"\x7fELF")
        fixture.write_bytes(original)
        master, slave = pty.openpty()
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 50, 180, 0, 0))
        process = subprocess.Popen(
            [str(binsider), "--accent-color", "white", "--tab", "static-analysis", str(fixture)],
            stdin=slave, stdout=slave, stderr=slave,
            env={**os.environ, "TERM": "xterm-256color"},
        )
        os.close(slave)
        output = bytearray()
        try:
            deadline = time.monotonic() + 10
            while time.monotonic() < deadline:
                if select.select([master], [], [], 0.1)[0]:
                    try:
                        output.extend(os.read(master, 65536))
                    except OSError:
                        break
                if all(text in output for text in (b"File Headers", b"known-true.elf", b"ELF")):
                    break
                assert process.poll() is None, output.decode(errors="replace")
            rendered = output.decode(errors="replace")
            assert "File Headers" in rendered, rendered
            assert "known-true.elf" in rendered, rendered
            assert "ELF" in rendered, rendered
            os.write(master, b"q")
            assert process.wait(timeout=5) == 0
        finally:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=5)
            os.close(master)
        assert fixture.read_bytes() == original
