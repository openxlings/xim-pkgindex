#!/usr/bin/env python3
"""Build LLVM 23.1.3 as the native-host development kit and runtime companion.

    build-llvm-family-native.py --version 23.1.3
        --platform macosx|windows --arch arm64|x86_64
        --shape shared|static --out DIR [--work DIR] [--what llvm-dev|libllvm]
        [--consumer-cxx PATH] [--log-out DIR] [--dry-run] [--keep-build]

One build produces the kit archive and, when there is a shared libLLVM, the
runtime companion, from the same install tree:
  macOS    llvm-dev-<v>-macosx-arm64.tar.gz, libllvm-<v>-macosx-arm64.tar.gz
  Windows  llvm-dev-<v>-windows-x86_64-<shape>.zip, and for the shared shape
           only libllvm-<v>-windows-x86_64-shared.zip
(top dirs llvm-dev-<v> / libllvm-<v>; the Windows shape suffix is for review
only, the chosen shape is published under the unsuffixed final name).

Design: .agents/docs/2026-12-18-llvm-infrastructure-windows-macos-supplement-design.md
D1 (platform kit shape), D2 (draft release), D8 (asset hygiene), D9 (one shape
per run, no in-run fallback, dry run), D10 (no libllvm for the static shape),
D13 (consumer probe compiled by the packaged toolchain).

macOS: Apple Clang, shared libLLVM/libclang-cpp/libclang, RTTI on, X86;AMDGPU;SPIRV.
Windows: clang-cl/MSVC ABI, RTTI on, X86;AMDGPU;SPIRV. `--shape shared` is the
experimental clang-cl superset (LLVM.dll + clang-cpp.dll); `--shape static` is
the industry-standard shape (component .lib + C API DLLs). The two are separate
runs (separate CI legs); a failing shape is reported, never replaced by the
other. The shape is recorded in README.provenance.

`--dry-run` configures the shape with X86 only, builds just its link targets
and writes a timing/disk report to --out; it packages nothing.

Exit codes: 0 built and packaged, 1 build/contract failure, 3 prerequisites
missing or host mismatch.
"""
from __future__ import annotations

import argparse
import hashlib
import os
import platform as hostplatform
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.request
import zipfile
from pathlib import Path

TARGETS = "X86;AMDGPU;SPIRV"
HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parents[2]
INPUTS = HERE.parent / "inputs.txt"
NEUTRALIZE = HERE / "neutralize-build-paths.py"
HYGIENE = HERE / "check-asset-hygiene.py"


class PrereqError(RuntimeError):
    """Missing tool/host or source input: exit 3."""


class BuildError(RuntimeError):
    """Build, scrub or contract check failed: exit 1."""


def needle_variants(path: str, platform: str) -> set[str]:
    """Every spelling of a build-machine directory the build can leave in a payload.

    On Windows the same directory appears as `D:\\a\\x` (native), `D:/a/x` (CMake and
    llvm-config), `D:\\\\a\\\\x` (an escaped string) and with either drive-letter case.
    A needle that is only the native spelling lets the others through."""
    path = path.rstrip("/\\")
    out = {path}
    if platform != "windows":
        return out
    fwd = path.replace("\\", "/")
    back = path.replace("/", "\\")
    for base in (fwd, back):
        out.add(base)
        out.add(base.replace("\\", "\\\\"))
        if len(base) > 1 and base[1] == ":":
            for letter in (base[0].lower(), base[0].upper()):
                variant = letter + base[1:]
                out.add(variant)
                out.add(variant.replace("\\", "\\\\"))
    return {v for v in out if len(v) > 2}


def expand_needles(paths: list[str], platform: str) -> list[str]:
    out: set[str] = set()
    for p in paths:
        if p and len(p.rstrip("/\\")) > 2:
            out |= needle_variants(p, platform)
    return sorted(out)


def log(msg: str) -> None:
    print(f"[llvm-native] {msg}", flush=True)


def redact(text: str, needles: list[str]) -> str:
    for n in sorted((n for n in needles if len(n) > 2), key=len, reverse=True):
        text = text.replace(n, "<path>")
    return text


def tail_file(path: Path, lines: int = 30) -> str:
    try:
        data = path.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return ""
    return "\n".join(data[-lines:])


def run_logged(cmd: list[str], *, env: dict[str, str] | None, cwd: Path | None,
               log_path: Path, needles: list[str], what: str) -> None:
    log_path.parent.mkdir(parents=True, exist_ok=True)
    with log_path.open("a", encoding="utf-8") as out:
        done = subprocess.run(cmd, env=env, cwd=cwd, stdout=out,
                              stderr=subprocess.STDOUT)
    if done.returncode != 0:
        detail = redact(tail_file(log_path), needles)
        raise BuildError(f"{what} failed (rc={done.returncode})\n{detail}")


def output(cmd: list[str], *, env: dict[str, str] | None = None,
           cwd: Path | None = None) -> str:
    done = subprocess.run(cmd, env=env, cwd=cwd, text=True, capture_output=True, timeout=120)
    if done.returncode != 0:
        raise BuildError(f"{Path(cmd[0]).name} failed (rc={done.returncode})")
    return done.stdout.strip()


def read_input_digest(inputs: Path, version: str) -> str:
    for line in inputs.read_text(encoding="utf-8").splitlines():
        fields = line.split()
        if len(fields) >= 3 and fields[0] == "llvm-project" and fields[1] == version:
            return fields[2]
    raise PrereqError(f"no llvm-project {version} digest in tools/res/inputs.txt")


# The static Windows kit installs what a consumer of the libraries and the compiler
# asks for, not every tool: a full `install` of 23.1.3 puts 109 statically linked
# executables (2.5 GiB of 3.4 GiB) next to the libraries. The names are install
# components (`ninja install-<name>`); the umbrella ones carry the libraries and the
# exported targets, so LLVMExports.cmake and ClangTargets.cmake list only what is
# installed (llvm-tblgen, llvm-config and clang) and stay consistent.
WINDOWS_STATIC_COMPONENTS = [
    "llvm-headers", "llvm-libraries", "cmake-exports", "llvm-config", "llvm-tblgen",
    "LLVM-C",
    "clang-headers", "clang-libraries", "clang-cmake-exports", "clang-resource-headers",
    "clang", "libclang", "libclang-headers",
]


def distribution_components(platform: str, shared: bool) -> list[str]:
    """The install components of a trimmed kit, empty when everything is installed."""
    if platform == "windows" and not shared:
        return list(WINDOWS_STATIC_COMPONENTS)
    return []


def cmake_args(platform: str, arch: str, version: str, src: Path, build: Path,
               prefix: Path, *, shared: bool = True, cc: str = "clang",
               cxx: str = "clang++", targets: str = TARGETS) -> list[str]:
    """The configuration for one platform; pure so the policy can be tested."""
    if platform not in ("macosx", "windows"):
        raise ValueError(f"unsupported native platform: {platform}")
    # LLVM 23 turns on its export annotations (LLVM_ABI = dllimport on Windows)
    # whenever plugins are enabled, and only a DLL build defines LLVM_EXPORTS; a
    # static Windows build with plugins therefore cannot compile (FileCheck.cpp:
    # "definition of dllimport static field"). The static Windows shape has no
    # plugin support, as in the upstream archive and vcpkg; plugins come with the
    # shared shape.
    plugins = "OFF" if (platform == "windows" and not shared) else "ON"
    args = [
        "-G", "Ninja",
        "-S", str(src / "llvm"),
        "-B", str(build),
        "-DCMAKE_BUILD_TYPE=Release",
        "-DCMAKE_INSTALL_PREFIX=" + str(prefix),
        "-DCMAKE_C_COMPILER=" + cc,
        "-DCMAKE_CXX_COMPILER=" + cxx,
        "-DLLVM_ENABLE_PROJECTS=clang",
        "-DLLVM_TARGETS_TO_BUILD=" + targets,
        "-DLLVM_ENABLE_RTTI=ON",
        "-DLLVM_ENABLE_EH=OFF",
        "-DLLVM_ENABLE_PLUGINS=" + plugins,
        "-DLLVM_ENABLE_TERMINFO=OFF",
        "-DLLVM_ENABLE_LIBEDIT=OFF",
        "-DLLVM_ENABLE_LIBXML2=OFF",
        "-DLLVM_ENABLE_ZLIB=OFF",
        "-DLLVM_ENABLE_ZSTD=OFF",
        "-DLLVM_ENABLE_LIBPFM=OFF",
        "-DLLVM_ENABLE_CURL=OFF",
        "-DLLVM_ENABLE_HTTPLIB=OFF",
        "-DLLVM_ENABLE_Z3_SOLVER=OFF",
        "-DLLVM_INCLUDE_TESTS=OFF",
        "-DLLVM_INCLUDE_EXAMPLES=OFF",
        "-DLLVM_INCLUDE_BENCHMARKS=OFF",
        "-DLLVM_INCLUDE_DOCS=OFF",
        "-DCLANG_INCLUDE_TESTS=OFF",
        "-DLLVM_PARALLEL_LINK_JOBS=1",
    ]
    if platform == "macosx":
        args += [
            "-DCMAKE_INSTALL_RPATH=@loader_path/../lib",
            "-DCMAKE_BUILD_WITH_INSTALL_RPATH=ON",
            "-DCMAKE_OSX_DEPLOYMENT_TARGET=14.0",
            "-DLLVM_BUILD_LLVM_DYLIB=ON",
            "-DLLVM_LINK_LLVM_DYLIB=ON",
            "-DCLANG_LINK_CLANG_DYLIB=ON",
        ]
    else:
        args += [
            "-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL",
        ]
        if shared:
            # LLVM 23 refuses LLVM_LINK_LLVM_DYLIB together with
            # LLVM_EXPORT_SYMBOLS_FOR_PLUGINS (HandleLLVMOptions.cmake): with the
            # shared LLVM.dll a plugin links the DLL and needs no executable export.
            args += [
                "-DLLVM_BUILD_LLVM_DYLIB=ON",
                "-DLLVM_BUILD_LLVM_DYLIB_VIS=ON",
                "-DLLVM_DYLIB_EXPORT_INLINES=ON",
                "-DLLVM_LINK_LLVM_DYLIB=ON",
                "-DCLANG_LINK_CLANG_DYLIB=ON",
            ]
        else:
            args += ["-DLLVM_BUILD_LLVM_C_DYLIB=ON"]
    components = distribution_components(platform, shared)
    if components:
        args.append("-DLLVM_DISTRIBUTION_COMPONENTS=" + ";".join(components))
    return args


def find_apple_clang(env: dict[str, str]) -> tuple[str, str]:
    """The Xcode toolchain's clang/clang++, never whichever `clang` is first on PATH.

    A hosted macOS image can carry another LLVM first on PATH (Homebrew). Its newer
    libc++ headers reference symbols the system libc++ does not export (for example
    std::__1::__hash_memory), so the tools fail to link. The bootstrap compiler is
    Apple Clang with the Xcode SDK's libc++, as designed."""
    found = []
    for name in ("clang", "clang++"):
        done = subprocess.run(["xcrun", "--find", name], text=True, capture_output=True,
                              timeout=60, env=env)
        path = done.stdout.strip()
        if done.returncode != 0 or not path:
            raise PrereqError(f"xcrun cannot find {name}: Xcode command line tools are required")
        found.append(path)
    version = output([found[0], "--version"], env=env).splitlines()[0]
    if "Apple clang" not in version:
        raise PrereqError("the macOS bootstrap compiler must be Apple Clang, found: " + version)
    return found[0], found[1]


def capture_vcvars(vcvars: Path, env: dict[str, str]) -> dict[str, str]:
    """The environment `vcvars64.bat` sets up, read back through a batch file.

    A batch file, not `cmd /c "call ..."` on the command line: Python's argument
    quoting and cmd's disagree on the embedded quotes."""
    with tempfile.TemporaryDirectory() as tmp:
        bat = Path(tmp) / "env.bat"
        bat.write_text(f'@call "{vcvars}" >nul\r\n@if errorlevel 1 exit /b 1\r\n@set\r\n',
                       encoding="utf-8")
        done = subprocess.run(["cmd", "/d", "/c", str(bat)], text=True, capture_output=True,
                              timeout=120, env=env)
    if done.returncode != 0:
        raise PrereqError("vcvars64.bat failed")
    return parse_set_output(done.stdout)


def parse_set_output(text: str) -> dict[str, str]:
    result: dict[str, str] = {}
    for line in text.splitlines():
        if "=" in line and not line.startswith("="):
            k, v = line.split("=", 1)
            result[k] = v
    return result


def prepare_toolchain(platform: str) -> tuple[dict[str, str], str, str, str, str]:
    """Return env, cc, cxx, cmake, ninja; sets up vcvars on Windows."""
    env = os.environ.copy()
    cmake = shutil.which("cmake", path=env.get("PATH"))
    ninja = shutil.which("ninja", path=env.get("PATH"))
    if not cmake or not ninja:
        raise PrereqError("cmake and ninja must be on PATH (the runner images provide both)")
    if platform == "macosx":
        cc, cxx = find_apple_clang(env)
        return env, cc, cxx, cmake, ninja

    # Windows: get the MSVC toolset/SDK environment and locate clang-cl.
    program_files = Path(env.get("ProgramFiles", "C:/Program Files"))
    program_files_x86 = Path(env.get("ProgramFiles(x86)", "C:/Program Files (x86)"))
    vswhere = program_files_x86 / "Microsoft Visual Studio/Installer/vswhere.exe"
    if vswhere.is_file():
        try:
            install = subprocess.run(
                [str(vswhere), "-latest", "-products", "*", "-requires",
                 "Microsoft.VisualStudio.Component.VC.Tools.x86.x64", "-property", "installationPath"],
                text=True, capture_output=True, timeout=60, env=env).stdout.strip()
        except (OSError, subprocess.SubprocessError):
            install = ""
        vcvars = Path(install) / "VC/Auxiliary/Build/vcvars64.bat"
        if install and vcvars.is_file():
            env.update(capture_vcvars(vcvars, env))
    if not shutil.which("ml64", path=env.get("PATH")):
        # The MSVC assembler (LLVM's BLAKE3 uses MASM); without the vcvars
        # environment CMake only reports "Found assembler: ml64" and the build fails.
        raise PrereqError("ml64 is not on PATH: the MSVC x64 toolset environment was not applied")
    candidates = [
        shutil.which("clang-cl", path=env.get("PATH")),
        shutil.which("clang-cl.exe", path=env.get("PATH")),
        program_files / "LLVM/bin/clang-cl.exe",
        Path(env.get("VCToolsInstallDir", "")) / "Llvm/x64/bin/clang-cl.exe",
    ]
    cc = next((str(p) for p in candidates if p and Path(p).is_file()), None)
    if not cc:
        raise PrereqError("clang-cl is required for the Windows kit (VS LLVM or LLVM install)")
    cxx = cc
    return env, cc, cxx, cmake, ninja


def extract_source(tarball: Path, dest: Path) -> int:
    """Extract with Python's tarfile: GNU tar reads `D:\\work\\x.tar` as host:path on
    Windows, and the source archive must unpack the same way on every host.

    Symbolic/hard links that the host refuses to create (no privilege on Windows)
    are skipped and counted; a regular file never is. Members outside `dest` are
    rejected."""
    skipped = 0
    root = dest.resolve()
    with tarfile.open(tarball, "r:xz") as t:
        for m in t:
            target = (root / m.name).resolve()
            if root != target and root not in target.parents:
                raise BuildError("source archive has a member outside the target directory")
            try:
                t.extract(m, root, **({"filter": "data"} if hasattr(tarfile, "data_filter") else {}))
            except OSError:
                if not (m.issym() or m.islnk()):
                    raise
                skipped += 1
    return skipped


def fetch_source(version: str, work: Path, needles: list[str]) -> tuple[Path, str]:
    digest = read_input_digest(INPUTS, version)
    src_parent = work / "src"
    src_dir = src_parent / f"llvm-{version}"
    if src_dir.is_dir():
        return src_dir, digest
    src_parent.mkdir(parents=True, exist_ok=True)
    tarball = src_parent / f"llvm-project-{version}.src.tar.xz"
    if not tarball.is_file():
        log(f"fetching llvm-project {version} source")
        url = (f"https://github.com/llvm/llvm-project/releases/download/llvmorg-{version}/"
               f"llvm-project-{version}.src.tar.xz")
        tmp = tarball.with_suffix(".part")
        try:
            with urllib.request.urlopen(url, timeout=300) as r, tmp.open("wb") as f:
                shutil.copyfileobj(r, f)
        except OSError as exc:
            raise PrereqError(f"source download failed: {exc}") from exc
        tmp.replace(tarball)
    h = hashlib.sha256()
    with tarball.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    if h.hexdigest() != digest:
        raise BuildError("llvm-project source digest does not match tools/res/inputs.txt")
    log("extracting source")
    skipped = extract_source(tarball, src_parent)
    if skipped:
        log(f"extracted; {skipped} link entries skipped (no link privilege on this host)")
    top = src_parent / f"llvm-project-{version}.src"
    if not top.is_dir():
        dirs = [d for d in src_parent.iterdir() if d.is_dir()]
        if len(dirs) != 1:
            raise BuildError("source archive did not produce one top directory")
        top = dirs[0]
    top.rename(src_dir)
    return src_dir, digest


DRY_RUN_TARGETS = {
    "shared": ["LLVM", "clang-cpp", "libclang"],
    "static": ["LLVM-C", "libclang"],
}


def configure_and_build(platform: str, arch: str, version: str, src: Path, work: Path,
                        prefix: Path, env: dict[str, str], cc: str, cxx: str,
                        cmake: str, ninja: str, needles: list[str], *, shape: str,
                        dry_run: bool = False) -> dict[str, float]:
    """One configuration, one shape. No fallback: a failing shape fails the run.

    Returns the elapsed seconds of each phase. A dry run configures with X86 only,
    builds the shape's link targets and does not install.
    """
    jobs = str(max(1, min(os.cpu_count() or 2, 4)))
    build = work / "build"
    if build.exists():
        shutil.rmtree(build)
    if prefix.exists():
        shutil.rmtree(prefix)
    build.mkdir(parents=True)
    prefix.mkdir(parents=True)
    args = cmake_args(platform, arch, version, src, build, prefix,
                      shared=(shape == "shared"), cc=cc, cxx=cxx,
                      targets="X86" if dry_run else TARGETS)
    times: dict[str, float] = {}
    log(f"configuring {platform}-{arch} ({shape}{', dry run' if dry_run else ''})")
    t0 = time.monotonic()
    run_logged([cmake, "-Wno-dev", *args], env=env, cwd=None,
               log_path=work / f"logs/configure-{shape}.log",
               needles=needles, what=f"configure ({shape})")
    times["configure"] = time.monotonic() - t0
    log(f"building {platform}-{arch} ({shape}); this is the long step")
    t0 = time.monotonic()
    components = distribution_components(platform, shape == "shared")
    cmd = [ninja, "-C", str(build), f"-j{jobs}"]
    if dry_run:
        cmd += DRY_RUN_TARGETS[shape]
    elif components:
        # The distribution, plus the one tool the hygiene gate reads PE imports with;
        # it is run from the build tree and never installed.
        cmd += ["distribution", "llvm-readobj"]
    run_logged(cmd, env=env, cwd=None, log_path=work / f"logs/build-{shape}.log",
               needles=needles, what=f"build ({shape})")
    times["build"] = time.monotonic() - t0
    if not dry_run:
        t0 = time.monotonic()
        run_logged([ninja, "-C", str(build),
                    "install-distribution" if components else "install"], env=env, cwd=None,
                   log_path=work / f"logs/install-{shape}.log",
                   needles=needles, what=f"install ({shape})")
        times["install"] = time.monotonic() - t0
    return times


def write_dry_run_report(out: Path, platform: str, arch: str, shape: str,
                         times: dict[str, float], work: Path, disk_before: int,
                         error: str) -> Path:
    """Numbers only: no path, no host identity."""
    disk_after = shutil.disk_usage(work).free
    lines = [
        f"dry run: {platform}-{arch} shape={shape} targets=X86",
        f"cpus: {os.cpu_count()}",
        f"link targets: {' '.join(DRY_RUN_TARGETS[shape])}",
    ]
    lines += [f"{k}_seconds: {v:.0f}" for k, v in times.items()]
    lines.append(f"disk_used_mib: {(disk_before - disk_after) // (1024 * 1024)}")
    lines.append("result: " + ("FAIL" if error else "ok"))
    if error:
        lines.append("error: " + error.splitlines()[0])
    report = out / f"dry-run-{platform}-{arch}-{shape}.txt"
    report.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return report


def required_kit_files(platform: str, version: str, shape: str) -> list[str]:
    major = version.split(".")[0]
    series = ".".join(version.split(".")[:2])
    common = [
        "bin/llvm-config", "bin/llvm-tblgen", "bin/clang", "bin/clang++",
        "lib/cmake/llvm/LLVMConfig.cmake", "lib/cmake/clang/ClangConfig.cmake",
        "include/llvm/IR/Module.h", "include/clang/Basic/Version.h",
        f"lib/clang/{major}/include/stddef.h",
    ]
    if platform == "macosx":
        return common + [
            f"lib/libLLVM.{series}.dylib", f"lib/libclang-cpp.{series}.dylib",
            "lib/libclang.dylib",
        ]
    win = [p + ".exe" if p.startswith("bin/") else p for p in common]
    if shape == "shared":
        win += [
            "bin/LLVM.dll", "bin/clang-cpp.dll", "bin/libclang.dll",
            "lib/LLVM.lib", "lib/clang-cpp.lib", "lib/libclang.lib",
        ]
    else:
        win += [
            "bin/LLVM-C.dll", "lib/LLVM-C.lib", "bin/libclang.dll", "lib/libclang.lib",
        ]
    return win


def probe_command(platform: str, shape: str, cxx: str, src: Path, exe: Path, prefix: Path,
                  cxxflags: list[str], ldflags: list[str], libs: list[str],
                  syslibs: list[str]) -> list[str]:
    """The compile+link command of the consumer probe, in the driver mode the kit's
    own llvm-config flags are written for.

    macOS: GNU driver, `-L`/`-l` names, an rpath to the kit. Windows: llvm-config
    prints MSVC-style flags (`/EHs-c-`, `/GR`, `-std:c++17`, `X.lib`, `-LIBPATH:`),
    so the packaged clang runs in cl mode and everything after `/link` goes to the
    linker."""
    if platform == "macosx":
        cmd = [cxx, "-std=c++17", str(src), *cxxflags, *ldflags, *libs, *syslibs,
               "-Wl,-rpath," + str(prefix / "lib"), "-o", str(exe)]
        if shape == "shared":
            cmd += ["-L" + str(prefix / "lib"), "-lclang-cpp"]
        return cmd
    # /MD: the kit is built with the dynamic CRT (CMAKE_MSVC_RUNTIME_LIBRARY) and so is
    # an mcpp consumer by default; clang-cl would otherwise default to /MT and the
    # linker rejects the RuntimeLibrary mismatch.
    cmd = [cxx, "--driver-mode=cl", "/nologo", "/MD", "/std:c++17", *cxxflags, str(src),
           "/Fe:" + str(exe), "/link", *ldflags, *libs, *syslibs]
    if shape == "shared":
        cmd += ["/LIBPATH:" + str(prefix / "lib"), "clang-cpp.lib"]
    return cmd


def check_contract(platform: str, version: str, prefix: Path, env: dict[str, str],
                   work: Path, needles: list[str], *, shape: str,
                   consumer_cxx: str | None = None) -> str:
    """Assert the kit's files, tools and the native compile/link/run probes.

    The probe is compiled by `consumer_cxx` (D13: the packaged xim:llvm toolchain
    a consumer builds with). Without it the bootstrap compiler is used and the
    result says so in the log; CI always passes it.
    """
    missing = [f for f in required_kit_files(platform, version, shape)
               if not (prefix / f).exists()]
    if platform == "windows" and shape == "static":
        libs = list((prefix / "lib").glob("LLVM*.lib"))
        if len(libs) < 2:
            missing.append("lib/LLVM*.lib component libraries")
    if missing:
        raise BuildError("kit contract files missing: " + ", ".join(missing[:8]))

    def tool(name: str) -> Path:
        return prefix / "bin" / (name + (".exe" if platform == "windows" else ""))

    llvm_config = str(tool("llvm-config"))
    clang = str(tool("clang"))
    env = dict(env)
    env["PATH"] = str(prefix / "bin") + os.pathsep + env.get("PATH", "")
    try:
        if output([llvm_config, "--version"], env=env, cwd=work) != version:
            raise BuildError("llvm-config does not report the requested version")
        if output([llvm_config, "--has-rtti"], env=env, cwd=work) != "YES":
            raise BuildError("kit has RTTI off")
        targets = output([llvm_config, "--targets-built"], env=env, cwd=work).split()
        if not {"X86", "AMDGPU", "SPIRV"} <= set(targets):
            raise BuildError("kit targets are incomplete: " + " ".join(targets))
        shared_mode = output([llvm_config, "--shared-mode"], env=env, cwd=work)
        want_mode = "shared" if shape == "shared" else "static"
        if shared_mode != want_mode:
            raise BuildError(f"shared-mode is {shared_mode}, expected {want_mode}")
        if version not in output([clang, "--version"], env=env, cwd=work):
            raise BuildError("clang --version does not report the requested version")
    except (BuildError, subprocess.SubprocessError) as exc:
        if isinstance(exc, BuildError):
            raise
        raise BuildError(f"tool probe failed: {exc}") from exc

    # Native compile, link and run probe: LLVM core plus the Clang API header.
    probe_dir = work / "probes"
    probe_dir.mkdir(parents=True, exist_ok=True)
    probe_src = probe_dir / "probe.cpp"
    probe_src.write_text(
        "#include <llvm/Config/llvm-config.h>\n"
        "#include <llvm/IR/Module.h>\n"
        "#include <clang/Basic/Version.h>\n"
        "#include <cstdio>\n"
        "int main() {\n"
        "  llvm::LLVMContext ctx;\n"
        "  llvm::Module mod(\"probe\", ctx);\n"
        "  std::printf(\"%s\\n\", LLVM_VERSION_STRING);\n"
        "  return 0;\n"
        "}\n", encoding="utf-8")
    if consumer_cxx:
        cxx = consumer_cxx
        log("consumer probe: packaged toolchain " +
            output([cxx, "--version"], env=env, cwd=work).splitlines()[0])
    else:
        cxx = (shutil.which("clang++") or "clang++") if platform == "macosx" else str(tool("clang++"))
        log("consumer probe: bootstrap compiler only (not the D13 contract)")
    def config(*opts: str) -> list[str]:
        return output([llvm_config, *opts], env=env, cwd=work).split()

    exe = probe_dir / ("probe.exe" if platform == "windows" else "probe")
    run_env = dict(env)
    run_env["PATH"] = str(prefix / "bin") + os.pathsep + run_env.get("PATH", "")
    if shape == "shared":
        # Load libclang-cpp together with libLLVM: Clang's version string lives in
        # clang-cpp, so calling it proves both shared libraries resolve at run time.
        probe_src.write_text(
            probe_src.read_text(encoding="utf-8").replace(
                "  return 0;", "  std::printf(\"%s\\n\", clang::getClangFullVersion().c_str());\n"
                "  return 0;"), encoding="utf-8")
    cmd = probe_command(platform, shape, cxx, probe_src, exe, prefix,
                        config("--cxxflags"), config("--ldflags"),
                        config("--libs", "core"), config("--system-libs"))
    run_logged(cmd, env=run_env, cwd=probe_dir, log_path=work / "logs/probe-build.log",
               needles=needles, what="native compile/link probe")
    got = output([str(exe)], env=run_env, cwd=probe_dir).splitlines()
    if not got or got[0] != version:
        raise BuildError("native probe reported an unexpected LLVM version")
    if shape == "shared" and (len(got) < 2 or version not in got[1]):
        raise BuildError("shared probe could not load clang-cpp with libLLVM")
    return shape


def scrub_and_check(payload: Path, platform: str, needles: list[str],
                    readobj: Path | None, work: Path, vc_runtime: str = "toolset") -> None:
    run_logged([sys.executable, str(NEUTRALIZE), str(payload), *needles],
               env=None, cwd=None, log_path=work / "logs/neutralize.log",
               needles=needles, what="build-path neutralisation")
    cmd = [sys.executable, str(HYGIENE), str(payload), "--platform", platform,
           "--vc-runtime", vc_runtime]
    for n in needles:
        cmd += ["--needle", n]
    if readobj and readobj.is_file():
        cmd += ["--readobj", str(readobj)]
    run_logged(cmd, env=None, cwd=None, log_path=work / "logs/hygiene.log",
               needles=needles, what="asset hygiene gate")


def make_provenance(platform: str, arch: str, version: str, source_digest: str,
                    shape: str, compiler: str, cmake: str, ninja: str,
                    python: str) -> str:
    config = ("Release; LLVM_ENABLE_PROJECTS=clang; LLVM_TARGETS_TO_BUILD=X86;AMDGPU;SPIRV; "
              "RTTI on; plugins " + ("off" if (platform == "windows" and shape != "shared") else "on") + "; optional terminfo/libedit/libxml2/zlib/zstd/libpfm/curl/"
              "httplib/z3 off; tests/examples/benchmarks/docs off")
    if platform == "macosx":
        config += "; shared libLLVM + libclang-cpp + libclang; deployment target 14.0"
    elif shape == "shared":
        config += "; Windows shared superset LLVM.dll + clang-cpp.dll + libclang.dll"
    else:
        config += "; Windows static baseline LLVM*.lib + LLVM-C.dll + libclang.dll"
    return (
        f"llvm-family {version} for {platform}-{arch}\n\n"
        f"source:    llvm-project release llvmorg-{version}, "
        f"llvm-project-{version}.src.tar.xz, sha256 {source_digest} (tools/res/inputs.txt)\n"
        "script:    tools/res/graphics/build-llvm-family-native.py\n"
        f"config:    {config}\n"
        f"toolchain: {compiler}; cmake {cmake}; ninja {ninja}; python {python}\n"
        f"shape:     {shape}\n"
        "checks:    kit contract, llvm-config and clang probes, native compile/link/run probe, "
        "build-path neutralisation, asset hygiene scan (paths and dependency closure)\n"
        "note:      the build machine's paths and tool identities are not recorded in this file\n"
    )


GITHUB_ASSET_LIMIT = 2 * 1024 ** 3 - 16 * 1024 ** 2


def check_asset_size(archive: Path) -> None:
    """A GitHub release asset is limited to 2 GiB; fail here, with the size, rather
    than after the upload step."""
    size = archive.stat().st_size
    log(f"{archive.name}: {size // (1024 * 1024)} MiB")
    if size > GITHUB_ASSET_LIMIT:
        raise BuildError(f"{archive.name} is {size // (1024 * 1024)} MiB, over the "
                         "2 GiB release asset limit: trim the payload")


def pack(src: Path, archive: Path, top: str) -> None:
    archive.parent.mkdir(parents=True, exist_ok=True)
    if archive.suffix == ".zip":
        with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, allowZip64=True) as z:
            for p in sorted(src.rglob("*")):
                rel = p.relative_to(src).as_posix()
                if p.is_dir():
                    continue
                if p.is_symlink():
                    z.writestr(f"{top}/{rel}", os.readlink(p))
                else:
                    z.write(p, f"{top}/{rel}")
    else:
        with tarfile.open(archive, "w:gz") as t:
            t.add(src, arcname=top, recursive=True)
    h = hashlib.sha256()
    with archive.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    archive.with_name(archive.name + ".sha256").write_text(
        f"{h.hexdigest()}  {archive.name}\n", encoding="utf-8")


def archive_names(platform: str, arch: str, version: str, shape: str) -> tuple[str, str | None]:
    """(kit, runtime companion or None). Windows names carry the shape (review only)."""
    ext = "zip" if platform == "windows" else "tar.gz"
    suffix = f"-{shape}" if platform == "windows" else ""
    kit = f"llvm-dev-{version}-{platform}-{arch}{suffix}.{ext}"
    if platform == "windows" and shape != "shared":
        return kit, None  # D10: the static shape has no shared libLLVM to ship
    return kit, f"libllvm-{version}-{platform}-{arch}{suffix}.{ext}"


def pack_runtime_companion(prefix: Path, rt_root: Path, platform: str, shape: str) -> None:
    if rt_root.exists():
        shutil.rmtree(rt_root)
    (rt_root / ("lib" if platform == "macosx" else "bin")).mkdir(parents=True)
    if platform == "macosx":
        for p in sorted((prefix / "lib").glob("libLLVM*.dylib")):
            dest = rt_root / "lib" / p.name
            if p.is_symlink():
                dest.symlink_to(os.readlink(p))
            else:
                shutil.copy2(p, dest)
        return
    if shape != "shared":
        raise BuildError("the static shape has no runtime companion (D10)")
    for name in ("LLVM.dll", "LLVM-C.dll"):
        p = prefix / "bin" / name
        if p.is_file():
            shutil.copy2(p, rt_root / "bin" / name)


def copy_logs(work: Path, log_out: Path | None, needles: list[str]) -> None:
    """Scrubbed copies of every build log, for diagnosing a failed run."""
    if log_out is None or not (work / "logs").is_dir():
        return
    log_out.mkdir(parents=True, exist_ok=True)
    for p in sorted((work / "logs").glob("*.log")):
        text = p.read_text(encoding="utf-8", errors="replace")
        (log_out / p.name).write_text(redact(text, needles), encoding="utf-8")


def build(platform: str, arch: str, version: str, out: Path, work: Path,
          what: str, keep_build: bool, *, shape: str = "shared",
          consumer_cxx: str | None = None, log_out: Path | None = None,
          dry_run: bool = False) -> None:
    host = hostplatform.system()
    machine = hostplatform.machine()
    actual_machine = "arm64" if machine in ("arm64", "aarch64") else (
        "x86_64" if machine in ("x86_64", "AMD64", "amd64") else machine)
    if what not in ("llvm-dev", "libllvm", "llvm-family"):
        raise PrereqError(f"unsupported --what {what}")
    if platform == "macosx" and shape != "shared":
        raise PrereqError("macOS has only the shared shape")
    if platform == "macosx" and (host != "Darwin" or actual_machine != "arm64"):
        raise PrereqError("macosx-arm64 must be built natively on an arm64 macOS host")
    if platform == "windows" and (host != "Windows" or actual_machine != "x86_64"):
        raise PrereqError("windows-x86_64 must be built natively on an x86_64 Windows host")

    out = out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    work = work.resolve()
    work.mkdir(parents=True, exist_ok=True)
    (work / "logs").mkdir(exist_ok=True)
    needles = [str(work), str(REPO_ROOT), str(Path.home()),
               os.environ.get("RUNNER_TEMP", ""), os.environ.get("RUNNER_WORKSPACE", ""),
               os.environ.get("GITHUB_WORKSPACE", ""), tempfile.gettempdir()]
    needles = expand_needles(needles, platform)
    work_needles = needles
    finished = False
    try:
        env, cc, cxx, cmake, ninja = prepare_toolchain(platform)
        src, source_digest = fetch_source(version, work, needles)
        work_needles = expand_needles(
            needles + [str(src), str(work / "build"), str(work / "dist"),
                       str(work / "payload")], platform)
        prefix = work / "dist" / f"llvm-dev-{version}"
        if dry_run:
            run_dry_run(platform, arch, version, out, work, src, prefix, env, cc, cxx,
                        cmake, ninja, work_needles, shape)
            finished = True
            return
        configure_and_build(platform, arch, version, src, work, prefix, env, cc, cxx,
                            cmake, ninja, work_needles, shape=shape)
        check_contract(platform, version, prefix, env, work, work_needles,
                       shape=shape, consumer_cxx=consumer_cxx)
        compiler_ver = output([cc, "--version"], env=env).splitlines()[0]
        cmake_ver = output([cmake, "--version"], env=env).splitlines()[0]
        ninja_ver = output([ninja, "--version"], env=env).splitlines()[0]
        py_ver = hostplatform.python_version()
        prov = make_provenance(platform, arch, version, source_digest, shape,
                               compiler_ver, cmake_ver, ninja_ver, py_ver)
        (prefix / "README.provenance").write_text(prov, encoding="utf-8")
        readobj = prefix / "bin" / ("llvm-readobj.exe" if platform == "windows"
                                    else "llvm-readobj")
        if not readobj.is_file():  # a trimmed kit does not install it
            readobj = work / "build" / "bin" / readobj.name
        kit_name, rt_name = archive_names(platform, arch, version, shape)
        rt_root = work / "payload" / f"libllvm-{version}"
        if rt_name:
            # The runtime companion comes from the same install tree.
            pack_runtime_companion(prefix, rt_root, platform, shape)
            (rt_root / "README.provenance").write_text(
                prov + "\nnote:      libllvm payload carries the library half of the same build\n",
                encoding="utf-8")
        scrub_and_check(prefix, platform, work_needles, readobj, work, "toolset")
        if rt_name:
            scrub_and_check(rt_root, platform, work_needles, readobj, work, "declared")
        log(f"packaging {kit_name}" + (f" and {rt_name}" if rt_name else "")
            + f" (shape={shape})")
        pack(prefix, out / kit_name, f"llvm-dev-{version}")
        check_asset_size(out / kit_name)
        if rt_name:
            pack(rt_root, out / rt_name, f"libllvm-{version}")
            check_asset_size(out / rt_name)
        log("done")
        finished = True
    finally:
        copy_logs(work, log_out, work_needles)
        if finished and not keep_build:
            shutil.rmtree(work, ignore_errors=True)


def run_dry_run(platform: str, arch: str, version: str, out: Path, work: Path,
                src: Path, prefix: Path, env: dict[str, str], cc: str, cxx: str,
                cmake: str, ninja: str, needles: list[str], shape: str) -> None:
    disk_before = shutil.disk_usage(work).free
    times: dict[str, float] = {}
    error = ""
    try:
        times = configure_and_build(platform, arch, version, src, work, prefix, env, cc,
                                    cxx, cmake, ninja, needles, shape=shape, dry_run=True)
    except BuildError as exc:
        error = redact(str(exc), needles)
    report = write_dry_run_report(out, platform, arch, shape, times, work, disk_before, error)
    log(f"dry run report: {report.name}")
    if error:
        raise BuildError("dry run failed: " + error.splitlines()[0])


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--version", default="23.1.3")
    ap.add_argument("--platform", required=True, choices=("macosx", "windows"))
    ap.add_argument("--arch", required=True, choices=("arm64", "x86_64"))
    ap.add_argument("--shape", default="shared", choices=("shared", "static"),
                    help="Windows only: shared clang-cl superset or static industry shape")
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--work", type=Path, default=None)
    ap.add_argument("--what", default="llvm-dev",
                    help="review package name; the family script emits the archives of "
                         "the shape (kit, and the runtime companion when it exists)")
    ap.add_argument("--consumer-cxx", default=None,
                    help="C++ compiler of the packaged xim:llvm toolchain used for the "
                         "consumer probe (D13)")
    ap.add_argument("--log-out", type=Path, default=None,
                    help="directory receiving scrubbed copies of the build logs")
    ap.add_argument("--dry-run", action="store_true",
                    help="configure with X86 only, build the shape's link targets, "
                         "write a timing/disk report, package nothing")
    ap.add_argument("--keep-build", action="store_true")
    args = ap.parse_args(argv)
    work = args.work or Path(tempfile.mkdtemp(prefix="llvm-family-"))
    try:
        build(args.platform, args.arch, args.version, args.out, work, args.what,
              args.keep_build, shape=args.shape, consumer_cxx=args.consumer_cxx,
              log_out=args.log_out, dry_run=args.dry_run)
    except PrereqError as exc:
        print(f"[llvm-native] prerequisite: {exc}", file=sys.stderr)
        return 3
    except (BuildError, OSError, subprocess.SubprocessError) as exc:
        print(f"[llvm-native] FAIL: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
