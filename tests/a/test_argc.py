"""Argc's installed parser and task runner, using its declared Bash runtime."""
import os
from pathlib import Path
import subprocess

import pytest

from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_valid_xvm_node_kinds,
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager, assert_xim_add_succeeds,
    assert_install_succeeds, assert_xvm_registered,
)
from tests.lib.platform_utils import current_platform, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/a/argc.lua"
SUPPORTED = pytest.mark.skipif(
    current_platform() not in {"linux", "macosx"}, reason="Argc packages support Linux and macOS"
)


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


@SUPPORTED
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("argc"))


@pytest.fixture
def runtime(tmp_path):
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = Path(xlings_home()) / "subos" / subos / "bin"
    command = bindir / "argc"
    assert command.is_file(), f"Missing argc shim: {command}"
    tool_path = str(bindir)
    if current_platform() == "macosx":
        # The platform supplies /bin/bash and /bin/cat. Expose only cat here,
        # so a missing configured interpreter cannot fall back to host PATH.
        native_tools = tmp_path / "native-tools"
        native_tools.mkdir()
        (native_tools / "cat").symlink_to("/bin/cat")
        tool_path += os.pathsep + str(native_tools)
    # Seal the tool search path: no host Bash (or other utilities) can make the
    # task-runner test pass when the recipe failed to provide its interpreter.
    env = {
        **os.environ, "HOME": str(tmp_path), "PATH": tool_path,
        "XLINGS_BIN": str(bindir),
        "XLINGS_SUBOS_LIB": str(bindir.parent / "lib"),
    }
    env.pop("ARGC_SHELL_PATH", None)
    script = tmp_path / "Argcfile.sh"
    script.write_text(
        '# @describe Offline greeting tasks\n'
        '# @cmd Greet a named recipient\n'
        '# @option --name! Recipient name\n'
        'greet() { printf "hello:%s\\n" "$argc_name"; }\n'
        'eval "$(argc --argc-eval "$0" "$@")"\n',
        encoding="utf-8",
    )

    def run(*args):
        return subprocess.run(
            [str(command), *map(str, args)], cwd=tmp_path, env=env,
            capture_output=True, text=True, timeout=20,
        )

    return run, script, env


@SUPPORTED
class TestVerify:
    @pytest.mark.verify
    def test_version_and_registration(self, runtime):
        run, _, _ = runtime
        result = run("--argc-version")
        assert result.returncode == 0, result.stderr
        assert result.stdout.startswith("argc ")
        assert_xvm_registered("argc")

    @pytest.mark.verify
    def test_task_and_required_argument(self, runtime):
        run, _, _ = runtime
        result = run("greet", "--name", "space traveller")
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == "hello:space traveller"
        missing = run("greet")
        assert missing.returncode != 0
        assert "--name" in missing.stderr

    @pytest.mark.verify
    def test_standalone_argument_parser(self, runtime, tmp_path):
        run, script, env = runtime
        built = tmp_path / "standalone.sh"
        result = run("--argc-build", script, built)
        assert result.returncode == 0, result.stderr
        shell = run("--argc-shell-path")
        assert shell.returncode == 0, shell.stderr
        interpreter = Path(shell.stdout.strip())
        if current_platform() == "linux":
            assert interpreter.is_relative_to(Path(xlings_home()) / "data" / "xpkgs")
        else:
            assert interpreter == Path("/bin/bash")
        # A generated CLI must actually run without argc on PATH.
        env["PATH"] = str(tmp_path / "empty-path")
        result = subprocess.run(
            [str(interpreter), str(built), "greet", "--name", "standalone user"],
            cwd=tmp_path, env=env, capture_output=True, text=True, timeout=20,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        assert result.stdout.strip() == "hello:standalone user"
