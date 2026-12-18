"""Host drivers reached through the runtime loader's cache, not through ELF search paths.

A host driver's user space (NVIDIA's GL, EGL and Vulkan libraries, Mesa d3d12's
`libd3d12.so`) opens its own libraries and their dependencies by bare name and
carries no search path. A host link package states the directory the runtime's
loader serves to every process by name (`exports.runtime.host_libdirs`, libxpkg
0.0.76); xlings writes it, then the package's runtime closure, into the cache
beside the glibc payload's loader, which glibc 2.44.3 reads (xlings design
2026-12-18, D165-D168). Nothing is reached by RPATH any more: no interposer, no
forced DT_RPATH on libGLX.so.0, no host directory on a consumer's search path.
"""

import re
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent
HOST_LINKS = {
    "nvidia-gl-host-link": REPO / "pkgs" / "n" / "nvidia-gl-host-link.lua",
    "wsl-gl-host-link": REPO / "pkgs" / "w" / "wsl-gl-host-link.lua",
}
LIBGLVND = REPO / "pkgs" / "l" / "libglvnd.lua"

pytestmark = pytest.mark.static


def _code(path: Path) -> str:
    return "\n".join(line for line in path.read_text(encoding="utf-8").splitlines()
                     if not line.lstrip().startswith("--"))


@pytest.mark.parametrize("name", sorted(HOST_LINKS))
def test_a_host_link_declares_what_the_loader_serves(name):
    code = _code(HOST_LINKS[name])
    assert 'host_libdirs = { "lib" }, libdirs = {}' in code, (
        "the host directory is served by name and is on no consumer's search path")
    assert '"xim:glibc@>=2.44.3"' in code, "the first runtime whose loader reads the cache"


def test_nvidia_has_no_interposer_and_names_its_closure():
    code = _code(HOST_LINKS["nvidia-gl-host-link"])
    for gone in ("host_link_interposer", "interposer-stub", "patchelf", "force-rpath", "os.exec("):
        assert gone not in code, gone
    assert "declare_libs" not in code, "the driver is not declared into the SubOS's lib"
    # What the driver opens by bare name besides its own libraries (measured on 580).
    for dep in ("xim:libX11", "xim:libXext", "xim:libxcb", "xim:libdrm", "xim:wayland", "xim:mesa"):
        assert f'"{dep}' in code, dep


def test_libglvnd_reaches_its_vendors_through_its_own_runpath():
    code = _code(LIBGLVND)
    assert "patchelf" not in code and "os.exec(" not in code
    assert re.search(r"elf\.edit,\s*dispatch,\s*\{\s*rpath\s*=\s*\{\s*add\s*=\s*want", code), (
        "libGLX.so.0's own DT_RUNPATH gets the vendor directory, in process")
    assert 'kind = "rpath"' not in code, "DT_RPATH is followed by everything below the vendor"
    entry = LIBGLVND.read_text(encoding="utf-8")
    start = entry.index('["1.7.0.1"] = {')
    assert re.search(r"revision = 2", entry[start:entry.index('["1.7.0"]', start)])
