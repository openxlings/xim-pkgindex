"""Pop package contracts and bounded, credential-free offline CLI acceptance."""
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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/p/pop.lua"
ROOT = Path(__file__).resolve().parents[2]
VERSION = "0.5.0"
PAYLOAD = (
    "LICENSE", "README.md", "completions/pop.bash", "completions/pop.fish",
    "completions/pop.zsh", "manpages/pop.1.gz",
)


@pytest.mark.static
@pytest.mark.parametrize("check", [
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds, assert_config_registers_package_name,
])
def test_metadata(check):
    check(parse_xpkg(PKG_FILE))


@pytest.mark.static
def test_resource_matrix():
    assert_no_typos(PKG_FILE)
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua is required to evaluate the resource matrix")
    subprocess.run([lua, "-", str(ROOT / PKG_FILE)], input=r'''
import = function() end
dofile(arg[1])
assert(package.spec == "2" and package.name == "pop")
assert(package.licenses[1] == "MIT" and package.programs[1] == "pop")
assert(package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
local platforms = {linux="Linux", macosx="Darwin", windows="Windows"}
local arch_alias = {x86_64="x86_64", aarch64="arm64"}
local update = package.extensions.autoupdate
assert(update.source == "https://github.com/charmbracelet/pop/releases")
assert(update.resources.CN == nil)
local count = 0
for platform, upstream in pairs(platforms) do
    local section = assert(package.xpm[platform])
    local version = section.latest.ref
    local entry = assert(section[version])
    local ext = platform == "windows" and "zip" or "tar.gz"
    local base = "https://github.com/charmbracelet/pop/releases/download/"
    assert(section.source == base .. "v${version}/pop_${version}_"
        .. upstream .. "_${arch_alias}." .. ext)
    for _, arch in ipairs(package.archs) do
        local supported = platform ~= "windows" or arch == "x86_64"
        local template = update.resources.GLOBAL.url[platform][arch]
        if supported then
            local hash = assert(entry.sha256[arch])
            assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
            assert(entry.arch_alias[arch] == arch_alias[arch])
            assert(template == base .. "${tag}/pop_${version}_" .. upstream
                .. "_" .. arch_alias[arch] .. "." .. ext)
            count = count + 1
        else
            assert(entry.sha256[arch] == nil and template == nil)
        end
    end
end
assert(count == 5)
''', text=True, capture_output=True, check=True, timeout=15)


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
    assert set(re.findall(r'import\("([^"]+)"\)', content)) <= {
        "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.(?:host|exists|curdir)\(|raise\()", content)


@pytest.mark.index
def test_register():
    assert_xim_add_succeeds(PKG_FILE)


def _xlings():
    suffix = ".exe" if os.name == "nt" else ""
    candidate = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    executable = str(candidate) if candidate.is_file() else shutil.which("xlings" + suffix)
    assert executable, "xlings executable is missing"
    return executable


def _shim():
    subos = Path(xlings_home()) / "subos"
    for name in dict.fromkeys((os.environ.get("XLINGS_TEST_SUBOS", "current"), "default")):
        shim = subos / name / "bin" / ("pop.exe" if os.name == "nt" else "pop")
        if shim.is_file():
            return shim
    pytest.fail(f"Missing Pop shim under {subos}")


@pytest.mark.lifecycle
def test_install():
    env = os.environ.copy()
    subos = Path(xlings_home()) / "subos" / os.environ.get("XLINGS_TEST_SUBOS", "default")
    env["XLINGS_BIN"] = str(subos / "bin")
    env["XLINGS_SUBOS_LIB"] = str(subos / "lib")
    result = subprocess.run([_xlings(), "install", under_test("pop", VERSION), "-y"],
                            capture_output=True, text=True, timeout=180, env=env)
    assert result.returncode == 0, result.stdout + result.stderr
    assert _shim().is_file()
    namespace = under_test("pop").split(":")[0]
    payload = Path(xlings_home()) / "data/xpkgs" / f"{namespace}-x-pop" / VERSION
    for name in (*PAYLOAD, "pop.exe" if os.name == "nt" else "pop"):
        assert (payload / name).is_file(), f"Missing Pop payload: {name}"


def _offline(tmp_path, *args, body=""):
    # Pop auto-discovers OAuth tokens. Redirect every platform's config root and
    # remove all delivery credentials; never consult the developer's mail setup.
    env = {key: value for key, value in os.environ.items()
           if not key.startswith("POP_") and key != "RESEND_API_KEY"}
    for key in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME", "XDG_DATA_HOME"):
        env[key] = str(tmp_path)
    env["NO_COLOR"] = "1"
    return subprocess.run([str(_shim()), *args], input=body, capture_output=True,
                          text=True, timeout=15, env=env, cwd=tmp_path)


@pytest.mark.verify
def test_version_and_help(tmp_path):
    version = _offline(tmp_path, "--version")
    assert version.returncode == 0, version.stdout + version.stderr
    assert f"pop version v{VERSION}" in version.stdout
    help_result = _offline(tmp_path, "--help")
    assert help_result.returncode == 0
    for flag in ("--preview", "--smtp.host", "--smtp.port", "--body", "--to"):
        assert flag in help_result.stdout


@pytest.mark.verify
@pytest.mark.parametrize("args,expected", [
    ([], "POP_SMTP_HOST"),
    (["--from", "sender@example.invalid", "--to", "recipient@example.invalid",
      "--subject", "Offline package acceptance", "--body", "# Local body"], "POP_SMTP_HOST"),
    (["--smtp.password", "non-secret-test-value"], "SMTP password provided without an SMTP username"),
    (["--smtp.port", "not-a-number"], 'invalid argument "not-a-number"'),
])
def test_offline_validation_without_delivery(tmp_path, args, expected):
    result = _offline(tmp_path, *args)
    assert result.returncode == 1
    assert expected in result.stdout + result.stderr
    assert "connecting to SMTP" not in result.stdout + result.stderr


@pytest.mark.verify
def test_preview_with_piped_markdown_does_not_launch_tui(tmp_path):
    # --preview is interactive, not a dry-run renderer. In non-TTY mode upstream
    # consumes the Markdown then prints usage, without connecting or sending.
    result = _offline(tmp_path, "--preview", "--smtp.host", "smtp.invalid",
                      "--from", "sender@example.invalid", "--to", "recipient@example.invalid",
                      "--subject", "Offline preview", body="# Local Markdown\n\nNot sent.\n")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "Usage:" in result.stdout + result.stderr
    assert "connecting to SMTP" not in result.stdout + result.stderr
    assert "Email sent" not in result.stdout + result.stderr
