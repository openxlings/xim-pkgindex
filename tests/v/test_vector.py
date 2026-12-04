"""Tests for the Vector CLI package."""
from pathlib import Path
import os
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
from tests.lib.platform_utils import under_test
from tests.lib.xpkg_parser import parse_xpkg

PKG = "vector"
PKG_FILE = "pkgs/v/vector.lua"
VERSION = "0.63.0"
REPO_ROOT = Path(__file__).resolve().parents[2]


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    result = subprocess.run(
        [lua, "-", *args],
        input=script,
        text=True,
        capture_output=True,
        check=False,
        timeout=10,
        cwd=REPO_ROOT,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    return result.stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields_and_registration(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_verified_release_matrix_and_cli_only_scope(self):
        _run_lua(
            r'''
import = function() end
assert(loadfile(arg[1]))()
local version = "0.63.0"
assert(package.name == "vector")
assert(package.repo == "https://github.com/vectordotdev/vector")
assert(package.xvm_enable == true)
assert(package.programs and #package.programs == 1 and package.programs[1] == "vector")
assert(package.extensions == nil and package.ci == nil)

local expected = {
    linux = {
        x86_64 = { alias = "x86_64", sha = "f55cdc13e8e1f6930ba7e812d7791e0aa443a4caf7e5d830eec4051030d4a52c",
            suffix = "x86_64-unknown-linux-gnu.tar.gz" },
        aarch64 = { alias = "aarch64", sha = "c7f0139eda43604fa2d0beea811c00c48818615747d1ab55720f1be13101fabf",
            suffix = "aarch64-unknown-linux-gnu.tar.gz" },
    },
    macosx = {
        aarch64 = { alias = "arm64", sha = "9ee68426941755b74c5033fdad27e87484d0c4da607c5f41b379660fa2e9db1f",
            suffix = "arm64-apple-darwin.tar.gz" },
    },
    windows = {
        x86_64 = { alias = "x86_64", sha = "f424d0f40a951020b962e6a401775c16ebef79a97f5516e96d63ab122c8857d4",
            suffix = "x86_64-pc-windows-msvc.zip" },
    },
}
local platforms = 0
for platform, arches in pairs(expected) do
    platforms = platforms + 1
    local section = assert(package.xpm[platform], "missing platform " .. platform)
    assert(section.latest and section.latest.ref == version)
    local entry = assert(section[version])
    local arch_count = 0
    for arch, record in pairs(arches) do
        arch_count = arch_count + 1
        assert(entry.arch_alias[arch] == record.alias, platform .. "/" .. arch .. " alias")
        local sha = assert(entry.sha256[arch], platform .. "/" .. arch .. " checksum")
        assert(sha == record.sha and #sha == 64 and sha:match("^[0-9a-f]+$"))
        local source = section.source:gsub("%${version}", version):gsub("%${arch_alias}", record.alias)
        assert(source == "https://github.com/vectordotdev/vector/releases/download/v" .. version ..
            "/vector-" .. version .. "-" .. record.suffix, source)
    end
    for arch in pairs(entry.sha256) do
        assert(arches[arch], "unverified architecture " .. platform .. "/" .. arch)
    end
    for arch in pairs(entry.arch_alias) do
        assert(arches[arch], "unverified alias " .. platform .. "/" .. arch)
    end
    assert(arch_count == (platform == "linux" and 2 or 1))
end
assert(platforms == 3)
for platform in pairs(package.xpm) do assert(expected[platform], "unexpected platform " .. platform) end
''',
            PKG_FILE,
        )

    @pytest.mark.static
    def test_hooks_only_extract_and_register_the_cli(self):
        _run_lua(
            r'''
import = function() end
local files, dirs, commands, system_commands, moves = {}, {}, {}, {}, {}
local function reset(archive, dir, executable, member, archive_exists)
    files, dirs, commands, system_commands, moves = {}, {}, {}, {}, {}
    pkginfo = {
        name = function() return "vector" end,
        version = function() return "0.63.0" end,
        install_file = function() return archive end,
        install_dir = function() return dir end,
    }
    if archive_exists then files[archive] = true end
    os.isfile = function(path) return files[path] == true end
    os.isdir = function(path) return dirs[path] == true end
    os.tryrm = function(path) dirs[path] = nil end
    os.mv = function(src, dst)
        assert(files[src], "move source missing: " .. src)
        moves[#moves + 1] = {src, dst}
        files[src] = nil
        files[dst] = true
    end
    os.getenv = function(key) return key == "SystemRoot" and "C:\\Windows" or nil end
    fs = { mkdir_p = function(path) dirs[path] = true end }
    log = { info = function() end }
    winpath = assert(loadfile("libs/winpath.lua"))()
    shell = { exec = function(args)
        commands[#commands + 1] = args
        if args[1] == "tar" then
            assert(args[2] == "-xzf")
            assert(args[3] == archive)
            assert(args[4] == "-C" and args[5] == dir)
            assert(args[6] == "--strip-components=3")
            assert(args[7] == "./" .. member, "extract only the CLI member, including tar's dot prefix")
            files[dir .. "/" .. executable] = true
        elseif args[1] == "chmod" then
            assert(args[3] == dir .. "/" .. executable)
        else
            error("unexpected shell command " .. table.concat(args, " "))
        end
    end }
    system = { exec = function(command)
        system_commands[#system_commands + 1] = command
        assert(command:find("C:\\Windows\\System32\\tar.exe ", 1, true) == 1)
        assert(command:find("--strip-components=1", 1, true))
        assert(command:find('"' .. member .. '"', 1, true), "match the ZIP's forward-slash member name")
        files[dir .. "/" .. executable] = true
    end }
    xvm = {
        add = function(name, options)
            assert(name == "vector" and options.bindir == dir)
            xvm.added = name
        end,
        remove = function(name) xvm.removed = name end,
    }
end

payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()

local function exercise(archive, dir, executable, member, is_windows, archive_exists)
    reset(archive, dir, executable, member, archive_exists)
    if not archive_exists then files[archive:match("^(.*)/[^/]+$") .. "/" .. member] = true end
    files[dir .. "/etc/systemd/vector.service"] = true
    assert(not installed(), "service files alone are not the installed CLI")
    files[dir .. "/etc/systemd/vector.service"] = nil
    assert(install())
    assert(installed())
    assert(files[dir .. "/" .. executable])
    assert(files[dir .. "/etc/systemd/vector.service"] == nil)
    if archive_exists and is_windows then
        assert(#system_commands == 1 and #commands == 0)
        assert(#moves == 0)
    elseif archive_exists then
        assert(#commands == 2 and #system_commands == 0)
        assert(commands[1][1] == "tar" and commands[2][1] == "chmod")
        assert(#moves == 0)
    else
        assert(#moves == 1 and moves[1][2] == dir .. "/" .. executable)
        assert(#system_commands == 0)
    end
    assert(config() and xvm.added == "vector")
    assert(uninstall() and xvm.removed == "vector")
end

exercise("/cache/vector-0.63.0-x86_64-unknown-linux-gnu.tar.gz",
         "/xpkgs/vector/linux", "vector",
         "vector-x86_64-unknown-linux-gnu/bin/vector", false, true)
exercise("/cache/vector-0.63.0-arm64-apple-darwin.tar.gz",
         "/xpkgs/vector/macos", "vector",
         "vector-arm64-apple-darwin/bin/vector", false, true)
exercise("C:/cache/vector-0.63.0-x86_64-pc-windows-msvc.zip",
         "C:/xpkgs/vector/windows", "vector.exe",
         "bin/vector.exe", true, true)
exercise("/cache/vector-0.63.0-aarch64-unknown-linux-gnu.tar.gz",
         "/xpkgs/vector/extracted", "vector",
         "vector-aarch64-unknown-linux-gnu/bin/vector", false, false)

files = {}
assert(not pcall(install), "missing archive and extracted CLI must fail")
''',
            PKG_FILE,
        )


    @pytest.mark.static
    @pytest.mark.skipif(os.name == "nt", reason="POSIX tarball extraction")
    def test_real_tarball_extraction_excludes_service_files(self, tmp_path):
        import tarfile

        source = tmp_path / "source"
        tree = source / "vector-x86_64-unknown-linux-gnu"
        (tree / "bin").mkdir(parents=True)
        (tree / "bin/vector").write_text("#!/bin/sh\nprintf 'vector test\\n'\n")
        (tree / "etc/systemd").mkdir(parents=True)
        (tree / "etc/systemd/vector.service").write_text("[Service]\nExecStart=vector\n")
        archive = tmp_path / "vector-0.63.0-x86_64-unknown-linux-gnu.tar.gz"
        with tarfile.open(archive, "w:gz") as tar:
            tar.add(tree, arcname="./vector-x86_64-unknown-linux-gnu")
        destination = tmp_path / "installed"
        _run_lua(
            r'''
import = function() end
pkginfo = {
    name = function() return "vector" end,
    version = function() return "0.63.0" end,
    install_file = function() return arg[2] end,
    install_dir = function() return arg[3] end,
}
local function execute(command)
    local ok = os.execute(command)
    assert(ok, command)
end
system = { exec = execute }
os.host = function() return "linux" end
shell = assert(loadfile("libs/shell.lua"))()
fs = { mkdir_p = function(path) shell.exec({"mkdir", "-p", path}) end }
os.tryrm = function(path) shell.exec({"rm", "-rf", path}) end
os.isfile = function(path)
    local file = io.open(path, "rb")
    if file then file:close(); return true end
    return false
end
payload = assert(loadfile("libs/payload.lua"))()
assert(loadfile(arg[1]))()
assert(install())
assert(installed())
''',
            PKG_FILE, str(archive), str(destination),
        )
        assert [path.name for path in destination.iterdir()] == ["vector"]
        output = subprocess.check_output([str(destination / "vector")], text=True, timeout=5)
        assert output == "vector test\n"


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation_boundaries(self):
        for assertion in (
            assert_no_exec_xvm,
            assert_no_bashrc_modification,
            assert_no_direct_path_modification,
            assert_uses_new_api,
            assert_no_direct_pkg_manager,
        ):
            assertion(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))
