"""tools/res/graphics/check-asset-hygiene.py: D8 path and dependency gates."""
import importlib.util
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def _load():
    path = ROOT / "tools/res/graphics/check-asset-hygiene.py"
    spec = importlib.util.spec_from_file_location("check_asset_hygiene", path)
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod
    spec.loader.exec_module(mod)
    return mod


hygiene = _load()


def test_path_findings_find_builder_path_without_echoing_it(tmp_path):
    secret = "/opt/build-machine/llvm-work"
    payload = tmp_path / "payload"
    cmake = payload / "lib/cmake/llvm/LLVMConfig.cmake"
    cmake.parent.mkdir(parents=True)
    cmake.write_text(f'set(LLVM_SOURCE_DIR "{secret}/llvm")\n', encoding="utf-8")

    findings = hygiene.path_findings(payload, [secret])

    assert len(findings) == 1
    assert findings[0].kind == "path"
    assert findings[0].file == "lib/cmake/llvm/LLVMConfig.cmake"
    assert findings[0].offset is not None
    assert secret not in findings[0].detail
    assert secret not in repr(findings[0])


def test_path_findings_catch_home_and_windows_user_patterns(tmp_path):
    payload = tmp_path / "payload"
    payload.mkdir()
    (payload / "a.txt").write_text("/home/alice/work/file\n", encoding="utf-8")
    (payload / "b.txt").write_text("C:\\Users\\alice\\work\\file\n", encoding="utf-8")

    findings = hygiene.path_findings(payload, [])
    labels = {(f.file, f.detail) for f in findings}

    assert ("a.txt", "posix-home") in labels
    assert ("b.txt", "windows-user") in labels
    assert all("alice" not in f.detail for f in findings)


def test_clean_payload_has_no_findings(tmp_path):
    payload = tmp_path / "payload"
    payload.mkdir()
    (payload / "share.txt").write_text("/usr/lib/libSystem.B.dylib\n", encoding="utf-8")

    assert hygiene.path_findings(payload, ["/opt/build-machine/work"]) == []


def test_macho_dependency_verdicts():
    assert hygiene.macho_dependency_verdict("/usr/lib/libc++.1.dylib") == (True, "system")
    assert hygiene.macho_dependency_verdict("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation") == (True, "system")
    assert hygiene.macho_dependency_verdict("@rpath/libLLVM.23.1.dylib") == (True, "payload")
    assert hygiene.macho_dependency_verdict("/opt/homebrew/opt/llvm/lib/libLLVM.dylib") == (False, "external")


def test_pe_dependency_verdicts():
    local = {"llvm.dll", "clang-cpp.dll"}
    assert hygiene.pe_dependency_verdict("KERNEL32.dll", local) == (True, "system")
    assert hygiene.pe_dependency_verdict("api-ms-win-crt-runtime-l1-1-0.dll", local) == (True, "system")
    assert hygiene.pe_dependency_verdict("LLVM.dll", local) == (True, "payload")
    # llvm-debuginfod's HTTP client on Windows
    assert hygiene.pe_dependency_verdict("WINHTTP.dll", local) == (True, "system")
    assert hygiene.pe_dependency_verdict("VCRUNTIME140.dll", local) == (True, "vc-runtime")
    assert hygiene.pe_dependency_verdict("python313.dll", local) == (False, "external")


def test_vc_runtime_import_is_covered_only_by_a_declared_mode():
    local = set()
    assert hygiene.pe_dependency_verdict("MSVCP140.dll", local, "forbid") == (False, "vc-runtime")
    assert hygiene.pe_dependency_verdict("MSVCP140.dll", local, "toolset") == (True, "vc-runtime")
    assert hygiene.pe_dependency_verdict("MSVCP140.dll", local, "declared") == (True, "vc-runtime")
    # the default of the CLI is the strict one
    assert hygiene.dependency_findings.__defaults__[-1] == "forbid"


def test_cli_clean_and_dirty_are_machine_readable(tmp_path, capsys):
    needle = "/opt/build-machine/work"
    clean = tmp_path / "clean"
    clean.mkdir()
    (clean / "file.txt").write_text("ok\n", encoding="utf-8")
    assert hygiene.main([str(clean), "--platform", "linux", "--needle", needle, "--json"]) == 0
    result = json.loads(capsys.readouterr().out)
    assert result["clean"] is True and result["findings"] == []

    dirty = tmp_path / "dirty"
    dirty.mkdir()
    (dirty / "README.provenance").write_text(f"built in {needle}\n", encoding="utf-8")
    assert hygiene.main([str(dirty), "--platform", "linux", "--needle", needle, "--json"]) == 1
    result = json.loads(capsys.readouterr().out)
    assert result["clean"] is False
    assert result["findings"][0]["file"] == "README.provenance"
    assert needle not in json.dumps(result)


def test_a_documentation_example_user_is_not_a_builder_path(tmp_path):
    payload = tmp_path / "payload"
    payload.mkdir()
    (payload / "help.txt").write_text(
        'use the Clang at an absolute path, e.g. /Users/foo/checker-1\n', encoding="utf-8")
    (payload / "real.txt").write_text("/Users/alice/checker-1\n", encoding="utf-8")
    findings = hygiene.path_findings(payload, [])
    assert [f.file for f in findings] == ["real.txt"]


def test_coff_imports_take_dll_names_not_symbols():
    flat = """File: a.exe
Import {
  Name: KERNEL32.dll
  ImportLookupTableRVA: 0x2000
  Symbol: CloseHandle (0)
  Symbol: ExitProcess (1)
}
Import {
  Name: VCRUNTIME140.dll
}
"""
    nested = """Import {
  Name: ntdll.dll
  Symbol {
    Hint: 1
    Name: NtClose
  }
}
DelayImport {
  Name: dbghelp.dll
  Symbol {
    Name: MiniDumpWriteDump
  }
}
"""
    assert hygiene.parse_coff_imports(flat) == ["KERNEL32.dll", "VCRUNTIME140.dll"]
    assert hygiene.parse_coff_imports(nested) == ["ntdll.dll", "dbghelp.dll"]
