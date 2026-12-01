"""JuiceFS packaging and mount-free SQLite/local-object-storage verification."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

import pytest

from tests.lib.assertions import (
    assert_config_registers_package_name,
    assert_install_succeeds,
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

PKG = "juicefs"
PKG_FILE = "pkgs/j/juicefs.lua"
VERSION = "1.4.2"
REPO = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.spec == "2"
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_resource_matrix(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        if not lua:
            pytest.skip("Lua interpreter is unavailable")
        script = r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.licenses[1] == "Apache-2.0")
assert(package.ci.mirror)
local update = package.extensions.autoupdate
assert(update.source == package.repo .. "/releases")
assert(update.resources.CN == nil)
local count = 0
for platform, section in pairs(package.xpm) do
    local version = section.latest.ref
    local entry = assert(section[version])
    -- Both Linux ELFs are static; no implicit host-library dependency.
    assert(section.deps == nil)
    for arch, digest in pairs(entry.sha256) do
        assert(#digest == 64 and digest:match("^[0-9a-f]+$"))
        local alias = assert(entry.arch_alias[arch])
        local url = section.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        local template = assert(update.resources.GLOBAL.url[platform][arch])
        assert(template:gsub("%${version}", version):gsub("%${tag}", "v" .. version) == url)
        count = count + 1
    end
end
assert(count == 5)
assert(package.xpm.linux[package.xpm.linux.latest.ref].sha256.aarch64)
assert(package.xpm.macosx[package.xpm.macosx.latest.ref].sha256.aarch64)
assert(package.xpm.windows[package.xpm.windows.latest.ref].sha256.aarch64 == nil)
'''
        subprocess.run(
            [lua, "-", PKG_FILE], input=script, text=True,
            capture_output=True, check=True, cwd=REPO,
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self, meta):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert set(meta.imports) <= {
            "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
            "xim.libxpkg.xvm", "xim.pkgindex.payload", "xim.pkgindex.winpath",
        }
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", meta.raw_content)


class TestIndex:
    @pytest.mark.index
    def test_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG), timeout=180)


def _run(tmp_path, *args, metadata="sqlite3://original.db"):
    suffix = ".exe" if os.name == "nt" else ""
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    shim = Path(xlings_home()) / "subos" / subos / "bin" / (PKG + suffix)
    assert shim.is_file(), f"Missing isolated shim: {shim}"
    home = tmp_path / "home"
    home.mkdir(exist_ok=True)
    env = os.environ.copy()
    for name in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME",
                 "XDG_CACHE_HOME", "XDG_DATA_HOME", "TMPDIR", "TEMP", "TMP"):
        env[name] = str(home)
    env["xpkgjuicefs"] = metadata
    result = subprocess.run(
        [str(shim), "--no-agent", "--no-color", *args], cwd=tmp_path, env=env,
        text=True, encoding="utf-8", capture_output=True, timeout=45,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


class TestVerify:
    @pytest.mark.verify
    def test_version(self, tmp_path):
        assert os.environ.get("XLINGS_TEST_VERSION", VERSION) in _run(tmp_path, "--version")

    @pytest.mark.verify
    def test_sqlite_storage_and_metadata_roundtrip(self, tmp_path):
        bucket = tmp_path / "local objects"
        _run(tmp_path, "format", "--storage", "file", "--bucket", bucket.as_posix(),
             "--capacity", "1", "--inodes", "100", "--trash-days", "0",
             "sqlite3://original.db", "xpkg-offline")
        assert (tmp_path / "original.db").read_bytes().startswith(b"SQLite format 3\x00")
        status = json.loads(_run(tmp_path, "status", "sqlite3://original.db"))
        setting = status["Setting"]
        assert setting["Name"] == "xpkg-offline"
        assert setting["Storage"] == "file"
        assert setting["Capacity"] == 1024 ** 3
        assert setting["Inodes"] == 100
        assert (bucket / "xpkg-offline" / "juicefs_uuid").read_text().strip() == setting["UUID"]

        source = tmp_path / "source"
        source.mkdir()
        content = b"JuiceFS offline object storage\n" + bytes(range(256)) * 17
        (source / "sample data.bin").write_bytes(content)
        # jfs:// uses JuiceFS's in-process filesystem, never FUSE or a mount.
        # Disable pprof globally; bind sync metrics only on an ephemeral loopback port.
        _run(tmp_path, "sync", "--metrics", "127.0.0.1:0", "--check-new",
             source.as_posix() + "/", "jfs://xpkgjuicefs/")
        _run(tmp_path, "dump", "sqlite3://original.db", "metadata.json")
        dump = json.loads((tmp_path / "metadata.json").read_text())
        file_entry = dump["FSTree"]["entries"]["sample%20data.bin"]
        assert file_entry["attr"]["type"] == "regular"
        assert file_entry["attr"]["length"] == len(content)
        assert file_entry["chunks"][0]["slices"][0]["len"] == len(content)
        assert dump["Counters"]["usedInodes"] >= 1

        # Recover into a second SQLite backend, then read the actual stored bytes
        # through that recovered metadata, not the source file or a host mount.
        _run(tmp_path, "load", "sqlite3://restored.db", "metadata.json")
        restored = json.loads(_run(tmp_path, "status", "sqlite3://restored.db"))
        assert restored["Setting"] == setting
        assert restored["Stat"]["UsedInodes"] >= 1
        assert restored["Stat"]["UsedSpace"] >= len(content)
        output = tmp_path / "recovered"
        _run(tmp_path, "sync", "--metrics", "127.0.0.1:0", "--check-new",
             "jfs://xpkgjuicefs/", output.as_posix() + "/",
             metadata="sqlite3://restored.db")
        assert (output / "sample data.bin").read_bytes() == content
