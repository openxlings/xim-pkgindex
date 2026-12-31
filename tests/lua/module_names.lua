-- The test harnesses mock the names of spec 1 (os.isfile, os.tryrm, os.iorun,
-- io.readfile, os.host, ...); libs/ and the recipes of spec 3 call the
-- modules' names (fs.is_file, fs.remove, system.exec, fs.read,
-- pkginfo.platform, ...). Once a harness loads a file of libs/ or pkgs/, each module name
-- it did not mock itself is answered by the spec 1 name it did mock, looked up
-- at the call. Loaded for every Lua the tests start (LUA_INIT, conftest.py).
--
-- What a hook asks the host for and spec 1 had no name for (a file's mode, an
-- archive, a link) is answered by the command line it stood for, given to the
-- harness's system.exec or os.exec: a harness that records commands sees it.
-- A harness that makes `system` when it is imported makes it here: the recipe has
-- no need of it any more.
local mocked = {}
local function asked(command)
    if not mocked.system and not rawget(os, "exec") and type(import) == "function" then pcall(import, "xim.libxpkg.system") end
    return system.exec(command)
end

local function unpacking(archive, dir, opt)
    local strip = type(opt) == "table" and opt.strip and ("--strip-components=" .. opt.strip .. " ") or ""
    if archive:match("%.zip$") and strip == "" then return string.format('unzip -q -o "%s" -d "%s"', archive, dir) end
    local how = archive:match("%.t?a?r?%.?gz$") and "z" or archive:match("%.tar%.bz2$") and "j" or archive:match("%.tar%.xz$") and "J" or ""
    return string.format('tar -x%sf "%s" %s-C "%s"', how, archive, strip, dir)
end

local bridge = {
    fs = {
        is_file = function(p) return os.isfile(p) end,
        is_dir  = function(p) return os.isdir(p) end,
        exists  = function(p) return os.exists(p) end,
        mkdir   = function(p)
            local mk = rawget(fs, "mkdir_p") or os.mkdir
            return mk(p)
        end,
        remove  = function(p) return os.tryrm(p) end,
        move    = function(a, b) return os.mv(a, b) end,
        copy    = function(a, b, o) return os.cp(a, b, o) end,
        read    = function(p) return io.readfile(p) end,
        write   = function(p, s) return io.writefile(p, s) end,
        chmod   = function(p, mode) return asked(string.format('chmod %s "%s"', mode, p)) end,
        extract = function(archive, dir, opt) return asked(unpacking(archive, dir, opt)) end,
        symlink = function(target, link) return asked(string.format('ln -sfn "%s" "%s"', target, link)) end,
    },
    system = {
        exec = function(cmd, opt)
            if type(opt) == "table" and opt.capture then return os.iorun(cmd) end
            return os.exec(cmd)
        end,
        run = function(cmd) return os.iorun(cmd) end,
    },
    pkginfo = {
        platform = function() return os.host() end,
        arch     = function() return os.arch() end,
    },
}

local function attach(name, t)
    if type(t) ~= "table" or getmetatable(t) then return end
    setmetatable(t, { __index = bridge[name] })
end

-- The mocked tables are kept beside _G rather than in it, so that every
-- assignment of one -- a harness may set `pkginfo` again for a second case --
-- passes through here and gets the module names.
local armed = false
local function arm()
    if armed then return end
    armed = true
    for name in pairs(bridge) do
        local t = rawget(_G, name)
        if t ~= nil then
            attach(name, t)
            mocked[name] = t
            rawset(_G, name, nil)
        end
    end
    setmetatable(_G, {
        __index = function(_, k)
            if bridge[k] then return mocked[k] or bridge[k] end
        end,
        __newindex = function(g, k, v)
            if bridge[k] then
                attach(k, v)
                mocked[k] = v
            else
                rawset(g, k, v)
            end
        end,
    })
end

for _, name in ipairs({ "loadfile", "dofile" }) do
    local original = _G[name]
    _G[name] = function(file, ...)
        if type(file) == "string" and (file:match("libs/[^/]+%.lua$") or file:match("pkgs/.+%.lua$")) then arm() end
        return original(file, ...)
    end
end
