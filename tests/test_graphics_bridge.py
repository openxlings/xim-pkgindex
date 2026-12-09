"""graphics: the WSL2 bridge, wired by the assembler and reported truthfully.

On WSL2 the Windows GPU is reached through two libraries this ecosystem does
not own, and the object that opens them is mesa's `libgallium`. The bridge is
a dependent of mesa, its libraries carry DT_RUNPATH, and nothing put the
bridge's `lib/` on that object's search path. So GL rendered on llvmpipe while
`pkgs/g/graphics.lua` printed "WSL2 D3D12 -- GL renders on the Windows GPU"
unconditionally.

`graphics.wire_host_bridge` appends the bridge's `lib/` to libgallium's
RUNPATH with patchelf and reads the edit back. The edit is a tool doing
something we cannot see, so the failures that matter are the quiet ones, and
each has a case in the harness:

* patchelf printed nothing -- the tool did not run. `unverified`, never
  `wired`: an absent observation is not a verdict. The same conflation that
  once recorded every vendor `native` (`tests/test_graphics_vendor_form.py`).
* patchelf answered 0 and wrote nothing. `broken runpath-not-set`, found by
  the read-back rather than by trusting an exit status.
* the directory is already on the path. No second `--add-rpath`: measured, the
  flag keeps DT_RUNPATH but is not idempotent.

and, at the recipe level (decision D12), a bridge that cannot be wired is an
error line and a truthful banner; `config()` still returns true, because the
stack is usable with Cairo and a failed install would leave no stack at all.

The fixtures are text, not ELF: the function reads `patchelf --print-rpath`
output, so a sidecar file stands in for the dynamic section and no toolchain
is needed to forge the failure cases.

Design: .agents/docs/2026-12-09-graphics-gtk4-stack-closure-design.md §3
"""

import re
import shutil
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent
HARNESS = REPO / "tests" / "lua" / "graphics_bridge_harness.lua"
GRAPHICS = REPO / "libs" / "graphics.lua"
RECIPE = REPO / "pkgs" / "g" / "graphics.lua"

pytestmark = pytest.mark.static


def test_graphics_lib_exists():
    assert GRAPHICS.is_file(), "libs/graphics.lua is the shared wiring probe"


def _bridge_function() -> str:
    text = GRAPHICS.read_text(encoding="utf-8")
    start = text.index("function graphics.wire_host_bridge")
    return text[start:text.index("\nreturn graphics", start)]


def test_wired_is_written_once_and_only_after_the_read_back():
    """An INVARIANT, in pure Python, that always runs.

    `state=wired` is the pass. It may be produced at exactly one point: after
    the path was read back and both libraries were found. A second
    `done("wired")` added beside an early return is the shape that regresses,
    and it regresses quietly -- as it did for `state=native`.
    """
    body = _bridge_function()
    assert body.count('done("wired")') == 1, (
        "a second place writes state=wired; the verdict has one exit"
    )
    assert body.index('done("unverified", " reason=tool-did-not-run")') < body.index('done("wired")')
    assert body.index('done("broken", " reason=runpath-not-set")') < body.index('done("wired")')


def test_never_rewrites_the_tag_and_never_touches_the_environment():
    """`--force-rpath` turns DT_RUNPATH into DT_RPATH, and the stack's
    libraries keep DT_RUNPATH. LD_LIBRARY_PATH is inherited by every child,
    host programs included (graphics-stack-spec §11). Neither may appear as a
    command or an assignment in either file.
    """
    for path in (GRAPHICS, RECIPE):
        text = path.read_text(encoding="utf-8")
        # As a command with its argument; the comments say why it is never passed.
        assert not re.search(r'--force-rpath\s+"', text), f"{path.name} must not pass --force-rpath"
        assert "LD_LIBRARY_PATH=" not in text, f"{path.name} must not set LD_LIBRARY_PATH"


def test_payload_is_last_on_the_bridge_line():
    """A payload path may contain a space, and the reader takes everything
    after ` payload=` as the remainder. That only works while it is last.
    """
    body = _bridge_function()
    m = re.search(r'state=" \.\. state \.\. \(extra or ""\)'
                  r'\n\s+\.\. " payload=" \.\. caller_dir', body)
    assert m, "the bridge line's field order changed; payload= must be last"


def test_one_writer_still_writes_the_record():
    """The bridge line goes into the record the vendor lines do.

    `graphics.record_wiring` is called from one place and the bridge is wired
    before it; a second call would be a second moment at which the file is
    half true.
    """
    text = RECIPE.read_text(encoding="utf-8")
    assert text.count("graphics.record_wiring(") == 1
    calls = [text.index("local bridge = __wire_host_bridge(lines)"),
             text.index("graphics.record_wiring(dispatch, lines)")]
    assert calls == sorted(calls)


def test_installed_homes_run_the_wiring_again():
    """Without a new key the hook never fires again on an already-assembled
    home, and the fix reaches fresh installs only -- silently.
    """
    text = RECIPE.read_text(encoding="utf-8")
    assert '["latest"] = { ref = "0.1.7" }' in text
    assert '["0.1.7"] = { }' in text
    assert 'local PATCHELF = "xim:patchelf@0.18.0"' in text
    assert 'build = { PATCHELF }' in text, (
        "patchelf is the tool of this wiring and must be a declared build "
        "dependency of the package that runs it"
    )
    assert 'patchelf = pkginfo.build_dep(PATCHELF_NAME, PATCHELF_VERSION)' in text, (
        "config() has no build-dep environment, so the lookup must name the "
        "declared version (a name-only lookup returns nil there, measured)"
    )


def test_banner_sentence_is_gated_on_the_verdict():
    """The GPU sentence used to be printed for every WSL2 host."""
    text = RECIPE.read_text(encoding="utf-8")
    assert text.count("GL renders on the Windows GPU") == 1
    gated = re.search(r'if bridge and bridge\.state == "wired" then\n'
                      r'\s*log\.info\("  WSL2 D3D12 — GL renders on the Windows GPU"\)', text)
    assert gated, "the GPU sentence is printed somewhere other than the wired branch"


@pytest.mark.skipif(
    shutil.which("lua5.4") is None and shutil.which("lua") is None,
    reason="no lua interpreter on this machine",
)
def test_bridge_states_and_banner(tmp_path):
    lua = shutil.which("lua5.4") or shutil.which("lua")
    fixtures = tmp_path / "fixtures"
    fixtures.mkdir()

    proc = subprocess.run(
        [lua, str(HARNESS)],
        env={"FAKE_ROOT": str(REPO), "FIXTURE_DIR": str(fixtures), "PATH": "/usr/bin:/bin"},
        capture_output=True,
        text=True,
    )
    assert proc.returncode == 0, proc.stdout + proc.stderr
