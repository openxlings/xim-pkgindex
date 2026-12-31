"""xlings install/remove 封装"""
import os
import shutil
import subprocess
from pathlib import Path


def place_client(home) -> Path:
    """The xlings under test in a home of its own, for a test that must not touch the person's: its path there.

    Since 2026.12.17 a release is an entry program and the image it starts, `bin/xlings` and `lib/<arch>/xlings.oke`:
    the entry alone finds no image. Both are taken from the payload the running home has; a client that is one program
    is that program.
    """
    name = "xlings.exe" if os.name == "nt" else "xlings"
    home = Path(home)
    (home / "bin").mkdir(parents=True, exist_ok=True)
    running = shutil.which("xlings")
    assert running, "xlings is required for this test"
    source = Path(os.environ.get("XLINGS_HOME") or Path.home() / ".xlings")
    payloads = [p for p in (source / "data" / "xpkgs" / "xim-x-xlings").glob("*") if (p / "lib").is_dir() and (p / "bin" / name).is_file()]
    if payloads:
        version = subprocess.run([running, "--version"], capture_output=True, text=True, timeout=60).stdout.split()[-1:]
        payload = next((p for p in payloads if [p.name] == version), max(payloads, key=lambda p: p.stat().st_mtime))
        shutil.copytree(payload / "lib", home / "lib", dirs_exist_ok=True)
        running = payload / "bin" / name
    return Path(shutil.copy2(Path(running).resolve(), home / "bin" / name))


def client_version() -> tuple[int, ...]:
    """The version of the xlings under test, to be compared as numbers."""
    said = subprocess.run(["xlings", "--version"], capture_output=True, text=True, timeout=60).stdout.split()
    return tuple(int(part) for part in said[-1].split(".")) if said else ()


def _run_xlings(args: list[str], timeout: int = 180) -> tuple[int, str]:
    try:
        r = subprocess.run(
            args,
            input="y\ny\ny\n",
            capture_output=True, text=True, encoding="utf-8", timeout=timeout,
        )
        return r.returncode, (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired:
        return 124, "timeout"


class XlingsClient:

    @staticmethod
    def install(pkg_name: str, timeout: int = 180) -> tuple[bool, str]:
        # -y matches posix-test.sh / windows-test.ps1: remove (and newer
        # install prompts) refuse to ask for confirmation when stdin is not
        # a TTY ("there is nobody to ask"), so piped "y" lines are not enough.
        code, out = _run_xlings(["xlings", "install", pkg_name, "-y"], timeout=timeout)
        success = code == 0 and ("installed" in out.lower() or "already installed" in out.lower())
        return success, out

    @staticmethod
    def remove(pkg_name: str, timeout: int = 60) -> tuple[bool, str]:
        code, out = _run_xlings(["xlings", "remove", pkg_name, "-y"], timeout=timeout)
        return code == 0, out

    @staticmethod
    def xim_add_xpkg(lua_path: str) -> tuple[bool, str]:
        # Index DB refresh latency can vary in CI, so keep a wider timeout budget.
        code, out = _run_xlings(["xlings", "config", "--add-xpkg", lua_path], timeout=45)
        # The output echoes the recipe path, so a package named like
        # `libgpg-error` must not read as a failure of its own registration.
        scan = out.replace(os.path.basename(lua_path), "<recipe>")
        scan = scan.replace(os.path.basename(lua_path).removesuffix(".lua"), "<package>").lower()
        has_error = "error" in scan and "please report" not in scan
        return code == 0 and not has_error, out
