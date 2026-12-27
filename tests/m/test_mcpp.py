"""测试 mcpp 包"""
import re
import pytest
from tests.lib.xpkg_parser import parse_xpkg
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type,
    assert_no_typos, assert_no_exec_xvm, assert_no_bashrc_modification,
    assert_no_direct_path_modification, assert_uses_new_api,
    assert_xim_add_succeeds, assert_install_succeeds,
    assert_command_output, assert_xvm_shim_exists,
)
from tests.lib.platform_utils import skip_if_not, under_test

PKG = "mcpp"
INSTALL_VERSION = "0.0.56"
PKG_FILE = "pkgs/m/mcpp.lua"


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
    def test_latest_names_every_architecture(self, meta):
        # The latest target covers every architecture of its platform with a
        # checksum. Two spellings occur: the legacy `url = "XLINGS_RES"`
        # sentinel with a per-architecture sha256 table, and the entry the
        # unified updater writes (#1027), one table per architecture with its
        # GLOBAL and CN url and its sha256.
        def platform_block(platform, next_marker):
            start = meta.raw_content.index(f"        {platform} = {{", meta.raw_content.index("    xpm = {"))
            end = meta.raw_content.index(next_marker, start)
            return meta.raw_content[start:end]

        platforms = (
            ("linux", "        macosx = {", {"x86_64", "aarch64"}),
            ("macosx", "        windows = {", {"aarch64"}),
            ("windows", "\n        },\n    },", {"x86_64", "aarch64"}),
        )
        for platform, next_marker, expected_arches in platforms:
            block = platform_block(platform, next_marker)
            m = re.search(r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([0-9.]+)"\s*\}', block)
            assert m, f"no `latest` ref in {platform} block"
            latest = m.group(1)
            entry_start = block.index(f'["{latest}"]', m.end())
            next_entry = re.search(r'\n\s*\["[0-9.]+' + r'"\]\s*=', block[entry_start + 1:])
            entry_end = (entry_start + 1 + next_entry.start()) if next_entry else len(block)
            entry = block[entry_start:entry_end]
            if re.search(r'url\s*=\s*"XLINGS_RES"', entry):
                hashes = {
                    arch: digest.lower()
                    for arch, digest in re.findall(
                        r'\b(x86_64|aarch64)\s*=\s*"([0-9a-fA-F]{64})"', entry)
                }
                assert set(hashes) == expected_arches, f"{platform}: {latest}"
                continue
            arches = re.findall(r'\b(x86_64|aarch64)\s*=\s*\{', entry)
            assert set(arches) == expected_arches, f"{platform}: {latest}"
            for arch in expected_arches:
                part = entry[entry.index(f"{arch} = {{"):]
                part = part[:part.index("sha256")+80]
                assert re.search(r'GLOBAL\s*=\s*"https://github\.com/xlings-res/mcpp/releases/download/', part), arch
                assert re.search(r'CN\s*=\s*"https://gitcode\.com/xlings-res/mcpp/releases/download/', part), arch
                assert re.search(r'sha256\s*=\s*"[0-9a-f]{64}"', part), arch

        assert re.search(r'\bxpm\s*=\s*\{\s*source\s*=\s*"xlings-res"', meta.raw_content)

    @pytest.mark.static
    def test_install_uses_runtime_dir(self, meta):
        assert "path.directory(archive)" in meta.raw_content
        assert "path.filename(mcpp_dir)" in meta.raw_content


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


def _active_code():
    """去掉 `--` 行注释后的配方正文。

    注释可以解释"为什么不动 .bashrc"；判断代码行为时只看注释之外的部分。
    """
    with open(PKG_FILE, "r", encoding="utf-8") as f:
        return re.sub(r'(?m)^\s*--.*$', '', f.read())


class TestCompletion:
    """TAB 补全：mcpp 2026.11.27.1 起自己回答（`mcpp __complete <words>`，mcpplibs.cmdline
    的协议），配方在 xvm.add 上声明协议，适配器由 xlings 写、放进 SubOS、随 `xlings use`
    移动（xlings 设计 2026-11-27 §22.3 第 8 条）；更早的版本没有这个入口，不声明。
    """

    @pytest.mark.static
    def test_declares_the_completion_protocol_for_the_versions_that_answer(self):
        active = _active_code()
        config = active[active.index("function config()"):active.index("function uninstall()")]
        # One declaration for both forms (an okb from 2026.12.19.1, a platform archive before).
        assert 'answers_completion(pkginfo.version()) and { protocol = "cmdline" }' in config
        assert config.count("completion = completion") == 2
        for owned in ("xlings-profile", "shell_profile", "register_completion", "BASH_VERSION",
                      "system.exec", ".bashrc", "bash_profile", "config.fish", "PowerShell_profile",
                      "zshrc", "append_to_shell_profile"):
            assert owned not in active, f"the recipe writes shell configuration: {owned}"


class TestLifecycle:
    @pytest.mark.lifecycle
    @skip_if_not('linux')
    def test_install(self):
        assert_install_succeeds(under_test(PKG, INSTALL_VERSION), timeout=420)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_mcpp(self):
        # Whichever version this run installed: the lifecycle job installs
        # the version this module pins, a candidate job only the candidate.
        assert_command_output("mcpp --version", regex=r"mcpp \d+(\.\d+)+")

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_mcpp_shim(self):
        assert_xvm_shim_exists("mcpp")
