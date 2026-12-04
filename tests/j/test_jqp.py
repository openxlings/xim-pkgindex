"""Official jqp resources and a real bounded terminal JSON-query smoke test."""
import errno
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time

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

PKG_FILE = "pkgs/j/jqp.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.8.0"


def _xlings(*args):
    executable = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    if not executable.is_file():
        executable = shutil.which("xlings")
    assert executable, "xlings must be installed for integration tests"
    result = subprocess.run([str(executable), *args], capture_output=True, text=True, timeout=180)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                      assert_config_registers_package_name, assert_valid_xvm_node_kinds):
            check(meta)
        assert_no_typos(PKG_FILE)
        assert meta.programs == ["jqp"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter unavailable; native resource verification also runs in CI")
        result = subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input='''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.licenses[1] == "MIT")
assert(package.xvm_enable and package.ci.mirror and package.ci.update == nil)
assert(#package.archs == 2)
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/noahgorstein/jqp/releases")
assert(auto.resources.CN == nil)
for platform, section in pairs(package.xpm) do
    assert(section.latest.ref == "0.8.0" and section.deps == nil)
    local entry = section["0.8.0"]
    for _, arch in ipairs(package.archs) do
        print(table.concat({platform, arch, entry.arch_alias[arch], entry.sha256[arch],
            section.source, auto.resources.GLOBAL.url[platform][arch]}, "|"))
    end
end
''', text=True, capture_output=True, timeout=10)
        assert result.returncode == 0, result.stderr
        targets = set()
        for line in result.stdout.splitlines():
            platform, arch, alias, digest, source, update = line.split("|")
            assert alias == {"x86_64": "x86_64", "aarch64": "arm64"}[arch]
            assert re.fullmatch(r"[0-9a-f]{64}", digest)
            upstream_os = {"linux": "Linux", "macosx": "Darwin", "windows": "Windows"}[platform]
            url = (f"https://github.com/noahgorstein/jqp/releases/download/v{VERSION}/"
                   f"jqp_{upstream_os}_{alias}.tar.gz")
            assert source.replace("${version}", VERSION).replace("${arch_alias}", alias) == url
            assert update.replace("${tag}", "v" + VERSION) == url
            targets.add((platform, arch))
        assert len(targets) == 6


class TestIsolation:
    @pytest.mark.isolation
    def test_portable_hooks(self):
        for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_uses_new_api,
                      assert_no_direct_pkg_manager):
            check(PKG_FILE)
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell", "xim.pkgindex.winpath",
        }
        assert not re.search(r"\b(?:path\.|os\.(?:host|arch|exists|curdir)\(|raise\()", source)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        _xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert "jqp" in _xlings("search", "jqp")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        _xlings("install", under_test("jqp", VERSION), "-y")
        roots = list((Path(xlings_home()) / "data" / "xpkgs").glob(f"*-x-jqp/{VERSION}"))
        assert len(roots) == 1, roots
        for name in ("jqp.exe" if os.name == "nt" else "jqp", "LICENSE", "README.md"):
            assert (roots[0] / name).is_file(), name


@pytest.fixture
def jqp():
    subos = Path(xlings_home()) / "subos"
    names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else ["current", "default"]
    for name in names:
        shim = subos / name / "bin" / ("jqp.exe" if os.name == "nt" else "jqp")
        if shim.is_file():
            return shim
    pytest.fail(f"Missing actual jqp shim in {subos}")


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, jqp):
        for args, expected in ((["--version"], VERSION), (["--help"], "--file")):
            result = subprocess.run([str(jqp), *args], capture_output=True, text=True, timeout=10)
            assert result.returncode == 0, result.stderr
            assert expected in result.stdout

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="POSIX PTY; Windows CI checks actual CLI and payload")
    def test_embedded_json_query(self, jqp, tmp_path):
        import fcntl
        import pty
        import select
        import struct
        import termios

        data = tmp_path / "input.json"
        data.write_text(json.dumps({"values": [314159, 271828]}))
        env = dict(os.environ, TERM="xterm-256color", HOME=str(tmp_path),
                   XDG_CONFIG_HOME=str(tmp_path), PATH=str(tmp_path))
        master, slave = pty.openpty()
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 32, 120, 0, 0))
        process = None
        output = bytearray()
        try:
            process = subprocess.Popen([str(jqp), "--file", str(data), ".values | add"],
                                       stdin=slave, stdout=slave, stderr=slave,
                                       env=env, cwd=tmp_path, start_new_session=True)
            os.close(slave)
            slave = None
            deadline = time.monotonic() + 10
            while time.monotonic() < deadline:
                if select.select([master], [], [], 0.1)[0]:
                    try:
                        chunk = os.read(master, 65536)
                    except OSError as exc:
                        if exc.errno == errno.EIO:
                            break
                        raise
                    if not chunk:
                        break
                    output.extend(chunk)
                    if b"585987" in output and b"Successfully executed query" in output:
                        break
                if process.poll() is not None:
                    break
            text = output.decode(errors="replace")
            assert "585987" in text and "Successfully executed query" in text, text
            os.write(master, b"\x03")
            assert process.wait(timeout=5) == 0, text
        finally:
            if process is not None and process.poll() is None:
                process.kill()
                process.wait(timeout=5)
            if slave is not None:
                os.close(slave)
            os.close(master)
