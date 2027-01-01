"""tools/res/publish.py: one build is the authority, two regions, never a replacement.

The platform is a dictionary here, in place of gitany's client: what each region's release
holds, and what it was asked to do. The cases are the rules of docs/11-official-resources.md:
the same digest goes to both regions (gate 2); what a region already holds is compared and
kept (gate 5); the bytes are checked against their sidecar wherever they come from; a step
that fails names the asset; and a build of a tree with uncommitted changes is not published.
"""
import hashlib
import importlib.util
import io
import json
import tarfile
from contextlib import redirect_stdout
from pathlib import Path

import pytest

pytestmark = pytest.mark.static
ROOT = Path(__file__).resolve().parents[1]
NAME = "demo-1.0-linux-x86_64.tar.gz"


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def artifact(root: Path, commit: str = "0123456789abcdef") -> dict[str, bytes]:
    """res-demo-1.0-x86_64/: demo-1.0-linux-x86_64.tar.gz, its sidecar, rebuild.json.

    The archive carries the builder block tools/res/build.sh writes. Returns the bytes by name."""
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w") as tar:
        body = (f"demo 1.0 for linux-x86_64, built from upstream's source\n\n"
                f"builder (tools/res/build.sh):\n  commit: {commit}\n  clock: SOURCE_DATE_EPOCH=0\n").encode()
        info = tarfile.TarInfo("demo-1.0/README.provenance")
        info.size = len(body)
        tar.addfile(info, io.BytesIO(body))
    payload, sidecar = buf.getvalue(), f"{sha256(buf.getvalue())}  {NAME}\n".encode()
    art = root / "res-demo-1.0-x86_64"
    art.mkdir(parents=True)
    (art / NAME).write_bytes(payload)
    (art / f"{NAME}.sha256").write_bytes(sidecar)
    (art / "rebuild.json").write_text(json.dumps({"same_host": True, "assets": []}))
    return {NAME: payload, f"{NAME}.sha256": sidecar}


@pytest.fixture
def platform(tmp_path, monkeypatch):
    """The tool, with `held` what the regions hold, `served` what GitHub hands out, `done` the calls."""
    spec = importlib.util.spec_from_file_location("res_publish", ROOT / "tools/res/publish.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    gitany, ci = mod.gitany, mod.xpkg_ci
    state = {"held": {gitany.GITHUB: {}, gitany.GITCODE: {}}, "served": {}, "done": [], "fails": None}

    def asset_list(host, repo, tag):
        assets = state["held"][host].get((repo, tag))
        if assets is None:
            return None
        return [{"name": n, "digest": "sha256:" + d, "size": 1, "id": 7} for n, d in assets.items()]

    def release_create(host, repo, tag, name, body):
        state["held"][host].setdefault((repo, tag), {})
        state["done"].append(("release", host, repo, tag, body))

    def asset_download(host, repo, tag, name, out):
        if name not in state["served"]:
            raise gitany.GitanyError(f"{name}: not found", kind="http", http=404)
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_bytes(state["served"][name])
        state["done"].append(("download", host, name))

    def mirror(plan_path, *, execute, **_):
        assert execute, "the plan is written for one purpose; a dry run never reaches mirror"
        if state["fails"]:
            raise gitany.GitanyError(state["fails"], kind="http", http=401)
        for entry in json.loads(Path(plan_path).read_text()):
            host = gitany.GITHUB if entry["platform"] == "github" else gitany.GITCODE
            repo = f"{entry['org']}/{entry['repo']}"
            for asset in entry["assets"]:
                state["held"][host].setdefault((repo, entry["tag"]), {})[asset["file"]] = asset["sha256"]
                state["done"].append(("upload", host, repo, asset["file"], asset["sha256"]))
        return []

    monkeypatch.setattr(gitany, "asset_list", asset_list)
    monkeypatch.setattr(gitany, "release_create", release_create)
    monkeypatch.setattr(gitany, "asset_download", asset_download)
    monkeypatch.setattr(gitany, "mirror", mirror)
    monkeypatch.setattr(ci, "resolve_gitcode_repo", lambda package: f"xlings-res-1/{package}")
    monkeypatch.setattr(ci, "ensure_mirror_repos", lambda package, repo, gitcode: None)
    monkeypatch.setattr(mod, "REPO_ROOT", tmp_path)
    return mod, state


def run(mod, root, execute, regions=("global", "cn")):
    out = io.StringIO()
    with redirect_stdout(out):
        code = mod.publish(root, execute, list(regions))
    return code, out.getvalue()


def uploads(state):
    """`(<host>, <repo>, <name>, <digest>)` for every asset a plan sent, the sidecars included."""
    return [tuple(e[1:]) for e in state["done"] if e[0] == "upload"]


def test_a_dry_run_says_what_it_would_do_and_writes_nothing(tmp_path, platform):
    mod, state = platform
    artifact(tmp_path)
    code, out = run(mod, tmp_path, execute=False)
    assert code == 0, out
    assert out.count("create-release") == 2, out
    assert state["done"] == []


def test_both_regions_receive_the_same_bytes_under_the_same_digest(tmp_path, platform):
    mod, state = platform
    files = artifact(tmp_path)
    code, out = run(mod, tmp_path, execute=True)
    assert code == 0, out
    sent = {(host, name): digest for host, _, name, digest in uploads(state) if name == NAME}
    assert sent == {(mod.gitany.GITHUB, NAME): sha256(files[NAME]), (mod.gitany.GITCODE, NAME): sha256(files[NAME])}
    notes = [body for kind, host, _, _, body in state["done"] if kind == "release" and host == mod.gitany.GITHUB][0]
    assert "at commit 0123456789abcdef" in notes and "never changes" in notes
    repos = {r["repo"] for r in json.loads((tmp_path / "published.json").read_text())}
    assert repos == {"xlings-res/demo", "xlings-res-1/demo"}


def test_what_a_region_holds_is_compared_and_kept(tmp_path, platform):
    mod, state = platform
    files = artifact(tmp_path)
    digest = sha256(files[NAME])
    state["held"][mod.gitany.GITHUB][("xlings-res/demo", "1.0")] = {NAME: "0" * 64}
    state["held"][mod.gitany.GITCODE][("xlings-res-1/demo", "1.0")] = {NAME: digest}
    code, out = run(mod, tmp_path, execute=True)
    assert code == 0, out
    assert "kept-published" in out and sum(l.startswith("published ") for l in out.splitlines()) == 1, out
    assert uploads(state) == [], "nothing published is replaced, and the same digest is not sent again"


def test_an_artifact_that_is_not_on_this_machine_is_taken_from_github_and_checked(tmp_path, platform):
    mod, state = platform
    files = artifact(tmp_path)
    for name in (NAME, f"{NAME}.sha256"):
        (tmp_path / "res-demo-1.0-x86_64" / name).unlink()
    state["held"][mod.gitany.GITHUB][("xlings-res/demo", "1.0")] = {
        NAME: sha256(files[NAME]), f"{NAME}.sha256": sha256(files[f"{NAME}.sha256"])}
    state["served"] = {**files, NAME: files[NAME] + b"other bytes"}
    with pytest.raises(SystemExit) as refused:
        run(mod, tmp_path, execute=True, regions=("cn",))
    assert "does not match its bytes" in str(refused.value)
    assert uploads(state) == []
    # What the sidecar refused stays named on disk; the next run is told again until it is gone.
    state["served"] = dict(files)
    for name in (NAME, f"{NAME}.sha256"):
        (tmp_path / "res-demo-1.0-x86_64" / name).unlink()
    state["done"].clear()
    code, out = run(mod, tmp_path, execute=True, regions=("cn",))
    assert code == 0, out
    assert [(host, name) for host, _, name, _ in uploads(state) if name == NAME] == [(mod.gitany.GITCODE, NAME)]


def test_a_build_of_a_tree_with_uncommitted_changes_is_not_published(tmp_path, platform):
    mod, state = platform
    artifact(tmp_path, commit="0123456789abcdef+dirty")
    with pytest.raises(SystemExit) as refused:
        run(mod, tmp_path, execute=True)
    assert "uncommitted changes" in str(refused.value)
    assert uploads(state) == []


def test_a_sidecar_that_disagrees_with_the_bytes_is_refused(tmp_path, platform):
    mod, state = platform
    art = tmp_path / "res-demo-1.0-x86_64"
    artifact(tmp_path)
    (art / f"{NAME}.sha256").write_text(f"{'0' * 64}  {NAME}\n")
    with pytest.raises(SystemExit) as refused:
        run(mod, tmp_path, execute=False, regions=("global",))
    assert "does not match its bytes" in str(refused.value)


def two_machines(root: Path, second: bytes) -> None:
    """One image built on both architectures' machines: res-tool-openkal-1.0-<arch>/tool-1.0.okb."""
    for arch, data in (("x86_64", b"image"), ("aarch64", second)):
        art = root / f"res-tool-openkal-1.0-{arch}"
        art.mkdir(parents=True)
        (art / "tool-1.0.okb").write_bytes(data)
        (art / "tool-1.0.okb.sha256").write_text(f"{sha256(data)}  tool-1.0.okb\n")


def test_an_image_is_its_package_s_and_the_same_bytes_on_both_machines(tmp_path, platform):
    mod, _ = platform
    two_machines(tmp_path / "same", b"image")
    rows = mod.collect(tmp_path / "same")
    assert {r["package"] for r in rows} == {"tool"} and {r["tag"] for r in rows} == {"1.0"}
    two_machines(tmp_path / "other", b"another")
    with pytest.raises(SystemExit, match="tool-1.0.okb: res-tool-openkal-1.0-aarch64 and res-tool-openkal-1.0-x86_64 differ"):
        mod.collect(tmp_path / "other")


def test_a_step_that_fails_names_the_asset(tmp_path, platform):
    mod, state = platform
    artifact(tmp_path)
    state["fails"] = "1 of 2 plan steps failed (upload demo-1.0-linux-x86_64.tar.gz: http)"
    code, out = run(mod, tmp_path, execute=True)
    assert code == 1
    # The rule of the script this verb replaced: a package whose copy does not land fails by name.
    assert "::error::xlings-res/demo@1.0 demo-1.0-linux-x86_64.tar.gz" in out
    assert (tmp_path / "published.json").is_file() is False


def test_a_cn_region_without_an_api_digest_is_verified_by_its_bytes(tmp_path, platform, monkeypatch):
    """GitCode's release API lists no assets; the CN copy is then read back by downloading it."""
    mod, state = platform
    files = artifact(tmp_path)
    digest = sha256(files[NAME])
    state["held"][mod.gitany.GITHUB][("xlings-res/demo", "1.0")] = {NAME: digest}
    # GitCode serves the bytes but lists nothing; GitHub still answers from `held`.
    listed = mod.gitany.asset_list
    monkeypatch.setattr(mod.gitany, "asset_list",
                        lambda host, repo, tag: [] if host == mod.gitany.GITCODE else listed(host, repo, tag))
    state["served"][NAME] = files[NAME]
    out = io.StringIO()
    with redirect_stdout(out):
        assert mod.admission(tmp_path, "demo") == 0, out.getvalue()
    record = json.loads((tmp_path / ".agents" / "docs" / f"{__import__('datetime').date.today().isoformat()}"
                         "-demo-resource-admission.json").read_text())
    assert record["status"] == "passed"
    assert record["mirror_verification"][0]["cn"] == "verified download digest"


def test_the_record_is_written_from_what_the_regions_hold(tmp_path, platform):
    mod, state = platform
    files = artifact(tmp_path)
    digest = sha256(files[NAME])
    state["held"][mod.gitany.GITHUB][("xlings-res/demo", "1.0")] = {NAME: digest}
    out = io.StringIO()
    with redirect_stdout(out):
        assert mod.admission(tmp_path, "demo") == 1, "the CN copy is missing: the record says so"
    state["held"][mod.gitany.GITCODE][("xlings-res-1/demo", "1.0")] = {NAME: digest}
    with redirect_stdout(out):
        assert mod.admission(tmp_path, "demo") == 0, out.getvalue()
    record = json.loads((tmp_path / ".agents" / "docs" / f"{__import__('datetime').date.today().isoformat()}"
                         "-demo-resource-admission.json").read_text())
    assert record["schema"] == 1 and record["status"] == "passed"
    assert record["archives"] == {NAME: digest} and record["commit"] == "0123456789abcdef"
    assert record["gates"]["rebuild"] == {NAME: {"same_host": True}}
    assert record["global_api_resources"][0]["url"] == f"https://github.com/xlings-res/demo/releases/download/1.0/{NAME}"
    assert record["mirror_verification"][0]["cn"] == "verified API digest"
