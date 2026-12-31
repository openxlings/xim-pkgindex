"""Memos resource, isolated lifecycle, and loopback server contracts."""
import contextlib
import json
import os
import re
from pathlib import Path
import shutil
import socket
import subprocess
import time
from urllib.error import URLError
from urllib.request import ProxyHandler, build_opener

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
)
from tests.lib.xlings_client import place_client
from tests.lib.xpkg_parser import parse_xpkg

ROOT = Path(__file__).resolve().parents[2]
RECIPE = ROOT / "pkgs/m/memos.lua"
VERSION = "26.11.3"


def run_lua(script):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    if not lua:
        pytest.skip("Lua interpreter is unavailable")
    subprocess.run([lua, "-", str(RECIPE)], input=script, text=True,
                   capture_output=True, check=True, cwd=ROOT)


@pytest.mark.static
def test_metadata():
    meta = parse_xpkg(str(RECIPE))
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(str(RECIPE))
    assert_config_registers_package_name(meta)


@pytest.mark.static
def test_resource_matrix_matches_upstream_checksums_and_updater():
    run_lua('''
import = function() end
dofile(arg[1])
local version = "26.11.3"
local aliases = {x86_64 = "amd64", aarch64 = "arm64"}
local upstream = {linux = "linux", macosx = "darwin", windows = "windows"}
local extensions = {linux = ".tar.gz", macosx = ".tar.gz", windows = ".zip"}
local hashes = {
    linux = {
        x86_64 = "971f68a2ecd5ab97a42d058deec8b2e91a52eb43de7d3128b16b7b04fa5b5590",
        aarch64 = "96a31f7a22a30b2a1164b3242467fdc1c2f21b0342599b5337b91729a04793e1",
    },
    macosx = {
        x86_64 = "086612418537586ee8cecab1f3c162a4c2d6c889b5b9fbfbc0ab780a060fb53d",
        aarch64 = "bfb9a69d71b109bac9d5f4f5240dfe3610ddf35fff02f8fdcceceb0ddaf4d458",
    },
    windows = {
        x86_64 = "e888cedcaa5460f02f9c5c829ca39a7fdac38459a487360f0c0293bdd64150b1",
        aarch64 = "51be390f6f8ea0a84ded265933156480ab8b410856063218ca336d92351531f0",
    },
}
assert(package.spec == "2" and package.xvm_enable)
assert(package.licenses[1] == "MIT")
assert(#package.archs == 2 and package.archs[1] == "x86_64" and package.archs[2] == "aarch64")
assert(#package.programs == 1 and package.programs[1] == "memos")
local auto = package.extensions.autoupdate
assert(auto.source == "https://github.com/usememos/memos/releases")
assert(auto.resources.CN == nil)
local count = 0
for platform, os_name in pairs(upstream) do
    local p = assert(package.xpm[platform])
    assert(p.latest.ref == version)
    local entry = assert(p[version])
    local platform_hashes = hashes[platform]
    for arch, alias in pairs(aliases) do
        assert(entry.arch_alias[arch] == alias)
        assert(entry.sha256[arch] == platform_hashes[arch])
        assert(#entry.sha256[arch] == 64 and entry.sha256[arch]:match("^%x+$"))
        local expected = "https://github.com/usememos/memos/releases/download/" .. version ..
            "/memos_" .. version .. "_" .. os_name .. "_" .. alias .. extensions[platform]
        local url = p.source:gsub("%${version}", version):gsub("%${arch_alias}", alias)
        assert(url == expected)
        local auto_url = auto.resources.GLOBAL.url[platform][arch]
        assert(auto_url:gsub("%${tag}", version):gsub("%${version}", version) == expected)
        count = count + 1
    end
    local declared = 0
    for _ in pairs(entry.sha256) do declared = declared + 1 end
    assert(declared == 2)
end
assert(count == 6)
''')


@pytest.mark.isolation
def test_isolation():
    for assertion in (assert_no_exec_xvm, assert_no_bashrc_modification,
                      assert_no_direct_path_modification, assert_no_direct_pkg_manager,
                      assert_uses_new_api):
        assertion(str(RECIPE))
    source = RECIPE.read_text(encoding="utf-8")
    assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.system",
        "xim.libxpkg.xvm", "xim.pkgindex.payload",
    }
    assert not re.search(r"\b(?:path\.|os\.host\(|is_host\(|raise\(|core\.)", source)


@pytest.fixture(scope="module")
def isolated_client(tmp_path_factory):
    xlings = shutil.which("xlings")
    if not xlings:
        pytest.skip("xlings is unavailable")
    work = tmp_path_factory.mktemp("memos")
    home = work / "xlings"
    user_home = work / "home"
    user_home.mkdir()
    manager = home / "bin" / ("xlings.exe" if os.name == "nt" else "xlings")
    manager.parent.mkdir(parents=True)
    place_client(manager.parent.parent)
    xlings = str(manager)
    env = {k: v for k, v in os.environ.items()
           if not k.startswith(("MEMOS_", "XLINGS_", "XVM_", "XIM_"))}
    env.update(XLINGS_HOME=str(home), HOME=str(user_home), USERPROFILE=str(user_home),
               XDG_CONFIG_HOME=str(work / "config"), XDG_DATA_HOME=str(work / "data"),
               XDG_CACHE_HOME=str(work / "cache"))
    if os.name == "nt":
        env["ProgramData"] = str(work / "program-data")
    env["PATH"] = str(manager.parent) + os.pathsep + env.get("PATH", "")
    indexes = os.environ.get("MEMOS_TEST_INDEXES")
    if indexes:
        for index in Path(indexes).iterdir():
            if index.is_dir() and index.name.startswith("xim-pkgindex"):
                shutil.copytree(index, home / "data" / index.name, dirs_exist_ok=True)

    def run(*args):
        result = subprocess.run([xlings, *args], env=env, cwd=work,
                                text=True, capture_output=True, timeout=240)
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    run("self", "init", "--home", str(home), "--agent")
    added = run("config", "--add-xpkg", str(RECIPE))
    local_recipe = "nothing to add" not in added
    shutil.copytree(ROOT / "libs", home / "data/xim-pkgindex-local/libs", dirs_exist_ok=True)
    archives = os.environ.get("MEMOS_TEST_ARCHIVES")
    if archives:
        run("config", "--add-archives", archives)
    yield work, home, env, user_home, run
    if local_recipe:
        run("config", "--remove-xpkg", "memos")


@pytest.mark.index
def test_index_registration_and_search(isolated_client):
    _, home, _, _, run = isolated_client
    listed = run("config", "--list-xpkg")
    if "memos" not in listed:
        assert (home / "data/xim-pkgindex/pkgs/m/memos.lua").is_file(), \
            "memos is neither a local recipe nor in the synced index"
    assert "memos" in run("search", "memos")


@pytest.fixture(scope="module")
def installed_memos(isolated_client):
    work, home, env, user_home, run = isolated_client
    exe = "memos.exe" if os.name == "nt" else "memos"
    local_recipe = home / "data/xim-pkgindex-local/pkgs/m/memos.lua"
    namespace = "local" if local_recipe.is_file() else "xim"
    identity = namespace + ":memos@" + VERSION
    payload_dir = home / "data/xpkgs" / (namespace + "-x-memos") / VERSION
    try:
        run("install", identity, "-y")
        assert (payload_dir / exe).is_file(), "release archive did not install the server executable"
        shims = list((home / "subos").glob("*/bin/" + exe))
        assert shims, "installation did not create an xvm command shim"
        assert "memos" in run("list", "memos")
        yield work, home, env, user_home, run, shims[0]
    finally:
        run("remove", identity, "-y")
        assert not payload_dir.exists()
        assert not list((home / "subos").glob("*/bin/" + exe)), "orphaned memos shim"
        for workspace in (home / "subos").glob("*/.xlings.json"):
            assert "memos" not in json.dumps(json.loads(workspace.read_text()).get("workspace"))
        assert "1 installed" not in run("list", "memos")


@pytest.mark.lifecycle
def test_installed_command_version_and_help(installed_memos):
    work, _, env, _, _, shim = installed_memos
    version = subprocess.run([str(shim), "version"], env=env, cwd=work,
                             text=True, capture_output=True, timeout=10)
    assert version.returncode == 0, version.stdout + version.stderr
    assert VERSION in version.stdout + version.stderr
    help_result = subprocess.run([str(shim), "--help"], env=env, cwd=work,
                                 text=True, capture_output=True, timeout=10)
    assert help_result.returncode == 0, help_result.stdout + help_result.stderr
    assert "--data" in help_result.stdout and "--port" in help_result.stdout


def _free_loopback_port():
    with contextlib.closing(socket.socket()) as listener:
        listener.bind(("127.0.0.1", 0))
        return listener.getsockname()[1]


def _check_http_server(work, env, shim, data_dir, cwd=None):
    config_dir = work / "memos-config"
    config_dir.mkdir(exist_ok=True)
    port = _free_loopback_port()
    command = [str(shim), "--addr", "127.0.0.1", "--port", str(port),
               "--config-dir", str(config_dir)]
    if data_dir is not None:
        command.extend(["--data", str(data_dir)])
    log_path = work / "memos-server.log"
    opener = build_opener(ProxyHandler({}))
    with log_path.open("w+", encoding="utf-8") as log:
        process = subprocess.Popen(command, cwd=work if cwd is None else cwd, env=env,
                                   stdout=log, stderr=subprocess.STDOUT)
        try:
            url = f"http://127.0.0.1:{port}/"
            deadline = time.monotonic() + 30
            while True:
                if process.poll() is not None:
                    log.flush()
                    log.seek(0)
                    raise AssertionError("Memos exited before serving HTTP:\n" + log.read())
                try:
                    with opener.open(url, timeout=1) as response:
                        body = response.read()
                        assert response.status == 200
                        assert response.headers.get_content_type() == "text/html"
                        assert b"<html" in body.lower()
                        script = re.search(rb'<script[^>]+src="([^"]+\.js)"', body)
                        assert script, "embedded web UI has no JavaScript entry point"
                        with opener.open(url.rstrip("/") + script[1].decode(), timeout=5) as asset:
                            assert asset.status == 200 and b"html" not in asset.headers.get_content_type().encode()
                            assert asset.read(100), "embedded JavaScript asset is empty"
                    break
                except (URLError, TimeoutError, socket.timeout):
                    assert time.monotonic() < deadline, "Memos did not serve its embedded web UI"
                    time.sleep(0.1)
            return log_path
        finally:
            process.terminate()
            try:
                process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)


def _home_as_the_client_leaves_it(work, env, user_home, shim):
    """What is in the person's home once the command was started: the client keeps its own state there on macOS."""
    subprocess.run([str(shim), "version"], env=env, cwd=work, check=True, capture_output=True, timeout=30)
    return set(user_home.rglob("*"))


@pytest.mark.verify
def test_http_server_uses_explicit_isolated_data_directory(installed_memos):
    work, _, env, user_home, _, shim = installed_memos
    data_dir = work / "explicit-data"
    before = _home_as_the_client_leaves_it(work, env, user_home, shim)
    log_path = _check_http_server(work, env, shim, data_dir)
    assert (data_dir / "memos_prod.db").is_file()
    assert str(data_dir.resolve()) in log_path.read_text(encoding="utf-8")
    written = sorted(map(str, set(user_home.rglob("*")) - before))
    assert not written, f"server wrote into the isolated user home: {written}"


@pytest.mark.verify
def test_default_data_directory_is_confined_to_isolated_workdir(installed_memos):
    work, _, env, user_home, _, shim = installed_memos
    if os.name != "nt":
        shared_default = Path("/var/opt/memos")
        if shared_default.is_dir() and os.access(shared_default, os.W_OK):
            pytest.skip("Memos would use writable /var/opt/memos; avoiding host data writes")
        default_dir = work / "default-data"
    else:
        default_dir = Path(env["ProgramData"]) / "memos"
    default_dir.mkdir(parents=True, exist_ok=True)
    before = _home_as_the_client_leaves_it(work, env, user_home, shim)
    log_path = _check_http_server(work, env, shim, None, cwd=default_dir)
    assert (default_dir / "memos_prod.db").is_file()
    assert str(default_dir.resolve()) in log_path.read_text(encoding="utf-8")
    written = sorted(map(str, set(user_home.rglob("*")) - before))
    assert not written, f"server wrote into the isolated user home: {written}"
