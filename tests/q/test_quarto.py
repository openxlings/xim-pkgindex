"""Quarto bundles its tools, declares their runtimes and routes through xvm."""
import os
from pathlib import Path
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
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/q/quarto.lua"
PKG = "quarto"
VERSION = "1.11.9"
SHA256 = "9d037baa3b38ffac7217edca1d2e53760b0fab4d5749220740a32056e03a1530"


def xlings(*args):
    executable = Path(xlings_home()) / "bin" / "xlings"
    command = str(executable) if executable.is_file() else shutil.which("xlings")
    assert command, "xlings is required"
    result = subprocess.run([command, *args], capture_output=True, text=True,
                            encoding="utf-8", errors="replace", timeout=240)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


def shim():
    base = Path(xlings_home()) / "subos"
    subos = os.environ.get("XLINGS_TEST_SUBOS", "current")
    bindir = base / subos / "bin"
    if subos == "current" and not bindir.is_dir():
        bindir = base / "default" / "bin"
    executable = bindir / PKG
    assert executable.is_file(), f"missing shim: {executable}"
    return str(executable)


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_release_resource(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)

        assert meta.name == "quarto"
        assert meta.programs == ["quarto"]
        assert set(meta.platforms) == {"linux"}
        assert 'archs = {"x86_64"}' in meta.raw_content
        assert f'["latest"] = {{ ref = "{VERSION}" }}' in meta.raw_content
        assert f'x86_64 = "{SHA256}"' in meta.raw_content
        assert f'quarto-${{version}}-linux-amd64.tar.gz' in meta.raw_content

    @pytest.mark.static
    def test_package_binds_bundled_command_and_checks_payload(self):
        source = Path(PKG_FILE).read_text(encoding="utf-8")
        for entry in (
            '"bin/quarto"',
            '"bin/tools/x86_64/deno"',
            '"bin/tools/x86_64/pandoc"',
            'payload.require(required_files())',
            'xvm.add("quarto", { bindir = pkginfo.install_dir() .. "/bin" })',
        ):
            assert entry in source
        assert "autoupdate" not in source


class TestIsolation:
    @pytest.mark.isolation
    def test_uses_subos_without_mutating_host_environment(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        xlings("config", "--add-xpkg", str(Path(PKG_FILE).resolve()), "--agent")


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        xlings("install", under_test(PKG, VERSION), "--yes", "--agent")
        assert Path(shim()).is_file()


class TestVerify:
    @pytest.mark.verify
    def test_version(self):
        result = subprocess.run([shim(), "--version"], stdin=subprocess.DEVNULL,
                                capture_output=True, text=True, timeout=60)
        assert result.returncode == 0, result.stdout + result.stderr
        assert VERSION in result.stdout

    @pytest.mark.verify
    def test_render_html(self, tmp_path):
        document = tmp_path / "smoke.qmd"
        document.write_text("# Runtime closure smoke test\n\nHello from **Quarto**.\n",
                            encoding="utf-8")
        result = subprocess.run([shim(), "render", str(document), "--to", "html"],
                                stdin=subprocess.DEVNULL, capture_output=True,
                                text=True, timeout=120)
        assert result.returncode == 0, result.stdout + result.stderr
        html = document.with_suffix(".html").read_text(encoding="utf-8")
        assert "Runtime closure smoke test" in html
        assert "Hello from <strong>Quarto</strong>" in html

    @pytest.mark.verify
    def test_xvm(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "default")
        assert_xvm_registered(PKG)
