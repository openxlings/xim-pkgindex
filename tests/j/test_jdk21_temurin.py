"""测试 jdk21-temurin 包"""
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
from tests.lib.platform_utils import skip_if_not

PKG = "jdk21-temurin"
PKG_FILE = "pkgs/j/jdk21-temurin.lua"

PLATFORMS = ("linux", "macosx", "windows")
# One resource per (platform, arch): linux x2, macosx x2, windows x1.
RESOURCE_COUNT = 5


def _code(content: str) -> str:
    """去掉 lua 行注释, 让下面的静态断言只看真实声明 (注释里也写了这些字面量)"""
    return "\n".join(
        line for line in content.splitlines() if not line.lstrip().startswith("--")
    )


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
    def test_plain_version_alias(self, meta):
        """`java --version` 只显示 21.0.13.1, 所以每个平台都要有 21.0.13.1 -> 21.0.13.1+2 别名"""
        aliases = re.findall(
            r'\["21\.0\.13\.1"\]\s*=\s*\{\s*ref\s*=\s*"21\.0\.13\.1\+2"\s*\}',
            _code(meta.raw_content),
        )
        assert len(aliases) == len(PLATFORMS), \
            f"the 21.0.13.1 alias should cover {PLATFORMS}, found {len(aliases)}"

    @pytest.mark.static
    def test_every_resource_has_cn_mirror(self, meta):
        """每个资源都要有 GLOBAL(upstream) + CN(TUNA) 两个源, 且 sha256 齐全"""
        content = _code(meta.raw_content)
        global_urls = re.findall(
            r'GLOBAL = "https://github\.com/adoptium/temurin21-binaries/[^"]+"', content)
        cn_urls = re.findall(
            r'CN = "https://mirrors\.tuna\.tsinghua\.edu\.cn/Adoptium/21/jdk/[^"]+"', content)
        shas = re.findall(r'sha256 = "[0-9a-f]{64}"', content)
        assert len(global_urls) == RESOURCE_COUNT, f"number of GLOBAL sources: {len(global_urls)}"
        assert len(cn_urls) == RESOURCE_COUNT, f"number of CN sources: {len(cn_urls)}"
        assert len(shas) == RESOURCE_COUNT, f"number of sha256: {len(shas)}"

    @pytest.mark.static
    def test_autoupdate_configured(self, meta):
        """声明 extensions.autoupdate (仅 GLOBAL 必需; TUNA 不在 autoupdate 中声明)"""
        code = _code(meta.raw_content)
        assert 'source = "https://github.com/adoptium/temurin21-binaries/releases"' in code
        assert 'tag = "jdk-${version}"' in code
        assert "required = true" in code
        assert "required = false" not in code

    @pytest.mark.static
    def test_macos_bundle_layout(self, meta):
        """macOS 是 .jdk bundle: bin 在 Contents/Home 下, 不能按 linux 布局搬运"""
        content = _code(meta.raw_content)
        assert re.search(r'os\.host\(\)\s*==\s*"macosx"', content), \
            "install must handle the macosx layout separately"
        assert re.search(r'"Contents"\s*,\s*"Home"', content), \
            "the macOS payload must be jdk-<ver>/Contents/Home"

    @pytest.mark.static
    def test_shared_names_are_flavor_scoped(self, meta):
        """java/javac 等是所有 JDK 发行版共享的名字, 必须带 flavor 版本"""
        code = _code(meta.raw_content)
        assert re.search(r'flavor\s*=\s*FLAVOR', code), \
            "a shared program name must be registered with a flavor (the flavor of xvm.add, xpkg §7.2)"
        assert re.search(r'xvm\.remove\(prog,\s*\{\s*flavor\s*=\s*FLAVOR\s*\}\)', code), \
            "unregistering names the same flavor"
        assert "flavor_version" not in code, "xvm.add composes the version; the recipe no longer writes <version>-<flavor> by hand"
        assert 'type = "group"' in code, \
            "the binding root should be a group node, or it leaves an orphan shim that always fails"

    @pytest.mark.static
    def test_java_home_registered(self, meta):
        """JDK 只注册 shim 不给 JAVA_HOME 的话, maven/gradle 之类工具找不到它"""
        assert "JAVA_HOME" in _code(meta.raw_content), "config should provide JAVA_HOME through xvm envs"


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
        # The JDK 21 tarball is ~200MB; the default 180s can be tight on a
        # cold cache.
        assert_install_succeeds(PKG, timeout=420)


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_java_version(self):
        # java prints its version banner on stderr. Assert the full build
        # string: "21" alone would also match a pre-existing system JDK.
        assert_command_output("java -version 2>&1", contains="21.0.13.1+2")

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_javac_version(self):
        assert_command_output("javac -version", contains="21.0.13.1")

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_java_home_points_at_xpkg(self):
        """java.home 必须落在本包的安装目录里 (macOS 上即 Contents/Home 那一层)"""
        assert_command_output(
            "java -XshowSettings:properties -version 2>&1",
            regex=r"java\.home = .*jdk21-temurin",
        )

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_java_home_env_reaches_jvm(self):
        """config 注册的 JAVA_HOME 必须真的进到 java 进程的环境里 (maven/gradle 靠它)"""
        assert_command_output(
            '''echo 'System.out.println("JH=[" + System.getenv("JAVA_HOME") + "]");' '''
            '''| jshell -s - 2>&1''',
            regex=r"JH=\[.*jdk21-temurin.*\]",
        )

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_xvm_java(self):
        assert_xvm_registered("java")

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_xvm_javac(self):
        assert_xvm_registered("javac")
