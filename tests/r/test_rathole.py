"""rathole release resources, isolated routing, and bounded loopback forwarding."""
import os
from pathlib import Path
import re
import shutil
import socket
import socketserver
import subprocess
import threading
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
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "rathole"
VERSION = "0.5.0"
PKG_FILE = "pkgs/r/rathole.lua"
ROOT = Path(__file__).resolve().parents[2]
TARGETS = {
    ("linux", "x86_64"): "x86_64-unknown-linux-gnu",
    ("linux", "aarch64"): "aarch64-unknown-linux-musl",
    ("macosx", "x86_64"): "x86_64-apple-darwin",
    ("windows", "x86_64"): "x86_64-pc-windows-msvc",
}


def isolated_home():
    home = os.environ.get("XLINGS_HOME")
    assert home, "Native checks require an explicit throwaway XLINGS_HOME"
    return Path(home)


def run_xlings(*args):
    name = "xlings.exe" if os.name == "nt" else "xlings"
    command = isolated_home() / "bin" / name
    assert command.is_file(), f"Bootstrap isolated client first: {command}"
    result = subprocess.run([str(command), *args, "--agent"], capture_output=True,
                            text=True, encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def executable():
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        command = isolated_home() / "subos" / name / "bin" / ("rathole.exe" if os.name == "nt" else PKG)
        if command.is_file():
            return str(command)
    pytest.fail("Installed rathole shim is missing from the isolated home")


def payload_binary():
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    roots = list((isolated_home() / "data" / "xpkgs").glob(f"*-x-rathole/{version}"))
    assert len(roots) == 1, roots
    return roots[0] / ("rathole.exe" if os.name == "nt" else PKG)


@pytest.mark.static
class TestStatic:
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall

    def test_complete_official_resources(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua is required to validate V2 resource declarations"
        script = r'''
function import() end
assert(loadfile(arg[1]))()
assert(package.licenses[1] == "Apache-2.0")
local update = package.extensions.autoupdate
assert(update.source == "https://github.com/rathole-org/rathole/releases")
for _, platform in ipairs({"linux", "macosx", "windows"}) do
    local p = package.xpm[platform]
    local version = p.latest.ref
    local entry = p[version]
    for _, arch in ipairs(package.archs) do
        local resource = entry[arch] or entry
        local hash = resource.sha256
        if type(hash) == "table" then hash = hash[arch] end
        local template = update.resources.GLOBAL.url[platform][arch]
        assert((hash ~= nil) == (template ~= nil))
        if hash then
            local url = resource.url or p.source
            url = url:gsub("%${version}", version):gsub("%${arch}", arch)
            assert(url == template:gsub("%${tag}", "v" .. version))
            print(platform .. "\t" .. arch .. "\t" .. version .. "\t" .. url .. "\t" .. hash)
        end
    end
end
'''
        result = subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=script,
                                capture_output=True, text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        actual = {}
        for line in result.stdout.splitlines():
            platform, arch, version, url, digest = line.split("\t")
            assert version == VERSION
            assert re.fullmatch(r"[0-9a-f]{64}", digest)
            actual[platform, arch] = url
        assert actual == {
            target: f"https://github.com/rathole-org/rathole/releases/download/v{VERSION}/rathole-{triple}.zip"
            for target, triple in TARGETS.items()
        }


@pytest.mark.isolation
class TestIsolation:
    @pytest.mark.parametrize("check", [assert_no_exec_xvm, assert_no_bashrc_modification,
                                      assert_no_direct_path_modification,
                                      assert_no_direct_pkg_manager, assert_uses_new_api])
    def test_subos_compliance(self, check):
        check(PKG_FILE)

    def test_runtime_api_boundary(self):
        source = (ROOT / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^\"]+)"\)', source)) == {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
            "xim.pkgindex.payload", "xim.pkgindex.shell",
        }
        assert not re.search(r'\b(?:path\.|os\.(?:host|curdir|execv)\(|is_host\(|raise\()', source)
        assert not re.search(r'\b(?:LD_LIBRARY_PATH|XLINGS_PROGRAM_LIBPATH|XLINGS_EXTRA_LIBPATH)\b', source)


@pytest.mark.index
class TestIndex:
    def test_register_and_search(self):
        run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
        assert PKG in run_xlings("search", under_test(PKG))


@pytest.mark.lifecycle
class TestLifecycle:
    def test_install(self):
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        run_xlings("install", under_test(PKG, version), "--yes")
        assert Path(executable()).is_file()


@pytest.mark.verify
class TestVerify:
    def test_version(self):
        result = subprocess.run([executable(), "--version"], capture_output=True,
                                text=True, timeout=15)
        assert result.returncode == 0, result.stdout + result.stderr
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in result.stdout

    def test_installed_payload(self):
        binary = payload_binary()
        with binary.open("rb") as stream:
            header = stream.read(512)
        assert header.startswith((b"\x7fELF", b"MZ", b"\xcf\xfa\xed\xfe"))
        if header.startswith(b"\x7fELF"):
            assert b"UPX!" not in header, "Packed ELF must be unpacked before relocation"
        if os.name == "nt":
            assert (binary.parent / "vcruntime140.dll").is_file()

    def test_loopback_forwarding(self, tmp_path):
        message = b"rathole-isolated-forwarding\n"

        class Echo(socketserver.StreamRequestHandler):
            def handle(self):
                self.request.settimeout(2)
                self.wfile.write(self.rfile.readline(1024))

        processes = []
        # Own the native processes directly: terminating a Windows xlings shim
        # only terminates its waiting parent, leaving the actual server alive.
        # The separate version test above exercises the installed shim.
        command = str(payload_binary())
        with socketserver.ThreadingTCPServer(("127.0.0.1", 0), Echo) as echo:
            echo.daemon_threads = True
            thread = threading.Thread(target=echo.serve_forever, daemon=True)
            thread.start()
            # Reserve distinct ephemeral ports until their configurations are ready.
            with socket.socket() as control, socket.socket() as forwarded:
                control.bind(("127.0.0.1", 0))
                forwarded.bind(("127.0.0.1", 0))
                control_addr = f"127.0.0.1:{control.getsockname()[1]}"
                forwarded_port = forwarded.getsockname()[1]
                server = tmp_path / "server.toml"
                client = tmp_path / "client.toml"
                server.write_text(
                    f'[server]\nbind_addr = "{control_addr}"\n'
                    '[server.services.echo]\ntoken = "temporary-loopback-only"\n'
                    f'bind_addr = "127.0.0.1:{forwarded_port}"\n')
                client.write_text(
                    f'[client]\nremote_addr = "{control_addr}"\nretry_interval = 1\n'
                    '[client.services.echo]\ntoken = "temporary-loopback-only"\n'
                    f'local_addr = "127.0.0.1:{echo.server_address[1]}"\n')
            try:
                with (tmp_path / "rathole.log").open("w+") as log:
                    try:
                        for config in (server, client):
                            processes.append(subprocess.Popen(
                                [command, str(config)], cwd=tmp_path,
                                stdout=log, stderr=subprocess.STDOUT))
                        deadline = time.monotonic() + 12
                        forwarded_message = b""
                        while time.monotonic() < deadline:
                            if any(process.poll() is not None for process in processes):
                                break
                            try:
                                with socket.create_connection(("127.0.0.1", forwarded_port), timeout=1) as connection:
                                    connection.settimeout(1)
                                    connection.sendall(message)
                                    chunks = bytearray()
                                    while len(chunks) < len(message):
                                        chunk = connection.recv(len(message) - len(chunks))
                                        if not chunk:
                                            break
                                        chunks.extend(chunk)
                                    forwarded_message = bytes(chunks)
                                    if forwarded_message == message:
                                        break
                            except OSError:
                                pass
                            time.sleep(0.1)
                        log.seek(0)
                        assert forwarded_message == message, log.read()
                    finally:
                        for process in processes:
                            if process.poll() is None:
                                process.terminate()
                        for process in processes:
                            try:
                                process.wait(timeout=3)
                            except subprocess.TimeoutExpired:
                                process.kill()
                                process.wait(timeout=3)
            finally:
                echo.shutdown()
                thread.join(timeout=3)
