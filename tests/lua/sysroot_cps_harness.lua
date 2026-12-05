-- Drive the CPS helpers of libs/sysroot.lua in plain Lua, with the handful of
-- globals the libxpkg prelude provides.
--
--     lua5.4 sysroot_cps_harness.lua <sysroot.lua> relocate <install_dir> <src_rel>
--     lua5.4 sysroot_cps_harness.lua <sysroot.lua> declare <install_dir> <src_rel>
--
-- `relocate` runs relocate_cps and prints OK. `declare` runs declare_cps with a
-- client that records declared assets, and prints each as `<src> -> <dst>`.

local lib, mode, install_dir, src_rel = ...

path = {}
function path.join(...)
    local parts = {...}
    local out = parts[1] or ""
    for i = 2, #parts do
        if out:sub(-1) == "/" then out = out .. parts[i] else out = out .. "/" .. parts[i] end
    end
    return out
end
os.isfile = function(p) local f = io.open(p, "rb"); if f then f:close(); return true end; return false end
os.isdir = function(p) local ok = os.execute(string.format('test -d "%s"', p)); return ok == true or ok == 0 end
os.mkdir = function(p) os.execute(string.format('mkdir -p "%s"', p)) end
io.readfile = function(p) local f = io.open(p, "rb"); if not f then return nil end; local t = f:read("a"); f:close(); return t end
io.writefile = function(p, t) local f = assert(io.open(p, "wb")); f:write(t); f:close() end

local declared = {}
function import(name)
    local short = name:match("[^.]+$")
    if short == "xvm" then
        _G.xvm = { files = function(a) declared[#declared + 1] = a.src .. " -> " .. a.dst end }
    elseif short == "system" then
        _G.system = { subos_sysrootdir = function() return "/nonexistent" end, exec = function() end }
    elseif short == "fs" then
        _G.fs = {}
    elseif short == "pkginfo" then
        _G.pkginfo = {}
    end
end

local sysroot = dofile(lib)

if mode == "relocate" then
    sysroot.relocate_cps(install_dir, src_rel)
    print("OK")
elseif mode == "declare" then
    sysroot.declare_cps(install_dir, src_rel, "pkg@1.0")
    for _, d in ipairs(declared) do print(d) end
end
