"""What a failed compile in a SubOS was given: the facts its message carries.

A compile that cannot find `stdio.h` names neither the compiler that ran nor where it looked. These
are the answers, read the way the test ran the compile (`bash -c`, the job's environment).
"""
import os
import subprocess
from pathlib import Path

from tests.lib.platform_utils import xlings_home

_VARIABLES = ("XLINGS_ACTIVE_SUBOS", "XLINGS_DYNAMIC_SUBOS_DIR", "XLINGS_SUBOS_LIB", "XLINGS_SUBOS_MODE",
              "XLINGS_PROJECT_DIR", "CPATH", "C_INCLUDE_PATH", "CPLUS_INCLUDE_PATH")


def _sh(cmd: str, env: dict | None = None, cwd: Path | None = None) -> str:
    try:
        r = subprocess.run(["bash", "-c", cmd], capture_output=True, text=True, timeout=60, cwd=cwd,
                           env=env if env is not None else os.environ)
        return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired:
        return "timeout"


def _project_of(cwd: Path) -> str:
    """The nearest project declaration above `cwd`: a project scope moves the sysroot to its SubOS."""
    for d in (cwd, *cwd.parents):
        for name in (".xlings.json", "xlings.toml"):
            if (d / name).is_file():
                return str(d / name)
    return "(none)"


def compiler_facts(compiler: str = "cc", env: dict | None = None, cwd: Path | None = None) -> str:
    """The compiler's resolution and include search, the SubOS variables, the project the compile's
    directory is in, and the SubOS's headers."""
    home = Path(xlings_home())
    subos = home / "subos"
    lines = [f"--- facts of `{compiler}`"]
    lines.append(f"command -v: {_sh(f'command -v {compiler}', env, cwd)}")
    lines.append("resolves to: " + _sh('readlink -f "$(command -v ' + compiler + ')"', env, cwd))
    search = _sh(f"{compiler} -v -E -x c /dev/null -o /dev/null 2>&1 "
                 "| sed -n '/^Target:/p;/^COLLECT_GCC_OPTIONS/p;/search starts here/,/End of search/p'", env, cwd)
    lines.append(f"include search:\n{search}")
    seen = env if env is not None else os.environ
    lines += [f"{v}={seen.get(v, '')}" for v in _VARIABLES if seen.get(v)]
    lines.append(f"project of {cwd or Path.cwd()}: {_project_of(Path(cwd or Path.cwd()).resolve())}")
    current = subos / "current"
    lines.append(f"subos/current -> {os.path.realpath(current) if current.exists() or current.is_symlink() else '(none)'}")
    lines.append(f"subos: {sorted(p.name for p in subos.iterdir()) if subos.is_dir() else '(none)'}")
    for name in dict.fromkeys(n for n in ("default", os.environ.get("XLINGS_TEST_SUBOS", "")) if n):
        include = subos / name / "usr" / "include"
        count = len(list(include.iterdir())) if include.is_dir() else None
        stdio = include / "stdio.h"
        lines.append(f"subos/{name}/usr/include: "
                     + ("(none)" if count is None else f"{count} entries")
                     + ", stdio.h " + ("-> " + os.path.realpath(stdio) if stdio.is_symlink() or stdio.exists() else "missing")
                     + (" (dangling)" if stdio.is_symlink() and not stdio.exists() else ""))
        if count:
            lines.append("  " + " ".join(sorted(e.name for e in include.iterdir())[:60]))
        declaration = subos / name / "xlings.toml"
        if declaration.is_file():
            lines.append(f"subos/{name}/xlings.toml:\n" + declaration.read_text(encoding="utf-8", errors="replace")[:1500])
    lines += _glibc_facts(home)
    return "\n".join(lines)


def _glibc_facts(home: Path) -> list[str]:
    """Where glibc's headers stand: the payload, the assets the recipe declared, their activation."""
    import json
    lines = []
    for payload in sorted((home / "data" / "xpkgs").glob("*-x-glibc/*")):
        lines.append(f"glibc payload {payload.name}: include/stdio.h "
                     + ("present" if (payload / "include" / "stdio.h").is_file() else "missing"))
    try:
        versions = json.loads((home / "data" / "versions.json").read_text(encoding="utf-8")).get("versions", {})
        files = sorted(k for k in versions if k.startswith("glibc.files."))
        lines.append(f"glibc.files assets in versions.json: {len(files)}")
        workspace = json.loads((home / "subos" / "default" / ".xlings.json").read_text(encoding="utf-8")).get("workspace", {})
        active = [k for k in files if (workspace.get(k) or {}).get("active")]
        lines.append(f"  active in subos/default: {len(active)}; glibc: {workspace.get('glibc')}")
        if files:
            lines.append(f"  {files[0]}: {json.dumps(versions[files[0]])[:300]}")
    except (OSError, ValueError) as e:
        lines.append(f"glibc assets unreadable: {e}")
    return lines
