"""Official fscan resources and a strictly offline CLI lifecycle smoke test."""
import os
from pathlib import Path
import shutil
import subprocess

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

RECIPE = Path(__file__).resolve().parents[2] / "pkgs/f/fscan.lua"
VERSION = "2.2.2"
EXE = "fscan.exe" if os.name == "nt" else "fscan"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(str(RECIPE))
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(str(RECIPE))
    assert meta.spec == "2"
    assert meta.programs == ["fscan"]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}


@pytest.mark.static
def test_official_resource_matrix():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    assert lua, "Lua is required for resource-table validation"
    result = subprocess.run(
        [lua, "-", str(RECIPE)], text=True, capture_output=True, check=True,
        timeout=10, input=r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
for platform, section in pairs(package.xpm) do
    assert(section.latest.ref == "2.2.2")
    local entry = section[section.latest.ref]
    for arch, hash in pairs(entry.sha256) do
        local url = section.source:gsub("%${version}", section.latest.ref)
        url = url:gsub("%${arch_alias}", assert(entry.arch_alias[arch]))
        print(platform .. "\t" .. arch .. "\t" .. url .. "\t" .. hash)
    end
end
''',
    )
    prefix = "https://github.com/shadow1ng/fscan/releases/download/v2.2.2/"
    expected = {
        ("linux", "x86_64"): ("fscan_2.2.2_linux_x64", "e5c645434b4fb3b9bfa8d7402e2e6e80189c9ec9533ebdc8620aaace686cd84c"),
        ("linux", "aarch64"): ("fscan_2.2.2_linux_arm64", "cfa5a78adc0b310811af11c0b9bdaaeda0d8443d271ad2c0b28b8b52064eb9fe"),
        ("macosx", "x86_64"): ("fscan_2.2.2_mac_x64", "674c6ead70c92bdbb18133eb1e58fde6c172c52d112c30a35dc73539cc38962d"),
        ("macosx", "aarch64"): ("fscan_2.2.2_mac_arm64", "eca58aa1c1fe7fc43e48478a907be40f1b8627c39674a0365c2aa67b83377418"),
        ("windows", "x86_64"): ("fscan_2.2.2_windows_x64.exe", "34973a25a3d67077fccd687a46bf6ad737ecac7ea6133a5993915901f193114a"),
    }
    actual = {}
    for line in result.stdout.splitlines():
        platform, arch, url, digest = line.split("\t")
        actual[platform, arch] = (url, digest)
    assert actual == {key: (prefix + name, digest) for key, (name, digest) in expected.items()}


@pytest.mark.isolation
def test_isolation():
    for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                  assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                  assert_uses_new_api):
        check(str(RECIPE))


def run_xlings(*args, cwd):
    client = Path(xlings_home()) / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    command = str(client) if client.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], cwd=cwd, capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=180)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


@pytest.mark.index
def test_register_and_search(tmp_path):
    run_xlings("config", "--add-xpkg", str(RECIPE), cwd=tmp_path)
    assert "fscan" in run_xlings("search", "fscan", cwd=tmp_path)


@pytest.mark.lifecycle
@pytest.mark.verify
def test_install_offline_help_and_remove(tmp_path):
    spec = under_test("fscan", os.environ.get("XLINGS_TEST_VERSION", VERSION))
    root = Path(xlings_home())
    subos = os.environ.get("XLINGS_TEST_SUBOS", "default")
    shim = root / "subos" / subos / "bin" / EXE
    payloads = root / "data" / "xpkgs"
    run_xlings("install", spec, "-y", cwd=tmp_path)
    try:
        assert shim.is_file(), "config must create the fscan shim"
        assert any(payloads.glob(f"*-x-fscan/*/{EXE}")), "the actual CLI payload is required"
        # -h takes a target host; --help is the supported, non-scanning flag.
        result = subprocess.run([str(shim), "--help"], cwd=tmp_path,
                                capture_output=True, text=True, encoding="utf-8",
                                errors="replace", timeout=15)
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert "Fscan " in output and "Usage of " in output, output
        assert "-h string" in output and "-p string" in output, output
        assert not list(tmp_path.iterdir()), "offline help must not create scan output"
    finally:
        run_xlings("remove", spec, "-y", cwd=tmp_path)
    assert not shim.exists(), "uninstall must remove the command route"
    assert not any(payloads.glob(f"*-x-fscan/*/{EXE}")), "uninstall must remove the payload"
