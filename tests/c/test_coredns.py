"""CoreDNS upstream resources, standalone installation, and SubOS isolation."""
import re

import pytest

from tests.lib.assertions import (
    assert_command_output,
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
    assert_xim_add_succeeds,
    assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not
from tests.lib.xpkg_parser import parse_xpkg

PKG = "coredns"
PKG_FILE = "pkgs/c/coredns.lua"
VERSION = "1.15.0"
RESOURCES = {
    "x86_64": (
        "amd64",
        "2495c5b8f3fab6d0a336c397f1227b75406d86e6ec7125744a29df9e936ab8cd",
    ),
    "aarch64": (
        "arm64",
        "73a5bf107c9791d57741ccd59ad138ab00bcd5bb3f62e2e28c999f5c047334a4",
    ),
}


@pytest.fixture(scope="module")
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    pytestmark = pytest.mark.static

    def test_required_metadata(self, meta):
        assert_required_fields(meta)
        assert_valid_spec(meta)
        assert_valid_type(meta)
        assert_no_typos(PKG_FILE)
        assert meta.name == PKG
        assert meta.spec == "2"
        assert meta.pkg_type == "package"
        assert meta.programs == ["coredns"]
        assert meta.has_xvm_enable
        for field in ("homepage", "repo", "docs", "status"):
            assert re.search(rf'\b{field}\s*=\s*"[^"]+"', meta.raw_content)
        for field in ("categories", "keywords"):
            assert re.search(rf'\b{field}\s*=\s*\{{\s*"[^"]+"', meta.raw_content)

    def test_supported_platforms_and_architectures(self, meta):
        assert set(meta.platforms) == {"linux"}
        archs = re.search(r"\barchs\s*=\s*\{([^}]+)\}", meta.raw_content)
        assert archs
        assert set(re.findall(r'"([^"]+)"', archs[1])) == set(RESOURCES)
        assert re.search(r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"' + VERSION + r'"', meta.raw_content)
        assert f'["{VERSION}"] = {{' in meta.raw_content

    @pytest.mark.parametrize("arch", RESOURCES)
    def test_authoritative_release_resources(self, meta, arch):
        alias, checksum = RESOURCES[arch]
        entry = re.search(rf"\b{arch}\s*=\s*\{{([^}}]+)\}}", meta.raw_content)
        assert entry, f"Missing per-architecture resource for {arch}"
        url = re.search(r'\burl\s*=\s*"([^"]+)"', entry[1])
        sha = re.search(r'\bsha256\s*=\s*"([0-9a-f]{64})"', entry[1])
        assert url and sha
        assert url[1] == (
            f"https://github.com/coredns/coredns/releases/download/v{VERSION}/"
            f"coredns_{VERSION}_linux_{alias}.tgz"
        )
        assert sha[1] == checksum
        assert len(re.findall(r'\bsha256\s*=', meta.raw_content)) == len(RESOURCES)

    def test_payload_layout_and_registration(self, meta):
        assert meta.has_install and meta.has_installed
        assert meta.has_config and meta.has_uninstall
        assert_config_registers_package_name(meta)
        body = meta.raw_content
        assert "pkginfo.install_file():match" in body
        assert 'download_dir .. "/coredns"' in body
        assert 'os.mv(executable, install_dir .. "/coredns")' in body
        assert 'assert(os.isfile(install_dir .. "/coredns")' in body
        assert 'xvm.add("coredns", { bindir = pkginfo.install_dir() })' in body
        assert 'xvm.remove("coredns")' in body


class TestIsolation:
    pytestmark = pytest.mark.isolation

    def test_subos_compliance(self):
        assert_no_exec_xvm(PKG_FILE)
        assert_no_bashrc_modification(PKG_FILE)
        assert_no_direct_path_modification(PKG_FILE)
        assert_no_direct_pkg_manager(PKG_FILE)
        assert_uses_new_api(PKG_FILE)

    def test_no_service_or_host_configuration(self, meta):
        hooks = meta.raw_content.split('import("xim.libxpkg.fs")', 1)[1]
        assert not re.search(r"\b(?:os|system)\.(?:exec|run|setenv|addenv)\s*\(", hooks)
        assert not re.search(r"\bio\.(?:open|write)\s*\(", hooks)
        assert not re.search(r"/etc/|systemctl|launchctl|sc\.exe|setcap", hooks)


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not("linux")
    def test_install(self):
        assert_install_succeeds(PKG)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not("linux")
    def test_version(self):
        # -version exits without opening a DNS listener or loading a Corefile.
        assert_command_output("coredns -version", regex=r"CoreDNS-\d+\.\d+\.\d+")

    @pytest.mark.verify
    @skip_if_not("linux")
    def test_xvm_registration(self):
        assert_xvm_registered("coredns")
