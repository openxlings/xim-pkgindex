package = {
    spec = "1",

    name = "jinja2",
    description = "Jinja2 for build tools that need it: a Python environment holding Jinja2 and MarkupSafe",
    homepage = "https://jinja.palletsprojects.com",
    maintainers = {"Pallets"},
    licenses = {"BSD-3-Clause"},
    repo = "https://github.com/pallets/jinja",
    docs = "https://jinja.palletsprojects.com",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"python", "build"},
    keywords = {"jinja2", "markupsafe", "meson", "template"},

    xpm = {
        linux = {
            -- A pin, not a floor: the MarkupSafe wheels below are built for
            -- CPython 3.13.
            deps = {"xim:python@3.13.12"},
            ["latest"] = { ref = "3.1.6" },
            ["3.1.6"] = {
                url = {
                    GLOBAL = "https://files.pythonhosted.org/packages/62/a1/3d680cbfd5f4b8f15abc1d571870c5fc3e594bb582bc3b64ea099db13e56/jinja2-3.1.6-py3-none-any.whl",
                    CN     = "https://gitcode.com/xlings-res-1/jinja2/releases/download/3.1.6/jinja2-3.1.6-py3-none-any.whl",
                },
                sha256 = {
                    x86_64 = "85ece4451f492d0c13c5dd7c13a64681a86afae63a5f347908daf103ce6d2f67",
                    aarch64 = "85ece4451f492d0c13c5dd7c13a64681a86afae63a5f347908daf103ce6d2f67",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.system")

-- Jinja2's one dependency, held to these two files: pip refuses any other.
local MARKUPSAFE = "markupsafe==3.0.3"
    .. " --hash=sha256:ccfcd093f13f0f0b7fdd0f198b90053bf7b2f02a3927a30e63f3ccc9df56b676"
    .. " --hash=sha256:133a43e73a802c5562be9bbcd03d090aa5a1fe899db609c29e8c8d815c5f6de6\n"

function install()
    local dir = pkginfo.install_dir()
    os.tryrm(dir)

    system.exec(string.format([[python3 -m venv "%s"]], dir))
    local python = path.join(dir, "bin", "python")
    local requirements = path.join(dir, "requirements.txt")
    io.writefile(requirements, MARKUPSAFE)
    system.exec(string.format(
        [["%s" -m pip install --require-hashes --no-deps -r "%s"]], python, requirements))
    -- xlings has checked the wheel against the sha256 above.
    system.exec(string.format(
        [["%s" -m pip install --no-deps "%s"]], python, pkginfo.install_file()))
    return true
end

function config()
    -- No command of its own: a consumer runs <install dir>/bin/python. The
    -- group entry lets `xlings remove jinja2` find the package.
    xvm.add("jinja2", { type = "group" })
    return true
end

function uninstall()
    xvm.remove("jinja2")
    return true
end
