"""libs/library.lua: the packages `mcpp pack` writes, installed and shown to an environment.

The two calls of a library's entry and the run-time beside a program's images are a contract that published entries
depend on (mcpp, SPEC-014 §8.1). Each case is one install over a real directory tree; the recipe library's functions
are the harness's, the index's modules the real ones.
"""
import json
import os
import shutil
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent
HARNESS = REPO / "tests" / "lua" / "library_harness.lua"

pytestmark = pytest.mark.static

PC = "# Written by mcpp pack.\nprefix=${pcfiledir}/../../..\nlibdir=${prefix}/lib/x86_64-linux-gnu\n\nName: acme.units\n"
CPS = '{\n  "cps_version": "0.15.0",\n  "cps_path": "@prefix@/lib/x86_64-linux-gnu/cps/acme.units"\n}\n'


def lua_text(value):
    """`value` as a Lua literal."""
    if isinstance(value, dict):
        return "{" + ", ".join(f"[{lua_text(k)}] = {lua_text(v)}" for k, v in value.items()) + "}"
    if isinstance(value, list):
        return "{" + ", ".join(lua_text(v) for v in value) + "}"
    return json.dumps(value)


class Home:
    """A home with one package to install, and the run-time `libokrt` 1.0.0."""

    def __init__(self, root, arch="x86_64", platform="linux", name="acme-units", suffix=".tar.gz"):
        self.root, self.arch, self.platform, self.name = root, arch, platform, name
        self.store = root / "home" / "data" / "xpkgs"
        self.installed = self.store / f"xim-x-{name}" / "1.2.0"
        self.unpacked = root / "downloads" / f"{name}-1.2.0"
        self.archive = root / "downloads" / f"{name}-1.2.0{suffix}"
        self.legs, self.deps = {}, {}
        for a in ("x86_64", "aarch64"):
            self.write(self.run_time / "lib" / a / "libokrt.okso", f"release 1.0.0 for {a}")
        # Images and a home's families have one name for an architecture, on every system.
        self.image_arch = "aarch64" if arch == "arm64" else arch
        self.unpacked.mkdir(parents=True)
        self.write(self.unpacked / "mcpp.toml", "[package]\n")

    @property
    def run_time(self):
        return self.store / "xim-x-libokrt" / "1.0.0"

    @staticmethod
    def write(file, text):
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text)

    def package(self, files=(), **facts):
        listed = []
        for path, more in files:
            self.write(self.unpacked / path, "an image")
            listed.append({"path": path, "role": "library", **more})
        self.write(self.unpacked / "mcpp-package.json", json.dumps({"kind": "library", "files": listed, **facts}))

    def takes_run_time(self, source=None):
        """The resolver's record; a client that has families holds the family's directory, and names it."""
        record = {"install_dir": str(self.run_time)}
        if source == "scope":
            family = self.root / "home" / "abi" / f"openkal-{self.image_arch}"
            family.parent.mkdir(parents=True, exist_ok=True)
            family.symlink_to(self.run_time / "lib" / self.image_arch)
            record.update(source=source, libdirs=[str(family)])
        self.deps["xim:libokrt"] = record

    def hook(self, name, *args):
        case = self.root / "case.lua"
        case.write_text("return " + lua_text({
            "platform": self.platform, "arch": self.arch, "name": self.name, "version": "1.2.0", "legs": self.legs,
            "install_dir": str(self.installed), "install_file": str(self.archive), "deps": self.deps}))
        lua = shutil.which("lua5.4") or shutil.which("lua")
        assert lua, "Lua 5.4 is required for the module tests"
        done = subprocess.run([lua, str(HARNESS), str(REPO / "libs"), str(case), name, *args],
                              capture_output=True, text=True, check=True)
        return done.stdout.strip().split("\n")


IMAGE = "lib/x86_64-openkal/shared/libunits.okso"
OTHER = "lib/aarch64-openkal/shared/libunits.okso"
IMAGES = [(IMAGE, {"leg": "x86_64-openkal"}), (OTHER, {"leg": "aarch64-openkal"})]
NEEDS = {"x86_64-openkal": ["xim:libokrt@>=1.0"], "aarch64-openkal": ["xim:libokrt@>=1.0"]}


def test_a_library_of_this_system_is_found_by_other_build_systems(tmp_path):
    home = Home(tmp_path)
    home.package()
    leg = "lib/x86_64-linux-gnu"
    home.write(home.unpacked / leg / "pkgconfig" / "acme.units.pc", PC)
    home.write(home.unpacked / leg / "cps" / "acme.units" / "acme.units.cps", CPS)
    home.legs = {"linux-x86_64": leg}
    assert home.hook("install") == ["OK"]
    assert not home.unpacked.exists()
    # Each description names the package itself, whichever directory it is read from.
    assert f"\nprefix={home.installed}\n" in (home.installed / leg / "pkgconfig" / "acme.units.pc").read_text()
    assert json.loads((home.installed / leg / "cps" / "acme.units" / "acme.units.cps").read_text())["prefix"] == str(home.installed)
    assert home.hook("config") == [
        "group acme-units",
        f"asset {leg}/pkgconfig/acme.units.pc -> usr/lib/pkgconfig/acme.units.pc (acme-units@1.2.0)",
        f"asset {leg}/cps/acme.units -> usr/lib/cps/acme.units (acme-units@1.2.0)",
        "OK"]


def test_a_system_without_an_entry_is_shown_no_description(tmp_path):
    home = Home(tmp_path, platform="macosx")
    home.package()
    pc = "lib/x86_64-linux-gnu/pkgconfig/acme.units.pc"
    home.write(home.unpacked / pc, PC)
    home.legs = {"linux-x86_64": "lib/x86_64-linux-gnu"}
    assert home.hook("install") == ["OK"]
    assert (home.installed / pc).read_text() == PC
    assert home.hook("config") == ["group acme-units", "OK"]


@pytest.mark.parametrize("source", ["scope", None])
def test_images_have_their_run_time_beside_them(tmp_path, source):
    home = Home(tmp_path)
    home.package(IMAGES, deps=NEEDS)
    home.takes_run_time(source)
    assert home.hook("install") == ["OK"]
    link = (home.installed / IMAGE).parent / "lib" / "x86_64"
    assert (link / "libokrt.okso").read_text() == "release 1.0.0 for x86_64"
    # The home may be mounted elsewhere, and a home with families changes the release in one place.
    assert not os.path.isabs(os.readlink(link))
    assert ("/abi/openkal-x86_64" in os.readlink(link)) == (source == "scope")
    # The images of another architecture are for another machine.
    assert not (home.installed / OTHER).parent.joinpath("lib").exists()


def test_a_link_is_absolute_where_the_store_is_itself_a_link(tmp_path):
    home = Home(tmp_path)
    home.package(IMAGES, deps=NEEDS)
    home.takes_run_time("scope")
    elsewhere = tmp_path / "volume" / "of" / "its" / "own"
    elsewhere.parent.mkdir(parents=True)
    home.store.rename(elsewhere)
    home.store.symlink_to(elsewhere)
    assert home.hook("install") == ["OK"]
    link = (home.installed / IMAGE).parent / "lib" / "x86_64"
    assert os.path.isabs(os.readlink(link)) and (link / "libokrt.okso").is_file()


def test_images_that_hold_their_run_time_get_none(tmp_path):
    home = Home(tmp_path)
    home.package(IMAGES)
    assert home.hook("install") == ["OK"]
    assert not (home.installed / IMAGE).parent.joinpath("lib").exists()


def test_a_junction_is_asked_for_on_windows_and_the_release_copied_without_one(tmp_path):
    home = Home(tmp_path, platform="windows")
    home.package(IMAGES, deps=NEEDS)
    home.takes_run_time("scope")
    ran, done = home.hook("install")
    link = (home.installed / IMAGE).parent / "lib" / "x86_64"
    assert ran.startswith("run C:\\Windows\\System32\\cmd.exe /d /c mklink /J ")
    assert ran.endswith("abi\\openkal-x86_64") and str(link).replace("/", "\\") in ran
    # No command runs here, as none does where a home of Windows is made on another system.
    assert done == "OK" and not link.is_symlink() and (link / "libokrt.okso").is_file()


@pytest.mark.parametrize("platform, arch, image", [("linux", "x86_64", "x86_64"), ("macosx", "arm64", "aarch64")])
def test_a_program_has_the_run_time_beside_its_image(tmp_path, platform, arch, image):
    home = Home(tmp_path, name="acme-tool", platform=platform, arch=arch)
    home.write(home.installed / "lib" / image / "tool.oke", "an image")
    home.takes_run_time("scope")
    assert home.hook("run_time", "lib/${arch}") == ["OK"]
    assert (home.installed / "lib" / image / "lib" / image / "libokrt.okso").read_text() == f"release 1.0.0 for {image}"


def test_a_system_that_says_arm64_takes_the_legs_of_aarch64(tmp_path):
    home = Home(tmp_path, platform="macosx", arch="arm64")
    leg = "lib/aarch64-macos"
    home.package(IMAGES, deps=NEEDS)
    home.write(home.unpacked / leg / "pkgconfig" / "acme.units.pc", PC)
    home.legs = {"macosx-aarch64": leg}
    home.takes_run_time("scope")
    assert home.hook("install") == ["OK"]
    assert ((home.installed / OTHER).parent / "lib" / "aarch64" / "libokrt.okso").is_file()
    assert f"asset {leg}/pkgconfig/acme.units.pc -> usr/lib/pkgconfig/acme.units.pc (acme-units@1.2.0)" in home.hook("config")


@pytest.mark.parametrize("platform", ["linux", "windows"])
def test_a_plugin_is_declared_under_each_interface_it_provides(tmp_path, platform):
    home = Home(tmp_path, name="acme-blur", platform=platform)
    plugin = "lib/x86_64-openkal/shared/libblur.okso"
    home.package([(plugin, {"leg": "x86_64-openkal", "provides": ["acme::Filter", "acme::Tool"]}),
                  (OTHER, {"leg": "aarch64-openkal", "provides": ["acme::Filter"]})])
    # On Windows a junction is asked for, which no command makes here, and the directory is copied.
    assert home.hook("install")[-1] == "OK"
    # An environment has a library under the path it has below the directory its package registers it from.
    trees = [f"openkal/plugins/{interface}/acme-blur" for interface in ("acme.Filter", "acme.Tool")]
    for tree in trees:
        assert (home.installed / "plugins" / tree / "libblur.okso").is_file()
        assert (home.installed / "plugins" / tree).is_symlink() == (platform == "linux")
    assert home.hook("config") == [
        "group acme-blur",
        *(f"lib acme-blur.{tree.split('/')[2]}: {home.installed}/plugins/{tree} (acme-blur@1.2.0)" for tree in trees),
        "OK"]


@pytest.mark.parametrize("spoil, why", [
    (lambda home: (home.unpacked / "mcpp-package.json").unlink(), "mcpp-package.json"),
    (lambda home: home.write(home.unpacked / "lib/x86_64-linux-gnu/pkgconfig/acme.units.pc", "prefix=/usr\n"),
     "does not begin its paths with prefix=${pcfiledir}"),
    (lambda home: home.package(IMAGES, deps=NEEDS), "`deps' does not name it"),
    (lambda home: shutil.rmtree(home.unpacked), "no extracted directory"),
])
def test_a_package_that_cannot_be_placed_leaves_nothing_and_says_why(tmp_path, spoil, why):
    home = Home(tmp_path)
    home.package()
    home.legs = {"linux-x86_64": "lib/x86_64-linux-gnu"}
    spoil(home)
    said = "\n".join(home.hook("install"))
    assert said.startswith("ERROR ") and why in said, said
    assert not home.installed.exists()
