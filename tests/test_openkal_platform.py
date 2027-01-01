"""`xpm.openkal`: the images every system starts, written once (docs/14-openkal-programs.md)

An image (`.oke`, `.okb`) is no system's program: one file holds it for both architectures, and Linux, macOS and Windows
start it through a runner. A recipe states it in the table of its own platform. While the index serves clients that look
their own system up (before xlings 2027.1.2.1), linux, macosx and windows read that table, or have releases of their own.
"""
import json
import re
from pathlib import Path

import pytest

from tests.test_platform_version_parity import _platform_sections, _strip_comments

pytestmark = pytest.mark.static
ROOT = Path(__file__).resolve().parents[1]
SYSTEMS = ("linux", "macosx", "windows")
FIRST_CLIENT = (2027, 1, 2, 1)   # the first that takes a package from `openkal`


def _recipes():
    for path in sorted((ROOT / "pkgs").glob("*/*.lua")):
        text = path.read_text(encoding="utf-8")
        xpm = re.search(r"^    xpm = \{$", text, re.M)
        yield path, text, text[xpm.start():] if xpm else ""


def _image_recipes():
    return [(p, t, x) for p, t, x in _recipes() if re.search(r"^        openkal = ", x, re.M)]


def _serves_older_clients():
    floor = json.loads((ROOT / "index-compat.json").read_text())["requires"]["xlings"]["min"]
    return tuple(int(n) for n in floor.split(".")) < FIRST_CLIENT


def test_a_program_that_is_an_image_has_its_own_platform():
    missing = [str(p.relative_to(ROOT)) for p, text, xpm in _recipes()
               if re.search(r'^[^-\n]*format\s*=\s*"ok"', text, re.M) and not re.search(r"^        openkal = ", xpm, re.M)]
    assert not missing, "a recipe that registers an image states it in xpm.openkal: " + ", ".join(missing)


def test_an_image_is_for_the_architectures_it_holds():
    for path, text, _ in _image_recipes():
        archs = set(re.findall(r'"([^"]+)"', re.search(r"^\s*archs\s*=\s*\{([^}]*)\}", text, re.M).group(1)))
        assert {"x86_64", "aarch64"} <= archs <= {"x86_64", "aarch64", "arm64"}, path


def test_what_starts_an_image_is_its_runner_and_no_dependency():
    for path, _, xpm in _image_recipes():
        sections = dict(_platform_sections(xpm))
        body = _strip_comments(sections.get("openkal", ""))
        stated = re.sub(r"\brunner\s*=\s*\"[^\"]*\"", "", body)
        assert "xim:okrun" not in stated, f"{path}: xpm.openkal names okrun as `deps = {{ runner = ... }}`, or not at all"


def test_the_systems_read_the_images_while_older_clients_are_served():
    if not _serves_older_clients():
        pytest.skip("every client takes a package from openkal itself")
    for path, _, xpm in _image_recipes():
        for system in SYSTEMS:
            own = re.search(rf"^        {system} *= (.*)$", xpm, re.M)
            assert own, f"{path}: {system} has no row"
            shared = re.search(r"^        openkal = (\w+),$", xpm, re.M)
            if shared:
                assert own.group(1) == shared.group(1) + ",", f"{path}: {system} is not the table of the images"
            else:
                table = xpm[own.start():]
                table = table[:table.index("\n        }") if own.group(1) == "{" else table.index("\n")]
                own_releases = re.search(r'^            \["\d', table, re.M)
                assert 'inherits = "openkal"' in table or own_releases, f"{path}: {system} neither reads the images nor has releases"
