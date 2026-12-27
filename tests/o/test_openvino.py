"""Tests for the openvino package -- the official OpenVINO runtime toolkit."""
import glob
import os
import re
import subprocess

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
)
from tests.lib.platform_utils import current_platform, under_test, xpkgs_dir

PKG = "openvino"
PKG_FILE = "pkgs/o/openvino.lua"
VERSION = "2026.5.1"
# The files a consumer of the payload reads, per platform the recipe lists.
FILES = {
    "linux": (
        "runtime/include/openvino/openvino.hpp",
        "runtime/lib/intel64/libopenvino.so",
        "runtime/lib/intel64/libtbb.so.12",
        "runtime/lib/intel64/libopenvino_ir_frontend.so",
        "docs/licensing/LICENSE",
    ),
    "windows": (
        "runtime/include/openvino/openvino.hpp",
        "runtime/lib/intel64/Release/openvino.lib",
        "runtime/bin/intel64/Release/openvino.dll",
        "runtime/3rdparty/tbb/bin/tbb12.dll",
        "docs/licensing/LICENSE",
    ),
}

on_listed_platform = pytest.mark.skipif(
    current_platform() not in FILES, reason=f"the recipe lists {sorted(FILES)}")


@pytest.fixture(scope='module')
def meta():
    return parse_xpkg(PKG_FILE)


def _payload_dir() -> str:
    for ns in ("xim", "local"):
        hits = glob.glob(os.path.join(xpkgs_dir(), f"{ns}-x-{PKG}", VERSION))
        if hits:
            return hits[0]
    pytest.fail(f"no {PKG} {VERSION} payload in the store ({xpkgs_dir()})")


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
    def test_every_resource_is_checksummed(self, meta):
        xpm = meta.raw_content.split("    xpm = {", 1)[1].split("\nimport(", 1)[0]
        resources = re.findall(r"^\s+url = ", xpm, re.M)
        sums = re.findall(r'sha256 = "[0-9a-f]{64}"', xpm)
        assert resources, "the recipe names no download"
        assert len(sums) == len(resources), f"{len(resources)} downloads, {len(sums)} sha256"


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
    @on_listed_platform
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=1200)


class TestVerify:
    @pytest.mark.verify
    @on_listed_platform
    def test_payload_files(self):
        root = _payload_dir()
        for rel in FILES[current_platform()]:
            assert os.path.isfile(os.path.join(root, *rel.split("/"))), f"missing {rel}"

    @pytest.mark.verify
    @pytest.mark.skipif(current_platform() != "linux", reason="ldd on Linux")
    def test_libraries_resolve(self):
        root = _payload_dir()
        # The payload leaves libstdc++ and libgcc_s to the program that loads
        # it. `ldd` on a library alone finds them only when its loader searches
        # a directory that has them (the `ldd` of xim:glibc does not search the
        # host's), so it is given those of the declared xim:gcc-runtime.
        runtime = glob.glob(os.path.join(xpkgs_dir(), "*-x-gcc-runtime", "15.1.0", "lib64"))
        assert runtime, f"no gcc-runtime 15.1.0 payload in the store ({xpkgs_dir()})"
        env = dict(os.environ, LD_LIBRARY_PATH=runtime[0])
        for rel in ('runtime/lib/intel64/libopenvino.so', 'runtime/lib/intel64/libopenvino_intel_cpu_plugin.so'):
            result = subprocess.run(["ldd", os.path.join(root, *rel.split("/"))],
                                    capture_output=True, text=True, timeout=60, env=env)
            assert result.returncode == 0, f"ldd {rel} failed: {result.stderr[:200]}"
            missing = [line.strip() for line in result.stdout.splitlines() if "not found" in line]
            assert not missing, f"{rel}: {missing}"
