"""Babashka's complete native matrix, isolation, and offline Clojure behavior."""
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
    assert_uninstall_succeeds,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.xvm_client import XvmClient

PKG = "babashka"
PKG_FILE = "pkgs/b/babashka.lua"
VERSION = "1.13.230"
REPO = Path(__file__).resolve().parents[2]


def _shim():
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    suffix = ".exe" if os.name == "nt" else ""
    return Path(xlings_home()) / "subos" / subos / "bin" / ("bb" + suffix)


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
        assert meta.programs == ["bb"]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}

    @pytest.mark.static
    def test_resource_resolution_and_dependencies(self):
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua 5.3+ is required to validate the real recipe"
        subprocess.run(
            [lua, "-", PKG_FILE], cwd=REPO, check=True, text=True,
            capture_output=True, input=r'''
import = function() end
assert(loadfile(arg[1]))()
assert(package.licenses[1] == "EPL-1.0")
assert(#package.archs == 2)
local au = package.extensions.autoupdate
assert(au.source == package.repo .. "/releases")
assert(au.resources.CN == nil)
local count = 0
for platform, upstream in pairs({linux="linux", macosx="macos", windows="windows"}) do
    local section = package.xpm[platform]
    assert(section.latest.ref == "1.13.230")
    local entry = section[section.latest.ref]
    for _, arch in ipairs(package.archs) do
        if platform == "windows" and arch == "aarch64" then
            assert(entry.sha256[arch] == nil)
            assert(au.resources.GLOBAL.url[platform][arch] == nil)
        else
            local alias = arch == "x86_64" and "amd64" or "aarch64"
            assert(entry.arch_alias[arch] == alias)
            local hash = assert(entry.sha256[arch])
            assert(#hash == 64 and hash:match("^[0-9a-f]+$"))
            local suffix = platform == "linux" and "-static.tar.gz"
                or (platform == "windows" and ".zip" or ".tar.gz")
            local expected = package.repo .. "/releases/download/v1.13.230/babashka-1.13.230-" .. upstream .. "-" .. alias .. suffix
            local actual = section.source:gsub("%${version}", "1.13.230"):gsub("%${arch_alias}", alias)
            assert(actual == expected)
            local update = au.resources.GLOBAL.url[platform][arch]:gsub("%${tag}", "v1.13.230"):gsub("%${version}", "1.13.230")
            assert(update == actual)
            count = count + 1
        end
    end
end
assert(count == 5)
assert(package.xpm.linux.deps.runtime[1] == "xim:glibc@>=2.39")
assert(package.xpm.windows.deps.runtime[1] == "xim:vcruntime")
assert(package.xpm.macosx.deps == nil)
''',
        )


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation_contract(self, meta):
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
        assert _shim().is_file(), f"Missing isolated bb shim: {_shim()}"


@pytest.fixture
def bb(tmp_path):
    shim = _shim()
    assert shim.is_file(), f"Missing isolated bb shim: {shim}"
    env = os.environ.copy()
    for key in ("BABASHKA_CLASSPATH", "BABASHKA_PRELOADS", "BABASHKA_DEPS", "CLASSPATH",
                "JAVA_TOOL_OPTIONS", "JDK_JAVA_OPTIONS", "_JAVA_OPTIONS"):
        env.pop(key, None)
    home = tmp_path / "home"
    home.mkdir()
    for key in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_CONFIG_HOME",
                "XDG_CACHE_HOME", "XDG_DATA_HOME", "XDG_STATE_HOME"):
        env[key] = str(home)
    env["JAVA_HOME"] = str(tmp_path / "no-jvm")
    config = tmp_path / "bb.edn"
    config.write_text("{}\n", encoding="utf-8")

    def run(*args):
        return subprocess.run(
            [str(shim), "--config", str(config), *map(str, args)],
            cwd=tmp_path, env=env, text=True, encoding="utf-8",
            capture_output=True, timeout=30,
        )

    return run


class TestVerify:
    @pytest.mark.verify
    def test_group_and_program_registration(self):
        assert XvmClient.is_registered(PKG)
        assert XvmClient.is_registered("bb")

    @pytest.mark.verify
    def test_offline_json_edn_file_transformation(self, bb, tmp_path):
        source = tmp_path / "input.json"
        source.write_text(json.dumps([
            {"name": "pear", "amount": 7}, {"name": "apple", "amount": 5},
        ]), encoding="utf-8")
        script = tmp_path / "transform.clj"
        script.write_text('''(require '[cheshire.core :as json] '[clojure.edn :as edn])
(let [[input output] *command-line-args*
      rows (json/parse-string (slurp input) true)
      summary {:total (reduce + (map :amount rows))
               :names (vec (sort (map :name rows)))}]
  (spit output (pr-str summary))
  (println (json/generate-string (edn/read-string (slurp output)))))
''', encoding="utf-8")
        target = tmp_path / "summary.edn"
        result = bb(script, source, target)
        assert result.returncode == 0, result.stderr
        assert json.loads(result.stdout) == {"total": 12, "names": ["apple", "pear"]}
        assert ':total 12' in target.read_text(encoding="utf-8")
        assert json.loads(source.read_text(encoding="utf-8"))[0]["name"] == "pear"

    @pytest.mark.verify
    def test_interpreter_error_reports_script_location(self, bb, tmp_path):
        script = tmp_path / "broken.clj"
        script.write_text('(throw (ex-info "intentional-offline-failure" {:kind :test}))\n', encoding="utf-8")
        result = bb(script)
        assert result.returncode != 0
        assert "intentional-offline-failure" in result.stderr
        assert "broken.clj:1" in result.stderr


class TestRemoval:
    @pytest.mark.lifecycle
    def test_remove(self):
        assert_uninstall_succeeds(under_test(PKG))
        assert not _shim().exists(), "bb shim survived removal"
        assert not XvmClient.is_registered("bb")
        assert not XvmClient.is_registered(PKG)
