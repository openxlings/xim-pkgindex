"""Tests for the llvm-dev package: the LLVM/Clang development kit (22.1.8, 23.1.3)
and mesa's frozen clc bundle (20.1.7.1) under one name."""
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
    assert_uninstall_succeeds, assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, xpkgs_dir

PKG = "llvm-dev"
PKG_FILE = "pkgs/l/llvm-dev.lua"
KIT_VERSIONS = ("22.1.8", "23.1.3")


@pytest.fixture(scope='module')
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.fixture(scope='module')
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
    def test_22_1_8_has_both_regions_and_x86_64_digest(self, text):
        # 22.1.8 stays in its published flat-form entry (x86_64 only).
        asset = "llvm-dev-22.1.8-linux-x86_64.tar.gz"
        for host in ("github.com", "gitcode.com"):
            assert f"https://{host}/xlings-res/llvm-dev/releases/download/22.1.8/{asset}" in text
        entry = re.search(r'\["22.1.8"\] = \{.*?sha256 = \{ x86_64 = "([0-9a-f]{64})" \}', text, re.S)
        assert entry, "22.1.8: no 64-hex sha256 for x86_64"

    @pytest.mark.static
    def test_23_1_3_has_both_arches_and_both_regions(self, text):
        # 23.1.3 is per-architecture: x86_64 keeps the published URL and digest
        # byte for byte (gains_architectures), aarch64 is added beside it.
        entry = re.search(r'\["23.1.3"\] = \{(.*?)\n            \},\n        \},', text, re.S)
        assert entry, "23.1.3: entry not found"
        body = entry.group(1)
        for arch in ("x86_64", "aarch64"):
            asset = f"llvm-dev-23.1.3-linux-{arch}.tar.gz"
            for host in ("github.com", "gitcode.com"):
                assert f"https://{host}/xlings-res/llvm-dev/releases/download/23.1.3/{asset}" in body
            assert re.search(r'%s = \{.*?sha256 = "[0-9a-f]{64}"' % arch, body, re.S), \
                f"23.1.3/{arch}: no 64-hex sha256"
        assert "a164433e3cfef68a2c925f4d1b414803ee94a043da23bcfbf37fb96c7ed9b24f" in body
        assert 'archs = {"x86_64", "aarch64", "arm64"}' in text

    @pytest.mark.static
    def test_macosx_has_only_23_1_3_with_both_regions_and_the_reviewed_digest(self, text):
        # The macOS kit was built natively and reviewed from its draft release;
        # the digest is that of the bytes read back from both hosts.
        block = text.split("        macosx = {", 1)[1].split("        windows = {", 1)[0]
        assert '["latest"] = { ref = "23.1.3" }' in block
        assert block.count('["') == 2, "macOS carries 23.1.3 and `latest` only"
        asset = "llvm-dev-23.1.3-macosx-arm64.tar.gz"
        for host in ("github.com", "gitcode.com"):
            assert f"https://{host}/xlings-res/llvm-dev/releases/download/23.1.3/{asset}" in block
        assert 'sha256 = "452ba92aaea4fedd42199de9a67395233bcbf04118b8336b999ee88da10e1017"' in block
        assert "deps =" not in block, "a Mach-O kit loads only system and @rpath libraries"

    @pytest.mark.static
    def test_windows_has_only_the_static_23_1_3_kit_with_both_regions_and_the_reviewed_digest(self, text):
        block = text.split("        windows = {", 1)[1]
        assert '["latest"] = { ref = "23.1.3" }' in block
        assert block.count('["') == 2, "Windows carries 23.1.3 and `latest` only"
        asset = "llvm-dev-23.1.3-windows-x86_64-static.zip"
        for host in ("github.com", "gitcode.com"):
            assert f"https://{host}/xlings-res/llvm-dev/releases/download/23.1.3/{asset}" in block
        assert 'sha256 = "d5d3b8fe2b1856d8bfae30974db4331153004f8fbf68f5f66340692449650271"' in block

    @pytest.mark.static
    def test_windows_declares_the_vc_runtime_and_places_it_app_local(self, text):
        # The binaries import the VC runtime (/MD). It is a declared xim dependency
        # copied beside them by the hook, never part of the archive.
        block = text.split("        windows = {", 1)[1]
        assert 'runtime = { "xim:vcruntime" }' in block
        hook = text.split("function install()", 1)[1].split("function config()", 1)[0]
        assert 'pkginfo.dep_install_dir("xim:vcruntime")' in hook
        assert 'os.cp(dll, path.join(pkginfo.install_dir(), "bin"))' in hook

    @pytest.mark.static
    def test_autoupdate_names_the_windows_asset(self, text):
        for host in ("github.com", "gitcode.com"):
            assert (f'windows = "https://{host}/xlings-res/llvm-dev/releases/download/'
                    f'${{version}}/llvm-dev-${{version}}-windows-x86_64-static.zip"') in text

    @pytest.mark.static
    def test_windows_contract_is_the_static_kits(self, text):
        hook = text.split("function install()", 1)[1].split("function config()", 1)[0]
        win = hook.split('elseif os.host() == "windows" then', 1)[1].split("else\n", 1)[0]
        for need in ("bin/llvm-config.exe", "bin/clang.exe", "bin/LLVM-C.dll", "lib/LLVM-C.lib",
                     "bin/libclang.dll", "lib/LLVMCore.lib", "lib/cmake/llvm/LLVMConfig.cmake",
                     "lib/cmake/clang/ClangConfig.cmake"):
            assert need in win, need
        assert "libLLVM" not in win and "clang-cpp" not in win, "no shared C++ library on Windows"

    @pytest.mark.static
    def test_versions_diverge_by_platform_on_purpose(self, text):
        assert "platform_versions_diverge = true," in text
        assert 'divergence = "platform"' in text

    @pytest.mark.static
    def test_autoupdate_names_the_macosx_asset(self, text):
        for host in ("github.com", "gitcode.com"):
            assert (f'macosx = "https://{host}/xlings-res/llvm-dev/releases/download/'
                    f'${{version}}/llvm-dev-${{version}}-macosx-arm64.tar.gz"') in text

    @pytest.mark.static
    def test_hook_branches_on_the_host_not_on_the_asset(self, text):
        # ELF-only sealing stays on Linux; the payload root and the contract are
        # looked up by this platform's library names.
        hook = text.split("function install()", 1)[1].split("function config()", 1)[0]
        assert 'if os.host() == "linux" then\n        selfcontain.seal' in hook
        assert "__root_marker()" in hook
        assert 'os.host() == "macosx" and "libclang-cpp.dylib" or "libclang-cpp.so"' in text
        assert '"libLLVM.dylib" or "libLLVM.so"' in text

    @pytest.mark.static
    def test_latest_is_23_1_3(self, text):
        # `latest` is the development kit, never mesa's frozen bundle: an
        # unpinned consumer asking for llvm-dev wants the general kit, and the
        # 23.1.3 line is the default.
        m = re.search(r'\["latest"\] = \{ ref = "([^"]+)" \}', text)
        assert m and m.group(1) == "23.1.3"

    @pytest.mark.static
    def test_autoupdate_names_both_linux_arches(self, text):
        for host in ("github.com", "gitcode.com"):
            assert f"https://{host}/xlings-res/llvm-dev/releases/download/${{version}}/llvm-dev-${{version}}-linux-aarch64.tar.gz" in text

    @pytest.mark.static
    def test_mesa_bundle_entry_is_unchanged(self, text):
        # A published entry never changes: 20.1.7.1 keeps its url and digest.
        assert "5a00dd63168c7520d972f142dabf3f3ae79edc38f58a3f4740999e9264c3a99e" in text
        assert "download/20.1.7.1/llvm-dev-20.1.7.1-linux-x86_64.tar.gz" in text

    @pytest.mark.static
    def test_registers_no_programs(self, text):
        # llvm and llvm-tools own `clang` and `llvm-config`; `programs` asserts
        # exclusive ownership, so this package reaches its tools by payload path.
        assert not re.search(r'^\s*programs\s*=', text, re.M)
        assert not re.search(r'^\s*xvm_enable\s*=\s*true', text, re.M)

    @pytest.mark.static
    def test_kit_deps_close_inside_the_ecosystem(self, text):
        # The floor is the measured one of the newest payload (cosh/sinh at
        # GLIBC_2.44 in libLLVM.so); a lower floor resolves a glibc the kit
        # cannot load against.
        assert 'deps = { "xim:gcc-runtime@>=15", "xim:glibc@>=2.44" }' in text

    @pytest.mark.static
    def test_hook_tells_the_bundle_from_the_kit_by_version(self, text):
        # The 20.x bundle is asserted to carry the translator and libclc; the
        # kit is asserted to carry llvm-config and the CMake packages. Neither
        # may be asked for the other's files.
        assert "function __is_mesa_bundle()" in text
        assert 'match("^20%.")' in text
        assert "lib/cmake/llvm/LLVMConfig.cmake" in text
        assert "lib/cmake/clang/ClangConfig.cmake" in text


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
    @skip_if_not('linux')
    def test_install(self):
        assert_install_succeeds(PKG, timeout=900)

    @pytest.mark.lifecycle
    @skip_if_not('macosx')
    def test_install_macosx(self):
        assert_install_succeeds(PKG, timeout=900)

    @pytest.mark.lifecycle
    @skip_if_not('windows')
    def test_install_windows(self):
        assert_install_succeeds(PKG, timeout=1200)


def _payload():
    """The installed payload under test (XLINGS_TEST_VERSION when the candidate job sets it)."""
    version = os.environ.get("XLINGS_TEST_VERSION", "")
    dirs = sorted(glob.glob(os.path.join(xpkgs_dir(), "*-x-llvm-dev", version or "*")))
    if not dirs:
        pytest.skip("llvm-dev is not installed in this home")
    return dirs[-1], os.path.basename(dirs[-1])


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    # A development kit is only as good as what a consumer can reach: the
    # files find_package and llvm-config ask for, in the install directory.
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_consumer_files_are_in_the_payload(self):
        root, version = _payload()
        want = ["lib/libclang-cpp.so"]
        if version.startswith("20."):
            want += ["lib/libLLVMSPIRVLib.so", "share/pkgconfig/libclc.pc"]
        else:
            want += ["bin/llvm-config", "lib/libLLVM.so",
                     "lib/cmake/llvm/LLVMConfig.cmake", "lib/cmake/clang/ClangConfig.cmake",
                     "include/llvm/IR/Module.h", "include/clang/Basic/Version.h"]
        if version == "23.1.3":
            # The mcpp bindings (llvm.dev and llvm.libclang) expose these
            # contract files from the same xim payload.
            want += ["bin/llvm-tblgen", "bin/clang", "bin/clang++",
                     "lib/libLLVM.so.23.1", "lib/libclang-cpp.so.23.1",
                     "lib/libclang.so", "lib/libclang.so.23.1",
                     "lib/clang/23/include/stddef.h",
                     "include/llvm-c/Core.h", "include/clang-c/Index.h"]
        missing = [f for f in want if not os.path.isfile(os.path.join(root, f))]
        assert not missing, f"{version}: the payload lacks {missing}"

    # llvm-config runs with nothing in the environment (the payload finds its
    # own libLLVM and the managed loader) and reports the kit it is part of.
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_llvm_config_runs_and_reports_the_version(self):
        root, version = _payload()
        if version.startswith("20."):
            pytest.skip("20.x is mesa's bundle; its llvm-config is not asserted here")
        def run(*args):
            return subprocess.run([os.path.join(root, "bin", "llvm-config"), *args], env={},
                                  capture_output=True, text=True, timeout=60)
        r = run("--version")
        assert r.returncode == 0 and r.stdout.strip() == version, r.stderr[-300:]
        assert run("--shared-mode").stdout.strip() == "shared"
        assert run("--has-rtti").stdout.strip() == "YES"
        targets = run("--targets-built").stdout.split()
        assert {"X86", "AMDGPU", "SPIRV"} <= set(targets)


class TestVerifyMacosx:
    """The macOS kit: what the mcpp bindings and a find_package consumer ask for,
    and the Mach-O facts the hygiene gate measured on the archive."""

    @pytest.mark.verify
    @skip_if_not('macosx')
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @skip_if_not('macosx')
    def test_consumer_files_are_in_the_payload(self):
        root, version = _payload()
        want = ["bin/llvm-config", "bin/llvm-tblgen", "bin/clang", "bin/clang++",
                "lib/libLLVM.23.1.dylib", "lib/libLLVM.dylib",
                "lib/libclang-cpp.23.1.dylib", "lib/libclang-cpp.dylib", "lib/libclang.dylib",
                "lib/cmake/llvm/LLVMConfig.cmake", "lib/cmake/clang/ClangConfig.cmake",
                "include/llvm/IR/Module.h", "include/llvm-c/Core.h",
                "include/clang/Basic/Version.h", "include/clang-c/Index.h",
                "lib/clang/23/include/stddef.h", "README.provenance"]
        missing = [f for f in want if not os.path.exists(os.path.join(root, f))]
        assert not missing, f"{version}: the payload lacks {missing}"

    @pytest.mark.verify
    @skip_if_not('macosx')
    def test_llvm_config_runs_with_an_empty_environment(self):
        root, version = _payload()
        def run(*args):
            return subprocess.run([os.path.join(root, "bin", "llvm-config"), *args], env={},
                                  capture_output=True, text=True, timeout=60)
        r = run("--version")
        assert r.returncode == 0 and r.stdout.strip() == version, r.stderr[-300:]
        assert run("--shared-mode").stdout.strip() == "shared"
        assert run("--has-rtti").stdout.strip() == "YES"
        assert {"X86", "AMDGPU", "SPIRV"} <= set(run("--targets-built").stdout.split())

    @pytest.mark.verify
    @skip_if_not('macosx')
    def test_dylibs_load_only_system_and_rpath_libraries(self):
        root, _ = _payload()
        for name in ("libLLVM.23.1.dylib", "libclang-cpp.23.1.dylib", "libclang.dylib"):
            out = subprocess.run(["otool", "-L", os.path.join(root, "lib", name)],
                                 capture_output=True, text=True, check=True).stdout
            deps = [line.split(" (", 1)[0].strip() for line in out.splitlines()[1:]]
            for dep in deps:
                assert dep.startswith(("/usr/lib/", "/System/", "@rpath/")), f"{name}: {dep}"
            ident = subprocess.run(["otool", "-D", os.path.join(root, "lib", name)],
                                   capture_output=True, text=True, check=True).stdout.split()[-1]
            assert ident == f"@rpath/{name}", f"{name}: install name {ident}"

    @pytest.mark.verify
    @skip_if_not('macosx')
    def test_nothing_of_the_build_machine_is_left(self):
        root, _ = _payload()
        bad = re.compile(rb"/Users/runner|/private/var/folders|hostedtoolcache|/Applications/Xcode")
        for rel in ("bin/llvm-config", "lib/cmake/llvm/LLVMConfig.cmake",
                    "lib/cmake/llvm/LLVMExports.cmake", "README.provenance"):
            with open(os.path.join(root, rel), "rb") as f:
                assert not bad.search(f.read()), f"{rel} names the build machine"


class TestVerifyWindows:
    """The static Windows kit: the tools and libraries a consumer asks for, an
    install tree that lists only what is there, and the runtime beside the binaries."""

    @pytest.mark.verify
    @skip_if_not('windows')
    def test_xvm_registered(self):
        assert_xvm_registered(PKG)

    @pytest.mark.verify
    @skip_if_not('windows')
    def test_consumer_files_are_in_the_payload(self):
        root, version = _payload()
        want = ["bin/llvm-config.exe", "bin/llvm-tblgen.exe", "bin/clang.exe", "bin/clang++.exe",
                "bin/LLVM-C.dll", "lib/LLVM-C.lib", "bin/libclang.dll", "lib/libclang.lib",
                "lib/LLVMCore.lib", "lib/clangAST.lib",
                "lib/cmake/llvm/LLVMConfig.cmake", "lib/cmake/clang/ClangConfig.cmake",
                "include/llvm/IR/Module.h", "include/llvm-c/Core.h",
                "include/clang/Basic/Version.h", "include/clang-c/Index.h",
                "lib/clang/23/include/stddef.h", "README.provenance"]
        missing = [f for f in want if not os.path.exists(os.path.join(root, f))]
        assert not missing, f"{version}: the payload lacks {missing}"

    @pytest.mark.verify
    @skip_if_not('windows')
    def test_the_install_tree_lists_exactly_the_installed_tools(self):
        # find_package(LLVM)/find_package(Clang) check the exported tools exist.
        root, _ = _payload()
        def tools(rel):
            with open(os.path.join(root, rel), encoding="utf-8") as f:
                return sorted(re.findall(r"add_executable\((\S+) IMPORTED", f.read()))
        assert tools("lib/cmake/llvm/LLVMExports.cmake") == ["llvm-config", "llvm-tblgen"]
        assert tools("lib/cmake/clang/ClangTargets.cmake") == ["clang"]
        exes = sorted(f for f in os.listdir(os.path.join(root, "bin")) if f.endswith(".exe"))
        assert exes == ["clang++.exe", "clang-cl.exe", "clang-cpp.exe", "clang.exe",
                        "llvm-config.exe", "llvm-tblgen.exe"], exes

    @pytest.mark.verify
    @skip_if_not('windows')
    def test_llvm_config_describes_the_static_kit(self):
        root, version = _payload()
        def run(*args):
            return subprocess.run([os.path.join(root, "bin", "llvm-config.exe"), *args],
                                  capture_output=True, text=True, timeout=60)
        r = run("--version")
        assert r.returncode == 0 and r.stdout.strip() == version, r.stderr[-300:]
        assert run("--shared-mode").stdout.strip() == "static"
        assert run("--has-rtti").stdout.strip() == "YES"
        assert {"X86", "AMDGPU", "SPIRV"} <= set(run("--targets-built").stdout.split())

    @pytest.mark.verify
    @skip_if_not('windows')
    def test_the_vc_runtime_is_placed_beside_the_binaries(self):
        root, _ = _payload()
        names = {n.lower() for n in os.listdir(os.path.join(root, "bin"))}
        assert {"vcruntime140.dll", "msvcp140.dll"} <= names, sorted(names)

    @pytest.mark.verify
    @skip_if_not('windows')
    def test_clang_runs(self):
        root, version = _payload()
        r = subprocess.run([os.path.join(root, "bin", "clang.exe"), "--version"],
                           capture_output=True, text=True, timeout=60)
        assert r.returncode == 0 and version in r.stdout, (r.stdout + r.stderr)[-300:]


class TestUninstall:
    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_uninstall(self):
        assert_uninstall_succeeds(PKG)

    @pytest.mark.lifecycle
    @skip_if_not('macosx')
    def test_uninstall_macosx(self):
        assert_uninstall_succeeds(PKG)

    @pytest.mark.lifecycle
    @skip_if_not('windows')
    def test_uninstall_windows(self):
        assert_uninstall_succeeds(PKG)
