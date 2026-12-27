"""Tests for the rknn-runtime package -- Rockchip's NPU runtime, prebuilt, Linux aarch64."""
import glob
import hashlib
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
from tests.lib.platform_utils import current_arch, current_platform, project_root, xpkgs_dir

PKG = "airockchip:rknn-runtime"
PKG_FILE = "pkgs/r/rknn-runtime.lua"
VERSIONS = ("2.5.0", "2.3.2")
HEADERS = ("include/rknn_api.h", "include/rknn_custom_op.h",
           "include/rknn_matmul_api.h", "include/Float16.h")
# What a consumer reads, per version: 2.3.2 ships no librknnmrt.
FILES = {
    "2.5.0": ("lib/librknnrt.so", "lib/librknnmrt.so", *HEADERS, "LICENSE"),
    "2.3.2": ("lib/librknnrt.so", *HEADERS, "LICENSE"),
}

on_listed_host = pytest.mark.skipif(
    current_platform() != "linux" or current_arch() not in ("aarch64", "arm64"),
    reason="the recipe lists Linux aarch64")


@pytest.fixture(scope='module')
def meta():
    return parse_xpkg(PKG_FILE)


def _source() -> str:
    with open(os.path.join(project_root(), *PKG_FILE.split("/")), encoding="utf-8") as f:
        return f.read()


def _payload_dir(version: str) -> str:
    hits = glob.glob(os.path.join(xpkgs_dir(), "*-x-rknn-runtime", version))
    assert hits, f"no rknn-runtime {version} payload in the store ({xpkgs_dir()})"
    return hits[0]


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
    def test_every_file_is_the_producer_s_and_pinned(self):
        source = _source()
        commits = re.findall(r'commit = "([0-9a-f]{40})"', source)
        assert len(commits) == len(VERSIONS)
        for url in re.findall(r'url = "([^"]+)"', source):
            assert url.startswith("https://raw.githubusercontent.com/airockchip/rknn-toolkit2/"), url
            assert url.split("/")[5] in commits, f"{url} is not at a commit the file lists name"
        for line in re.findall(r'^\s+\{ "(?:lib|include|\.)", .*$', source, re.M):
            assert re.search(r'"[0-9a-f]{64}" \},$', line), f"no sha256: {line}"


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
    @on_listed_host
    @pytest.mark.parametrize("version", VERSIONS)
    def test_install(self, version):
        assert_install_succeeds(f"{PKG}@{version}", timeout=600)


class TestVerify:
    @pytest.mark.verify
    @on_listed_host
    @pytest.mark.parametrize("version", VERSIONS)
    def test_payload_files(self, version):
        root = _payload_dir(version)
        for rel in FILES[version]:
            assert os.path.isfile(os.path.join(root, *rel.split("/"))), f"{version}: missing {rel}"

    @pytest.mark.verify
    @on_listed_host
    def test_runtime_is_the_producer_s_bytes_before_relocation(self):
        # The headers are not rewritten by anything after install(), so they
        # still carry the digests the recipe states.
        root = _payload_dir("2.5.0")
        with open(os.path.join(root, "include", "rknn_api.h"), "rb") as f:
            digest = hashlib.sha256(f.read()).hexdigest()
        assert f'"{digest}"' in _source()

    @pytest.mark.verify
    @on_listed_host
    @pytest.mark.parametrize("version", VERSIONS)
    def test_libraries_resolve(self, version):
        root = _payload_dir(version)
        runtime = glob.glob(os.path.join(xpkgs_dir(), "*-x-gcc-runtime", "15.1.0", "lib64"))
        assert runtime, f"no gcc-runtime 15.1.0 payload in the store ({xpkgs_dir()})"
        env = dict(os.environ, LD_LIBRARY_PATH=runtime[0])
        result = subprocess.run(["ldd", os.path.join(root, "lib", "librknnrt.so")],
                                capture_output=True, text=True, timeout=60, env=env)
        assert result.returncode == 0, f"ldd failed: {result.stderr[:200]}"
        missing = [line.strip() for line in result.stdout.splitlines() if "not found" in line]
        assert not missing, f"{version}: {missing}"
