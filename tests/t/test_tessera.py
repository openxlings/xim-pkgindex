"""Official Tessera resources, isolation, and a local-only terminal dashboard."""
import os
import re
import select
import shutil
import signal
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "tessera"
PKG_FILE = "pkgs/t/tessera.lua"
VERSION = "0.51.1"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert meta.name == PKG
    assert meta.spec == "2"
    assert meta.programs == [PKG]
    assert meta.has_xvm_enable
    assert meta.has_install and meta.has_installed
    assert meta.has_config and meta.has_uninstall
    assert set(meta.platforms) == {"linux", "macosx"}


@pytest.mark.static
def test_linux_managed_loader_preserves_go_elf(meta):
    source = meta.raw_content
    assert '"xim:glibc@>=2.34"' in source
    assert 'import("xim.libxpkg.elfpatch")' in source
    assert 'elfpatch.skip()' in source
    assert 'elfpatch.set_interpreter(dir .. "/tessera", loader)' in source
    assert '"tessera: managed glibc loader is missing"' in source


@pytest.mark.static
def test_resources_have_complete_canonical_arch_matrix(meta):
    xpm = meta.raw_content.split("    xpm = {", 1)[1]
    for platform, block in re.findall(
        r"^        (linux|macosx) = \{(.*?)^        \},", xpm,
        re.MULTILINE | re.DOTALL,
    ):
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in block
        hashes = re.search(r"sha256 = \{(.*?)\}", block, re.DOTALL)
        assert hashes, platform
        assert set(re.findall(r'(\w+) = "[0-9a-f]{64}"', hashes.group(1))) == {
            "x86_64", "aarch64",
        }


@pytest.mark.isolation
@pytest.mark.parametrize("assertion", [
    assert_no_exec_xvm,
    assert_no_bashrc_modification,
    assert_no_direct_path_modification,
    assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_subos_isolation(assertion):
    assertion(PKG_FILE)


@pytest.mark.isolation

def test_portable_hook_api(meta):
    assert all(
        module.startswith("xim.libxpkg.") or module == "xim.pkgindex.payload"
        for module in meta.imports
    )
    assert not re.search(
        r"\b(?:path\.|os\.(?:host|arch|curdir|exists|execv)\(|raise\(|try\s*\{)",
        meta.raw_content,
    )


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.lifecycle
def test_install():
    assert_install_succeeds(under_test(PKG, VERSION))


@pytest.mark.verify
def test_version():
    result = subprocess.run(
        [PKG, "--version"], capture_output=True, text=True, timeout=15, check=True,
    )
    # The renamed upstream executable still reports WTF in this release.
    assert f"v{VERSION}" in result.stdout


@pytest.mark.verify
def test_registration():
    assert_xvm_registered(PKG)


@pytest.mark.verify
@pytest.mark.skipif(
    not sys.platform.startswith("linux"),
    reason=(
        "the interactive TUI is only checked where this recipe patches the ELF. "
        "On macOS the release runs on the system libraries and the recipe's "
        "install hook does nothing platform-specific; the pty quit keystroke "
        "also does not terminate the macOS build, so a cross-platform PTY test "
        "would only measure a difference it is not asserting."
    ),
)
def test_local_dashboard_renders_and_quits(tmp_path):
    import fcntl
    import pty
    import struct
    import termios

    marker = "Local dashboard ready"
    textfile = tmp_path / "dashboard.txt"
    textfile.write_text(marker + "\n", encoding="utf-8")
    config = tmp_path / "config.yml"
    original = f"""wtf:
  exitMessage:
    display: false
  grid:
    columns: [60]
    rows: [10]
  mods:
    local_text:
      type: textfile
      title: Local-only dashboard
      enabled: true
      filePaths: ["{textfile.as_posix()}"]
      format: false
      refreshInterval: 3600
      position:
        top: 0
        left: 0
        height: 1
        width: 1
"""
    config.write_text(original, encoding="utf-8")
    home = tmp_path / "home"
    home.mkdir()
    env = {
        **os.environ,
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(home / "config"),
        "TERM": "xterm-256color",
    }
    env.pop("WTF_CONFIG", None)
    # Run the payload, not the subos shim. Under XLINGS_TEST_SUBOS the shim is
    # a symlink to the xlings client. Giving that client this test's throwaway
    # HOME makes it start a fresh home inside the pty instead of rendering the
    # dashboard; the read loop times out and the cleanup then waits on a child
    # that never leaves the pty. The payload is what `tessera --version` above
    # already exercises.
    from tests.lib.platform_utils import xpkgs_dir

    namespace = under_test(PKG, VERSION).split(":", 1)[0]
    executable = os.path.join(xpkgs_dir(), f"{namespace}-x-tessera", VERSION, PKG)
    assert os.path.isfile(executable), f"installed payload is missing: {executable}"
    pid, master = pty.fork()
    if pid == 0:
        try:
            fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 24, 80, 0, 0))
            os.execve(executable, [PKG, "--config", str(config)], env)
        finally:
            # execve only returns on failure; never fall back into pytest in
            # the child, where its traceback would hold this pty open.
            os._exit(127)

    output = bytearray()
    status = None
    rendered = False
    try:
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            if select.select([master], [], [], 0.1)[0]:
                try:
                    chunk = os.read(master, 65536)
                except OSError:
                    break
                if not chunk:
                    break
                output.extend(chunk)
                visible = re.sub(rb"\x1b\[[0-?]*[ -/]*[@-~]", b"", output)
                if marker.encode() in visible:
                    rendered = True
                    os.write(master, b"q")
                    break
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            waited, status = os.waitpid(pid, os.WNOHANG)
            if waited:
                break
            status = None
            time.sleep(0.05)
        assert rendered, output.decode("utf-8", errors="replace")
        assert status is not None, "dashboard did not quit after q"
        assert os.waitstatus_to_exitcode(status) == 0
        assert config.read_text(encoding="utf-8") == original
        assert not (home / "config" / "wtf" / "config.yml").exists()
    finally:
        if status is None:
            try:
                os.kill(pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            # Reap with the same bound the loops above use. An unbounded
            # waitpid is what turned one unrendered dashboard into a 60-minute
            # CI cancellation instead of a failure.
            deadline = time.monotonic() + 5
            while time.monotonic() < deadline:
                waited, _ = os.waitpid(pid, os.WNOHANG)
                if waited:
                    break
                time.sleep(0.05)
            else:
                pytest.fail("tessera did not exit after SIGKILL")
        os.close(master)
