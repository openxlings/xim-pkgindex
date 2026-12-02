"""Static, isolated-lifecycle, and safe fixture tests for CodeGraph."""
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
    assert_platform_supported,
    assert_required_fields,
    assert_uses_new_api,
    assert_valid_spec,
    assert_valid_type,
    assert_valid_xvm_node_kinds,
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG = "codegraph"
PKG_FILE = "pkgs/c/codegraph.lua"
VERSION = "1.6.7"
REPO = Path(__file__).resolve().parents[2]
SHA256 = {
    "codegraph-linux-x64.tar.gz": "55910bef8053997c5ffd0224e87d6543a498f0ad7ac320458fb33df662217a16",
    "codegraph-linux-arm64.tar.gz": "bc1628a1c1aed58db08976fcbf7f297c9a166b6a112c09ca08c588549c4e4dec",
    "codegraph-darwin-x64.tar.gz": "7948dfea4a74d63bfb68c700091de89dbd372e76c47ba9ce56fecb021afa430e",
    "codegraph-darwin-arm64.tar.gz": "76ed0835ec605ee7c3542325c33af358e53f75db9280eae1eea6636f62f7542e",
    "codegraph-win32-x64.zip": "b2c7c9d71ecb7616103f50b9592e15cbc21877667d3c4f530a48ed354060ad2c",
    "codegraph-win32-arm64.zip": "dedf14412c1c19827bbc75391c2f1f522410b9bab4596d2139c5a94b1f11e68f",
}


def _run_xlings(*args):
    suffix = ".exe" if os.name == "nt" else ""
    candidate = Path(xlings_home()) / "bin" / ("xlings" + suffix)
    command = str(candidate) if candidate.is_file() else shutil.which("xlings")
    assert command, "xlings is required for index and lifecycle checks"
    result = subprocess.run(
        [command, *args], capture_output=True, text=True, encoding="utf-8",
        errors="replace", timeout=180,
    )
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "[error]" not in output.lower(), output
    return output


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_metadata_and_platform_matrix(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert meta.spec == "2"
        assert_valid_type(meta)
        assert_valid_xvm_node_kinds(meta)
        assert_config_registers_package_name(meta)
        assert_no_typos(PKG_FILE)
        assert meta.programs == [PKG]
        assert set(meta.platforms) == {"linux", "macosx", "windows"}
        for platform in ("linux", "macosx", "windows"):
            assert_platform_supported(meta, platform)

    @pytest.mark.static
    def test_release_assets_hashes_and_update_templates(self, meta):
        source = meta.raw_content
        assert source.count('["latest"] = { ref = "1.6.7" }') == 3
        assert source.count('arch_alias = { x86_64 = "x64", aarch64 = "arm64" }') == 3
        assert set(re.findall(r'(?<![0-9a-f])[0-9a-f]{64}(?![0-9a-f])', source)) == set(SHA256.values())
        assert all(source.count(digest) == 1 for digest in SHA256.values())
        assert 'licenses = {"MIT"}' in source
        for url in (
            "https://github.com/colbymchenry/codegraph/releases/download/v${version}/codegraph-linux-${arch_alias}.tar.gz",
            "https://github.com/colbymchenry/codegraph/releases/download/v${version}/codegraph-darwin-${arch_alias}.tar.gz",
            "https://github.com/colbymchenry/codegraph/releases/download/v${version}/codegraph-win32-${arch_alias}.zip",
        ):
            assert url in source
        for asset in SHA256:
            assert f"https://github.com/colbymchenry/codegraph/releases/download/${{tag}}/{asset}" in source
        assert 'lib/kernel/codegraph-kernel.node' in source
        assert 'tree-sitter-typescript.wasm' in source


class TestIsolation:
    @pytest.mark.isolation
    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)
        source = (REPO / PKG_FILE).read_text(encoding="utf-8")
        assert not re.search(r"\b(?:path\.|is_host\(|os\.host\(|raise\()", source)
        assert set(re.findall(r'import\("([^"]+)"\)', source)) <= {
            "xim.libxpkg.pkginfo", "xim.libxpkg.xvm", "xim.pkgindex.payload",
            "xim.pkgindex.shell", "xim.pkgindex.winpath",
        }


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        out = _run_xlings("install", under_test(PKG, VERSION), "--yes")
        assert "installed" in out.lower(), out


class TestVerify:
    def _shim(self):
        suffix = ".exe" if os.name == "nt" else ""
        root = Path(xlings_home()) / "subos"
        selected = os.environ.get("XLINGS_TEST_SUBOS")
        names = [selected] if selected else ["current", "default"]
        for name in names:
            if name:
                candidate = root / name / "bin" / (PKG + suffix)
                if candidate.is_file():
                    return candidate
        raise AssertionError(f"missing installed CodeGraph shim under {root}")

    @pytest.mark.verify
    def test_help_and_version(self):
        result = subprocess.run(
            [str(self._shim()), "--version"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=15,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert VERSION in output

        result = subprocess.run(
            [str(self._shim()), "--help"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=15,
        )
        output = result.stdout + result.stderr
        assert result.returncode == 0, output
        assert "init" in output and "query" in output

    @pytest.mark.verify
    def test_semantic_index_and_query_in_temporary_fixture(self):
        with tempfile.TemporaryDirectory(prefix="codegraph isolated home ") as home, \
             tempfile.TemporaryDirectory(prefix="codegraph fixture ") as project:
            root = Path(project)
            source = root / "src" / "billing.ts"
            source.parent.mkdir()
            source.write_text(
                "export function calculateInvoiceTotal(unitPrice: number, quantity: number): number {\n"
                "  return unitPrice * quantity;\n"
                "}\n\n"
                "export function submitInvoice(): number {\n"
                "  return calculateInvoiceTotal(17, 3);\n"
                "}\n",
                encoding="utf-8",
            )
            env = os.environ.copy()
            env.update({
                "HOME": home,
                "USERPROFILE": home,
                "XDG_CONFIG_HOME": str(Path(home) / "config"),
                "XDG_DATA_HOME": str(Path(home) / "data"),
                "XDG_CACHE_HOME": str(Path(home) / "cache"),
                "CODEGRAPH_NO_DAEMON": "1",
                "CODEGRAPH_TELEMETRY": "0",
                "DO_NOT_TRACK": "1",
            })
            shim = str(self._shim())
            result = subprocess.run(
                [shim, "init", "--local-only", "--yes", project],
                cwd=project, env=env, capture_output=True, text=True,
                encoding="utf-8", errors="replace", timeout=90,
            )
            output = result.stdout + result.stderr
            assert result.returncode == 0, output
            assert "Indexed 1 files" in output, output
            assert (root / ".codegraph" / "codegraph.db").is_file()

            result = subprocess.run(
                [shim, "query", "calculateInvoiceTotal"],
                cwd=project, env=env, capture_output=True, text=True,
                encoding="utf-8", errors="replace", timeout=30,
            )
            output = result.stdout + result.stderr
            assert result.returncode == 0, output
            assert "calculateInvoiceTotal" in output
            assert "src/billing.ts:1" in output

    @pytest.mark.verify
    def test_xvm_registered(self, monkeypatch):
        if not os.environ.get("XLINGS_TEST_SUBOS"):
            monkeypatch.setenv("XLINGS_TEST_SUBOS", "current")
        assert_xvm_registered(PKG)
