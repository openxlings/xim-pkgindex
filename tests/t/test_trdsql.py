"""Portable resources and real, isolated SQL-on-files lifecycle coverage."""
import csv
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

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
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = str(ROOT / "pkgs/t/trdsql.lua")
VERSION = os.environ.get("XLINGS_TEST_VERSION", "1.2.3")


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
def test_metadata(meta):
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert meta.spec == "2"
    assert meta.name == "trdsql"
    assert meta.programs == ["trdsql"]
    assert set(meta.platforms) == {"linux", "macosx", "windows"}
    assert meta.has_installed and meta.has_install and meta.has_config and meta.has_uninstall
    assert meta.has_xvm_enable
    assert_config_registers_package_name(meta)
    assert_valid_xvm_node_kinds(meta)
    assert_no_typos(PKG_FILE)


@pytest.mark.static
def test_resources_and_autoupdate():
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua is needed to evaluate resource tables")
    script = '''
import = function() end
assert(loadfile(arg[1]))()
assert(package.repo == "https://github.com/noborus/trdsql")
assert(package.licenses[1] == "MIT")
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.38")
local update = package.extensions.autoupdate
assert(update.source == package.repo .. "/releases")
assert(update.resources.GLOBAL.required == true)
for platform, upstream in pairs({linux="linux", macosx="darwin", windows="windows"}) do
    local resource = assert(package.xpm[platform])
    local version = resource.latest.ref
    local entry = assert(resource[version])
    local archs = platform == "windows" and {"x86_64"} or {"x86_64", "aarch64"}
    if platform == "windows" then
        assert(entry.sha256.aarch64 == nil)
        assert(update.resources.GLOBAL.url.windows.aarch64 == nil)
    end
    for _, arch in ipairs(archs) do
        local hash = assert(entry.sha256[arch])
        assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
        local url = resource.source:gsub("%${version}", version)
            :gsub("%${arch_alias}", entry.arch_alias[arch])
        local template = assert(update.resources.GLOBAL.url[platform][arch])
        local expected = template:gsub("%${tag}", "v" .. version):gsub("%${version}", version)
        assert(url == expected, platform .. "/" .. arch .. " resource drift")
        assert(url:find("_" .. upstream .. "_", 1, true))
        assert(not url:find("linux_old", 1, true))
    end
end
'''
    result = subprocess.run([lua, "-", PKG_FILE], input=script, capture_output=True,
                            text=True, timeout=10)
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
def test_portable_payload_hooks(meta):
    assert set(meta.imports) == {
        "xim.libxpkg.pkginfo", "xim.libxpkg.fs", "xim.libxpkg.xvm",
        "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)
    assert "payload.unpack{ extracted = root, strip = 1 }" in meta.raw_content
    assert "payload.require(required_files(exe))" in meta.raw_content


@pytest.fixture(scope="module")
def isolated_index():
    xlings = shutil.which("xlings")
    if not xlings:
        pytest.skip("xlings is needed for native isolated lifecycle tests")
    with tempfile.TemporaryDirectory(prefix="trdsql-xlings-") as tmp:
        home = Path(tmp)
        env = {key: value for key, value in os.environ.items() if not key.startswith("XLINGS_")}
        bindir = home / "subos/default/bin"
        env.update({
            "XLINGS_HOME": tmp, "XLINGS_ACTIVE_SUBOS": "default",
            "XLINGS_BIN": str(bindir), "XLINGS_SUBOS_LIB": str(bindir.parent / "lib"),
            "XLINGS_SUBOS_LIBS": str(bindir.parent / "lib"),
            "HOME": tmp, "USERPROFILE": tmp, "BASH_ENV": os.devnull,
            "XDG_CONFIG_HOME": str(home / "config"), "XDG_CACHE_HOME": str(home / "cache"),
            "XDG_DATA_HOME": str(home / "data"), "XDG_STATE_HOME": str(home / "state"),
        })
        manager = home / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
        manager.parent.mkdir()
        place_client(manager.parent.parent)

        def run(*args, timeout=120, **kwargs):
            result = subprocess.run([str(manager), *args, "--agent"], env=env, capture_output=True,
                                    text=True, timeout=timeout, cwd=home, **kwargs)
            assert result.returncode == 0, result.stdout + result.stderr
            assert "[error]" not in (result.stdout + result.stderr).lower(), result.stdout + result.stderr
            return result

        run("self", "init", "--home", tmp)
        run("config", "--mirror", "GLOBAL")
        for index in ("xim-pkgindex", "xim-pkgindex-local"):
            shutil.copytree(ROOT / "libs", home / "data" / index / "libs", dirs_exist_ok=True)
        run("config", "--add-xpkg", PKG_FILE)
        # The synced index may already ship this recipe. `--add-xpkg` then
        # refuses the byte-identical copy and leaves no local overlay, so the
        # namespace under test is the one the overlay file answers: `local:`
        # while this checkout is the only provider, `xim:` after it has
        # landed. The same file is what `--remove-xpkg` looks for, so the
        # teardown cannot fail on a recipe the add refused.
        overlay = home / "data/xim-pkgindex-local/pkgs/t/trdsql.lua"
        spec = ("local:trdsql@" if overlay.is_file() else "xim:trdsql@") + VERSION
        yield home, env, run, spec
        if overlay.is_file():
            run("config", "--remove-xpkg", "trdsql")


@pytest.mark.index
def test_index_registration(isolated_index):
    _, _, run, spec = isolated_index
    result = run("search", "trdsql")
    registry = spec.split("@")[0]
    assert registry in result.stdout


@pytest.fixture(scope="module")
def installed_trdsql(isolated_index):
    home, env, run, spec = isolated_index
    run("install", spec, "--subos", "default", "-y", timeout=180)
    namespace = spec.split(":")[0]
    payload = home / "data/xpkgs" / (namespace + "-x-trdsql") / VERSION
    exe = "trdsql.exe" if os.name == "nt" else "trdsql"
    shim = home / "subos/default/bin" / exe
    try:
        for name in (exe, "LICENSE", "README.md", "config.json.sample"):
            assert (payload / name).is_file(), f"missing real payload: {name}"
        assert shim.is_file(), "xvm command shim was not registered"
        assert shim.resolve().is_relative_to(home.resolve()), "shim escapes the isolated home"
        yield shim, env, payload
    finally:
        run("remove", spec, "--subos", "default", "-y")
        assert not payload.exists(), "payload remains after uninstall"
        assert not shim.exists(), "command shim remains after uninstall"
        workspace = json.loads((home / "subos/default/.xlings.json").read_text()).get("workspace", {})
        assert "trdsql" not in (workspace or {}), "xvm registration remains after uninstall"


@pytest.mark.lifecycle
def test_native_install(installed_trdsql):
    shim, env, _ = installed_trdsql
    result = subprocess.run([str(shim), "-version"], env=env, capture_output=True,
                            text=True, timeout=10)
    assert result.returncode == 0, result.stdout + result.stderr
    assert VERSION in result.stdout + result.stderr


@pytest.mark.verify
@pytest.mark.parametrize("suffix,delimiter,options", [
    ("csv", ",", []), ("tsv", "\t", ["-id", "\t"]),
])
def test_sql_selection_and_aggregation(installed_trdsql, tmp_path, suffix, delimiter, options):
    shim, env, _ = installed_trdsql
    source = tmp_path / ("sales." + suffix)
    with source.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.writer(stream, delimiter=delimiter)
        writer.writerows([
            ["category", "amount"], ["fruit", 3], ["vegetable", 7],
            ["fruit", 5], ["fruit", 1],
        ])
    query = (f'SELECT category, SUM(CAST(amount AS INTEGER)), COUNT(*) FROM "{source.as_posix()}" '
             'WHERE CAST(amount AS INTEGER) >= 3 GROUP BY category ORDER BY category')
    result = subprocess.run([str(shim), "-ih", "-ocsv", *options, query], env=env,
                            capture_output=True, text=True, timeout=10)
    assert result.returncode == 0, result.stdout + result.stderr
    assert list(csv.reader(io.StringIO(result.stdout))) == [
        ["fruit", "8", "2"], ["vegetable", "7", "1"],
    ]
