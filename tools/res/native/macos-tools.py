#!/usr/bin/env python3
"""Build git, curl, bash, coreutils or make for macOS on Apple silicon, from upstream's source.

    macos-tools.py --what git|curl|bash|coreutils|make --version V --out DIR
        [--work DIR] [--log-out DIR] [--platform macosx] [--arch arm64] [--dry-run]

What a program of this index needs on macOS is this index's own: the tools in /usr/bin only start those of Xcode, and a
program that is held to its files (Luban's `confined`) has no Xcode. Each archive links the system's libraries and nothing
else; OpenSSL and libcurl are linked in, and certificates are read from /etc/ssl/cert.pem, which the system keeps.
The versions are those Linux has (inputs.txt), an own build of git counted as there (<upstream>-<n>).

It runs in res-build-native.yml (`script`), on a Mac with Xcode or its command line tools. Exit codes: 0 built and packed,
1 a build or a check failed, 3 not such a host, or an input is missing.
"""
import argparse
import hashlib
import os
import pathlib
import platform
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request

INPUTS = pathlib.Path(__file__).resolve().parents[1] / "inputs.txt"
OLDEST = "14.0"
SOURCES = {
    "git": "https://mirrors.edge.kernel.org/pub/software/scm/git/git-{v}.tar.xz",
    "curl": "https://curl.se/download/curl-{v}.tar.xz",
    "openssl": "https://github.com/openssl/openssl/releases/download/openssl-{v}/openssl-{v}.tar.gz",
    "bash": "https://ftpmirror.gnu.org/gnu/bash/bash-{v}.tar.gz",
    "coreutils": "https://ftpmirror.gnu.org/gnu/coreutils/coreutils-{v}.tar.xz",
    "make": "https://ftpmirror.gnu.org/gnu/make/make-{v}.tar.gz",
}
OPENSSL = "3.5.10"
CERTIFICATES = "/etc/ssl/cert.pem"


def wrong(status, what):
    print(f"macos-tools: {what}", file=sys.stderr)
    sys.exit(status)


def digest_of(name, version):
    for line in INPUTS.read_text(encoding="utf-8").splitlines():
        words = line.split()
        if words[:2] == [name, version]:
            return words[2]
    wrong(3, f"inputs.txt names no {name} {version}")


class Build:
    def __init__(self, work, logs):
        self.work, self.logs, self.facts = work, logs, []
        self.jobs = str(os.cpu_count() or 2)
        # Neither the clock nor this machine's directories are in what is made.
        flags = f"-O2 -ffile-prefix-map={work}=/build -mmacosx-version-min={OLDEST} -arch arm64"
        self.env = {
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": str(work), "TMPDIR": str(work), "LANG": "C", "LC_ALL": "C",
            "MACOSX_DEPLOYMENT_TARGET": OLDEST, "ZERO_AR_DATE": "1", "SOURCE_DATE_EPOCH": "0", "CFLAGS": flags, "LDFLAGS": f"-mmacosx-version-min={OLDEST} -arch arm64",
        }
        if "DEVELOPER_DIR" in os.environ:
            self.env["DEVELOPER_DIR"] = os.environ["DEVELOPER_DIR"]

    def run(self, words, at, name, **more):
        """One step; its output is in a log, and the end of that is shown when it fails."""
        log = self.logs / f"{name}.log"
        with log.open("ab") as to:
            ended = subprocess.run([str(w) for w in words], cwd=at, env={**self.env, **more}, stdin=subprocess.DEVNULL, stdout=to, stderr=subprocess.STDOUT)
        if ended.returncode:
            print(log.read_text(errors="replace")[-6000:], file=sys.stderr)
            wrong(1, f"{name}: `{' '.join(map(str, words[:4]))}` ended with {ended.returncode}")

    def source(self, name, version):
        """Upstream's archive, of the digest that is written down, unpacked."""
        address = SOURCES[name].format(v=version)
        kept = self.work / address.rsplit("/", 1)[1]
        with urllib.request.urlopen(address, timeout=120) as answer, kept.open("wb") as to:
            shutil.copyfileobj(answer, to)
        found, stated = hashlib.sha256(kept.read_bytes()).hexdigest(), digest_of(name, version)
        if found != stated:
            wrong(1, f"{address} is {found}, and inputs.txt says {stated}")
        self.facts.append(f"{name} {version} ({address}, sha256 {stated})")
        with tarfile.open(kept) as t:
            t.extractall(self.work, filter="tar") if sys.version_info >= (3, 12) else t.extractall(self.work)
        return self.work / f"{name}-{version}"

    def openssl(self):
        """Its libraries state the flags they were compiled with and where they are installed: neither names this machine."""
        at, to = self.source("openssl", OPENSSL), self.work / "ssl"
        plain = {"CFLAGS": f"-O2 -mmacosx-version-min={OLDEST}", "LDFLAGS": ""}
        self.run(["./Configure", "darwin64-arm64-cc", "no-shared", "no-tests", "no-docs", "no-module", "no-engine", "--prefix=/usr/local", "--openssldir=/etc/ssl", "--libdir=lib"], at, "openssl", **plain)
        self.run(["make", "-s", f"-j{self.jobs}", "build_libs"], at, "openssl", **plain)
        self.run(["make", "-s", "install_dev", f"DESTDIR={to}"], at, "openssl", **plain)
        return to / "usr/local"

    def curl(self, version, ssl):
        at, to = self.source("curl", version), self.work / "curl"
        self.run(["./configure", "-q", f"--prefix={to}", "--disable-shared", "--enable-static", f"--with-openssl={ssl}", "--with-zlib", "--without-libpsl", "--without-libidn2",
                  "--without-brotli", "--without-zstd", "--without-nghttp2", "--disable-ldap", "--disable-manual", "--disable-dependency-tracking", f"--with-ca-bundle={CERTIFICATES}"], at, "curl", PKG_CONFIG="/usr/bin/false")
        self.run(["make", "-s", f"-j{self.jobs}"], at, "curl")
        self.run(["make", "-s", "install"], at, "curl")
        return to


def of_gnu(build, name, version, options=(), programs=None):
    at, to = build.source(name, version), build.work / "stage"
    build.run(["./configure", "-q", "--prefix=/usr/local", "--disable-nls", "--disable-dependency-tracking", *options], at, name)
    build.run(["make", "-s", f"-j{build.jobs}"], at, name)
    build.run(["make", "-s", "install", f"DESTDIR={to}"], at, name)
    tree = build.work / "tree"
    shutil.copytree(to / "usr/local/bin", tree / "bin", symlinks=True)
    if programs:
        for file in (tree / "bin").iterdir():
            if file.name not in programs:
                file.unlink()
    return tree


def made(build, what, version):
    """The tree of the archive, and the directory all of it is in there; none where it is in none."""
    upstream = version.rsplit("-", 1)[0] if what == "git" else version
    if what == "make":
        return of_gnu(build, what, version, ["--without-guile"]), f"make-{version}-macosx-arm64"
    if what == "bash":
        return of_gnu(build, what, version, ["--without-bash-malloc", "--with-curses"], {"bash"}), f"bash-{version}"
    if what == "coreutils":
        return of_gnu(build, what, version, ["--without-libgmp", "--without-openssl", "--disable-acl", "--enable-no-install-program=stdbuf,chcon,runcon"]), f"coreutils-{version}"
    ssl = build.openssl()
    if what == "curl":
        to, tree = build.curl(version, ssl), build.work / "tree"
        (tree / "bin").mkdir(parents=True)
        shutil.copy2(to / "bin/curl", tree / "bin/curl")
        return tree, f"curl-{version}-macosx-arm64"
    with_curl = next(line.split()[1] for line in INPUTS.read_text(encoding="utf-8").splitlines() if line.startswith("curl "))
    library, at, tree = build.curl(with_curl, ssl), build.source("git", upstream), build.work / "tree"
    flags = ["prefix=/", "gitexecdir=libexec/git-core", "template_dir=share/git-core/templates", "sysconfdir=/etc", "RUNTIME_PREFIX=YesPlease", "NO_GETTEXT=YesPlease", "NO_TCLTK=YesPlease",
             "NO_PERL=YesPlease", "NO_PYTHON=YesPlease", "NO_INSTALL_HARDLINKS=YesPlease", "INSTALL_SYMLINKS=YesPlease", "NO_FINK=YesPlease", "NO_DARWIN_PORTS=YesPlease", "NO_HOMEBREW=YesPlease", "USE_LIBPCRE=",
             f"CURL_CONFIG={library}/bin/curl-config", f"CURL_CFLAGS=-I{library}/include", f"CURL_LDFLAGS=-L{library}/lib -lcurl -L{ssl}/lib -lssl -lcrypto -lz -framework CoreFoundation -framework CoreServices -framework SystemConfiguration",
             f"CFLAGS={build.env['CFLAGS']}", f"LDFLAGS={build.env['LDFLAGS']}"]
    build.run(["make", "-s", f"-j{build.jobs}", *flags, "all"], at, "git")
    build.run(["make", "-s", *flags, f"DESTDIR={tree}", "install"], at, "git")
    for left in ("share/man", "share/perl5", "share/gitweb"):
        shutil.rmtree(tree / left, ignore_errors=True)
    return tree, None


def programs_in(tree):
    for file in sorted(tree.rglob("*")):
        if file.is_file() and not file.is_symlink():
            with file.open("rb") as f:
                if f.read(4) == b"\xcf\xfa\xed\xfe":
                    yield file


def checked(build, what, version, tree):
    """It is linked with the system alone, says its version, names no directory of this machine, and does its work."""
    said = lambda *words, **more: subprocess.run([str(w) for w in words], env={**build.env, **more}, capture_output=True, text=True, errors="replace")
    for file in programs_in(tree):
        subprocess.run(["strip", "-S", "-x", str(file)], check=True, capture_output=True)
        subprocess.run(["codesign", "--force", "--sign", "-", str(file)], check=True, capture_output=True)
        for line in said("otool", "-L", file).stdout.splitlines()[1:]:
            if not line.split()[0].startswith(("/usr/lib/", "/System/")):
                wrong(1, f"{file.name} needs {line.split()[0]}")
        for mark in (str(build.work), str(pathlib.Path.home()), "/opt/homebrew", "/usr/local/Cellar"):
            if mark.encode() in file.read_bytes():
                wrong(1, f"{file.name} names {mark}")
    program = tree / "bin" / ("ls" if what == "coreutils" else what)
    first = said(program, "--version").stdout.splitlines()[:1]
    if not first or version.split("-")[0] not in first[0]:
        wrong(1, f"{program.name} --version says {first}, and not {version}")
    if what == "git":
        if str(tree / "libexec/git-core") not in said(program, "--exec-path").stdout:
            wrong(1, "git does not find its own programs from where it lies")
        at = build.work / "clone"
        got = said(program, "clone", "-q", "--depth", "1", "https://github.com/octocat/Hello-World.git", at, **{k: v for k, v in os.environ.items() if k.lower().endswith("_proxy")})
        if not (at / "README").is_file():
            wrong(1, f"git clones nothing by https: {got.stderr}")
    if what == "curl":
        got = said(program, "-fsSI", "https://github.com/", **{k: v for k, v in os.environ.items() if k.lower().endswith("_proxy")})
        if got.returncode:
            wrong(1, f"curl reaches nothing by https: {got.stderr}")
    if what == "make":
        (build.work / "Makefile").write_text("all: ; @echo made $(MAKE_VERSION)\n")
        if said(program, "-C", build.work, "--no-print-directory").stdout.strip() != f"made {version}":
            wrong(1, "make makes nothing")
    if what == "bash" and said(program, "-c", "declare -A a=([x]=7); echo ${a[x]}").stdout != "7\n":
        wrong(1, "bash runs nothing")
    if what == "coreutils" and said(tree / "bin/date", "-u", "-d", "@0", "+%F").stdout != "1970-01-01\n":
        wrong(1, "date is not that of the coreutils")


def packed(tree, top, to):
    """The same bytes for the same tree: names in order, nobody's files, no time."""
    def plain(info):
        info.uid = info.gid = info.mtime = 0
        info.uname = info.gname = ""
        info.mode = 0o755 if info.isdir() or info.mode & 0o100 else 0o644
        return info
    raw = to.with_suffix("")
    with tarfile.open(raw, "w", format=tarfile.GNU_FORMAT) as t:
        for file in sorted(tree.rglob("*")):
            t.add(file, "/".join(filter(None, [top, file.relative_to(tree).as_posix()])), recursive=False, filter=plain)
    subprocess.run(["gzip", "-9nf", str(raw)], check=True)
    found = hashlib.sha256(to.read_bytes()).hexdigest()
    to.with_name(to.name + ".sha256").write_text(f"{found}  {to.name}\n")
    print(f"{to.name} {to.stat().st_size} {found}")


ask = argparse.ArgumentParser()
for name, more in {"--what": {"required": True, "choices": ["git", "curl", "bash", "coreutils", "make"]}, "--version": {"required": True}, "--out": {"required": True}, "--work": {}, "--log-out": {},
                   "--platform": {"default": "macosx"}, "--arch": {"default": "arm64"}, "--shape": {}, "--consumer-cxx": {}, "--dry-run": {"action": "store_true"}}.items():
    ask.add_argument(name, **more)
asked = ask.parse_args()
if (platform.system(), platform.machine(), asked.platform, asked.arch) != ("Darwin", "arm64", "macosx", "arm64"):
    wrong(3, "it builds for macOS on Apple silicon, there")
if not re.fullmatch(r"[0-9][0-9.]*(-[0-9]+)?", asked.version):
    wrong(3, f"{asked.version} is no version")
out, logs = pathlib.Path(asked.out).resolve(), pathlib.Path(asked.log_out or asked.out).resolve()
out.mkdir(parents=True, exist_ok=True)
logs.mkdir(parents=True, exist_ok=True)
within = pathlib.Path(asked.work).resolve() if asked.work else None
if within:
    within.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(dir=within) as made_in:
    build = Build(pathlib.Path(made_in).resolve(), logs)
    tree, top = made(build, asked.what, asked.version)
    checked(build, asked.what, asked.version, tree)
    compiler = subprocess.run(["clang", "--version"], capture_output=True, text=True).stdout.splitlines()[0]
    (tree / "README.provenance").write_text(f"{asked.what} {asked.version} for macOS {OLDEST} and later, arm64\n" + "".join(f"  {f}\n" for f in build.facts)
                                            + f"built by tools/res/native/macos-tools.py of xim-pkgindex with {compiler}; it links the system's libraries alone\n")
    if not asked.dry_run:
        packed(tree, top, out / f"{asked.what}-{asked.version}-macosx-arm64.tar.gz")
