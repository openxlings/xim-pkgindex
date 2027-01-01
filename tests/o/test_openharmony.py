"""Tests for OpenHarmony's packages: the two SDK bases, the device bridge and the disks of the emulator's system."""
import os
import re
import subprocess
import tomllib

import pytest
from tests.lib.assertions import (
    assert_required_fields, assert_valid_spec, assert_valid_type, assert_no_typos, assert_no_exec_xvm,
    assert_no_bashrc_modification, assert_no_direct_path_modification, assert_xim_add_succeeds, assert_install_succeeds,
)
from tests.lib.base_package import assert_base_package
from tests.lib.platform_utils import project_root, skip_if_not, xpkgs_dir
from tests.lib.xpkg_parser import parse_xpkg

BASES = ["x86_64-linux-ohos-sysroot", "aarch64-linux-ohos-sysroot"]
DISKS = {"ohos-disk-image": ("x86_64", "bzImage"), "aarch64-ohos-disk-image": ("aarch64", "Image")}
ALL = [*BASES, *DISKS, "hdc"]


def _file(name):
    return f"pkgs/{name[0]}/{name}.lua"


def _text(name):
    with open(os.path.join(project_root(), _file(name)), encoding="utf-8") as handle:
        return handle.read()


def _root(name):
    roots = [d for d in os.listdir(xpkgs_dir()) if d.endswith("-x-" + name)]
    assert roots, f"the payload of {name} did not land"
    base = os.path.join(xpkgs_dir(), roots[0])
    return os.path.join(base, sorted(os.listdir(base))[-1])


@pytest.mark.static
@pytest.mark.parametrize("name", ALL)
def test_the_recipe_is_valid(name):
    meta = parse_xpkg(_file(name))
    assert_required_fields(meta)
    assert_valid_spec(meta)
    assert_valid_type(meta)
    assert_no_typos(_file(name))


@pytest.mark.isolation
@pytest.mark.parametrize("name", ALL)
def test_the_recipe_stays_in_its_payload(name):
    assert_no_exec_xvm(_file(name))
    assert_no_bashrc_modification(_file(name))
    assert_no_direct_path_modification(_file(name))


@pytest.mark.static
@pytest.mark.parametrize("name", [*BASES, *DISKS])
def test_one_archive_serves_every_host(name):
    """The payload is the target's code or data: a second digest would be a second payload."""
    assert len(set(re.findall(r'"([0-9a-f]{64})"', _text(name)))) == 1


@pytest.mark.static
@pytest.mark.parametrize("name", DISKS)
def test_the_profile_names_its_disks_in_the_systems_order(name):
    arch, kernel = DISKS[name]
    profile = tomllib.loads(re.search(r"local profile = \[=\[\n(.*?)\]=\]", _text(name), re.S).group(1))
    machine = profile["machine"]
    assert machine["image"] == "userdata.qcow2"
    assert f"{{profile-dir}}/{kernel}" in machine["args"]
    assert machine["arch"] == arch
    disks = re.findall(r"\{profile-dir\}/(\w+)\.qcow2", " ".join(machine["args"]))
    assert disks == ["updater", "system", "vendor"]
    assert " ".join(machine["args"]).count("snapshot=on") == len(disks), "a run leaves the package's disks as they are"


@pytest.mark.index
@pytest.mark.parametrize("name", ALL)
def test_xim_add(name):
    assert_xim_add_succeeds(_file(name))


@pytest.mark.lifecycle
@skip_if_not("linux")
@pytest.mark.parametrize("name", [*BASES, "hdc"])
def test_install(name):
    assert_install_succeeds(name, timeout=900)


@pytest.mark.verify
@skip_if_not("linux")
@pytest.mark.parametrize("name", BASES)
def test_a_base_is_complete(name):
    root = _root(name)
    assert_base_package(root)
    with open(os.path.join(root, "mcpp.toml"), "rb") as handle:
        provides = tomllib.load(handle)["package"]["provides"]
    assert {"mcpp:c-abi=musl", "mcpp:compiler-runtime=compiler-rt"} <= set(provides)


@pytest.mark.verify
@skip_if_not("linux")
def test_the_bridge_starts_with_the_library_beside_it():
    """Its run path is written for its dependencies at the install; its own directory stays in it."""
    done = subprocess.run([os.path.join(_root("hdc"), "hdc"), "-v"], capture_output=True, text=True, timeout=60)
    assert done.returncode == 0 and "Ver:" in done.stdout, done.stdout + done.stderr
