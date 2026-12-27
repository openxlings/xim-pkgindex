"""A recipe of spec 3 imports each libxpkg module it uses (xpkg §6.2).

Spec 3 runs a recipe in an environment of its own: a module is a table only once
`import("xim.libxpkg.<module>")` gave it, and the global `path` of spec 1 and 2 is not there
(§6.3). A hook that names `path.join` without the import fails only when it runs: arm-mingw-gcc
17.0.0-2026.12.19 failed its config() on Windows on ARM64 with "attempt to index a nil value
(global 'path')" (mcpp's candidate probe, 2026-12-20), where no install test of this index runs.
"""
import glob
import os
import re

import pytest

from tests.lib.platform_utils import project_root

pytestmark = pytest.mark.static

MODULES = ("path", "fs", "log", "system", "pkginfo", "xvm", "subos", "pkgmanager", "elfpatch",
           "elf", "json", "base64")


def _code(text):
    """The recipe without comments and string literals, where a module's name is not a use."""
    text = re.sub(r"--\[(=*)\[.*?\]\1\]", "", text, flags=re.S)
    text = re.sub(r"--[^\n]*", "", text)
    text = re.sub(r"\[(=*)\[.*?\]\1\]", '""', text, flags=re.S)
    return re.sub(r"\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*'", '""', text)


def unimported(text):
    """The libxpkg modules a spec 3 recipe uses without importing them; empty for other specs."""
    if not re.search(r"\bspec\s*=\s*[\"']3[\"']", text):
        return []
    code = _code(text)
    imported = set(re.findall(r"import\(\s*[\"']xim\.libxpkg\.(\w+)[\"']", text))
    local = set(re.findall(r"\blocal\s+(\w+)\s*=", code)) | set(re.findall(r"\bfunction\s+\w+\s*\(([^)]*)\)", code))
    used = {m for m in MODULES if re.search(rf"(?<![\w.:]){m}\s*\.\s*[A-Za-z_]", code)}
    return sorted(m for m in used - imported if m not in local)


def test_a_module_used_without_its_import_is_found():
    recipe = 'package = { spec = "3", name = "x" }\nimport("xim.libxpkg.pkginfo")\n' \
             'function config() local d = path.join(pkginfo.install_dir(), "bin") return true end\n'
    assert unimported(recipe) == ["path"]
    assert unimported(recipe.replace('spec = "3"', 'spec = "1"')) == []
    assert unimported(recipe + 'import("xim.libxpkg.path")\n') == []


def test_each_spec3_recipe_imports_the_modules_it_uses():
    found = []
    for f in sorted(glob.glob(os.path.join(project_root(), "pkgs", "**", "*.lua"), recursive=True)):
        with open(f, encoding="utf-8") as fh:
            missing = unimported(fh.read())
        if missing:
            found.append(f"{os.path.relpath(f, project_root())}: {', '.join(missing)}")
    assert not found, "spec 3 recipes that use a module they do not import:\n" + "\n".join(found)
