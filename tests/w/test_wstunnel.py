"""Official wstunnel resources, isolated lifecycle and offline CLI verification."""
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys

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
)
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/w/wstunnel.lua"
VERSION = "11.1.0"
HASHES = {
    ("linux", "x86_64"): "512edf4e7bb64fc133522220123514868fae75b5bae4124b53e396787276aa23",
    ("linux", "aarch64"): "148895f957a68be39e2b65d28c5f2065b9c58c4a0cfd48c560b2b3267f398464",
    ("macosx", "x86_64"): "68bf470b58f6cb7d3dcd96deb42fb5676b8810ef7751a53f7d9e3f8178a1d085",
    ("macosx", "aarch64"): "87fc0d68563248729c8c45359e5a7501041990145850c43c23a96e51656c2880",
    ("windows", "x86_64"): "b271d076fbba92fe3d8c9b7612bf17f4ac905d68614a6c40debd73107883d75e",
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.name == "wstunnel"
        assert meta.programs == ["wstunnel"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
        assert meta.has_xvm_enable
        assert 'licenses = {"BSD-3-Clause"}' in meta.raw_content

    @pytest.mark.static
    def test_release_hashes_and_latest(self, meta):
        xpm = meta.raw_content.split("    xpm = {", 1)[1].split('\nimport(', 1)[0]
        for host in ("linux", "macosx", "windows"):
            block = xpm.split(f"        {host} = {{", 1)[1].split("\n        },", 1)[0]
            actual = dict(re.findall(r'(x86_64|aarch64) = "([0-9a-f]{64})"', block))
            assert actual == {arch: digest for (os_name, arch), digest in HASHES.items() if os_name == host}
            assert f'["latest"] = {{ ref = "{VERSION}" }}' in block
            assert f'["{VERSION}"]' in block
            asset_os = "darwin" if host == "macosx" else host
            assert f"wstunnel_${{version}}_{asset_os}_" in block
            if host != "windows":
                assert 'arch_alias = { x86_64 = "amd64", aarch64 = "arm64" }' in block
        assert 'deps = { runtime = {"xim:vcruntime"} }' in xpm
        assert "xlings-res" not in xpm

    @pytest.mark.static
    def test_payload_and_windows_runtime(self, meta):
        source = meta.raw_content
        assert '"LICENSE", "README.md"' in source
        assert "return payload.present(required_files())" in source
        assert "return payload.require(files)" in source
        assert 'pkginfo.dep_install_dir("xim:vcruntime")' in source
        assert "runtime provider file is missing" in source
        assert "\\\\System32\\\\tar.exe" in source
        assert 'xvm.add("wstunnel", { bindir = pkginfo.install_dir() })' in source
        assert 'xvm.remove("wstunnel")' in source


class TestIsolation:
    @pytest.mark.isolation
    def test_portable_hooks(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        approved = {"xim.pkgindex.payload", "xim.pkgindex.shell", "xim.pkgindex.winpath"}
        assert all(name.startswith("xim.libxpkg.") or name in approved for name in meta.imports)
        assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|try\s*\{)", meta.raw_content)


def _run(argv, env, timeout=240):
    result = subprocess.run(
        [str(arg) for arg in argv], cwd=ROOT, env=env,
        capture_output=True, text=True, timeout=timeout,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert "[error]" not in result.stdout.lower(), result.stdout + result.stderr
    return result


def _package(env, version=""):
    local = Path(env["XLINGS_HOME"]) / "data/xim-pkgindex-local" / PKG_FILE
    name = ("local:" if local.is_file() else "xim:") + "wstunnel"
    return name + ("@" + version if version else "")


@pytest.fixture(scope="module")
def sandbox(tmp_path_factory):
    manager = shutil.which("xlings")
    assert manager, "xlings is required for index/lifecycle tests"
    root = tmp_path_factory.mktemp("wstunnel-isolated")
    home, xhome = root / "home", root / "xlings"
    home.mkdir()
    (xhome / "bin").mkdir(parents=True)
    executable = xhome / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    place_client(executable.parent.parent)
    bindir = xhome / "subos/default/bin"
    env = {
        **os.environ, "HOME": str(home), "USERPROFILE": str(home),
        "XLINGS_HOME": str(xhome), "XLINGS_ACTIVE_SUBOS": "default",
        "XLINGS_BIN": str(bindir), "XLINGS_SUBOS_LIBS": str(bindir.parent / "lib"),
        "XLINGS_SUBOS_LIB": str(bindir.parent / "lib"),
        "XDG_CONFIG_HOME": str(root / "config"), "XDG_CACHE_HOME": str(root / "cache"),
        "XDG_DATA_HOME": str(root / "data"), "XDG_STATE_HOME": str(root / "state"),
        "BASH_ENV": os.devnull, "PATH": str(bindir) + os.pathsep + os.environ["PATH"],
        # Upstream clap treats NO_COLOR as a boolean, not the conventional "1".
        "NO_COLOR": "true",
    }
    try:
        _run([executable, "self", "init", "--agent"], env)
        _run([executable, "config", "--mirror", "GLOBAL", "--agent"], env)
        _run([executable, "update", "--yes", "--agent"], env)
        # Local helpers must resolve to the real index, not permissive stubs.
        shutil.copytree(ROOT / "libs", xhome / "data/xim-pkgindex/libs", dirs_exist_ok=True)
        _run([executable, "config", "--add-xpkg", ROOT / PKG_FILE, "--agent"], env)
        if archives := os.environ.get("XLINGS_TEST_ARCHIVES"):
            host = {"linux": "linux", "darwin": "macosx", "win32": "windows"}[sys.platform]
            arch = {"amd64": "x86_64", "x86_64": "x86_64", "arm64": "aarch64",
                    "aarch64": "aarch64"}[platform.machine().lower()]
            asset_os = "darwin" if host == "macosx" else host
            asset_arch = {"x86_64": "amd64", "aarch64": "arm64"}[arch]
            source = Path(archives) / f"wstunnel_{VERSION}_{asset_os}_{asset_arch}.tar.gz"
            assert hashlib.sha256(source.read_bytes()).hexdigest() == HASHES[host, arch]
            runtime = xhome / "data/runtimedir"
            runtime.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, runtime / source.name)
        yield executable, env, bindir
    finally:
        if os.name == "nt":
            # The shim dispatcher can briefly outlive its completed payload.
            # Join only this sandbox's entry processes before deleting the EXE.
            _run(["powershell", "-NoProfile", "-NonInteractive", "-Command",
                  "$ErrorActionPreference = 'Stop'; Get-Process | "
                  "Where-Object { $_.Path -eq $env:XLINGS_TEST_ENTRY } | "
                  "Wait-Process -Timeout 15"],
                 {**env, "XLINGS_TEST_ENTRY": str(executable)}, timeout=30)
        shutil.rmtree(root)


@pytest.fixture(scope="module")
def installed(sandbox):
    executable, env, bindir = sandbox
    version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
    binary = bindir / ("wstunnel.exe" if os.name == "nt" else "wstunnel")
    store = Path(env["XLINGS_HOME"]) / "data/xpkgs"
    try:
        _run([executable, "install", _package(env, version), "--subos", "default", "-u", "--yes", "--agent"], env)
        assert binary.is_file(), "installation did not create the actual wstunnel shim"
        payloads = list(store.glob(f"*-x-wstunnel/{version}"))
        assert len(payloads) == 1
        for filename in (binary.name, "LICENSE", "README.md"):
            assert (payloads[0] / filename).is_file(), f"missing payload: {filename}"
        if os.name == "nt":
            assert (payloads[0] / "vcruntime140.dll").is_file()
        yield binary, env
    finally:
        _run([executable, "remove", _package(env), "--subos", "default", "--yes", "--agent"], env)
        assert not binary.exists(), "uninstall left a wstunnel shim behind"
        assert not list(store.glob(f"*-x-wstunnel/{version}/wstunnel*")), "uninstall left the executable payload behind"
        registry = Path(env["XLINGS_HOME"]) / "subos/default/.xlings.json"
        if registry.is_file():
            assert "wstunnel" not in (json.loads(registry.read_text()).get("workspace") or {})


class TestIndex:
    @pytest.mark.index
    def test_registration_and_search(self, sandbox):
        executable, env, _ = sandbox
        assert _package(env) in _run([executable, "search", "wstunnel", "--agent"], env).stdout


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install_is_idempotent(self, installed, sandbox):
        binary, env = installed
        executable, _, _ = sandbox
        assert os.access(binary, os.X_OK)
        version = os.environ.get("XLINGS_TEST_VERSION", VERSION)
        result = _run([executable, "install", _package(env, version), "--subos", "default", "--yes", "--agent"], env)
        assert "already installed" in result.stdout.lower()
        assert "wstunnel" in _run([executable, "list", "wstunnel", "--agent"], env).stdout


class TestVerify:
    @pytest.mark.verify
    def test_actual_shim_version(self, installed):
        binary, env = installed
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in _run([binary, "--version"], env).stdout

    @pytest.mark.verify
    @pytest.mark.parametrize("command,expected", [
        ([], ("client", "server")),
        (["client"], ("--local-to-remote", "--remote-to-local")),
        (["server"], ("--restrict-to", "--restrict-config")),
    ])
    def test_offline_subcommand_help(self, installed, command, expected):
        binary, env = installed
        output = _run([binary, *command, "--help"], env).stdout
        assert all(token in output for token in expected)

    @pytest.mark.verify
    @pytest.mark.parametrize("command", ["client", "server"])
    def test_missing_endpoint_rejected_without_network(self, installed, command):
        binary, env = installed
        result = subprocess.run(
            [str(binary), command], cwd=ROOT, env=env,
            capture_output=True, text=True, timeout=15,
        )
        assert result.returncode != 0
        assert "required" in result.stderr.lower()
        assert "Usage:" in result.stderr
