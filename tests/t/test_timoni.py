"""Timoni metadata, isolation, installation and offline module packaging."""
import hashlib
import io
import json
import os
from pathlib import Path
import re
import subprocess
import tarfile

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
    assert_xim_add_succeeds,
)
from tests.lib.platform_utils import under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/t/timoni.lua"
ROOT = Path(__file__).resolve().parents[2]


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


@pytest.mark.static
@pytest.mark.parametrize("check", [
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_valid_xvm_node_kinds, assert_config_registers_package_name,
])
def test_metadata(meta, check):
    check(meta)


@pytest.mark.static
def test_no_typos():
    assert_no_typos(PKG_FILE)


@pytest.mark.isolation
@pytest.mark.parametrize("check", [
    assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_no_direct_pkg_manager,
])
def test_isolation(check):
    check(PKG_FILE)


@pytest.mark.isolation
def test_portable_api_boundary():
    source = (ROOT / PKG_FILE).read_text(encoding="utf-8")
    assert set(re.findall(r'import\("([^\"]+)"\)', source)) <= {
        "xim.libxpkg.fs", "xim.libxpkg.pkginfo", "xim.libxpkg.xvm",
        "xim.pkgindex.payload", "xim.pkgindex.shell",
    }
    assert not re.search(r'\b(?:path\.|is_host\(|os\.host\(|raise\()', source)


@pytest.mark.index
def test_registration():
    assert_xim_add_succeeds(PKG_FILE)
    result = subprocess.run(
        ["xlings", "search", "timoni"], capture_output=True, text=True,
        encoding="utf-8", timeout=30,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert under_test("timoni") in result.stdout, result.stdout


def _shim():
    subos = Path(xlings_home()) / "subos"
    names = [os.environ["XLINGS_TEST_SUBOS"]] if os.environ.get("XLINGS_TEST_SUBOS") else ["current", "default"]
    executable = "timoni.exe" if os.name == "nt" else "timoni"
    for name in names:
        candidate = subos / name / "bin" / executable
        if candidate.is_file():
            return candidate
    pytest.fail(f"Timoni shim missing from {subos}")


@pytest.mark.lifecycle
def test_install():
    version = os.environ.get("XLINGS_TEST_VERSION", "0.38.0")
    result = subprocess.run(
        ["xlings", "install", under_test("timoni", version), "-y"],
        capture_output=True, text=True, encoding="utf-8", timeout=180,
    )
    assert result.returncode == 0, result.stdout + result.stderr
    assert _shim().is_file()
    payloads = list((Path(xlings_home()) / "data/xpkgs").glob(f"*-x-timoni/{version}"))
    assert payloads, "No Timoni payload installed"
    for payload in payloads:
        assert (payload / ("timoni.exe" if os.name == "nt" else "timoni")).is_file()
        assert (payload / "LICENSE").is_file()


def _run(*args, cwd=None):
    return subprocess.run(
        [str(_shim()), *map(str, args)], cwd=cwd, capture_output=True,
        text=True, encoding="utf-8", timeout=30,
    )


@pytest.mark.verify
def test_version():
    result = _run("version")
    assert result.returncode == 0, result.stdout + result.stderr
    assert f'client: {os.environ.get("XLINGS_TEST_VERSION", "0.38.0")}' in result.stdout


@pytest.mark.verify
def test_offline_module_build(tmp_path):
    # Embedded starter blueprint: no Kubernetes server, CUE download or OCI registry.
    result = _run("mod", "init", "demo", tmp_path)
    assert result.returncode == 0, result.stdout + result.stderr
    module = tmp_path / "demo"
    assert 'module: "timoni.sh/demo"' in (module / "cue.mod/module.cue").read_text(encoding="utf-8")
    assert (module / "timoni.cue").is_file()
    output = tmp_path / "oci"
    result = _run("mod", "build", module, "-v", "1.2.3", "-o", output, "--format", "oci-layout")
    assert result.returncode == 0, result.stdout + result.stderr
    assert json.loads((output / "oci-layout").read_text()) == {"imageLayoutVersion": "1.0.0"}
    index = json.loads((output / "index.json").read_text())
    descriptor = index["manifests"][0]
    assert descriptor["annotations"]["org.opencontainers.image.ref.name"] == "1.2.3"

    def blob(descriptor):
        algorithm, digest = descriptor["digest"].split(":", 1)
        content = (output / "blobs" / algorithm / digest).read_bytes()
        assert hashlib.sha256(content).hexdigest() == digest
        return content

    manifest = json.loads(blob(descriptor))
    assert manifest["annotations"]["org.opencontainers.image.version"] == "1.2.3"
    expected = {"module": "timoni.cue", "module/vendor": "cue.mod/module.cue"}
    for kind, filename in expected.items():
        layer = next(layer for layer in manifest["layers"] if layer["annotations"]["sh.timoni.content.type"] == kind)
        with tarfile.open(fileobj=io.BytesIO(blob(layer)), mode="r:*") as archive:
            members = {member.name.removeprefix("./"): member for member in archive.getmembers()}
            assert archive.extractfile(members[filename]).read() == (module / filename).read_bytes()


@pytest.mark.verify
def test_missing_module_rejected(tmp_path):
    result = _run("mod", "build", tmp_path / "missing", "-v", "1.0.0", "-o", tmp_path / "bad.tar")
    assert result.returncode != 0, result.stdout + result.stderr
    assert "missing" in result.stdout + result.stderr
    assert not (tmp_path / "bad.tar").exists()
