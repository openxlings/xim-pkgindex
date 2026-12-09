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
import re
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
    for name, version, url, *_ in rows:
        assert re.fullmatch(r"[0-9a-f]{64}", recorded.get((name, version), "")), \
            f"tools/res/inputs.txt has no digest for {name} {version}"
        for arch in TIERS_CHECKED[tier]:
            assert any(e["what"] == name and e["version"] == version and e["arch"] == arch for e in matrix), \
                f".github/res-build-matrix.json has no {arch} job for {name} {version}"


def test_the_helpers_come_first_and_bison_has_its_m4():
    order = [name for name, *_ in tiers()["TH"]]
    assert order.index("m4") < order.index("bison") < order.index("flex"), order
    bison = next(row for row in tiers()["TH"] if row[0] == "bison")
    assert bison[5] == "m4" and "M4=m4" in bison[4], bison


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
