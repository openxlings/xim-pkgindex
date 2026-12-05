"""Firecracker's upstream resource matrix, payload normalization and isolation."""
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
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/f/firecracker.lua"
ROOT = Path(__file__).resolve().parents[2]
PROGRAMS = {
    "firecracker", "jailer", "cpu-template-helper", "rebase-snap",
    "seccompiler-bin", "snapshot-editor",
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(PKG_FILE)
    assert meta.spec == "2"
    assert meta.name == "firecracker"
    assert meta.pkg_type == "package"
    assert len(meta.programs) == len(PROGRAMS)
    assert set(meta.programs) == PROGRAMS
    assert meta.has_xvm_enable
    assert set(meta.platforms) == {"linux"}
    for field in ("homepage", "repo", "docs", "licenses", "status", "categories", "keywords"):
        assert re.search(rf"\b{field}\s*=", meta.raw_content), field


@pytest.mark.static
def test_verified_resources_and_update_templates():
    lua = shutil.which("lua") or shutil.which("lua5.4")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    script = r'''
import = function() end
dofile(arg[1])
local verified = {
    x86_64 = "1ac8eec866dd5eea14efecf6323e22b23eea24054545338a5b34bc5bca6623cd",
    aarch64 = "2a6130ff0338901ff9d7fbd73ce046c6b1c6123889dc84a34d678aa53bd0c0c2",
}
local linux = package.xpm.linux
local version = linux.latest.ref
assert(version == "1.18.0")
local release = assert(linux[version])
assert(#package.archs == 2)
local seen = {}
for _, arch in ipairs(package.archs) do
    assert(verified[arch] and not seen[arch], "unsupported or duplicate architecture")
    seen[arch] = true
    local digest = assert(release.sha256[arch], "missing architecture checksum")
    assert(#digest == 64 and digest:match("^[0-9a-f]+$"))
    assert(digest == verified[arch], "checksum differs from the upstream sidecar")
    local expected = "https://github.com/firecracker-microvm/firecracker/releases/download/v"
        .. version .. "/firecracker-v" .. version .. "-" .. arch .. ".tgz"
    local resolved = package.xpm.source:gsub("%$%{version%}", version):gsub("%$%{arch%}", arch)
    assert(resolved == expected, "source must resolve to the verified upstream asset")
    local update = package.extensions.autoupdate.resources.GLOBAL.url.linux[arch]
    assert(update:gsub("%$%{tag%}", "v" .. version) == expected,
        "automatic updates must select the same architecture and archive layout")
end
for arch in pairs(release.sha256) do assert(seen[arch], "undeclared architecture") end
for platform in pairs(package.xpm) do
    assert(platform == "source" or platform == "linux", "unverified platform")
end
assert(package.extensions.autoupdate.source ==
    "https://github.com/firecracker-microvm/firecracker/releases")
'''
    result = subprocess.run(
        [lua, "-", str(ROOT / PKG_FILE)], input=script,
        text=True, capture_output=True, timeout=10,
    )
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.static
def test_archive_layout_and_payload_checks(meta):
    source = meta.raw_content
    assert meta.has_install and meta.has_installed
    assert 'pkginfo.install_file():match("firecracker%-(v[^/]+)%.tgz$")' in source
    assert 'payload.unpack({ extracted = "release-" .. suffix })' in source
    assert 'os.mv(dir .. "/" .. name .. "-" .. suffix, dir .. "/" .. name)' in source
    assert 'table.insert(required_files, name)' in source
    assert 'table.insert(required_files, name .. ".json")' in source
    for filename in ("LICENSE", "NOTICE", "THIRD-PARTY", "firecracker_spec.yaml", "seccomp-filter.json"):
        assert f'"{filename}"' in source
    assert "return payload.require(required_files)" in source
    assert "return payload.present(required_files)" in source


@pytest.mark.static
def test_all_programs_registered_and_removed(meta):
    assert meta.has_config and meta.has_uninstall
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    config = meta.raw_content.split("function config()", 1)[1].split("function uninstall()", 1)[0]
    uninstall = meta.raw_content.split("function uninstall()", 1)[1]
    assert "for _, name in ipairs(programs) do" in config
    assert 'xvm.add(name, { bindir = pkginfo.install_dir() })' in config
    assert "for _, name in ipairs(programs) do" in uninstall
    assert "xvm.remove(name)" in uninstall


@pytest.mark.isolation
def test_subos_isolation():
    assert_no_exec_xvm(PKG_FILE)
    assert_no_bashrc_modification(PKG_FILE)
    assert_no_direct_path_modification(PKG_FILE)
    assert_no_direct_pkg_manager(PKG_FILE)
    assert_uses_new_api(PKG_FILE)


@pytest.mark.index
def test_index_registration():
    assert_xim_add_succeeds(PKG_FILE)

@pytest.mark.isolation
def test_runtime_api_boundary(meta):
    assert set(meta.imports) == {
        "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(
        r"\b(?:path\.|is_host\s*\(|os\.(?:host|arch|curdir|exists|execv|files)\s*\(|raise\s*\(|try\s*\{)",
        meta.raw_content,
    )
    assert not re.search(r"\b(?:chmod|chown|usermod|setcap|sysctl|modprobe|sudo)\b", meta.raw_content)
