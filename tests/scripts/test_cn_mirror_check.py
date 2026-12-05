"""cn-mirror-check.py: a CN address a change adds is read back; 404 fails, a slow host warns."""
import importlib.util
from pathlib import Path

import pytest

pytestmark = pytest.mark.static
ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("cn_mirror_check", ROOT / ".github/scripts/cn-mirror-check.py")
cn = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cn)


def row(url):
    return ("pkgs/m/mesa.lua", "linux", "25.0.7.3", "aarch64", url)


def answers(table):
    """A fetch answering each URL with its statuses in turn."""
    calls = {}
    def fetch(url):
        calls[url] = calls.get(url, 0) + 1
        statuses = table[url]
        return statuses[min(calls[url], len(statuses)) - 1]
    return fetch, calls


def test_served_missing_and_unanswered_are_told_apart():
    fetch, calls = answers({"a": [206], "b": [404], "c": [429, 429, 200], "d": [503]})
    missing, unanswered, served = cn.check([row("a"), row("b"), row("c"), row("d")],
                                           fetch=fetch, sleep=lambda s: None)
    assert served == 2                       # a, and c after two 429s
    assert [m[4] for m in missing] == ["b"]  # 404 is not asked again
    assert calls["b"] == 1
    assert [(u[0][4], u[1]) for u in unanswered] == [("d", 503)]
    assert calls["d"] == cn.TRIES


def test_a_missing_address_fails_and_names_the_entry(tmp_path, monkeypatch, capsys):
    listing = tmp_path / "cn.tsv"
    listing.write_text("\t".join(row("https://gitcode.com/xlings-res/x/y.tar.gz")) + "\n" * 2)
    monkeypatch.setattr(cn, "first_byte", lambda url: 404)
    monkeypatch.setattr(cn.time, "sleep", lambda s: None)
    assert cn.main([str(listing)]) == 1
    out = capsys.readouterr().out
    assert '::error file=pkgs/m/mesa.lua::xpm.linux["25.0.7.3"] aarch64' in out


def test_an_empty_listing_passes(tmp_path):
    listing = tmp_path / "cn.tsv"
    listing.write_text("")
    assert cn.main([str(listing)]) == 0
