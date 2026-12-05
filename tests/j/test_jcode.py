"""Jcode archive integrity, isolated registration, and no-key provider diagnostics."""
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile

import pytest

from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_config_registers_package_name, assert_no_exec_xvm,
    assert_no_bashrc_modification, assert_no_direct_path_modification,
    assert_no_direct_pkg_manager, assert_uses_new_api,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
PKG_FILE = "pkgs/j/jcode.lua"
LUA = shutil.which("lua5.4") or shutil.which("lua")


def run_command(args, **kwargs):
    result = subprocess.run(args, text=True, capture_output=True, timeout=180, **kwargs)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "[error]" not in result.stderr.lower(), result.stderr
    return result.stdout


def xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    return run_command([str(Path(xlings_home()) / "bin" / ("xlings" + suffix)), *args], cwd=ROOT)


def jcode_binary():
    filename = "jcode.exe" if os.name == "nt" else "jcode"
    for subos in (os.environ.get("XLINGS_TEST_SUBOS", "current"), "default"):
        binary = Path(xlings_home()) / "subos" / subos / "bin" / filename
        if binary.is_file():
            return str(binary)
    pytest.fail("The isolated Jcode shim is missing")


def offline_env(home):
    # Do not inherit credentials, external CLI logins, or the real user's config.
    env = {key: value for key, value in os.environ.items()
           if key in {"PATH", "SystemRoot", "SYSTEMROOT", "COMSPEC", "PATHEXT",
                      "TEMP", "TMP", "XLINGS_HOME", "XLINGS_TEST_SUBOS"}}
    env.update(HOME=str(home), USERPROFILE=str(home),
               XDG_CONFIG_HOME=str(home / "config"), XDG_DATA_HOME=str(home / "data"),
               JCODE_HOME=str(home / ".jcode"), JCODE_NO_TELEMETRY="1",
               JCODE_CHECK_UPDATES="false", JCODE_NO_AUTO_UPDATE="1",
               JCODE_NON_INTERACTIVE="1", NO_COLOR="1")
    return env


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        for check in (assert_required_fields, assert_valid_spec, assert_valid_type,
                      assert_config_registers_package_name):
            check(meta)

    @pytest.mark.static
    @pytest.mark.skipif(not LUA or os.name == "nt", reason="POSIX Lua archive harness")
    @pytest.mark.parametrize("missing", [None, "entrypoint", "companion", "archive"])
    def test_release_landing_and_incomplete_payload(self, tmp_path, missing):
        """Keep the real launcher/helper relationship and fail on missing payloads."""
        archive = tmp_path / "jcode-linux-x86_64.tar.gz"
        install = tmp_path / "installed"
        helper = "jcode-linux-x86_64.bin"
        files = {"jcode-linux-x86_64": '#!/bin/sh\nexec "$(dirname "$0")/jcode-linux-x86_64.bin" "$@"\n',
                 helper: "#!/bin/sh\nprintf 'offline-helper-ok\\n'\n",
                 "assets/provider.txt": "preserved companion asset\n"}
        if missing == "entrypoint":
            del files["jcode-linux-x86_64"]
        if missing == "companion":
            del files[helper]
        with tarfile.open(archive, "w:gz") as target:
            for name, text in files.items():
                data = text.encode()
                info = tarfile.TarInfo(name)
                info.size, info.mode = len(data), 0o755
                target.addfile(info, io.BytesIO(data))
        if missing == "archive":
            archive.unlink()
        unrelated = tmp_path / "unrelated-cache-file"
        unrelated.write_text("must not move", encoding="utf-8")
        script = r'''
import = function() end
local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
system = {exec = function(cmd)
    local ok = os.execute(cmd)
    assert(ok == true or ok == 0, cmd)
end}
fs = {mkdir_p = function(p) system.exec("mkdir -p " .. quote(p)) end}
pkginfo = {install_file = function() return arg[2] end,
           install_dir = function() return arg[3] end,
           name = function() return "jcode" end}
os.host = function() return "linux" end
os.isfile = function(p)
    local f = io.open(p, "rb")
    if not f then return false end
    f:close()
    return true
end
os.tryrm = function(p) system.exec("rm -rf " .. quote(p)) end
os.mv = function(a, b) assert(os.rename(a, b)) end
shell = dofile("libs/shell.lua")
payload = dofile("libs/payload.lua")
dofile(arg[1])
local ok, message = pcall(install)
if arg[4] == "complete" then
    assert(ok, message)
else
    assert(not ok, "incomplete archive must fail")
    local expected = arg[4] == "archive" and "missing release archive"
        or (arg[4] == "companion" and "jcode-linux-x86_64.bin" or "jcode-linux-x86_64")
    assert(tostring(message):find(expected, 1, true), tostring(message))
end
'''
        run_command([LUA, "-", PKG_FILE, str(archive), str(install), missing or "complete"],
                    input=script, cwd=ROOT)
        assert unrelated.read_text(encoding="utf-8") == "must not move"
        if missing is None:
            assert run_command([str(install / "jcode")]).strip() == "offline-helper-ok"
            assert (install / "assets/provider.txt").read_text(encoding="utf-8") == files["assets/provider.txt"]


class TestIsolation:
    @pytest.mark.isolation
    def test_hooks_preserve_user_environment(self):
        for check in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                      assert_uses_new_api):
            check(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_register(self):
        xlings("config", "--add-xpkg", str(ROOT / PKG_FILE))


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        xlings("install", under_test("jcode"), "-y")
        assert Path(jcode_binary()).is_file()
        if os.name == "nt":
            # A preinstalled runner CRT must not mask a broken clean-machine package.
            namespace = under_test("jcode").split(":", 1)[0]
            version = os.environ.get("XLINGS_TEST_VERSION", "1.4.0")
            directory = Path(xlings_home()) / "data" / "xpkgs" / (namespace + "-x-jcode") / version
            assert (directory / "vcruntime140.dll").is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, tmp_path):
        env = offline_env(tmp_path)
        binary = jcode_binary()
        expected = os.environ.get("XLINGS_TEST_VERSION", "1.4.0")
        assert expected in run_command([binary, "--no-update", "--no-selfdev", "--version"], env=env)
        help_text = run_command([binary, "--help"], env=env)
        assert "provider-doctor" in help_text and "--no-update" in help_text

    @pytest.mark.verify
    def test_offline_provider_catalog_and_model_routing(self, tmp_path):
        """Exercise production catalog reload/picker/routing without keys or network."""
        report = json.loads(run_command(
            [jcode_binary(), "--no-update", "--no-selfdev", "provider-doctor", "deepseek",
             "--tier", "offline", "--json"], env=offline_env(tmp_path)))
        assert report["provider_id"] == "deepseek"
        assert report["tier"] == "offline" and report["tier_passed"] is True
        assert report["spend"]["billable_calls"] == 0
        checks = {check["checkpoint"]: check for check in report["checks"]}
        for checkpoint in ("catalog_hot_reload_current_session", "picker_live_models",
                           "picker_fallback_labeling", "model_switch_route"):
            assert checks[checkpoint]["status"] == "pass", checks[checkpoint]
        for checkpoint in ("auth_credential_loaded", "model_catalog_live_endpoint",
                           "non_streaming_chat_completion", "streaming_chat_completion"):
            assert checks[checkpoint]["status"] == "skip", checks[checkpoint]
