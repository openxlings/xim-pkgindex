#!/usr/bin/env python3
"""Mirror-only helper: inspect, materialize, verify and publish declared resources;
and the architecture checks K1 and K3 on changed recipes (`arch-check`).

Automatic package updates use the pinned upstream xpkgindex-update tool.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import tarfile
import zipfile
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

try:
    from redact import redact
    import gitany_client
    import mirror_orgs
except ImportError:  # imported as tools.xpkg_ci
    from tools.redact import redact
    from tools import gitany_client, mirror_orgs


ROOT = Path(__file__).resolve().parents[1]
# Canonical arch spellings used in release URLs when a recipe doesn't declare
# its own per-version alias (e.g. jq ships jq-linux-amd64 / jq-macos-arm64).
DEFAULT_ARCH_ALIASES = {"x86_64": "amd64", "aarch64": "arm64"}
# Recognized release archive extensions; anything else is a raw binary asset
# whose integrity is guaranteed by its sha256 rather than a structural check.
ARCHIVE_SUFFIXES = (".tar.gz", ".tar.xz", ".tar.bz2", ".tgz", ".zip")


def lua_code(text: str) -> str:
    """The recipe without its comments, strings kept as they are.

    The fields below are found by pattern; a comment that quotes one
    (`ci = { mirror = true }` in a note saying why a recipe does not declare
    it) was read as the declaration (android-platform, 2026-11-27).
    """
    out: list[str] = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c in "\"'":
            j = i + 1
            while j < n and text[j] != c and text[j] != "\n":
                j += 2 if text[j] == "\\" else 1
            out.append(text[i:j + 1])
            i = j + 1
            continue
        if c == "[" or text.startswith("--", i):
            comment = text.startswith("--", i)
            m = re.match(r"\[(=*)\[", text[i + 2:] if comment else text[i:])
            if m:
                start = i + (2 if comment else 0) + m.end()
                end = text.find("]" + m.group(1) + "]", start)
                end = n if end < 0 else end + len(m.group(1)) + 2
                if not comment:
                    out.append(text[i:end])
                i = end
                continue
            if comment:
                end = text.find("\n", i)
                i = n if end < 0 else end
                continue
        out.append(c)
        i += 1
    return "".join(out)


def ci_block(text: str) -> str:
    m = re.search(r"\bci\s*=\s*\{", text)
    if not m:
        return ""
    depth = 1
    i = m.end()
    while i < len(text) and depth:
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
        i += 1
    return text[m.end() : i - 1] if depth == 0 else ""


def bool_field(body: str, name: str) -> bool:
    return re.search(rf"\b{re.escape(name)}\s*=\s*true\b", body) is not None


def string_list_field(body: str, name: str) -> list[str] | None:
    match = re.search(rf"\b{re.escape(name)}\s*=\s*\{{([^{{}}]*)\}}", body)
    if not match:
        return None
    return re.findall(r'"([^"]+)"', match.group(1))


def source_value(text: str) -> str | dict[str, str] | None:
    m = re.search(r"\bsource\s*=\s*\"([^\"]+)\"", text)
    if m:
        return m.group(1)
    m = re.search(r"\bsource\s*=\s*\{((?:[^{}]|\$\{[^{}]*\})*)\}", text)
    if not m:
        return None
    values = dict(re.findall(r"\b([A-Za-z][A-Za-z0-9_]*)\s*=\s*\"([^\"]+)\"", m.group(1)))
    return values or None


def inspect_package(path: Path) -> dict[str, Any]:
    text = lua_code(path.read_text(encoding="utf-8"))
    body = ci_block(text)
    repo = re.search(r"\brepo\s*=\s*\"([^\"]+)\"", text)
    name = re.search(r"\bname\s*=\s*\"([^\"]+)\"", text)
    platforms = []
    for platform in ("linux", "macosx", "windows"):
        if re.search(rf"\b{platform}\s*=\s*\{{", text):
            platforms.append(platform)
    return {
        "package": name.group(1) if name else path.stem,
        "path": str(path),
        "repo": repo.group(1) if repo else None,
        "source": source_value(text),
        "mirror": bool_field(body, "mirror"),
        "platforms": platforms,
    }


def cmd_inspect(args: argparse.Namespace) -> int:
    root = Path(args.workspace)
    records = [inspect_package(p) for p in sorted((root / "pkgs").glob("*/*.lua"))]
    if args.only:
        records = [r for r in records if r["package"] == args.only]
    print(json.dumps({"packages": records}, indent=2, ensure_ascii=False))
    return 0


def validate_manifest(manifest: dict[str, Any]) -> list[str]:
    errors = []
    required = ("format", "package", "version", "assets")
    for key in required:
        if key not in manifest:
            errors.append(f"missing manifest field: {key}")
    assets = manifest.get("assets")
    if not isinstance(assets, list) or not assets:
        errors.append("manifest.assets must be a non-empty list")
        return errors
    seen = set()
    for asset in assets:
        for key in ("os", "arch", "filename", "size", "sha256", "source_url"):
            if key not in asset:
                errors.append(f"asset missing field: {key}")
        identity = (asset.get("os"), asset.get("arch"))
        if identity in seen:
            errors.append(f"duplicate platform/arch asset: {identity}")
        seen.add(identity)
        if not isinstance(asset.get("size"), int) or asset.get("size", 0) <= 0:
            errors.append(f"invalid asset size: {asset.get('filename')}")
        if not re.fullmatch(r"[0-9a-f]{64}", str(asset.get("sha256", ""))):
            errors.append(f"invalid asset sha256: {asset.get('filename')}")
        url = str(asset.get("source_url", ""))
        if not url.startswith("https://"):
            errors.append(f"source_url must use https: {asset.get('filename')}")
    return errors


def find_block(text: str, key: str) -> tuple[int, int] | None:
    match = re.search(rf'\["{re.escape(key)}"\]\s*=\s*\{{', text)
    if not match:
        return None
    body_start = match.end()
    depth = 1
    i = body_start
    while i < len(text) and depth:
        if text[i] == "{": depth += 1
        elif text[i] == "}": depth -= 1
        i += 1
    return (body_start, i - 1) if depth == 0 else None


def lua_string(body: str, key: str) -> str | None:
    match = re.search(rf'\b{re.escape(key)}\s*=\s*"([^"]+)"', body)
    return match.group(1) if match else None


def entry_url(body: str) -> str | None:
    """The upstream URL of a version entry.

    An entry spells it as a string, or as a region map
    `url = { GLOBAL = "...", CN = "..." }` once a mirror carries it (xpackage
    v2). The mirror is materialized from GLOBAL, the upstream bytes; reading
    only the string form failed every pnpm release since 7.33.7 gained a CN URL
    ("URL/template missing", runs 35108801349, 39872912661, 44882411917)."""
    url = lua_string(body, "url")
    if url:
        return url
    match = re.search(r"\burl\s*=\s*\{([^{}]*)\}", body)
    if not match:
        return None
    regions = dict(re.findall(r"\b([A-Za-z][A-Za-z0-9_]*)\s*=\s*\"([^\"]+)\"", match.group(1)))
    return regions.get("GLOBAL")


def source_templates(body: str) -> dict[str, str] | None:
    match = re.search(r"\bsource\s*=\s*\{((?:[^{}]|\$\{[^{}]*\})*)\}", body)
    if not match:
        return None
    values = dict(re.findall(r"\b([A-Za-z][A-Za-z0-9_]*)\s*=\s*\"([^\"]+)\"", match.group(1)))
    return values or None


def declared_arches(text: str) -> list[str]:
    match = re.search(r'\barchs\s*=\s*\{([^}]*)\}', text)
    return re.findall(r'"([^"]+)"', match.group(1)) if match else []


def arch_aliases(body: str) -> dict[str, str]:
    """Read a version entry's `arch_alias` table.

    Scoped to the `arch_alias = { ... }` block on purpose. `sha256` is a
    per-arch table of exactly the same `<arch> = "<string>"` shape, so a scan
    over the whole version body collects both and the later one wins. In the
    field order docs/specs/xpackage-v2.md documents (`arch_alias` first, then
    `sha256`) that made every alias resolve to a checksum, and the mirror
    built `...-linux-7cd69277....tar.gz`. Nothing in the index had both an
    `arch_alias` and `ci.mirror` until now, which is why it never fired.
    """
    match = re.search(r'\barch_alias\s*=\s*\{([^{}]*)\}', body)
    if not match:
        return {}
    return dict(re.findall(r'(x86_64|aarch64|x86)\s*=\s*"([^"]+)"', match.group(1)))


def checksum_arches(body: str) -> list[str]:
    """The arches a version entry declares a per-arch `sha256` for.

    This is the authoritative statement of what a platform actually ships: a
    checksum exists if and only if an asset exists, and it is the same table
    xlings resolves against (fail-closed) at install time. `package.archs` is
    the UNION across platforms and cannot answer the per-platform question --
    qemu-riscv declares `{x86_64, aarch64}` because linux and macosx ship both,
    while xPack publishes no win32-arm64 at all.

    Scoped to the `sha256 = { ... }` block for the same reason `arch_aliases`
    is scoped to its own: the two tables have identical shape.
    """
    match = re.search(r'\bsha256\s*=\s*\{([^{}]*)\}', body)
    if not match:
        return []
    seen = re.findall(r'(x86_64|aarch64|x86)\s*=\s*"', match.group(1))
    return [a for i, a in enumerate(seen) if a not in seen[:i]]


def expand_template(template: str, package: str, version: str,
                    platform: str, arch: str,
                    aliases: dict[str, str] | None = None) -> str:
    aliases = aliases or dict(DEFAULT_ARCH_ALIASES)
    values = {
        "name": package, "version": version, "os": platform,
        "arch": arch, "arch_alias": aliases.get(arch, arch),
        "ext": "zip" if platform == "windows" else "tar.gz",
    }
    for key, value in values.items():
        template = template.replace("${" + key + "}", value)
        template = template.replace("{" + key + "}", value)
    return template


def resolve_platform_arches(arches: list[str], template: str,
                            aliases: dict[str, str]) -> tuple[list[str] | None, str | None]:
    """Decide which arches to materialize for one platform's URL template.

    Three shapes to distinguish:

    * arch-parameterized template (``${arch}``/``{arch}``) — one URL per arch,
      covers every declared arch.
    * arch-baked URL — no template but the URL string contains one arch's name
      or alias (e.g. bat ships x86_64 on linux and aarch64 on macOS, so each
      platform pins to exactly one declared arch).
    * arch-independent URL — no template and no arch spelling appears at all
      (e.g. nvm's pure-shell tag archive, whose bytes serve every arch). One
      mirror asset is recorded per declared arch, all pointing at the same
      upstream URL and sharing the same sha256.

    Returns ``(arches, None)`` on success or ``(None, error)`` when a
    non-parameterized URL matches more than one declared arch (ambiguous).

    Note this only decides which arches a TEMPLATE can express. It cannot know
    which arches a platform actually ships -- that is `checksum_arches`, and
    `materialize` prefers it whenever the version entry carries a per-arch
    `sha256`. Reaching here with a per-arch table means the recipe is a V1
    single-hash shape.
    """
    if ("${arch}" in template or "{arch}" in template
            or "${arch_alias}" in template or "{arch_alias}" in template):
        return arches, None
    if len(arches) == 1:
        return [arches[0]], None

    def present(arch: str) -> bool:
        # Match the arch by its own name, the recipe's declared alias, or the
        # canonical default spelling (amd64/arm64), so jq-style URLs resolve.
        for spelling in (arch, aliases.get(arch), DEFAULT_ARCH_ALIASES.get(arch)):
            if spelling and spelling in template:
                return True
        return False

    matched = [a for a in arches if present(a)]
    if not matched:
        return arches, None
    if len(matched) > 1:
        return None, (f"ambiguous arch in non-arch-templated URL "
                      f"(declared {arches}, matched {matched})")
    return matched, None


def validate_archive(path: Path) -> str | None:
    try:
        if path.name.endswith((".tar.gz", ".tar.xz", ".tar.bz2", ".tgz")):
            with tarfile.open(path, "r:*") as archive:
                if archive.next() is None:
                    return "tar archive is empty"
        elif path.name.endswith(".zip"):
            with zipfile.ZipFile(path) as archive:
                if archive.testzip() is not None:
                    return "zip CRC check failed"
                if not archive.namelist():
                    return "zip archive is empty"
        else:
            return "unsupported archive extension"
    except (OSError, tarfile.TarError, zipfile.BadZipFile, StopIteration) as exc:
        return str(exc) or "archive validation failed"
    return None


def materialize(args: argparse.Namespace) -> int:
    """Download a declared version and emit an immutable mirror manifest."""
    root = Path(args.workspace)
    recipe = root / "pkgs" / args.package[0] / f"{args.package}.lua"
    if not recipe.is_file():
        return fail(f"package recipe not found: {recipe}")
    text = lua_code(recipe.read_text(encoding="utf-8"))
    xpm_match = re.search(r"\bxpm\s*=\s*\{", text)
    if not xpm_match:
        return fail("xpm block not found")
    start = xpm_match.end()
    depth = 1
    i = start
    while i < len(text) and depth:
        if text[i] == "{": depth += 1
        elif text[i] == "}": depth -= 1
        i += 1
    xpm_body = text[start:i - 1]
    arches = declared_arches(text) or ["x86_64"]
    # `ci.platforms`, when present, narrows the mirror to a subset of the
    # (linux, macosx, windows) blocks declared in xpm. Some packages share a
    # recipe file across unrelated upstreams — nvm-sh/nvm on linux/macosx and
    # coreybutler/nvm-windows on a different version line — where the "one
    # version per package" contract can't cover every platform. Absent the
    # field, all declared platforms mirror as before.
    ci_platforms = string_list_field(ci_block(text), "platforms")
    assets = []
    chosen_version = args.version
    # An arch-independent URL is materialized once per platform: the second
    # arch reuses the file downloaded for the first. Keyed by URL, not by
    # filename, so two versions with the same tag name across platforms would
    # still each fetch their own bytes.
    fetched: dict[str, dict[str, Any]] = {}
    for platform in ("linux", "macosx", "windows"):
        if ci_platforms is not None and platform not in ci_platforms:
            continue
        platform_match = re.search(rf'\b{platform}\s*=\s*\{{', xpm_body)
        if not platform_match:
            continue
        ps = platform_match.end(); depth = 1; j = ps
        while j < len(xpm_body) and depth:
            if xpm_body[j] == "{": depth += 1
            elif xpm_body[j] == "}": depth -= 1
            j += 1
        platform_body = xpm_body[ps:j - 1]
        ref = re.search(r'\["latest"\]\s*=\s*\{\s*ref\s*=\s*"([^"]+)"', platform_body)
        if not ref and re.search(r'\binherits\s*=\s*"openkal"', platform_body):
            continue   # its releases are the images of every system, which are mirrored as they are published
        version = args.version or (ref.group(1) if ref else None)
        if not version:
            return fail(f"{platform}: latest ref/version missing")
        chosen_version = chosen_version or version
        if version != chosen_version:
            return fail(f"platform latest refs disagree: {chosen_version} vs {version}")
        version_block = find_block(platform_body, version)
        if not version_block:
            return fail(f"{platform}: version {version} block missing")
        body = platform_body[version_block[0]:version_block[1]]
        url = entry_url(body)
        source_match = re.search(r'\bsource\s*=\s*"([^"]+)"', platform_body)
        if not source_match:
            source_match = re.search(r'\bsource\s*=\s*"([^"]+)"', xpm_body)
        source_map = source_templates(platform_body) or source_templates(xpm_body) or {}
        template = url or source_map.get("GLOBAL") or (source_match.group(1) if source_match else None)
        if url == "XLINGS_RES" or template == "xlings-res":
            return fail(f"{platform}: cannot materialize an already mirrored XLINGS_RES source")
        if not template:
            return fail(f"{platform}: URL/template missing")
        aliases = arch_aliases(body)
        # Ask the version entry which arches THIS platform ships before falling
        # back to inference from `package.archs` + the URL shape. `archs` is the
        # union across platforms and says nothing per-platform: qemu-riscv
        # declares {x86_64, aarch64} because linux and macosx ship both, while
        # xPack publishes no win32-arm64 -- and the mirror duly tried to fetch
        # `...-win32-aarch64.zip` and died on a 404 (measured, run 32184409615).
        use_arches = checksum_arches(body)
        if use_arches:
            unknown = [a for a in use_arches if arches and a not in arches]
            if unknown:
                return fail(f"{platform}: sha256 declares {unknown}, "
                            f"absent from package.archs {arches}")
        else:
            use_arches, arch_error = resolve_platform_arches(arches, template, aliases)
            if arch_error:
                return fail(f"{platform}: {arch_error}")
        for arch in use_arches:
            final_url = expand_template(template, args.package, version, platform, arch, aliases)
            if not final_url.startswith("https://"):
                return fail(f"{platform}/{arch}: source URL must use https")
            cached = fetched.get(final_url)
            if cached is not None:
                assets.append({"os": platform, "arch": arch, **cached})
                continue
            filename = final_url.rsplit("/", 1)[-1]
            output = Path(args.output) / filename
            output.parent.mkdir(parents=True, exist_ok=True)
            request = urllib.request.Request(final_url, headers={"User-Agent": "xim-pkgindex-xpkg-ci"})
            digest = hashlib.sha256(); size = 0
            try:
                with urllib.request.urlopen(request, timeout=180) as response, output.open("wb") as stream:
                    while True:
                        chunk = response.read(64 * 1024)
                        if not chunk: break
                        stream.write(chunk); digest.update(chunk); size += len(chunk)
            except Exception as exc:
                output.unlink(missing_ok=True)
                return fail(f"failed to download {final_url}: {exc}")
            # Archives get a structural check; raw binaries (jq, xmake bundles)
            # have no container to validate, so their sha256 is the guarantee.
            if filename.endswith(ARCHIVE_SUFFIXES):
                archive_error = validate_archive(output)
                if archive_error:
                    output.unlink(missing_ok=True)
                    return fail(f"invalid archive {filename}: {archive_error}")
            sidecar = output.with_name(output.name + ".sha256")
            sidecar.write_text(f"{digest.hexdigest()}  {output.name}\n", encoding="utf-8")
            fetched[final_url] = {"filename": filename, "size": size,
                                  "sha256": digest.hexdigest(),
                                  "source_url": final_url, "path": str(output),
                                  "sidecar_path": str(sidecar)}
            assets.append({"os": platform, "arch": arch, **fetched[final_url]})
    manifest = {"format": 1, "package": args.package, "version": chosen_version,
                "source_repo": lua_string(text, "repo"), "assets": assets}
    errors = validate_manifest(manifest)
    if errors:
        return fail("; ".join(errors))
    manifest_path = Path(args.output) / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(manifest, indent=2))
    return 0


def cmd_verify(args: argparse.Namespace) -> int:
    path = Path(args.manifest)
    try:
        manifest = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return fail(f"cannot read manifest: {exc}")
    errors = validate_manifest(manifest)
    if errors:
        for error in errors:
            print(f"error: {redact(error)}", file=sys.stderr)
        return 1
    print(json.dumps({"status": "verified", "manifest": str(path)}, indent=2))
    return 0


GITHUB_ORG = "xlings-res"
def resolve_gitcode_org(package: str) -> str:
    """The GitCode org for this package, reusing a published project when one exists."""
    pinned = mirror_orgs.load_pinned(ROOT / ".github" / "mirror-orgs.json")
    counts: dict[str, int] = {}

    def exists(org: str, name: str) -> bool:
        return gitany_client.repo_exists(gitany_client.GITCODE, org, name)

    def count(org: str) -> int:
        if org not in counts:
            counts[org] = gitany_client.repo_count(gitany_client.GITCODE, org)
        return counts[org]

    try:
        return mirror_orgs.resolve(package, exists=exists, count=count, pinned=pinned)
    except mirror_orgs.QuotaError as exc:
        raise gitany_client.GitanyError(str(exc), kind="quota") from exc


def resolve_gitcode_repo(package: str) -> str:
    return f"{resolve_gitcode_org(package)}/{package}"


def _seed_repo(host: str, repo: str, description: str) -> None:
    """Create one README commit on main; release creation needs a branch."""
    user = "x-access-token" if host == gitany_client.GITHUB else "oauth2"
    token = (os.environ.get("XLINGS_RES_TOKEN") or os.environ.get("GH_TOKEN")
             if host == gitany_client.GITHUB else os.environ.get("GITCODE_TOKEN"))
    if not token:
        raise gitany_client.GitanyError(
            f"no token to seed {host}/{repo}; set the {host} token", kind="auth")
    with tempfile.TemporaryDirectory() as seed:
        work = Path(seed)
        subprocess.run(["git", "init", "-q", "-b", "main", str(work)], check=True)
        (work / "README.md").write_text(f"# {repo.split('/', 1)[-1]}\n\n{description}.\n",
                                        encoding="utf-8")
        env = {
            **os.environ,
            "GIT_AUTHOR_NAME": "xlings-res-bot",
            "GIT_AUTHOR_EMAIL": "xlings-res-bot@users.noreply.github.com",
            "GIT_COMMITTER_NAME": "xlings-res-bot",
            "GIT_COMMITTER_EMAIL": "xlings-res-bot@users.noreply.github.com",
        }
        subprocess.run(["git", "-C", str(work), "add", "README.md"], check=True, env=env)
        subprocess.run(["git", "-C", str(work), "commit", "-qm", "seed mirror repo"],
                       check=True, env=env)
        askpass = work / "askpass"
        askpass.write_text(
            "#!/bin/sh\n"
            'case "$1" in *Username*) printf \'%s\\n\' "$GIT_SEED_USER" ;; '
            '*Password*) printf \'%s\\n\' "$GIT_SEED_TOKEN" ;; esac\n',
            encoding="utf-8",
        )
        askpass.chmod(0o700)
        push_env = {
            **env,
            "GIT_ASKPASS": str(askpass),
            "GIT_TERMINAL_PROMPT": "0",
            "GIT_SEED_USER": user,
            "GIT_SEED_TOKEN": token,
        }
        done = subprocess.run(
            ["git", "-C", str(work), "push", "-q",
             f"https://{host}/{repo}.git", "main"],
            text=True, capture_output=True, env=push_env,
        )
        if done.returncode != 0:
            raise gitany_client.GitanyError(
                f"failed to seed {host}/{repo}: {redact(done.stderr)}", kind="remote")


def _has_main(host: str, repo: str) -> bool:
    done = subprocess.run(
        ["git", "ls-remote", "--heads", f"https://{host}/{repo}.git", "main"],
        text=True, capture_output=True,
    )
    return done.returncode == 0 and bool(done.stdout.strip())


def ensure_mirror_repos(package: str, repo: str, gitcode_repo: str | None) -> str | None:
    """Provision both repos and their main branches; idempotent, never overwrites."""
    description = f"xlings-res immutable mirror for {package}"
    try:
        if not gitany_client.repo_exists(gitany_client.GITHUB, GITHUB_ORG, package):
            gitany_client.repo_create(gitany_client.GITHUB, GITHUB_ORG, package, description)
            _seed_repo(gitany_client.GITHUB, repo, description)
        elif not _has_main(gitany_client.GITHUB, repo):
            _seed_repo(gitany_client.GITHUB, repo, description)
        if gitcode_repo:
            gitcode_org, gitcode_name = gitcode_repo.split("/", 1)
            if not gitany_client.repo_exists(gitany_client.GITCODE, gitcode_org, gitcode_name):
                gitany_client.repo_create(gitany_client.GITCODE, gitcode_org, gitcode_name, description)
                _seed_repo(gitany_client.GITCODE, gitcode_repo, description)
            elif not _has_main(gitany_client.GITCODE, gitcode_repo):
                _seed_repo(gitany_client.GITCODE, gitcode_repo, description)
    except gitany_client.GitanyError as exc:
        return str(exc)
    return None


def cmd_ensure_repo(args: argparse.Namespace) -> int:
    package = args.package
    repo = f"{GITHUB_ORG}/{package}"
    try:
        gitcode_repo = None if args.skip_gitcode else resolve_gitcode_repo(package)
    except gitany_client.GitanyError as exc:
        return fail(str(exc))
    problem = ensure_mirror_repos(package, repo, gitcode_repo)
    if problem:
        return fail(problem)
    print(json.dumps({"status": "ready", "package": package,
                      "github": repo, "gitcode": gitcode_repo}, indent=2))
    return 0


def cmd_mirror(args: argparse.Namespace) -> int:
    path = Path(args.manifest)
    try:
        manifest = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return fail(f"cannot read manifest: {exc}")
    errors = validate_manifest(manifest)
    if errors:
        for error in errors:
            print(f"error: {redact(error)}", file=sys.stderr)
        return 1
    package = manifest["package"]
    tag = str(manifest["version"])
    github_repo = f"{GITHUB_ORG}/{package}"
    try:
        gitcode_repo = None if args.skip_gitcode else resolve_gitcode_repo(package)
    except gitany_client.GitanyError as exc:
        return fail(str(exc))
    try:
        plan = gitany_client.mirror_plan(manifest, github_repo, gitcode_repo)
    except gitany_client.GitanyError as exc:
        return fail(str(exc))
    manifest["github_repo"] = github_repo
    if gitcode_repo:
        manifest["gitcode_repo"] = gitcode_repo
        manifest["gitcode_org"] = gitcode_repo.split("/", 1)[0]
    if not args.execute:
        print(json.dumps({"status": "dry-run", "plan": plan}, indent=2))
        return 0
    if args.ensure_repos:
        problem = ensure_mirror_repos(package, github_repo, gitcode_repo)
        if problem:
            return fail(problem)
    targets = [(gitany_client.GITHUB, github_repo)]
    if gitcode_repo:
        targets.append((gitany_client.GITCODE, gitcode_repo))
    for host, repo in targets:
        owner, name = repo.split("/", 1)
        if not gitany_client.repo_exists(host, owner, name) or not _has_main(host, repo):
            return fail(f"{host}/{repo} is missing or has no main; run mirror-provision first")
    plan_path = Path(tempfile.mkdtemp(prefix="xpkg-mirror-plan-")) / "plan.json"
    plan_path.write_text(json.dumps(plan, indent=2), encoding="utf-8")
    try:
        gitany_client.mirror(plan_path, execute=True, parallel=2)
    except gitany_client.GitanyError as exc:
        return fail(str(exc))
    print(json.dumps({"status": "mirrored", "package": package, "version": tag,
                      "github": github_repo, "gitcode": gitcode_repo}, indent=2))
    return 0


def changed_recipes(base: str, root: Path) -> list[str]:
    """The recipes under pkgs/ the work tree adds or modifies against `base`."""
    run = subprocess.run(["git", "-C", str(root), "diff", "--name-only", "--no-renames",
                          "--diff-filter=AM", base, "--", "pkgs/"], capture_output=True, text=True)
    if run.returncode != 0:
        raise RuntimeError(f"git diff against {base} failed: {run.stderr.strip()}")
    return sorted(line for line in run.stdout.splitlines() if line.endswith(".lua"))


def cmd_arch_check(args: argparse.Namespace) -> int:
    """K1 and K3 (ecosystem-convergence design §5.6) on the changed recipes.

    K1: a Linux entry with an artifact names the architectures it is for
    (`sha256 = { x86_64 = h }`, the same hash under each architecture when it
    has no machine code, or an artifact per architecture). K3: `package.archs`
    is the union of what the entries list; `--fix` rewrites it.
    """
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import xpkg_arch as xa

    root = Path(args.workspace).resolve()
    if args.files:
        files = args.files
    elif args.all:
        files = xa.all_recipe_files(root)
    else:
        files = changed_recipes(args.base, root)
    if not files:
        print("arch check: PASS (no changed recipe)")
        return 0
    loaded = xa.load_recipes(files, root=root)
    findings = []
    for file in files:
        item = loaded.get(file, {})
        pkg = item.get("package")
        if not isinstance(pkg, dict):
            print(f"::error file={file}::cannot load the recipe: {item.get('error')}")
            findings.append(None)
            continue
        findings += xa.check_k1(file, pkg)
        for f in xa.check_k3(file, pkg):
            if args.fix:
                path = root / file
                text = path.read_text(encoding="utf-8")
                fixed = xa.fix_archs_text(text, f.fix)
                if fixed is None:
                    print(f"::error file={file}::K3 {f.message}; --fix found no single `archs = {{...}}` "
                          f"line: write archs = {{{', '.join(repr(a).replace(chr(39), chr(34)) for a in f.fix)}}}")
                    findings.append(f)
                else:
                    path.write_text(fixed, encoding="utf-8")
                    print(f"fixed {file}: archs = {{{', '.join(f.fix)}}}")
                continue
            findings.append(f)
    for f in findings:
        if f is not None:
            print(f"::error file={f.file}::{f.code} {f.message}")
    status = "FAIL" if findings else "PASS"
    print(f"arch check: {status} ({len(findings)} finding(s) in {len(files)} recipe(s))")
    return 1 if findings else 0


def fail(message: str) -> int:
    print(f"error: {redact(message)}", file=sys.stderr)
    return 2


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace", default=str(ROOT))
    sub = parser.add_subparsers(dest="command", required=True)

    p = sub.add_parser("inspect")
    p.add_argument("--only")
    p.set_defaults(func=cmd_inspect)
    p = sub.add_parser("verify")
    p.add_argument("manifest")
    p.set_defaults(func=cmd_verify)
    p = sub.add_parser("mirror")
    p.add_argument("manifest")
    p.add_argument("--execute", action="store_true")
    p.add_argument("--ensure-repos", action="store_true",
                   help="provision missing repos (manual only; not used by publish jobs)")
    p.add_argument("--skip-gitcode", action="store_true", help="publish the GitHub mirror only")
    p.set_defaults(func=cmd_mirror, ensure_repos=False)
    p = sub.add_parser("ensure-repo")
    p.add_argument("package")
    p.add_argument("--skip-gitcode", action="store_true", help="provision the GitHub mirror only")
    p.set_defaults(func=cmd_ensure_repo)
    p = sub.add_parser("materialize")
    p.add_argument("package")
    p.add_argument("--version")
    p.add_argument("--output", required=True)
    p.set_defaults(func=materialize)
    p = sub.add_parser("arch-check", help="K1 and K3 on the recipes changed against --base")
    p.add_argument("--base", default="origin/main")
    p.add_argument("--all", action="store_true", help="every recipe, not the changed ones")
    p.add_argument("--fix", action="store_true", help="K3: rewrite package.archs to the union")
    p.add_argument("files", nargs="*")
    p.set_defaults(func=cmd_arch_check)
    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
