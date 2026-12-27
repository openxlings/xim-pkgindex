"""测试 xlings 包"""
import re
import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_registered,
)
from tests.lib.platform_utils import skip_if_not, under_test

PKG = "xlings"
INSTALL_VERSION = "0.4.51"
PKG_FILE = "pkgs/x/xlings.lua"


@pytest.fixture(scope='module')
def meta():
    return parse_xpkg(PKG_FILE)


class TestStatic:
    @pytest.mark.static
    def test_required_fields(self, meta):
        assert_required_fields(meta)

    @pytest.mark.static
    def test_valid_spec(self, meta):
        assert_valid_spec(meta)

    @pytest.mark.static
    def test_valid_type(self, meta):
        assert_valid_type(meta)

    @pytest.mark.static
    def test_no_typos(self):
        assert_no_typos(PKG_FILE)

    @pytest.mark.static
    def test_recent_versions_use_xlings_res(self, meta):
        # Version-agnostic: the `latest` entry in every platform block is either the historical
        # XLINGS_RES shape or the okb-only entry `bump_index.py` writes (design 2026-12-16 D137):
        # one `.okb` URL template for GLOBAL/CN and the same digest for every arch in the block.
        # A few stable historical versions stay XLINGS_RES. Avoids going stale on each bump.
        def platform_block(platform, next_platform):
            start = meta.raw_content.index(f"        {platform} = {{", meta.raw_content.index("    xpm = {"))
            if next_platform is None:
                return meta.raw_content[start:]
            end = meta.raw_content.index(f"        {next_platform} = {{", start)
            return meta.raw_content[start:end]

        stable_versions = ("0.4.44", "0.4.43", "0.4.42", "0.4.41", "0.4.40")
        # The architectures bump_index.py writes for the latest release: Windows on ARM64 from
        # 2026.12.20.1, whose okb carries the windows-aarch64 runner and door.
        expected_arches = {
            "linux": {"x86_64", "aarch64"},
            "macosx": {"aarch64"},
            "windows": {"x86_64", "aarch64"},
        }
        for platform, next_platform in (("linux", "macosx"), ("macosx", "windows"), ("windows", None)):
            block = platform_block(platform, next_platform)
            m = re.search(r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([0-9.]+)"\s*\}', block)
            assert m, f"no `latest` ref in {platform} block"
            latest = m.group(1)
            entry_start = block.index(f'["{latest}"]', m.end())
            next_entry = re.search(r'\n\s*\["[0-9.]+' + r'"\]\s*=', block[entry_start + 1:])
            entry_end = (entry_start + 1 + next_entry.start()) if next_entry else len(block)
            entry = block[entry_start:entry_end]
            hashes = {
                arch: digest.lower()
                for arch, digest in re.findall(
                    r'\b(x86_64|aarch64)\s*=\s*"([0-9a-fA-F]{64})"', entry)
            }
            assert set(hashes) == expected_arches[platform]
            if re.search(r'url\s*=\s*"XLINGS_RES"', entry):
                pass  # historical platform-archive entry
            else:
                assert re.search(
                    r'GLOBAL\s*=\s*"https://github\.com/xlings-res/xlings/releases/download/'
                    r'\$\{version\}/\$\{name\}-\$\{version\}\.okb"', entry), entry
                assert re.search(
                    r'CN\s*=\s*"https://gitcode\.com/xlings-res/xlings/releases/download/'
                    r'\$\{version\}/\$\{name\}-\$\{version\}\.okb"', entry), entry
                assert len(set(hashes.values())) == 1, "one .okb has one digest for every arch"
            for version in stable_versions:
                assert re.search(rf'\["{re.escape(version)}"\]\s*=\s*(?:"XLINGS_RES"|\{{\s*url\s*=\s*"XLINGS_RES")', block)

    @pytest.mark.static
    def test_release_payload_branches(self, meta):
        # One recipe serves the raw ok package and the historical platform archives: the new client
        # registers format "ok" by the capability probe; the old client extracts the host door from
        # the okb and binds its payload root (design 2026-12-16 D136). No okrun package is needed.
        text = meta.raw_content
        assert 'okrun@>=0.8.0' not in text
        assert 'local function is_okb' in text
        assert 'local function supports_ok_format' in text
        assert 'type(elf.read) == "function"' in text
        assert 'format = "ok"' in text
        assert 'local function install_old_entry' in text
        assert 'fs.extract(okb, work)' in text
        assert 'xlings-door' in text
        assert 'bindir = pkginfo.install_dir()' in text
        assert 'os.isfile(okb)' in text
        assert '__install_home_config()' in text
        assert not re.search(r'res_versioned', text)

    @pytest.mark.static
    def test_the_install_scripts_payload_is_registered_as_its_image(self, meta):
        # The bundle's payload has the image in lib/<arch>/ and the entry in bin/. config() runs over it at the
        # first `self update`; registered by bin/, every program of a project answered as xlings.
        text = meta.raw_content
        config = text[text.index("function config()"):text.index("function uninstall()")]
        image = config.index('os.isfile(path.join(pkginfo.install_dir(), "lib", pkginfo.arch(), "xlings.oke"))')
        assert 'xvm.add("xlings", { file = "lib/${arch}/xlings.oke", format = "ok" })' in config[image:]
        assert image < config.index('bindir = path.join(pkginfo.install_dir(), "bin")')


class TestIndex:
    @pytest.mark.index
    def test_xim_add(self):
        assert_xim_add_succeeds(PKG_FILE)


class TestIsolation:
    @pytest.mark.isolation
    def test_no_exec_xvm(self):
        assert_no_exec_xvm(PKG_FILE)

    @pytest.mark.isolation
    def test_no_bashrc(self):
        assert_no_bashrc_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_no_path_modification(self):
        assert_no_direct_path_modification(PKG_FILE)

    @pytest.mark.isolation
    def test_new_api(self):
        assert_uses_new_api(PKG_FILE)


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_install(self):
        assert_install_succeeds(under_test(PKG, INSTALL_VERSION))


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_xlings(self):
        assert_command_output(
            "xlings use xlings@0.4.51 >/dev/null && xlings --version 2>&1 | head -1",
            contains="xlings 0.4.51",
        )
