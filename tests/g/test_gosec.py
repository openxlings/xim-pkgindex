"""gosec's supported resources and real, offline Go security analysis."""
import json
import os
from pathlib import Path
import re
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

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/g/gosec.lua"
VERSION = "2.30.0"


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(PKG_FILE)
    for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                  assert_valid_xvm_node_kinds, assert_config_registers_package_name):
        check(meta)
    assert_no_typos(PKG_FILE)
    assert meta.programs == ["gosec"]
    assert meta.has_installed and meta.has_install and meta.has_uninstall


@pytest.mark.static
def test_supported_resources_and_go_dependency():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua is required to evaluate the resource matrix")
    result = subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.licenses[1] == "Apache-2.0")
assert(#package.archs == 1 and package.archs[1] == "x86_64")
assert(package.xpm.macosx == nil)
local hashes = {
    linux = "3fcce2c4e802ff4169217874602a7df355e9a37bcb6ffaa34b08f3d5f336cdfb",
    windows = "503bdfe6155584f2497ef855846b66406bce5b574ce1a9c7a7bb171aff2caa02",
}
local update = package.extensions.autoupdate
assert(update.source == "https://github.com/securego/gosec/releases")
assert(update.resources.CN == nil)
for platform, hash in pairs(hashes) do
    local section = assert(package.xpm[platform])
    assert(section.latest.ref == "2.30.0")
    assert(section.deps[1] == "xim:go@>=1.25" and #section.deps == 1)
    local entry = section[section.latest.ref]
    assert(entry.sha256.x86_64 == hash and entry.sha256.aarch64 == nil)
    assert(entry.arch_alias.x86_64 == "amd64")
    assert(section.source == "https://github.com/securego/gosec/releases/download/v${version}/gosec_${version}_"
        .. platform .. "_${arch_alias}.tar.gz")
    local urls = update.resources.GLOBAL.url[platform]
    assert(urls.x86_64 == "https://github.com/securego/gosec/releases/download/${tag}/gosec_${version}_"
        .. platform .. "_amd64.tar.gz")
    assert(urls.aarch64 == nil)
end
''', text=True, capture_output=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_no_direct_pkg_manager,
    assert_uses_new_api,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_supported_hook_apis():
    content = (ROOT / PKG_FILE).read_text()
    assert set(re.findall(r'import\("([^\"]+)"\)', content)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.shell",
        "xim.pkgindex.winpath",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|arch|exists|curdir)\(|raise\()", content)


def _env():
    env = os.environ.copy()
    # Both destinations must be explicit: defaults may retain literal @xlings.
    subos = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "default")
    env["XLINGS_BIN"] = str(subos / "bin")
    env["XLINGS_SUBOS_LIB"] = str(subos / "lib")
    return env


def _xlings():
    suffix = ".exe" if os.name == "nt" else ""
    candidate = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    executable = str(candidate) if candidate.is_file() else shutil.which("xlings" + suffix)
    assert executable, "xlings executable is missing"
    return executable


def _run_xlings(*args):
    assert os.environ.get("XLINGS_HOME"), "Runtime checks require an explicit isolated XLINGS_HOME"
    result = subprocess.run([_xlings(), *args], env=_env(), text=True,
                            capture_output=True, timeout=300, stdin=subprocess.DEVNULL)
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout + result.stderr


def _register():
    output = _run_xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))
    assert "[error]" not in output.lower(), output
    local = Path(xlings_home()) / "data" / "xim-pkgindex-local"
    if local.is_dir():
        # Without the sibling helpers, libxpkg can silently import proxy stubs.
        shutil.copytree(ROOT / "libs", local / "libs", dirs_exist_ok=True)


@pytest.mark.index
def test_register_and_search():
    _register()
    assert under_test("gosec") in _run_xlings("search", "gosec")


@pytest.fixture(scope="module")
def installed_gosec():
    _register()
    target = under_test("gosec", VERSION)
    output = _run_xlings("install", target, "-y")
    assert "[error]" not in output.lower(), output
    home = Path(xlings_home())
    namespace = target.split(":", 1)[0]
    payload = home / "data" / "xpkgs" / f"{namespace}-x-gosec" / VERSION
    exe = "gosec.exe" if os.name == "nt" else "gosec"
    for name in (exe, "LICENSE.txt", "README.md"):
        assert (payload / name).is_file(), f"Missing real payload: {payload / name}"
    names = dict.fromkeys((os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"))
    shim = next((home / "subos" / name / "bin" / exe for name in names
                 if (home / "subos" / name / "bin" / exe).is_file()), None)
    assert shim is not None, "The gosec shim was not created in XLINGS_HOME"
    assert shim.absolute().is_relative_to(home.absolute())
    yield shim
    _run_xlings("remove", target, "-y")
    assert not shim.exists() and not shim.is_symlink(), "gosec shim leaked after uninstall"
    assert not payload.exists(), "gosec payload leaked after uninstall"
    for config in (home / "subos").glob("*/.xlings.json"):
        workspace = json.loads(config.read_text()).get("workspace") or {}
        assert "gosec" not in json.dumps(workspace), f"gosec registration leaked in {config}"


@pytest.mark.lifecycle
def test_real_payload_and_shim(installed_gosec):
    result = subprocess.run([str(installed_gosec), "-version"], env=_env(),
                            text=True, capture_output=True, timeout=30)
    assert result.returncode == 0, result.stdout + result.stderr
    assert VERSION in result.stdout + result.stderr


@pytest.mark.verify
@pytest.mark.parametrize("unsafe", [False, True], ids=["safe", "hardcoded-credential"])
def test_offline_go_security_report(installed_gosec, tmp_path, unsafe):
    (tmp_path / "go.mod").write_text("module example.com/gosec-acceptance\n\ngo 1.25\n")
    declaration = 'const password = "b7Q!m2V@x9L#r4T$"' if unsafe else 'const greeting = "hello"'
    variable = "password" if unsafe else "greeting"
    (tmp_path / "main.go").write_text(
        f"package main\n{declaration}\nfunc main() {{ _ = {variable} }}\n")
    env = _env()
    env.pop("GOROOT", None)
    env.update({
        "PATH": str(installed_gosec.parent) + os.pathsep + env.get("PATH", ""),
        "GOTOOLCHAIN": "local", "GOPROXY": "off", "GOSUMDB": "off",
        "GOWORK": "off", "GOENV": "off", "CGO_ENABLED": "0",
        "GOCACHE": str(tmp_path / "go-cache"),
        "GOMODCACHE": str(tmp_path / "module-cache"),
        "GOPATH": str(tmp_path / "go-path"),
    })
    go = installed_gosec.parent / ("go.exe" if os.name == "nt" else "go")
    assert go.is_file(), "Declared xim:go dependency did not create a managed Go shim"
    version = subprocess.run([str(go), "version"], env=env, text=True,
                             capture_output=True, timeout=30)
    assert version.returncode == 0, version.stdout + version.stderr
    assert "go version go1." in version.stdout
    result = subprocess.run([str(installed_gosec), "-include=G101", "-fmt=json", "./..."],
                            cwd=tmp_path, env=env, text=True, capture_output=True, timeout=180)
    assert result.returncode == (1 if unsafe else 0), result.stdout + result.stderr
    report = json.loads(result.stdout)
    assert not report.get("Golang errors"), report
    assert report["Stats"]["files"] == 1, report
    issues = report.get("Issues") or []
    if unsafe:
        assert any(issue["rule_id"] == "G101" and "main.go" in issue["file"]
                   and "b7Q!m2V@x9L#r4T$" in issue["code"] for issue in issues), report
        assert report["Stats"]["found"] >= 1
    else:
        assert issues == [] and report["Stats"]["found"] == 0, report
