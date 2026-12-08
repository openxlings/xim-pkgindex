#!/usr/bin/env python3
"""Read back the CN addresses a change adds on the xlings-res mirror.

    cn-mirror-check.py <cn-resources.tsv>

The file is check-revision.lua's `--cn-resources` output: one line per
architecture whose CN address on https://gitcode.com/xlings-res/ the change
adds or moves (`<file>\t<platform>\t<version>\t<arch>\t<url>`). Each address is
asked for its first byte with a GET (GitCode answers HEAD with 401):

- 200 or 206: served;
- 404: not there -- the entry names a mirror copy nobody uploaded. This is a
  warning naming the entry, not a failure: a client that finds the CN copy
  missing falls back to GLOBAL, so the install works and only the CN path is
  slower until a maintainer publishes the copy (the mirror is optional);
- anything else (429, 401 and 5xx are GitCode's answers to a burst): asked
  again after a pause, up to five times; still unanswered is a warning too --
  the mirror's host being slow is not the change's fault.

The check keeps reading the CN half so that a missing copy stays visible in
the run's annotations (after xim-pkgindex #1477 the whole Linux aarch64
graphics closure named CN addresses that answered 404 and nothing said so),
but it never fails a change: the exit status is 0.
"""
import sys
import time
import urllib.error
import urllib.request

TRIES = 5
PAUSE = 15          # seconds, times the try's number
SPACING = 1.0       # seconds between addresses: GitCode answers 429 to a burst


def first_byte(url: str) -> int:
    """The status of a GET of the first byte (redirects followed)."""
    request = urllib.request.Request(url, headers={"Range": "bytes=0-0", "User-Agent": "xim-pkgindex-ci"})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return response.status
    except urllib.error.HTTPError as error:
        return error.code
    except (urllib.error.URLError, TimeoutError, OSError):
        return 0


def check(rows, fetch=None, sleep=None):
    """rows: (file, platform, version, arch, url). Returns (missing, unanswered, served)."""
    fetch, sleep = fetch or first_byte, sleep or time.sleep
    missing, unanswered, served = [], [], 0
    for index, row in enumerate(rows):
        if index:
            sleep(SPACING)
        status = 0
        for attempt in range(1, TRIES + 1):
            status = fetch(row[4])
            if status in (200, 206, 404):
                break
            if attempt < TRIES:
                sleep(PAUSE * attempt)
        if status in (200, 206):
            served += 1
        elif status == 404:
            missing.append(row)
        else:
            unanswered.append((row, status))
    return missing, unanswered, served


def read(path):
    rows, seen = [], set()
    with open(path, encoding="utf-8") as f:
        for line in f:
            parts = line.rstrip("\n").split("\t")
            if len(parts) == 5 and parts[4] not in seen:
                seen.add(parts[4])
                rows.append(tuple(parts))
    return rows


def main(argv):
    if len(argv) != 1:
        print(__doc__, file=sys.stderr)
        return 2
    rows = read(argv[0])
    missing, unanswered, served = check(rows)
    for (file, platform, version, arch, url), status in unanswered:
        print(f"::warning file={file}::xpm.{platform}[\"{version}\"] {arch}: the CN mirror did not answer "
              f"(last status {status or 'no response'}): {url}")
    for file, platform, version, arch, url in missing:
        print(f"::warning file={file}::xpm.{platform}[\"{version}\"] {arch}: the CN address answers 404 -- "
              f"clients fall back to GLOBAL; a maintainer can upload the asset to the xlings-res mirror "
              f"(mirror-publish.yml, tools/res/graphics/publish.sh) to serve CN: {url}")
    print(f"CN mirror: {served} served, {len(missing)} missing, {len(unanswered)} unanswered "
          f"({len(rows)} address(es) this change adds or moves)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
