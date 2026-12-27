-- Drive libs/library.lua over a real directory tree in plain Lua, with the parts of libxpkg it and the modules it
-- imports call. The modules of this index are the real ones.
--
--     lua5.4 library_harness.lua <libs> <case.lua> <hook> [argument]
--
-- CASE returns the install as a table: platform, arch, name, version, install_dir, install_file, deps (the resolver's
-- records) and legs. HOOK is `install`, `config` or `run_time` (ARGUMENT is its directory). Printed are the commands
-- run, the assets and names declared, and `OK` or `ERROR <why>`.

local libs, case_file, hook, argument = ...
local case = dofile(case_file)

local function quoted(p) return "'" .. tostring(p):gsub("'", "'\\''") .. "'" end
local function sh(...)
    local words = {}
    for i, w in ipairs({...}) do words[i] = i == 1 and w or quoted(w) end
    local ok = os.execute(table.concat(words, " ") .. " 2>/dev/null")
    return ok == true or ok == 0
end
local function must(ok, what) if not ok then error("harness: " .. what, 0) end return true end

path = {}
function path.join(first, ...)
    local out = first
    for _, part in ipairs({...}) do if part ~= "" then out = out:gsub("[/\\]+$", "") .. "/" .. part end end
    return out
end
function path.filename(p) return p:match("[^/\\]+$") or "" end
function path.directory(p) return p:match("^(.*)[/\\][^/\\]+$") or "" end

fs = {
    is_file = function(p) return sh("test -f", p) end,
    is_dir = function(p) return sh("test -d", p) end,
    mkdir = function(p) return must(sh("mkdir -p", p), "mkdir " .. p) end,
    remove = function(p) return must(sh("rm -rf", p), "remove " .. p) end,
    move = function(a, b) return must(sh("mv", a, b), "move " .. a) end,
    copy = function(a, b) return must(sh("cp -R", a, b), "copy " .. a) end,
    symlink = function(target, link) return must(sh("ln -s", target, link), "symlink " .. link) end,
    read = function(p) local f = assert(io.open(p, "rb")); local t = f:read("a"); f:close(); return t end,
    write = function(p, t) local f = assert(io.open(p, "wb")); f:write(t); f:close() end,
    list = function(p)
        local pipe, out = assert(io.popen("ls -1 " .. quoted(p))), {}
        for name in pipe:lines() do out[#out + 1] = { name = name } end
        pipe:close()
        return out
    end,
}
-- The texts of the tests hold no bracket in a string.
json = {
    decode = function(text)
        text = text:gsub("%[", "{"):gsub("%]", "}"):gsub('("[^"]*")%s*:', "[%1]="):gsub("null", "nil")
        return assert(load("return " .. text))()
    end,
}
pkginfo = {
    platform = function() return case.platform end,
    arch = function() return case.arch end,
    name = function() return case.name end,
    version = function() return case.version end,
    install_dir = function() return case.install_dir end,
    install_file = function() return case.install_file end,
    resolved_dep = function(name) return (case.deps or {})[name] end,
}
local function said(cmd) print("run " .. (type(cmd) == "table" and table.concat(cmd, " ") or cmd)) end
system = {
    run = function(cmd) said(cmd); return { ok = false, code = 127, out = "" } end,
    exec = function(cmd) said(cmd) end,
    subos_sysrootdir = function() return "/nonexistent" end,
}
log = { info = function() end, warn = function() end, error = function() end }
xvm = {
    add = function(name, opts)
        opts = opts or {}
        local of = opts.bindir and (": " .. path.join(opts.bindir, opts.filename) .. " (" .. tostring(opts.binding) .. ")")
        print((opts.type or "program") .. " " .. name .. (of or ""))
    end,
    files = function(a) print("asset " .. a.src .. " -> " .. a.dst .. " (" .. tostring(a.binding) .. ")") end,
}
function import(name)
    local own = name:match("^xim%.pkgindex%.(.+)$")
    if own then _G[own] = dofile(libs .. "/" .. own .. ".lua") end
end

import("xim.pkgindex.library")
local ok, why = pcall(function()
    if hook == "run_time" then return library.run_time(argument) end
    return library[hook](case.legs or {})
end)
print(ok and why == true and "OK" or "ERROR " .. tostring(why))
