"""termscp: official portable resources, isolated lifecycle and offline SSH import."""
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import tomllib

import pytest

from tests.lib.assertions import (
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
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/t/termscp.lua"
VERSION = "1.2.3"
HASHES = {
    ("linux", "x86_64"): "aa8c2c4d2027d35df61ec48dccb7f786475c798890226c2e62700769c8d6586c",
    ("linux", "aarch64"): "7863bf6213c3e3f38b379012c98179a220c94a929dfcae684885b21788905f1c",
    ("macosx", "x86_64"): "51b2681c0dbba0735cd4f409fbed5a9f419803652aa2957cf169c18449b2bde0",
    ("windows", "x86_64"): "1e9b22ab4f64c7c7e8871a8b0843020ef25c3f7f564f7afd50c1d352000cf763",
}
TARGETS = {"linux": "unknown-linux-musl", "macosx": "apple-darwin", "windows": "pc-windows-msvc"}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.name == "termscp"
        assert meta.programs == ["termscp"]
        assert set(meta.platforms) == set(TARGETS)
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
        assert meta.has_xvm_enable

    @pytest.mark.static
    def test_verified_resources_and_update_matrix(self, meta):
        resources = meta.raw_content.split("    xpm = {", 1)[1].split("\nimport(", 1)[0]
        update = meta.raw_content.split("    extensions = {", 1)[1].split("    xpm = {", 1)[0]
        for host, target in TARGETS.items():
            block = resources.split(f"        {host} = {{", 1)[1].split("\n        },", 1)[0]
            actual = dict(re.findall(r'(x86_64|aarch64) = "([0-9a-f]{64})"', block))
            assert actual == {arch: digest for (system, arch), digest in HASHES.items() if system == host}
            assert f'["latest"] = {{ ref = "{VERSION}" }}' in block
            extension = "zip" if host == "windows" else "tar.gz"
            assert f"termscp-v${{version}}-${{arch}}-{target}.{extension}" in block
            for (system, arch) in HASHES:
                if system == host:
                    assert f"termscp-${{tag}}-{arch}-{target}.{extension}" in update
        assert update.count("https://github.com/veeso/termscp/releases/download/") == len(HASHES)
        assert 'deps = { runtime = {"xim:vcruntime"} }' in resources
        assert "xlings-res" not in resources


class TestIsolation:
    @pytest.mark.isolation
    def test_portable_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        allowed = {"xim.pkgindex.payload", "xim.pkgindex.shell"}
        assert all(name.startswith("xim.libxpkg.") or name in allowed for name in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", meta.raw_content)
        assert "return payload.present(required_files())" in meta.raw_content
        assert "return payload.require(files)" in meta.raw_content
        assert 'fs.files(crt .. "/bin")' in meta.raw_content
        assert '#runtime_files > 0' in meta.raw_content
        assert 'xvm.add("termscp", { bindir = pkginfo.install_dir() })' in meta.raw_content
        assert 'xvm.remove("termscp")' in meta.raw_content


def _run(argv, env, timeout=240):
    result = subprocess.run([str(arg) for arg in argv], cwd=ROOT, env=env,
                            capture_output=True, text=True, timeout=timeout)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "[error]" not in result.stdout.lower(), result.stdout + result.stderr
    return result


def _package(env, version=""):
    local = Path(env["XLINGS_HOME"]) / "data/xim-pkgindex-local" / PKG_FILE
    name = ("local:" if local.is_file() else "xim:") + "termscp"
    return name + ("@" + version if version else "")


@pytest.fixture(scope="module")
def sandbox(tmp_path_factory):
    manager = shutil.which("xlings")
    assert manager, "xlings is required for index/lifecycle tests"
    root = tmp_path_factory.mktemp("termscp-isolated")
    home, xhome = root / "home", root / "xlings"
    home.mkdir()
    (xhome / "bin").mkdir(parents=True)
    executable = xhome / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    place_client(executable.parent.parent)
    bindir = xhome / "subos/default/bin"
    env = {
        **os.environ, "HOME": str(home), "USERPROFILE": str(home),
        "APPDATA": str(root / "appdata"), "LOCALAPPDATA": str(root / "localappdata"),
        "XLINGS_HOME": str(xhome), "XLINGS_ACTIVE_SUBOS": "default",
        "XLINGS_BIN": str(bindir), "XLINGS_SUBOS_LIBS": str(bindir.parent / "lib"),
        "XLINGS_SUBOS_LIB": str(bindir.parent / "lib"),
        "XDG_CONFIG_HOME": str(root / "config"), "XDG_CACHE_HOME": str(root / "cache"),
        "XDG_DATA_HOME": str(root / "data"), "XDG_STATE_HOME": str(root / "state"),
        "BASH_ENV": os.devnull, "PATH": str(bindir) + os.pathsep + os.environ["PATH"],
    }
    try:
        _run([executable, "self", "init", "--agent"], env)
        _run([executable, "config", "--mirror", "GLOBAL", "--agent"], env)
        _run([executable, "update", "--yes", "--agent"], env)
        # Ensure local helper imports execute real code, never permissive stubs.
        shutil.copytree(ROOT / "libs", xhome / "data/xim-pkgindex/libs", dirs_exist_ok=True)
        _run([executable, "config", "--add-xpkg", ROOT / PKG_FILE, "--agent"], env)
        if archives := os.environ.get("XLINGS_TEST_ARCHIVES"):
            host = {"linux": "linux", "darwin": "macosx", "win32": "windows"}[sys.platform]
            arch = {"amd64": "x86_64", "x86_64": "x86_64", "arm64": "aarch64",
                    "aarch64": "aarch64"}[platform.machine().lower()]
            extension = "zip" if host == "windows" else "tar.gz"
            source = Path(archives) / f"termscp-v{VERSION}-{arch}-{TARGETS[host]}.{extension}"
            assert hashlib.sha256(source.read_bytes()).hexdigest() == HASHES[host, arch]
            runtime = xhome / "data/runtimedir"
            runtime.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, runtime / source.name)
        yield executable, env, bindir
    finally:
        if os.name == "nt":
            _run(["powershell", "-NoProfile", "-NonInteractive", "-Command",
                  "$ErrorActionPreference = 'Stop'; Get-Process | "
                  "Where-Object { $_.Path -eq $env:XLINGS_TEST_ENTRY } | Wait-Process -Timeout 15"],
                 {**env, "XLINGS_TEST_ENTRY": str(executable)}, timeout=30)
        shutil.rmtree(root)


@pytest.fixture(scope="module")
def installed(sandbox):
    executable, env, bindir = sandbox
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    binary = bindir / ("termscp.exe" if os.name == "nt" else "termscp")
    store = Path(env["XLINGS_HOME"]) / "data/xpkgs"
    try:
        _run([executable, "install", _package(env, version), "--subos", "default", "-u", "--yes", "--agent"], env)
        assert binary.is_file(), "installation did not create the actual termscp shim"
        payloads = list(store.glob(f"*-x-termscp/{version}"))
        assert len(payloads) == 1
        payload = payloads[0] / binary.name
        assert payload.is_file() and payload.stat().st_size > 1_000_000
        if os.name == "nt":
            assert (payloads[0] / "vcruntime140.dll").is_file()
        assert version in _run([payload, "--version"], env).stdout
        yield binary, env
    finally:
        _run([executable, "remove", _package(env), "--subos", "default", "--yes", "--agent"], env)
        assert not binary.exists(), "uninstall left a termscp shim behind"
        assert not list(store.glob(f"*-x-termscp/{version}/termscp*")), "uninstall left the executable payload behind"
        registry = Path(env["XLINGS_HOME"]) / "subos/default/.xlings.json"
        if registry.is_file():
            assert "termscp" not in (json.loads(registry.read_text()).get("workspace") or {})


class TestIndex:
    @pytest.mark.index
    def test_registration_and_search(self, sandbox):
        executable, env, _ = sandbox
        assert _package(env) in _run([executable, "search", "termscp", "--agent"], env).stdout


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_is_idempotent(self, installed, sandbox):
        binary, env = installed
        executable, _, _ = sandbox
        assert os.access(binary, os.X_OK)
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        result = _run([executable, "install", _package(env, version), "--subos", "default", "--yes", "--agent"], env)
        assert "already installed" in result.stdout.lower()
        assert "termscp" in _run([executable, "list", "termscp", "--agent"], env).stdout


class TestVerify:
    @pytest.mark.verify
    def test_shim_version_and_help(self, installed):
        binary, env = installed
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in _run([binary, "--version"], env).stdout
        output = _run([binary, "--help"], env).stdout
        assert all(word in output for word in ("import-ssh-hosts", "--wno-keyring", "Sftp", "theme"))

    @pytest.mark.verify
    def test_invalid_tick_value_rejected_offline(self, installed):
        binary, env = installed
        result = subprocess.run([str(binary), "--ticks", "not-an-integer"], env=env,
                                capture_output=True, text=True, timeout=15)
        assert result.returncode != 0
        assert "Error parsing option '--ticks'" in result.stderr
        assert "not-an-integer" in result.stderr

    @pytest.mark.verify
    @pytest.mark.skipif(os.name == "nt", reason="Upstream Windows Known Folder config lookup ignores temporary HOME/USERPROFILE")
    def test_offline_explicit_ssh_config_import(self, installed, tmp_path):
        binary, env = installed
        config = tmp_path / "ssh-config"
        config.write_text("Host isolated-local-file\n    HostName 127.0.0.1\n    User offline-user\n    Port 2222\n")
        output = _run([binary, "--wno-keyring", "import-ssh-hosts", config], env).stdout
        assert "SSH hosts have been successfully imported!" in output
        root = Path(env["HOME"]).parent
        bookmarks = list(root.rglob("bookmarks.toml"))
        assert len(bookmarks) == 1
        imported = tomllib.loads(bookmarks[0].read_text())["bookmarks"]["isolated-local-file"]
        assert imported == {"protocol": "SFTP", "address": "127.0.0.1", "port": 2222, "username": "offline-user"}
        assert config.read_text().startswith("Host isolated-local-file\n")
