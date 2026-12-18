"""Tests for libllvm: the libLLVM.so runtime companion, 20.1.7 (mesa) and
23.1.3 (the 23.1.3 llvm-dev kit's exact pair) on Linux x86_64 and aarch64."""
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
    assert_xim_add_succeeds, assert_install_succeeds, assert_uninstall_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, xlings_home, xpkgs_dir

PKG = "libllvm"
PKG_FILE = "pkgs/l/libllvm.lua"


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
    def test_latest_is_23_1_3(self, text):
        assert '["latest"] = { ref = "23.1.3" }' in text
        assert '["latest"] = { ref = "20.1.7" }' not in text

    @pytest.mark.static
    def test_23_1_3_has_both_arches_both_regions_and_digests(self, text):
        block = text.split('["23.1.3"] = {', 1)[1].split('\n            },', 1)[0]
        for arch in ("x86_64", "aarch64"):
            asset = f"libllvm-23.1.3-linux-{arch}.tar.gz"
            for host in ("github.com", "gitcode.com"):
                assert f"https://{host}/xlings-res/libllvm/releases/download/23.1.3/{asset}" in block
            assert re.search(r'%s = \{.*?sha256 = "[0-9a-f]{64}"' % arch, block, re.S), \
                f"23.1.3/{arch}: no 64-hex sha256"

    @pytest.mark.static
    def test_macosx_has_only_23_1_3_with_both_regions_and_the_reviewed_digest(self, text):
        block = text.split("        macosx = {", 1)[1]
        assert '["latest"] = { ref = "23.1.3" }' in block
        assert block.count('["') == 2, "macOS carries 23.1.3 and `latest` only"
        asset = "libllvm-23.1.3-macosx-arm64.tar.gz"
        for host in ("github.com", "gitcode.com"):
            assert f"https://{host}/xlings-res/libllvm/releases/download/23.1.3/{asset}" in block
        assert 'sha256 = "f09825095b9fc0405cf74deeb7b424680bd3ed31d74a37ba634c87a0c676aead"' in block
        assert "deps =" not in block

    @pytest.mark.static
    def test_there_is_no_windows_entry(self, text):
        # The Windows kit is static: no shared libLLVM to be a runtime of.
        assert "        windows = {" not in text
        assert "platform_versions_diverge = true," in text

    @pytest.mark.static
    def test_macosx_hook_checks_the_dylib_and_does_not_seal(self, text):
        hook = text.split("function install()", 1)[1].split("function config()", 1)[0]
        mac = hook.split('if os.host() == "macosx" then', 1)[1].split("return true", 1)[0]
        assert '"libLLVM." .. tostring(series) .. ".dylib"' in mac
        assert "selfcontain.seal" not in mac
        assert 'if os.host() ~= "macosx" then\n        sysroot.declare_libs' in text

    @pytest.mark.static
    def test_20_1_7_entry_is_unchanged(self, text):
        assert "1de66726fb14ed043e1f6a17ffb80e03578c2e01da85f024c46689140d31246f" in text
        assert "a8d79cb8d1a4ebd75ae4d75850056a2cec6f42f7b447441947ff42b786b96e80" in text
        assert "download/20.1.7/libllvm-20.1.7-linux-x86_64.tar.gz" in text
        assert "download/20.1.7/libllvm-20.1.7-linux-aarch64.tar.gz" in text

    @pytest.mark.static
    def test_floors_are_the_measured_23_1_3_ones(self, text):
        assert 'deps = { "xim:gcc-runtime@>=15", "xim:glibc@>=2.44" }' in text

    @pytest.mark.static
    def test_hook_derives_the_top_directory_from_the_version(self, text):
        assert 'libllvm-20.1.7' not in text.split('function install()', 1)[1]
        assert '"libllvm-" .. pkginfo.version()' in text
        assert 'libLLVM%.so%..' in text

    @pytest.mark.static
    def test_autoupdate_covers_both_arches_and_regions(self, text):
        for host in ("github.com", "gitcode.com"):
            for arch in ("x86_64", "aarch64"):
                assert f"https://{host}/xlings-res/libllvm/releases/download/${{version}}/libllvm-${{version}}-linux-{arch}.tar.gz" in text
            assert (f'macosx = "https://{host}/xlings-res/libllvm/releases/download/'
                    f'${{version}}/libllvm-${{version}}-macosx-arm64.tar.gz"') in text
        assert 'verify = "sha256-sidecar"' in text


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
        assert_install_succeeds(PKG, timeout=600)

    @pytest.mark.lifecycle
    @skip_if_not("macosx")
    def test_install_macosx(self):
        assert_install_succeeds(PKG, timeout=600)


def _payload():
    dirs = sorted(glob.glob(os.path.join(xpkgs_dir(), "*-x-libllvm", "23.1.3")))
    if not dirs:
        pytest.skip("libllvm 23.1.3 is not installed in this home")
    return dirs[-1]


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_libllvm_so_soname_and_symbol_version(self):
        root = _payload()
        so = os.path.join(root, "lib", "libLLVM.so.23.1")
        assert os.path.isfile(so), f"payload lacks lib/libLLVM.so.23.1: {os.listdir(os.path.join(root, 'lib'))}"
        d = subprocess.run(["readelf", "-d", so], capture_output=True, text=True, check=True).stdout
        assert "Library soname: [libLLVM.so.23.1]" in d, d
        for needed in re.findall(r"Shared library: \[([^\]]+)\]", d):
            assert "/" not in needed, f"DT_NEEDED has an absolute path: {needed}"
        v = subprocess.run(["readelf", "--version-info", so], capture_output=True, text=True, check=True).stdout
        assert "LLVM_23.1" in v, "libLLVM.so has no LLVM_23.1 symbol version"

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_installed_runpath_is_the_client_closure(self):
        # On install the client rewrites RUNPATH to the dependency closure it
        # resolved (the package's own lib dir and the ABI/glibc dir); an older
        # client leaves the payload's `$ORIGIN`. Every entry must stay inside
        # the xlings home (or be `$ORIGIN`), never an outside/build path.
        root = _payload()
        so = os.path.join(root, "lib", "libLLVM.so.23.1")
        d = subprocess.run(["readelf", "-d", so], capture_output=True, text=True, check=True).stdout
        values = [line.split("[", 1)[1].split("]", 1)[0] for line in d.splitlines()
                  if "RPATH" in line or "RUNPATH" in line]
        home = xlings_home()
        for value in values:
            for entry in value.split(":"):
                assert entry == "$ORIGIN" or entry.startswith(home + os.sep), \
                    f"unexpected rpath entry outside the xlings home closure: {entry}"

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_abi_matches_the_kit_when_both_are_installed(self):
        root = _payload()
        kits = sorted(glob.glob(os.path.join(xpkgs_dir(), "*-x-llvm-dev", "23.1.3")))
        if not kits:
            pytest.skip("llvm-dev 23.1.3 is not installed in this home")
        so = os.path.join(root, "lib", "libLLVM.so.23.1")
        kit_so = os.path.join(kits[-1], "lib", "libLLVM.so.23.1")
        assert os.path.isfile(kit_so)

        def dynsyms(path):
            out = subprocess.run(["readelf", "--dyn-syms", "-W", path], capture_output=True, text=True, check=True).stdout
            rows = []
            for line in out.splitlines():
                line = line.strip()
                if not line or not line[0].isdigit():
                    continue
                fields = line.split()
                if len(fields) >= 8:
                    # Type, Bind, Vis, Ndx, Name (Value and Size may differ by build
                    # sections; the exported symbol names, bindings and versions must match).
                    rows.append((fields[3], fields[4], fields[5], fields[6], fields[7]))
            return sorted(rows)

        for path in (so, kit_so):
            d = subprocess.run(["readelf", "-d", path], capture_output=True, text=True, check=True).stdout
            assert "Library soname: [libLLVM.so.23.1]" in d, path
            v = subprocess.run(["readelf", "--version-info", path], capture_output=True, text=True, check=True).stdout
            assert "LLVM_23.1" in v, path
        a, b = dynsyms(so), dynsyms(kit_so)
        assert len(a) > 1000
        assert a == b, "libllvm's exported dynamic symbols differ from the llvm-dev kit's"


class TestVerifyMacosx:
    @pytest.mark.verify
    @skip_if_not("macosx")
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @skip_if_not("macosx")
    def test_the_dylib_and_its_symlinks(self):
        root = _payload()
        lib = os.path.join(root, "lib")
        real = os.path.join(lib, "libLLVM.23.1.dylib")
        assert os.path.isfile(real) and not os.path.islink(real), os.listdir(lib)
        for link in ("libLLVM.dylib", "libLLVM-23.dylib"):
            assert os.path.islink(os.path.join(lib, link)), link
            assert os.path.realpath(os.path.join(lib, link)) == os.path.realpath(real)

    @pytest.mark.verify
    @skip_if_not("macosx")
    def test_install_name_and_dependencies_are_the_kits(self):
        root = _payload()
        so = os.path.join(root, "lib", "libLLVM.23.1.dylib")
        ident = subprocess.run(["otool", "-D", so], capture_output=True, text=True,
                               check=True).stdout.split()[-1]
        assert ident == "@rpath/libLLVM.23.1.dylib"
        out = subprocess.run(["otool", "-L", so], capture_output=True, text=True, check=True).stdout
        for line in out.splitlines()[1:]:
            dep = line.split(" (", 1)[0].strip()
            assert dep.startswith(("/usr/lib/", "/System/", "@rpath/")), dep

    @pytest.mark.verify
    @skip_if_not("macosx")
    def test_it_is_the_same_library_as_the_kits_when_both_are_installed(self):
        root = _payload()
        kits = sorted(glob.glob(os.path.join(xpkgs_dir(), "*-x-llvm-dev", "23.1.3")))
        if not kits:
            pytest.skip("llvm-dev 23.1.3 is not installed in this home")
        a = os.path.join(root, "lib", "libLLVM.23.1.dylib")
        b = os.path.join(kits[-1], "lib", "libLLVM.23.1.dylib")
        assert os.path.getsize(a) == os.path.getsize(b)
        with open(a, "rb") as fa, open(b, "rb") as fb:
            assert fa.read() == fb.read(), "libllvm's dylib differs from the kit's"


class TestUninstall:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_uninstall(self):
        assert_uninstall_succeeds(PKG)

    @pytest.mark.lifecycle
    @skip_if_not("macosx")
    def test_uninstall_macosx(self):
        assert_uninstall_succeeds(PKG)
