"""kube-bench packaging contracts; verification never executes CIS audit probes."""
from hashlib import sha256
from io import BytesIO
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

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
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "kube-bench"
PKG_FILE = "pkgs/k/kube-bench.lua"
REPO = Path(__file__).resolve().parents[2]
VERSION = "0.16.0"
REQUIRED = (
    "kube-bench",
    "cfg/config.yaml",
    "cfg/cis-1.12/config.yaml",
    "cfg/cis-1.12/master.yaml",
    "cfg/cis-1.12/node.yaml",
)


def _run_lua(script, *args):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter unavailable")
    return subprocess.run(
        [lua, "-", *map(str, args)], input=script, text=True,
        capture_output=True, check=True, cwd=REPO,
    ).stdout


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
class TestStatic:
    def test_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)

    def test_official_matrix_and_updater_agree(self):
        _run_lua('''
import = function() end
dofile(arg[1])
assert(package.xvm_enable and #package.programs == 1)
assert(package.programs[1] == "kube-bench")
assert(package.xpm.windows == nil, "upstream does not publish Windows binaries")
local expected = {
    linux = {
        x86_64 = "82dbc7e598740dc9344d41f8ad0b8210d57c4c00bdb2c5f1d8a69a2b98baddcf",
        aarch64 = "64500561f5fcaa3f86fe951ed26bbfc28f7bbf3d2eac13843abfd2924955d10b",
    },
    macosx = {
        x86_64 = "0c1d7acaa459073e73f2754812dada5f4eb97c057a9929de52c81c8d37b726be",
        aarch64 = "88562c03fbffafb2c46de935573a4778c0cfa7cce234bdfeb370a9d5d3b8120a",
    },
}
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/aquasecurity/kube-bench/releases")
assert(auto.resources.CN == nil, "do not invent unverified mirrors")
for platform, arches in pairs(expected) do
    local p = assert(package.xpm[platform])
    local v = p.latest.ref
    assert(v == "0.16.0")
    local entry = assert(p[v])
    for arch, hash in pairs(arches) do
        assert(entry.sha256[arch] == hash)
        local alias = arch == "x86_64" and "amd64" or "arm64"
        assert(entry.arch_alias[arch] == alias)
        local url = p.source:gsub("%${version}", v):gsub("%${arch_alias}", alias)
        local update = auto.resources.GLOBAL.url[platform][arch]
        update = update:gsub("%${tag}", "v" .. v):gsub("%${version}", v)
        assert(url == update, "installer and updater disagree: " .. platform .. "/" .. arch)
    end
    for arch in pairs(entry.sha256) do assert(arches[arch]) end
end
''', PKG_FILE)

    @pytest.mark.skipif(os.name == "nt", reason="POSIX archive extraction hooks")
    @pytest.mark.parametrize("missing", [None, *REQUIRED])
    def test_extracts_entire_tree_and_rejects_missing_payload(self, tmp_path, missing):
        archive = tmp_path / "release archive.tar.gz"
        destination = tmp_path / "installed payload"
        members = {name: (name + "\n").encode() for name in REQUIRED}
        members["cfg/future-benchmark/nested/extra.yaml"] = b"extra: preserved\n"
        if missing:
            del members[missing]
        with tarfile.open(archive, "w:gz") as tar:
            for name, data in members.items():
                info = tarfile.TarInfo(name)
                info.size = len(data)
                tar.addfile(info, BytesIO(data))
        output = _run_lua('''
import = function() end
dofile(arg[1])
payload = assert(loadfile("libs/payload.lua"))()
local function quote(s) return string.format("%q", s) end
local function exec(cmd)
    local ok = os.execute(cmd)
    assert(ok == true or ok == 0, "command failed: " .. cmd)
end
pkginfo = {
    install_file = function() return arg[2] end,
    install_dir = function() return arg[3] end,
    name = function() return "kube-bench" end,
}
os.isfile = function(p)
    local file = io.open(p, "rb")
    if not file then return false end
    file:close()
    return true
end
os.tryrm = function(p) exec("rm -rf " .. quote(p)) end
fs = { mkdir_p = function(p) exec("mkdir -p " .. quote(p)) end }
system = { exec = exec }
assert(not installed())
local ok, err = pcall(install)
if arg[4] ~= "" then
    assert(not ok, "incomplete archive must fail")
    assert(tostring(err):find(arg[4], 1, true), tostring(err))
    assert(not installed())
else
    assert(ok, tostring(err))
    assert(installed())
end
print("checked")
''', PKG_FILE, archive, destination, missing or "")
        assert output.strip() == "checked"
        if missing is None:
            actual = {
                path.relative_to(destination).as_posix(): path.read_bytes()
                for path in destination.rglob("*") if path.is_file()
            }
            assert actual == members  # no dropped or rewritten cfg, no wrapper
            assert os.access(destination / PKG, os.X_OK)

    def test_missing_archive_is_not_replaced_with_binary_only_install(self):
        _run_lua('''
import = function() end
dofile(arg[1])
pkginfo = { install_file = function() return "/missing.tar.gz" end }
os.isfile = function() return false end
local ok, err = pcall(install)
assert(not ok and tostring(err):find("complete cfg tree", 1, true))
''', PKG_FILE)

    def test_registration_prints_explicit_config_location_and_uninstall_removes_route(self):
        _run_lua('''
import = function() end
dofile(arg[1])
local dir = "/isolated home/data/xpkgs/local-x-kube-bench/0.16.0"
pkginfo = { install_dir = function() return dir end }
local adds, removes, messages = {}, {}, {}
xvm = {
    add = function(name, options) adds[#adds+1] = {name, options} end,
    remove = function(name) removes[#removes+1] = name end,
}
log = { info = function(fmt, ...) messages[#messages+1] = string.format(fmt, ...) end }
assert(config())
assert(#adds == 1 and adds[1][1] == "kube-bench" and adds[1][2].bindir == dir)
assert(#messages == 1 and messages[1]:find('--config-dir "' .. dir .. '/cfg"', 1, true))
assert(uninstall())
assert(#removes == 1 and removes[1] == "kube-bench")
''', PKG_FILE)


@pytest.mark.isolation
class TestIsolation:
    @pytest.mark.parametrize("check", [
        assert_no_exec_xvm, assert_no_bashrc_modification,
        assert_no_direct_path_modification, assert_no_direct_pkg_manager,
        assert_uses_new_api,
    ])
    def test_isolation(self, check):
        check(PKG_FILE)

    def test_supported_runtime_apis(self):
        source = (REPO / PKG_FILE).read_text()
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.fs", "xim.libxpkg.log", "xim.libxpkg.pkginfo",
            "xim.libxpkg.system", "xim.libxpkg.xvm", "xim.pkgindex.payload",
        }
        code = re.sub(r"--[^\n]*", "", source)
        assert not re.search(r'\b(?:path\.[A-Za-z_]\w*\s*\(|is_host\(|os\.host\(|raise\()', code)


@pytest.mark.index
class TestIndex:
    def test_register(self):
        assert_xim_add_succeeds(PKG_FILE)


@pytest.mark.skipif(current_platform() not in {"linux", "macosx"}, reason="upstream POSIX binaries only")
@pytest.mark.lifecycle
class TestLifecycle:
    def test_install(self):
        assert_install_succeeds(under_test(PKG, VERSION))


@pytest.mark.skipif(current_platform() not in {"linux", "macosx"}, reason="upstream POSIX binaries only")
@pytest.mark.verify
class TestVerify:
    def test_offline_cli_and_complete_config_payload(self, tmp_path):
        home = Path(xlings_home())
        namespace = under_test(PKG).split(":")[0]
        root = home / "data/xpkgs" / f"{namespace}-x-{PKG}" / VERSION
        cfg_files = sorted(path for path in (root / "cfg").rglob("*") if path.is_file())
        assert len(cfg_files) == 288
        manifest = "".join(
            f"{sha256(path.read_bytes()).hexdigest()}  {path.relative_to(root).as_posix()}\n"
            for path in cfg_files
        )
        assert sha256(manifest.encode()).hexdigest() == "a5a35d94fc12a1264751e280fbe0fe1ef1abd3d53b1aaf50b59f592c5b93e94f"
        subos = "current" if (home / "subos/current").exists() else "default"
        shim = home / "subos" / subos / "bin" / PKG
        result = subprocess.run(
            [str(shim), "version", "--config-dir", str(root / "cfg")],
            cwd=tmp_path, capture_output=True, text=True, timeout=15,
        )
        assert result.returncode == 0, result.stderr
        assert result.stdout.strip() == VERSION
        help_result = subprocess.run(
            [str(shim), "run", "--help"], cwd=tmp_path,
            capture_output=True, text=True, timeout=15,
        )
        assert help_result.returncode == 0
        assert "--targets" in help_result.stdout and "--config-dir" in help_result.stdout
        # Cobra's version command initializes Viper without executing any audit.
        # A bad explicit config must fail: success above must not mean config IO
        # was silently ignored.
        bad_config = tmp_path / "malformed.yaml"
        bad_config.write_text("broken: [unterminated\n")
        bad = subprocess.run(
            [str(shim), "version", "--config", str(bad_config)],
            cwd=tmp_path, capture_output=True, text=True, timeout=15,
        )
        assert bad.returncode != 0
        assert "Failed to read config file" in bad.stdout + bad.stderr
        registries = list((home / "subos").glob("*/.xlings.json"))
        assert any(
            (json.loads(path.read_text()).get("workspace") or {}).get(PKG)
            for path in registries
        ), "native subos registration is missing"
