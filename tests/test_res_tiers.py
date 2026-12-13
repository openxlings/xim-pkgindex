"""The tiers are data, and three files must agree on them.

tools/res/graphics/tiers.sh names, for each package the factory builds from upstream's
release, a source and a version. tools/res/inputs.txt must hold that version's digest, and
.github/res-build-matrix.json must hold a job that builds it: a tier entry without its digest
builds from whatever the URL serves, and one without a job can be built by hand only. Each is
how a resource stops being reproducible.

Checked for the tiers this repository added whole: TH, the build helpers (both architectures),
and T6, the GTK 4 stack (aarch64: its x86_64 assets were published earlier and are not rebuilt).
The older tiers were built before inputs.txt was kept for all of them and are not held to it here.

And the dispatch: `only` takes a list, so a batch is one dispatch.
"""
import importlib.util
import json
import os
import re
import subprocess
from pathlib import Path

import pytest

pytestmark = pytest.mark.static
ROOT = Path(__file__).resolve().parents[1]
TIERS = ROOT / "tools/res/graphics/tiers.sh"
INPUTS = ROOT / "tools/res/inputs.txt"
MATRIX = ROOT / ".github/res-build-matrix.json"

# tier -> the architectures a job must exist for
TIERS_CHECKED = {"TH": ("x86_64", "aarch64"), "T6": ("aarch64",)}
# The sixth field names packages `--deps` resolves; the fifth is the build's own arguments.
ENTRY = re.compile(r'^\s*"([a-zA-Z0-9_+.-]+)\|([^|]+)\|([^|]+)\|([^|]+)\|([^|]*)(?:\|([^|]*))?",?\s*$')


def tiers():
    """`{tier: [(name, version, url, system, extra, deps)]}` for every array in tiers.sh."""
    found, current = {}, None
    for line in TIERS.read_text(encoding="utf-8").splitlines():
        opened = re.match(r"^([A-Za-z0-9_]+)=\($", line)
        if opened:
            current = opened.group(1)
            found[current] = []
        elif line == ")":
            current = None
        elif current:
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            m = ENTRY.match(line)
            assert m, f"tiers.sh {current}: a line that is neither a comment nor an entry: {line!r}"
            found[current].append(tuple((g or "").strip() for g in m.groups()))
    return found


def digests():
    out = {}
    for line in INPUTS.read_text(encoding="utf-8").splitlines():
        parts = line.split()
        if not line.strip() or line.startswith("#") or len(parts) < 3:
            continue
        out[(parts[0], parts[1])] = parts[2]
    return out


def jobs():
    return json.loads(MATRIX.read_text(encoding="utf-8"))


@pytest.mark.parametrize("tier", [t for t in sorted(TIERS_CHECKED) if t in tiers()])
def test_every_entry_has_its_digest_and_its_jobs(tier):
    rows = tiers()[tier]
    assert rows, f"tiers.sh has no {tier}"
    recorded, matrix = digests(), jobs()
    for name, version, url, system, *_ in rows:
        # A repack's digest is of upstream's .deb for the architecture, named
        # `<name>-deb-<arch>` in inputs.txt (the archive is what is checked;
        # the payload is its contents).
        for arch in TIERS_CHECKED[tier]:
            key = f"{name}-deb-{arch}" if system == "repack" else name
            assert re.fullmatch(r"[0-9a-f]{64}", recorded.get((key, version), "")), \
                f"tools/res/inputs.txt has no digest for {key} {version}"
            assert any(e["what"] == name and e["arch"] == arch
                       and (e["version"] == version or e["version"].startswith(version + "-r"))
                       for e in matrix), \
                f".github/res-build-matrix.json has no {arch} job for {name} {version}"


def test_the_helpers_come_first_and_bison_has_its_m4():
    order = [name for name, *_ in tiers()["TH"]]
    assert order.index("m4") < order.index("bison") < order.index("flex"), order
    bison = next(row for row in tiers()["TH"] if row[0] == "bison")
    assert bison[5] == "m4" and "M4=m4" in bison[4], bison


def test_no_tier_entry_puts_a_build_flag_in_its_deps_field():
    """Fields 5 and 6 are `extra`, then `deps`; tiers.sh passes the sixth to --deps.

    The 16 entries that moved from build-gtk4-stack.sh were written in ITS
    field order (deps, extra) and every T6 job failed at the first entry with
    `SKIP: --deps --disable-pcre2grep: not installed` -- a flag handed to the
    package resolver.
    """
    for tier, rows in tiers().items():
        for name, version, url, system, extra, deps in rows:
            for token in deps.split():
                assert not token.startswith("-"), f"{tier}/{name}: `{token}` is a build flag in the deps field"


def test_patch_is_built_before_every_helper_it_patches():
    """The tool that applies the tier's patches is built in the tier, above them."""
    order = [name for name, *_ in tiers()["TH"]]
    named = {p.name for p in (ROOT / "tools/res/graphics/patches").iterdir()}
    for name, version, *_ in tiers()["TH"]:
        if any(p.startswith(f"{name}-{version}-") for p in named):
            assert order.index("patch") < order.index(name), f"patch is built after {name}"


def test_build_sh_dispatches_every_tier_member_to_the_graphics_build():
    """A name tiers.sh can build is built by `tools/res/build.sh <name>`: the dispatch names it."""
    dispatch = next(line for line in (ROOT / "tools/res/build.sh").read_text(encoding="utf-8").splitlines()
                    if line.startswith("expat|libffi|freetype|fontconfig|"))
    for tier in [t for t in ("TH", "T6") if t in tiers()]:
        for name, *_ in tiers()[tier]:
            assert re.search(rf"(^|[|(]){re.escape(name)}([|)])", dispatch), f"{name} is not dispatched to res.sh"


def test_a_patch_a_tier_comment_names_is_there():
    patches = {p.name for p in (ROOT / "tools/res/graphics/patches").iterdir()}
    for named in re.findall(r"(patches/[A-Za-z0-9._+-]+\.patch)", TIERS.read_text(encoding="utf-8")):
        assert named.split("/")[-1] in patches, f"tiers.sh names {named}, which does not exist"


def _tier_run(tmp_path, arch, target, extra=()):
    """Run tiers.sh with a fake builder that records each call; return the names it built."""
    home = tmp_path / "xh"
    subos = home / "subos" / "gfxbuild"
    (subos / "lib").mkdir(parents=True)
    machine = {"x86_64": 62, "aarch64": 183}[arch]
    libc = bytearray(64)
    libc[18:20] = machine.to_bytes(2, "little")
    (subos / "lib" / "libc.so.6").write_bytes(bytes(libc))
    log = tmp_path / "built.log"
    fake = tmp_path / "build.sh"
    fake.write_text(f'#!/usr/bin/env bash\necho "$@" >> {log}\n', encoding="utf-8")
    fake.chmod(0o755)
    env = dict(os.environ, XLINGS_HOME=str(home), XLINGS_GFX_SUBOS="gfxbuild",
               XLINGS_GFX_BUILD=str(fake), XLINGS_GFX_REPACK=str(fake))
    run = subprocess.run(["bash", str(TIERS), "all", "--to", target, *extra],
                         capture_output=True, text=True, env=env, timeout=60)
    assert run.returncode == 0, run.stderr
    built = []
    for line in log.read_text(encoding="utf-8").splitlines():
        args = line.split()
        built.append(args[args.index("--name") + 1])
    return built


def test_a_t6_target_builds_the_tier_and_skips_mesa_and_llvm(tmp_path):
    """The order a T6 job runs: helpers, T0 (x86_64 included), X, T4, T6 -- and not mesa."""
    built = _tier_run(tmp_path, "x86_64", "gtk4")
    t6 = [name for name, *_ in tiers()["T6"]]
    # `file` is a TH package no build runs; the skip list leaves it out.
    th = [name for name, *_ in tiers()["TH"] if name != "file"]
    assert built[:len(th)] == th
    assert "file" not in built
    # freetype and fontconfig are T0 entries and gtk4 draws text with them;
    # taking them from the index would make the job's inputs differ per arch.
    assert {"freetype", "fontconfig"} <= set(built)
    for absent in ("mesa", "libllvm", "elfutils", "glslang", "alsa-lib", "libXtst"):
        assert absent not in built, absent
    assert built[-len(t6):] == t6


def test_a_t6_target_keeps_the_input_libraries_gtk4_links(tmp_path):
    built = _tier_run(tmp_path, "aarch64", "gtk4")
    for needed in ("libXi", "libXcursor", "libxkbcommon", "libglvnd", "cairo", "pango"):
        assert needed in built, f"gtk4 links {needed}"


def test_a_mesa_target_stops_before_t6_and_skips_its_text_stack(tmp_path):
    built = _tier_run(tmp_path, "x86_64", "mesa")
    assert built[-1] == "mesa"
    assert not {"gtk4", "glib", "pango"} & set(built)
    # mesa does not need freetype or fontconfig, and building them would only
    # lengthen the job.
    assert not {"freetype", "fontconfig"} & set(built)


def test_the_dispatch_takes_a_batch():
    spec = importlib.util.spec_from_file_location("ci_res_plan", ROOT / ".github/scripts/ci-res-plan.py")
    plan = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(plan)
    entries = jobs()
    names = ["bison", "m4", "patch"]
    selected = plan.select(entries, ",".join(names))["include"]
    assert {e["what"] for e in selected} == set(names)
    assert all(e["arch"] in ("x86_64", "aarch64") for e in selected)
    assert len(selected) == 6
    # One version of one resource, and a list with a repeated name: once each.
    assert {e["version"] for e in plan.select(entries, "m4@1.4.21")["include"]} == {"1.4.21"}
    assert len(plan.select(entries, "m4,m4@1.4.21")["include"]) == 2
    with pytest.raises(ValueError, match="Unknown"):
        plan.select(entries, "m4,typo")
    assert plan.select(entries, "") == {"include": entries}
