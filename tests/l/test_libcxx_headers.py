"""Tests for libcxx-headers: the host-independent libc++ headers and std-module text
package (23.1.3, one archive for every platform and architecture)."""
import glob
import os
import re
import shutil
import subprocess
import tempfile

import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds, assert_uninstall_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, xpkgs_dir

PKG = "libcxx-headers"
PKG_FILE = "pkgs/l/libcxx-headers.lua"
SHA_23 = "9158458a5f5b0ed3cfd93eef69255b6a58da3f2fd3bd868f40eb091cc35f7376"
SHA_22 = "e3e33e3d8b991810f0645221241a6ae55023bd8da10bb5febcd98098cc8d8982"


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope="module")
def text():
    return open(PKG_FILE, encoding="utf-8").read()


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
    def test_latest_is_23_1_3_on_all_three_platforms(self, text):
        assert text.count('["latest"] = { ref = "23.1.3" }') == 3
        assert '["latest"] = { ref = "22.1.8" }' not in text

    @pytest.mark.static
    def test_one_archive_same_digest_for_every_platform_and_arch(self, text):
        # 23.1.3: linux has both arches; macosx/windows one digest; all equal.
        assert text.count(SHA_23) == 4, "23.1.3 must carry the same sha on every platform/arch"
        assert text.count(SHA_22) == 4, "published 22.1.8 entry must stay unchanged"
        assert text.count("libcxx-headers-${version}.tar.xz") >= 2
        assert "https://github.com/xlings-res/libcxx-headers/releases/download/23.1.3/libcxx-headers-23.1.3.tar.xz" not in text  # template form
        assert "libcxx-headers/releases/download/${version}/libcxx-headers-${version}.tar.xz" in text

    @pytest.mark.static
    def test_no_ci_block_and_no_programs(self, text):
        assert not re.search(r"^\s*ci\s*=", text, re.M)
        assert not re.search(r"^\s*programs\s*=", text, re.M)

    @pytest.mark.static
    def test_install_asserts_both_halves_and_module_sources(self, text):
        for path in (
            "include/c++/v1/algorithm",
            "share/libc++/v1/std/array.inc",
            "share/libc++/v1/std/cstdio.inc",
            "share/libc++/v1/std.cppm",
            "share/libc++/v1/std.compat.cppm",
            "share/libc++/v1/std.compat/cassert.inc",
        ):
            assert path in text, f"install() does not assert {path}"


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
        assert_install_succeeds(PKG)


def _payload():
    dirs = sorted(glob.glob(os.path.join(xpkgs_dir(), "*-x-libcxx-headers", "23.1.3")))
    if not dirs:
        pytest.skip("libcxx-headers 23.1.3 is not installed in this home")
    return dirs[-1]


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_payload_layout_is_the_d4_layout_and_text_only(self):
        root = _payload()
        for rel in (
            "include/c++/v1/algorithm",
            "include/c++/v1/vector",
            "share/libc++/v1/std.cppm",
            "share/libc++/v1/std.compat.cppm",
            "share/libc++/v1/std/array.inc",
            "share/libc++/v1/std/cstdio.inc",
            "share/libc++/v1/std.compat/cstdio.inc",
        ):
            assert os.path.isfile(os.path.join(root, rel)), f"payload lacks {rel}"
        assert not any("__config_site" == os.path.basename(p)
                       for d, _, fs in os.walk(os.path.join(root, "include", "c++", "v1"))
                       for p in [os.path.join(d, f) for f in fs])
        for d, _, fs in os.walk(root):
            for f in fs:
                with open(os.path.join(d, f), "rb") as fh:
                    data = fh.read()
                assert b"\x00" not in data, f"non-text file in libcxx-headers: {f}"

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_headers_compile_through_isystem(self):
        clang = shutil.which("clang++") or shutil.which("clang++-18") or shutil.which("clang++-17")
        if not clang:
            pytest.skip("no host clang++ to compile against the headers")
        version_text = subprocess.run([clang, "--version"], capture_output=True, text=True, check=True).stdout
        match = re.search(r"clang version (\d+)", version_text)
        if not match or int(match.group(1)) < 21:
            pytest.skip(f"host {clang} is older than libc++ 23's supported Clang 21+: {version_text.splitlines()[0]}")
        root = _payload()
        with tempfile.TemporaryDirectory() as td:
            cfg = os.path.join(td, "c++", "v1")
            os.makedirs(cfg)
            with open(os.path.join(cfg, "__config_site"), "w") as f:
                f.write("#ifndef _LIBCPP___CONFIG_SITE\n#define _LIBCPP___CONFIG_SITE\n"
                        "#define _LIBCPP_ABI_VERSION 1\n#define _LIBCPP_ABI_NAMESPACE __1\n"
                        "#define _LIBCPP_ABI_FORCE_ITANIUM 0\n#define _LIBCPP_ABI_FORCE_MICROSOFT 0\n"
                        "#define _LIBCPP_HAS_THREADS 1\n#define _LIBCPP_HAS_MONOTONIC_CLOCK 1\n"
                        "#define _LIBCPP_HAS_FILESYSTEM 1\n#define _LIBCPP_HAS_LOCALIZATION 1\n"
                        "#define _LIBCPP_HAS_RANDOM_DEVICE 1\n#define _LIBCPP_HAS_TIME_ZONE_DATABASE 1\n"
                        "#define _LIBCPP_HAS_WIDE_CHARACTERS 1\n#define _LIBCPP_HAS_UNICODE 1\n"
                        "#define _LIBCPP_HARDENING_MODE_DEFAULT 2\n"
                        "#define _LIBCPP_ASSERTION_SEMANTIC_DEFAULT 2\n"
                        "#define _LIBCPP_HAS_MUSL_LIBC 0\n#define _LIBCPP_HAS_THREAD_API_PTHREAD 1\n"
                        "#define _LIBCPP_HAS_THREAD_API_EXTERNAL 0\n#define _LIBCPP_HAS_THREAD_API_WIN32 0\n"
                        "#define _LIBCPP_HAS_THREAD_API_C11 0\n#define _LIBCPP_HAS_VENDOR_AVAILABILITY_ANNOTATIONS 0\n"
                        "#define _LIBCPP_INSTRUMENTED_WITH_ASAN 0\n#define _LIBCPP_LIBC_PICOLIBC 0\n"
                        "#define _LIBCPP_LIBC_NEWLIB 0\n#define _LIBCPP_LIBC_LLVM_LIBC 0\n"
                        "#endif\n")
            src = os.path.join(td, "t.cpp")
            with open(src, "w") as f:
                f.write("#include <vector>\n#include <algorithm>\nint main(){std::vector<int> v{1,2}; std::remove(v.begin(), v.end(), 1); return 0;}\n")
            r = subprocess.run([clang, "-std=c++23", "-fsyntax-only", "-nostdinc++",
                                "-isystem", cfg, "-isystem", os.path.join(root, "include", "c++", "v1"), src],
                               capture_output=True, text=True, timeout=120)
            assert r.returncode == 0, r.stderr[-1000:]


class TestUninstall:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_uninstall(self):
        assert_uninstall_succeeds(PKG)
