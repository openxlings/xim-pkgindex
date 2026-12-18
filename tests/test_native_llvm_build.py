"""tools/res/graphics/build-llvm-family-native.py configuration policy."""
import importlib.util
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _load():
    path = ROOT / "tools/res/graphics/build-llvm-family-native.py"
    spec = importlib.util.spec_from_file_location("build_llvm_family_native", path)
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod
    spec.loader.exec_module(mod)
    return mod


native = _load()


def _args(platform, shared=True):
    return native.cmake_args(
        platform, "arm64" if platform == "macosx" else "x86_64", "23.1.3",
        Path("/src"), Path("/build"), Path("/prefix"), shared=shared,
        cc="clang-cl" if platform == "windows" else "clang",
        cxx="clang-cl" if platform == "windows" else "clang++")


def test_macos_config_is_the_shared_rtti_contract():
    args = _args("macosx")
    assert "-DLLVM_ENABLE_PROJECTS=clang" in args
    assert "-DLLVM_TARGETS_TO_BUILD=X86;AMDGPU;SPIRV" in args
    assert "-DLLVM_ENABLE_RTTI=ON" in args
    assert "-DLLVM_BUILD_LLVM_DYLIB=ON" in args
    assert "-DLLVM_LINK_LLVM_DYLIB=ON" in args
    assert "-DCLANG_LINK_CLANG_DYLIB=ON" in args
    assert "-DLLVM_ENABLE_PLUGINS=ON" in args
    assert "-DCMAKE_OSX_DEPLOYMENT_TARGET=14.0" in args
    assert "-DCMAKE_INSTALL_RPATH=@loader_path/../lib" in args
    assert not any(a.startswith("-DLLVM_BUILD_LLVM_DYLIB_VIS=") for a in args)


def test_windows_shared_superset_config():
    args = _args("windows", shared=True)
    assert "-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL" in args
    assert "-DLLVM_BUILD_LLVM_DYLIB=ON" in args
    assert "-DLLVM_BUILD_LLVM_DYLIB_VIS=ON" in args
    assert "-DLLVM_DYLIB_EXPORT_INLINES=ON" in args
    assert "-DLLVM_LINK_LLVM_DYLIB=ON" in args
    assert "-DCLANG_LINK_CLANG_DYLIB=ON" in args
    # LLVM 23 rejects LLVM_LINK_LLVM_DYLIB with LLVM_EXPORT_SYMBOLS_FOR_PLUGINS
    assert "-DLLVM_EXPORT_SYMBOLS_FOR_PLUGINS=ON" not in args
    assert "-DLLVM_ENABLE_PLUGINS=ON" in args
    assert "-DLLVM_ENABLE_RTTI=ON" in args


def test_windows_static_baseline_does_not_request_the_shared_dll():
    args = _args("windows", shared=False)
    assert "-DLLVM_BUILD_LLVM_C_DYLIB=ON" in args
    assert "-DLLVM_BUILD_LLVM_DYLIB=ON" not in args
    assert "-DLLVM_BUILD_LLVM_DYLIB_VIS=ON" not in args
    assert "-DLLVM_LINK_LLVM_DYLIB=ON" not in args
    assert "-DCLANG_LINK_CLANG_DYLIB=ON" not in args
    # plugins force dllimport annotations that a static Windows build cannot compile
    assert "-DLLVM_ENABLE_PLUGINS=OFF" in args
    assert "-DLLVM_EXPORT_SYMBOLS_FOR_PLUGINS=ON" not in args
    assert "-DLLVM_ENABLE_RTTI=ON" in args


def test_input_digest_is_read_from_inputs_file(tmp_path):
    f = tmp_path / "inputs.txt"
    f.write_text("# comment\nllvm-project 23.1.3 deadbeef\n", encoding="utf-8")
    assert native.read_input_digest(f, "23.1.3") == "deadbeef"


def test_provenance_has_no_build_machine_paths(tmp_path):
    text = native.make_provenance(
        "windows", "x86_64", "23.1.3", "a" * 64, "static",
        "clang version 19.1.0", "cmake 4.5.1", "1.12.1", "3.12.0")
    assert str(tmp_path) not in text
    assert "/home/" not in text and "/Users/" not in text
    assert "sha256 " + "a" * 64 in text
    assert "static baseline" in text


def test_cmake_args_take_the_target_list_for_the_dry_run():
    args = native.cmake_args("windows", "x86_64", "23.1.3", Path("/src"), Path("/b"),
                             Path("/p"), shared=False, cc="clang-cl", cxx="clang-cl",
                             targets="X86")
    assert "-DLLVM_TARGETS_TO_BUILD=X86" in args


def test_archive_names_carry_the_windows_shape_and_static_has_no_runtime():
    assert native.archive_names("macosx", "arm64", "23.1.3", "shared") == (
        "llvm-dev-23.1.3-macosx-arm64.tar.gz", "libllvm-23.1.3-macosx-arm64.tar.gz")
    assert native.archive_names("windows", "x86_64", "23.1.3", "shared") == (
        "llvm-dev-23.1.3-windows-x86_64-shared.zip",
        "libllvm-23.1.3-windows-x86_64-shared.zip")
    # D10: no shared libLLVM, no libllvm archive
    assert native.archive_names("windows", "x86_64", "23.1.3", "static") == (
        "llvm-dev-23.1.3-windows-x86_64-static.zip", None)


def test_the_static_shape_cannot_make_a_runtime_companion(tmp_path):
    import pytest
    with pytest.raises(native.BuildError):
        native.pack_runtime_companion(tmp_path / "prefix", tmp_path / "rt", "windows", "static")


def test_required_files_follow_the_run_shape():
    shared = native.required_kit_files("windows", "23.1.3", "shared")
    static = native.required_kit_files("windows", "23.1.3", "static")
    assert "bin/LLVM.dll" in shared and "lib/clang-cpp.lib" in shared
    assert "bin/LLVM.dll" not in static and "bin/LLVM-C.dll" in static


def test_the_build_does_not_shadow_the_platform_module():
    # build() once called platform.system() on its own `platform: str` argument
    import inspect
    src = inspect.getsource(native.build)
    assert "hostplatform.system()" in src and " platform.system()" not in src


def test_a_failing_shape_is_not_replaced_by_the_other(tmp_path, monkeypatch):
    import pytest
    calls = []

    def fake_logged(cmd, **kw):
        calls.append(kw["what"])
        if kw["what"].startswith("build"):
            raise native.BuildError("link failed")

    monkeypatch.setattr(native, "run_logged", fake_logged)
    with pytest.raises(native.BuildError):
        native.configure_and_build("windows", "x86_64", "23.1.3", tmp_path / "src",
                                   tmp_path, tmp_path / "prefix", {}, "clang-cl",
                                   "clang-cl", "cmake", "ninja", [], shape="shared")
    assert calls == ["configure (shared)", "build (shared)"]


def test_dry_run_configures_x86_only_and_builds_the_link_targets(tmp_path, monkeypatch):
    seen = []
    monkeypatch.setattr(native, "run_logged", lambda cmd, **kw: seen.append(cmd))
    times = native.configure_and_build("windows", "x86_64", "23.1.3", tmp_path / "src",
                                       tmp_path, tmp_path / "prefix", {}, "clang-cl",
                                       "clang-cl", "cmake", "ninja", [], shape="static",
                                       dry_run=True)
    assert set(times) == {"configure", "build"}
    assert "-DLLVM_TARGETS_TO_BUILD=X86" in seen[0]
    assert seen[1][-2:] == ["LLVM-C", "libclang"]
    assert len(seen) == 2  # no install


def test_dry_run_report_has_numbers_and_no_paths(tmp_path):
    out = tmp_path / "out"
    out.mkdir()
    report = native.write_dry_run_report(out, "windows", "x86_64", "shared",
                                         {"configure": 12.0, "build": 3400.0}, tmp_path,
                                         10 * 1024 * 1024 * 1024, "")
    text = report.read_text(encoding="utf-8")
    assert "build_seconds: 3400" in text and "result: ok" in text
    assert str(tmp_path) not in text


def test_logs_are_copied_scrubbed(tmp_path):
    work = tmp_path / "work"
    (work / "logs").mkdir(parents=True)
    (work / "logs/build.log").write_text(f"error in {work}/src/x.cpp\n", encoding="utf-8")
    native.copy_logs(work, tmp_path / "keep", [str(work)])
    text = (tmp_path / "keep/build.log").read_text(encoding="utf-8")
    assert str(work) not in text and "<path>" in text


def _make_source_tar(path, with_link=True):
    import io, tarfile
    with tarfile.open(path, "w:xz") as t:
        data = b"int main() {}\n"
        info = tarfile.TarInfo("llvm-project-1.src/llvm/a.cpp")
        info.size = len(data)
        t.addfile(info, io.BytesIO(data))
        if with_link:
            link = tarfile.TarInfo("llvm-project-1.src/llvm/link")
            link.type = tarfile.SYMTYPE
            link.linkname = "a.cpp"
            t.addfile(link)


def test_extract_source_uses_tarfile_and_unpacks_regular_files(tmp_path):
    tar = tmp_path / "src.tar.xz"
    _make_source_tar(tar)
    dest = tmp_path / "out"
    dest.mkdir()
    native.extract_source(tar, dest)
    assert (dest / "llvm-project-1.src/llvm/a.cpp").read_text() == "int main() {}\n"


def test_extract_source_skips_a_refused_link_but_not_a_regular_file(tmp_path, monkeypatch):
    import pytest, tarfile
    tar = tmp_path / "src.tar.xz"
    _make_source_tar(tar)
    real = tarfile.TarFile.extract

    def refuse_links(self, member, *a, **k):
        if member.issym():
            raise PermissionError("no link privilege")
        return real(self, member, *a, **k)

    monkeypatch.setattr(tarfile.TarFile, "extract", refuse_links)
    dest = tmp_path / "out"
    dest.mkdir()
    assert native.extract_source(tar, dest) == 1

    def refuse_all(self, member, *a, **k):
        raise PermissionError("disk")

    monkeypatch.setattr(tarfile.TarFile, "extract", refuse_all)
    with pytest.raises(PermissionError):
        native.extract_source(tar, dest)


def test_extract_source_rejects_a_member_outside_the_target(tmp_path):
    import io, pytest, tarfile
    tar = tmp_path / "evil.tar.xz"
    with tarfile.open(tar, "w:xz") as t:
        info = tarfile.TarInfo("../escape.txt")
        info.size = 1
        t.addfile(info, io.BytesIO(b"x"))
    dest = tmp_path / "out"
    dest.mkdir()
    with pytest.raises(native.BuildError):
        native.extract_source(tar, dest)


def test_parse_set_output_reads_the_vcvars_environment():
    env = native.parse_set_output("PATH=C:\\a;C:\\b\r\nINCLUDE=C:\\inc\r\n=C:=C:\\x\r\n")
    assert env["PATH"] == "C:\\a;C:\\b" and env["INCLUDE"] == "C:\\inc"
    assert "" not in env


def test_find_apple_clang_rejects_a_non_apple_compiler(monkeypatch):
    import pytest
    import subprocess as sp

    def fake_run(cmd, **kw):
        return sp.CompletedProcess(cmd, 0, stdout="/opt/llvm/bin/" + cmd[-1] + "\n", stderr="")

    monkeypatch.setattr(native.subprocess, "run", fake_run)
    monkeypatch.setattr(native, "output", lambda cmd, **kw: "clang version 21.1.0")
    with pytest.raises(native.PrereqError):
        native.find_apple_clang({})
    monkeypatch.setattr(native, "output", lambda cmd, **kw: "Apple clang version 17.0.0")
    assert native.find_apple_clang({}) == ("/opt/llvm/bin/clang", "/opt/llvm/bin/clang++")


def test_windows_needles_cover_every_spelling_of_a_directory():
    got = native.needle_variants("D:\\a\\_temp\\work", "windows")
    assert {"D:\\a\\_temp\\work", "D:/a/_temp/work", "D:\\\\a\\\\_temp\\\\work",
            "d:/a/_temp/work", "d:\\a\\_temp\\work"} <= got
    assert native.needle_variants("/Users/runner/work", "macosx") == {"/Users/runner/work"}
    assert native.expand_needles(["", "/x"], "macosx") == []


def test_windows_probe_runs_the_packaged_clang_in_cl_mode():
    cmd = native.probe_command("windows", "static", "clang++.exe", Path("p.cpp"),
                               Path("p.exe"), Path("C:/kit"),
                               ["-IC:/kit/include", "/EHs-c-", "/GR", "-std:c++17"],
                               ["-LIBPATH:C:/kit/lib"], ["LLVMCore.lib"], ["psapi.lib"])
    assert cmd[:4] == ["clang++.exe", "--driver-mode=cl", "/nologo", "/MD"]
    link = cmd.index("/link")
    assert "/EHs-c-" in cmd[:link] and "p.cpp" in cmd[:link]
    assert cmd[link + 1:] == ["-LIBPATH:C:/kit/lib", "LLVMCore.lib", "psapi.lib"]
    shared = native.probe_command("windows", "shared", "clang++.exe", Path("p.cpp"),
                                  Path("p.exe"), Path("C:/kit"), [], [], [], [])
    assert shared[-1] == "clang-cpp.lib"


def test_macos_probe_has_an_rpath_to_the_kit_and_links_clang_cpp_when_shared():
    cmd = native.probe_command("macosx", "shared", "clang++", Path("p.cpp"), Path("p"),
                               Path("/kit"), ["-I/kit/include"], ["-L/kit/lib"],
                               ["-lLLVM"], [])
    assert "-Wl,-rpath,/kit/lib" in cmd and "-lclang-cpp" in cmd
    assert cmd[-2:] == ["-L/kit/lib", "-lclang-cpp"] or "-lclang-cpp" in cmd[-2:]


def test_asset_size_gate(tmp_path, monkeypatch):
    import pytest
    small = tmp_path / "a.zip"
    small.write_bytes(b"x" * 10)
    native.check_asset_size(small)
    monkeypatch.setattr(native, "GITHUB_ASSET_LIMIT", 5)
    with pytest.raises(native.BuildError):
        native.check_asset_size(small)


def test_static_windows_installs_a_distribution_not_every_tool():
    args = _args("windows", shared=False)
    dist = [a for a in args if a.startswith("-DLLVM_DISTRIBUTION_COMPONENTS=")]
    assert len(dist) == 1
    names = dist[0].split("=", 1)[1].split(";")
    # what a consumer of the libraries and the compiler asks for, and the contract files
    for need in ("llvm-libraries", "llvm-headers", "cmake-exports", "llvm-config",
                 "llvm-tblgen", "clang", "clang-libraries", "clang-cmake-exports",
                 "clang-resource-headers", "libclang", "LLVM-C"):
        assert need in names, need
    assert len(names) == len(set(names))
    # no individual tool beyond the three the exported targets name
    assert not {"llvm-ar", "llvm-nm", "opt", "llc", "clang-tblgen"} & set(names)


def test_other_shapes_install_everything():
    assert native.distribution_components("macosx", True) == []
    assert native.distribution_components("windows", True) == []
    assert not any(a.startswith("-DLLVM_DISTRIBUTION_COMPONENTS")
                   for a in _args("macosx") + _args("windows", shared=True))


def test_a_full_static_windows_build_builds_and_installs_the_distribution(tmp_path, monkeypatch):
    seen = []
    monkeypatch.setattr(native, "run_logged", lambda cmd, **kw: seen.append(cmd))
    native.configure_and_build("windows", "x86_64", "23.1.3", tmp_path / "src", tmp_path,
                               tmp_path / "prefix", {}, "clang-cl", "clang-cl", "cmake",
                               "ninja", [], shape="static")
    assert seen[1][-2:] == ["distribution", "llvm-readobj"]
    assert seen[2][-1] == "install-distribution"


def test_a_macos_build_still_installs_everything(tmp_path, monkeypatch):
    seen = []
    monkeypatch.setattr(native, "run_logged", lambda cmd, **kw: seen.append(cmd))
    native.configure_and_build("macosx", "arm64", "23.1.3", tmp_path / "src", tmp_path,
                               tmp_path / "prefix", {}, "clang", "clang++", "cmake",
                               "ninja", [], shape="shared")
    assert seen[1][-1].startswith("-j")
    assert seen[2][-1] == "install"
