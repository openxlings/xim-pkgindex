-- Packages `mcpp pack` writes: a library's install and its place in an environment, and the run-time of images.
--
-- Loaded by package hooks via:
--     import("xim.pkgindex.library")
--
-- The entry `mcpp emit xpkg --package` writes for a library calls the first two, and the entry of a program made of
-- openkal images the third. What they do is stated by mcpp's SPEC-014 §8.1, since a published entry depends on it:
--
--     local legs = { ["linux-x86_64"] = "lib/x86_64-linux-gnu" }
--     function install() return library.install(legs) end
--     function config()  return library.config(legs) end
--
-- LEGS names the leg whose descriptions an environment of each system and architecture is shown. Everything else is
-- read from the package itself, `mcpp-package.json`: which files are images, what they need of the machine and which
-- interfaces they provide. A system without an entry installs the package and is shown no description, which holds
-- for a package of images: other build systems do not link them.

import("xim.libxpkg.fs")
import("xim.libxpkg.json")
import("xim.libxpkg.path")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.system")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.sysroot")
import("xim.pkgindex.winpath")

local library = {}

-- The standard library of images as a package of its own: the family `openkal-<arch>' of a home.
local RUN_TIME = "xim:libokrt"

local function facts(dir)
    return json.decode(fs.read(path.join(dir, "mcpp-package.json")))
end

-- The architecture of this environment by its canonical name, which the legs of a package and the directories of
-- images have on every system: `pkginfo.arch()' says `arm64' on macOS and Windows.
local function architecture()
    local arch = pkginfo.arch()
    return arch == "arm64" and "aarch64" or arch
end

local function leg_shown(legs)
    return legs[pkginfo.platform() .. "-" .. architecture()]
end

-- The leg of a package that holds images of this machine's architecture.
local function image_leg() return architecture() .. "-openkal" end

local function images_of(package)
    local out = {}
    for _, file in ipairs(package.files or {}) do
        if file.leg == image_leg() and file.path:match("%.okso$") then out[#out + 1] = file end
    end
    return out
end

-- Where a plugin lies in an environment's libraries, and the directory of the package it is: the plugins of
-- `acme::Filter' in `openkal/plugins/acme.Filter/', each in a directory of its own named after its package, which holds
-- what the plugin needs beside it. The package has the same tree below PLUGINS, for a library is registered by one name
-- in its package and in the environment.
local PLUGINS = "plugins"

local function plugins_of(package)
    local out, seen = {}, {}
    for _, image in ipairs(images_of(package)) do
        for _, interface in ipairs(image.provides or {}) do
            local dotted = interface:gsub("::", ".")
            if not seen[dotted] then
                seen[dotted] = true
                out[#out + 1] = { interface = dotted, from = path.directory(image.path),
                                  as = "openkal/plugins/" .. dotted .. "/" .. pkginfo.name() }
            end
        end
    end
    return out
end

local function takes_run_time(package)
    for _, dep in ipairs((package.deps or {})[image_leg()] or {}) do
        if dep:match("^[^@]+") == RUN_TIME then return true end
    end
    return false
end

-- TARGET as a link in FROM states it: relative within one tree, so that a home mounted elsewhere keeps its links.
local function from_there(from, target)
    local up, down = {}, {}
    for part in from:gmatch("[^/]+") do up[#up + 1] = part end
    for part in target:gmatch("[^/]+") do down[#down + 1] = part end
    local common = 0
    while common < #up and common < #down and up[common + 1] == down[common + 1] do common = common + 1 end
    if common == 0 then return target end
    return ("../"):rep(#up - common) .. table.concat(down, "/", common + 1)
end

-- A link at LINK to the directory TARGET: relative on Linux and macOS, a junction on Windows, where a symbolic link
-- asks for a privilege. Whether LINK is a directory afterwards.
local function link_directory(link, target)
    local parent = path.directory(link)
    fs.mkdir(parent)
    if pkginfo.platform() == "windows" then
        local root = winpath.native(os.getenv("SystemRoot") or "C:\\Windows"):gsub("\\+$", "")
        system.run({ root .. "\\System32\\cmd.exe", "/d", "/c", "mklink", "/J", winpath.native(link), winpath.native(target) })
        return fs.is_dir(link)
    end
    -- Where the store itself is a link, `..' leads elsewhere, and the link has to be absolute.
    for _, stated in ipairs({ from_there(parent, target), target }) do
        fs.remove(link)
        if pcall(fs.symlink, stated, link) and fs.is_dir(link) then return true end
    end
    return false
end

-- The run-time beside the images of DIR, as `lib/<arch>', where an image looks for what it needs; `${arch}' in DIR is
-- the architecture as images have it, so one entry serves every archive of a program. The link names the
-- home's own directory of the family where the client has one (xlings 2026.12.25.1): an update of the run-time is
-- then an update of every program that uses it, and no program is installed again. Where no link can be made (a
-- volume without them, a home of Windows made on another system) the package holds a copy of this release.
function library.run_time(dir)
    local arch = architecture()
    dir = dir:gsub("%${arch}", arch)
    local dep = pkginfo.resolved_dep(RUN_TIME)
    if not dep then
        error(string.format("%s: its images take %s from the machine, and `deps' does not name it", pkginfo.name(), RUN_TIME))
    end
    local own = path.join(dep.install_dir, "lib", arch)
    local family = dep.source == "scope" and (dep.libdirs or {})[1] or own
    if not fs.is_dir(own) then error(string.format("%s: %s has no run-time for %s", pkginfo.name(), RUN_TIME, arch)) end
    local link = path.join(pkginfo.install_dir(), dir, "lib", arch)
    if not link_directory(link, (family:gsub("\\", "/"))) then
        fs.remove(link)
        fs.copy(own, link)
    end
    return true
end

-- A `.pc' as `mcpp pack' writes it finds its package from the directory it lies in, which is another one through the
-- view of an environment. A description without that line is not one of `mcpp pack', and is refused before its paths
-- reach a compiler.
local function relocate_pkgconfig(dir)
    if not fs.is_dir(dir) then return end
    local prefix = "prefix=" .. pkginfo.install_dir():gsub("\\", "/")
    for _, name in ipairs(sysroot.entries(dir)) do
        local file = path.join(dir, name)
        local head, tail = ("\n" .. fs.read(file)):match("^(.-\n)prefix=%${pcfiledir}[/.]*(\r?\n.*)$")
        if not head then error(string.format("%s: %s does not begin its paths with prefix=${pcfiledir}", pkginfo.name(), file)) end
        fs.write(file, (head .. prefix .. tail):sub(2))
    end
end

local function land(legs)
    local dir = pkginfo.install_dir()
    -- The archive's one directory is named after the archive.
    local top = path.filename(pkginfo.install_file():gsub("\\", "/"))
    for _, suffix in ipairs({ ".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.zst", ".tar.bz2", ".tar", ".zip" }) do
        if top:sub(-#suffix) == suffix then top = top:sub(1, -#suffix - 1) break end
    end
    payload.unpack{ extracted = top, strip = 1 }
    payload.require{ "mcpp.toml", "mcpp-package.json" }

    local leg = leg_shown(legs)
    if leg then
        relocate_pkgconfig(path.join(dir, leg, "pkgconfig"))
        sysroot.relocate_cps(dir, path.join(leg, "cps"))
    end
    local package = facts(dir)
    if takes_run_time(package) then
        local done = {}
        for _, image in ipairs(images_of(package)) do
            local at = path.directory(image.path)
            if not done[at] then done[at] = library.run_time(at) end
        end
    end
    for _, plugin in ipairs(plugins_of(package)) do
        local from, to = path.join(dir, plugin.from), path.join(dir, PLUGINS, plugin.as)
        if not link_directory(to, from) then fs.copy(from, to) end
    end
end

-- The archive becomes the package. A package that cannot be placed leaves no directory, and the reason is the error.
function library.install(legs)
    local ok, why = pcall(land, legs)
    if not ok then
        fs.remove(pkginfo.install_dir())
        error(why, 0)
    end
    return true
end

-- What an environment sees of the package: the descriptions of its leg, and each plugin under its interface, in
-- `lib/openkal/plugins/<interface>/<package>/'.
function library.config(legs)
    local dir, name = pkginfo.install_dir(), pkginfo.name()
    local binding = name .. "@" .. pkginfo.version()
    -- A library has no program: its root is a group, and no command of that name enters the environment.
    xvm.add(name, { type = "group" })
    local leg = leg_shown(legs)
    if leg then
        sysroot.declare_pkgconfig(dir, path.join(leg, "pkgconfig"), binding)
        sysroot.declare_cps(dir, path.join(leg, "cps"), binding)
    end
    for _, plugin in ipairs(plugins_of(facts(dir))) do
        xvm.add(name .. "." .. plugin.interface,
                { type = "lib", bindir = path.join(dir, PLUGINS), filename = plugin.as, binding = binding })
    end
    return true
end

return library
