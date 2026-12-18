-- Run gcc.lua's __rewrite_specs_linux() against a synthetic gcc, in plain Lua.
--
--     lua5.4 gcc_specs_rewrite_harness.lua <recipe.lua> <install_dir> <specs_dir|-> <bindir>
--
-- <install_dir>/bin/gcc is a script the caller wrote: it answers -dumpspecs and
-- -print-libgcc-file-name as gcc does. <specs_dir> is where the payload of
-- gcc-specs-config is (the index's own pkgs/g holds its file), `-` for none.
--
-- The recipe runs as a hook of spec 1 does: its global table is its own `_G`,
-- `import` binds a module by its last component in that table, and the
-- compatibility names the script reads (`cprint`, `path`, `io.writefile`,
-- `string.replace`) are there. What compiles and runs a program
-- (__specs_interp_exists) answers from the specs file this run wrote.
--
-- Prints `INFO`/`WARN`/`ERROR <message>` for each log call, `EXEC <argv>` for
-- each command the recipe runs through the index's shell lib, then
-- `REWRITE <result>` (or `REWRITE ERROR <message>` if it raised).

local recipe, install_dir, specs_dir, bindir = ...
assert(recipe and install_dir and specs_dir and bindir,
       "usage: lua gcc_specs_rewrite_harness.lua <recipe.lua> <install_dir> <specs_dir|-> <bindir>")
if specs_dir == "-" then specs_dir = nil end

function string.trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
-- The compatibility layer's string.replace: every `old`, plain with { plain = true }.
function string.replace(s, old, new, opt)
    local out, start = {}, 1
    local plain = opt and opt.plain
    while true do
        local i, j = s:find(old, start, plain)
        if not i then break end
        out[#out + 1] = s:sub(start, i - 1)
        out[#out + 1] = new
        start = j + 1
    end
    out[#out + 1] = s:sub(start)
    return table.concat(out)
end

local function isfile(p)
    local f = io.open(p, "rb")
    if f then f:close() return true end
    return false
end
local function readfile(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local s = f:read("a")
    f:close()
    return s
end
local function writefile(p, s)
    local f = assert(io.open(p, "wb"))
    f:write(s)
    f:close()
end

local log = {
    debug = function() end,
    info = function(fmt, ...) print("INFO " .. string.format(fmt, ...)) end,
    warn = function(fmt, ...) print("WARN " .. string.format(fmt, ...)) end,
    error = function(fmt, ...) print("ERROR " .. string.format(fmt, ...)) end,
}
local modules = {
    ["xim.libxpkg.pkginfo"] = {
        install_dir = function() return install_dir end,
        version = function() return "16.1.0" end,
        dep_install_dir = function(name)
            if name == "xim:gcc-specs-config" then return specs_dir end
            return nil
        end,
    },
    ["xim.libxpkg.log"] = log,
    ["xim.libxpkg.system"] = {
        bindir = function() return bindir end,
        subos_sysrootdir = function() return "/subos-sysroot" end,
    },
    ["xim.libxpkg.xvm"] = {},
    ["xim.libxpkg.pkgmanager"] = {},
    -- libxpkg's utils.input_args_process: `--key value` and `--key=value` of the keys given.
    ["xim.libxpkg.utils"] = {
        input_args_process = function(keys, args)
            local result, i = {}, 1
            while i <= #args do
                local k, v = args[i]:match("^(%-%-[%w%-]+)=(.+)$")
                if k and keys[k] ~= nil then
                    result[k] = v
                    i = i + 1
                elseif args[i]:match("^%-%-") and keys[args[i]] ~= nil and i < #args then
                    result[args[i]] = args[i + 1]
                    i = i + 2
                else
                    i = i + 1
                end
            end
            return true, result
        end,
    },
    ["xim.pkgindex.shell"] = {
        exec = function(argv) print("EXEC " .. table.concat(argv, " ")) end,
    },
}

local env = setmetatable({}, { __index = _G })
env._G = env
env.import = function(name)
    local mod = modules[name] or {}
    env[name:match("([^.]+)$")] = mod
    return mod
end
env.cprint = function(fmt, ...)
    local ok, msg = pcall(string.format, (fmt:gsub("%${%w+}", "")), ...)
    print("CPRINT " .. (ok and msg or fmt))
end
env.os = setmetatable({
    host = function() return "linux" end,
    isfile = isfile,
    iorun = function(cmd)
        local f = io.popen(cmd .. " 2>/dev/null")
        local out = f and f:read("a") or ""
        if f then f:close() end
        return out
    end,
}, { __index = os })
env.io = setmetatable({ writefile = writefile, readfile = readfile }, { __index = io })
env.path = {
    join = function(...) return table.concat({ ... }, "/") end,
    directory = function(p) return p:match("(.*)/") or "." end,
    filename = function(p) return p:match("([^/]+)$") or p end,
}

local chunk = assert(loadfile(recipe, "t", env))
chunk()

local gcc_bin = install_dir .. "/bin/gcc"
local specs_file = install_dir .. "/lib/gcc/x86_64-linux-gnu/16.1.0/specs"
-- A payload this home wrote: its specs are its own to rewrite.
env.__specs_file = function() return nil end
env.__writable = function() return true end
env.__link_entry = function() return false end
-- What a program built by this gcc would show: the interpreter its specs name.
env.__specs_interp_exists = function(_, dynamic_linker)
    local specs = readfile(specs_file)
    if specs and specs:find(dynamic_linker, 1, true) then return true end
    return false, "the specs do not name " .. dynamic_linker
end

local ok, result = pcall(env.__rewrite_specs_linux, "/payload/glibc/lib64", "/payload/glibc/lib64/ld-linux-x86-64.so.2")
if ok then
    print("REWRITE " .. tostring(result))
else
    print("REWRITE ERROR " .. tostring(result))
end
