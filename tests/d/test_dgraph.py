"""Dgraph package metadata, isolation, and offline CLI verification."""
import gzip
import json
import os
from pathlib import Path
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
from tests.lib.platform_utils import skip_if_not, under_test, xlings_home
from tests.lib.xpkg_parser import parse_xpkg

PKG_FILE = "pkgs/d/dgraph.lua"
VERSION = "25.5.1"


def _dgraph():
    subos = os.environ.get("XLINGS_TEST_SUBOS")
    for name in ([subos] if subos else ["current", "default"]):
        shim = Path(xlings_home()) / "subos" / name / "bin" / "dgraph"
        if shim.is_file():
            return str(shim)
    pytest.fail("Dgraph shim is missing from the test XLINGS_HOME")


def _run(tmp_path, *args):
    return subprocess.run(
        [_dgraph(), *args], cwd=tmp_path, capture_output=True,
        text=True, check=True, timeout=20,
    ).stdout


class TestStatic:
    @pytest.mark.static
    def test_metadata(self):
        meta = parse_xpkg(PKG_FILE)
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert_config_registers_package_name(meta)
        assert_valid_xvm_node_kinds(meta)


class TestIsolation:
    @pytest.mark.isolation
    def test_isolation(self):
        assert_uses_new_api(PKG_FILE)
        assert_no_exec_xvm(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)


class TestIndex:
    @pytest.mark.index
    def test_registration(self):
        assert_xim_add_succeeds(PKG_FILE)


@skip_if_not("linux")
class TestLifecycle:
    @pytest.mark.lifecycle
    def test_install(self):
        assert_install_succeeds(under_test("dgraph", VERSION))


@skip_if_not("linux")
class TestVerify:
    @pytest.mark.verify
    def test_version_and_help(self, tmp_path):
        assert VERSION in _run(tmp_path, "version")
        help_text = _run(tmp_path, "--help")
        assert "alpha" in help_text and "zero" in help_text

    @pytest.mark.verify
    def test_geojson_to_rdf(self, tmp_path):
        source = tmp_path / "places.geojson"
        output = tmp_path / "places.rdf.gz"
        source.write_text(json.dumps({
            "type": "FeatureCollection",
            "features": [{
                "type": "Feature",
                "geometry": {"type": "Point", "coordinates": [12, 34]},
                "properties": {"name": "Example"},
            }],
        }), encoding="utf-8")
        _run(tmp_path, "conv", "--geo", str(source), "--out", str(output),
             "--geopred", "location")
        with gzip.open(output, "rt", encoding="utf-8") as stream:
            lines = stream.read().splitlines()
        assert '_:places-0 <name> "Example" .' in lines
        geometry_lines = [line for line in lines if "<location>" in line]
        assert len(lines) == 2 and len(geometry_lines) == 1
        geometry = geometry_lines[0].removeprefix('_:places-0 <location> "')
        assert geometry.endswith('"^^<geo:geojson> .')
        geometry = geometry.removesuffix('"^^<geo:geojson> .')
        assert json.loads(geometry.replace("'", '"')) == {
            "type": "Point", "coordinates": [12, 34],
        }
