"""测试 jdk-temurin 包"""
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
from tests.lib.xvm_client import XvmClient

PKG = "jdk-temurin"
PKG_FILE = "pkgs/j/jdk-temurin.lua"
# The flavor the recipe registers java and its tools under (xpkg §7.2).
FLAVOR = "temurin"

PLATFORMS = ("linux", "macosx", "windows")
# One resource per (platform, arch): linux x2, macosx x2, windows x1, per full version.
RESOURCES_PER_VERSION = 5


def _code(content: str) -> str:
    """去掉 lua 行注释, 让下面的静态断言只看真实声明 (注释里也写了这些字面量)"""
    return "\n".join(
        line for line in content.splitlines() if not line.lstrip().startswith("--")
    )


def _full_versions(content: str) -> set:
    """`25.0.4+7` / `25.0.5.1+2` 这样的完整版本块 (别名 `25.0.4` 不算)"""
    return set(re.findall(
        r'^\s*\["(\d+(?:\.\d+)+\+\d+)"\]\s*=\s*\{\s*$', _code(content), re.M))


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
        """`java --version` 只显示 25.0.4, 所以每个平台都要有 25.0.4 -> 25.0.4+7 别名"""
        aliases = re.findall(
            r'\["25\.0\.4"\]\s*=\s*\{\s*ref\s*=\s*"25\.0\.4\+7"\s*\}',
            _code(meta.raw_content),
        )
        assert len(aliases) == len(PLATFORMS), \
            f"the 25.0.4 alias should cover {PLATFORMS}, found {len(aliases)}"

    @pytest.mark.static
    def test_every_resource_has_cn_mirror(self, meta):
        """每个资源都要有 GLOBAL(upstream) + CN 两个源, 且 sha256 齐全

        CN 是 GitCode 上的 xlings-res 镜像, 或 USTC 对 adoptium 的镜像
        (自动更新生成的版本块用后者)。
        """
        content = _code(meta.raw_content)
        expected = RESOURCES_PER_VERSION * len(_full_versions(meta.raw_content))
        global_urls = re.findall(
            r'GLOBAL = "https://github\.com/adoptium/temurin25-binaries/[^"]+"', content)
        cn_urls = re.findall(
            r'CN = "https://(?:gitcode\.com/xlings-res/jdk-temurin'
            r'|mirrors\.ustc\.edu\.cn/github-release/adoptium/temurin25-binaries)/[^"]+"',
            content)
        shas = re.findall(r'sha256 = "[0-9a-f]{64}"', content)
        assert len(global_urls) == expected, f"number of GLOBAL sources: {len(global_urls)}"
        assert len(cn_urls) == expected, f"number of CN sources: {len(cn_urls)}"
        assert len(shas) == expected, f"number of sha256: {len(shas)}"
        # GitCode 的 release API 会把路径里的 `+` 解成空格然后 404, 镜像 tag 用 `_`。
        gitcode = [u for u in cn_urls if "gitcode.com" in u]
        assert "%2B" not in "".join(gitcode), "a CN mirror tag must not carry a URL-encoded '+'"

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
        """java/javac 等是所有 JDK 发行版共享的名字, 必须带 flavor 版本

        用裸的数字版本注册的话, jdk-zulu/jdk-oracle 想注册同一个 `java@25.0.4+7`
        会被 xvm 直接拒绝 (another package already owns this exact name and
        version), 整个 config 批次失败 —— 等于 Temurin 一装, 别的发行版就装不上。
        """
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
        # The JDK 25 tarball is ~200MB; the default 180s can be tight on a
        # cold cache.
        assert_install_succeeds(PKG, timeout=420)


def _active() -> str:
    """The Temurin version `java` runs, as the SubOS registers it.

    Not the version `latest` names: the verify step asks for `xim:jdk-temurin` without a version, and a request
    with no version is answered by an installed version when there is one (xlings 2026.12.19.1
    and 2026.12.20.2 alike). A dependent that pins an older Temurin (coursier, kotlin, gradle,
    bundletool) and ran earlier in the same job installed that one first, and it stays."""
    info = XvmClient.info("java")
    assert info, "java is not registered in this SubOS"
    version = info["version"]
    assert version.endswith("-" + FLAVOR), f"java is {version}, not this distribution's ({FLAVOR})"
    version = version[: -len(FLAVOR) - 1]
    with open(PKG_FILE, encoding="utf-8") as f:
        assert version in _full_versions(f.read()), f"{version} is not a version this recipe declares"
    return version


class TestVerify:
    @pytest.mark.verify
    @skip_if_not('linux')
    def test_java_version(self):
        # java prints its version banner on stderr. Assert the full build
        # string: "25" alone would also match a pre-existing system JDK.
        assert_command_output("java -version 2>&1", contains=_active())

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_javac_version(self):
        assert_command_output("javac -version", contains=_active().split("+")[0])

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_java_home_points_at_xpkg(self):
        """java.home 必须落在本包的安装目录里 (macOS 上即 Contents/Home 那一层)"""
        assert_command_output(
            "java -XshowSettings:properties -version 2>&1",
            regex=r"java\.home = .*jdk-temurin",
        )

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_java_home_env_reaches_jvm(self):
        """config 注册的 JAVA_HOME 必须真的进到 java 进程的环境里 (maven/gradle 靠它)"""
        assert_command_output(
            '''echo 'System.out.println("JH=[" + System.getenv("JAVA_HOME") + "]");' '''
            '''| jshell -s - 2>&1''',
            regex=r"JH=\[.*jdk-temurin.*\]",
        )

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_xvm_java(self):
        assert_xvm_registered("java")

    @pytest.mark.verify
    @skip_if_not('linux')
    def test_xvm_javac(self):
        assert_xvm_registered("javac")
