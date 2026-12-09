-- Exercise graphics.wire_host_bridge -- and the config() that calls it -- in a
-- plain-Lua sandbox, the way libxpkg runs a hook: no xmake, only the globals
-- the prelude provides.
--
-- WHAT THIS IS DEFENDING
--
-- On WSL2 the Windows GPU is reached through two libraries this ecosystem
-- does not own, and the object that opens them is mesa's libgallium. Nothing
-- put the bridge on that object's search path, so GL rendered on llvmpipe
-- while the install banner said "the Windows GPU" unconditionally.
--
-- The wiring edits an ELF with patchelf and reads the edit back. Every way
-- that can go wrong silently has a case here:
--
--   * the tool did not run (patchelf printed nothing) -> `unverified`, never
--     `wired`: an absent observation is not a verdict
--   * the tool answered but did not write -> `broken runpath-not-set`
--   * the directory is already on the path -> no second `--add-rpath`
--     (measured: the flag is not idempotent)
--   * a library the driver opens is not in the directory -> `broken missing=`
--
-- and, at the recipe level (D12): a bridge that cannot be wired is an error
-- line and a truthful banner, not a failed config().
--
-- Fixtures are text, not ELF: the function reads `patchelf --print-rpath`
-- output, so a sidecar file `<lib>.rpath` stands in for the dynamic section.
-- Its ABSENCE is how "the tool printed nothing" is reproduced. A marker file
-- `<lib>.add-noop` makes the simulated `--add-rpath` answer without writing,
-- which is the case a trust-the-exit-status implementation would call wired.

local ROOT  = assert(os.getenv("FAKE_ROOT"), "FAKE_ROOT required")
local FIX   = assert(os.getenv("FIXTURE_DIR"), "FIXTURE_DIR required")

-- ── a real scratch filesystem, through the sandbox's vocabulary ─────────
local function sh(cmd)
    local p = io.popen(cmd)
    if not p then return "" end
    local out = p:read("*a") or ""
    p:close()
    return out
end

path = {}
function path.join(...)
    local parts = {...}
    local out = parts[1] or ""
    for i = 2, #parts do
        if out:sub(-1) == "/" then out = out .. parts[i]
        else out = out .. "/" .. parts[i] end
    end
    return out
end
function path.directory(p) return (p:gsub("/[^/]*$", "")) end
function path.filename(p) return (p:match("[^/]+$")) end

-- The recipe's sandboxed `os` table, as the prelude builds it: no getenv, no
-- files, no execute -- only what a hook is permitted. `exec` is the one this
-- wiring uses, and it is routed through the same fake tool as system.run so
-- that a command sent through either is recorded.
local OS_KEYS = { "isfile", "isdir", "dirs", "mkdir", "mv", "cp", "tryrm", "exec", "iorun" }
for _, k in ipairs(OS_KEYS) do _G.os[k] = nil end

-- ── the fake tools ──────────────────────────────────────────────────────
-- Every command the module or the recipe runs, in order, as
-- "<system.run|os.exec> <command>". (The module uses system.run only: a
-- released client's hook sandbox has no os.exec -- measured 2026-12-10.)
local calls = {}

local TOOL_BIN = FIX .. "/tool bin/patchelf"     -- a space, on purpose

local function fake_tool(via, cmd)
    table.insert(calls, via .. " " .. cmd)
    local target = cmd:match('"([^"]+)"')
    if cmd:match("^readelf %-d ") then
        local f = io.open(target .. ".readelf", "rb")
        if not f then return "" end
        local out = f:read("*a"); f:close(); return out
    end
    if cmd:match("^readlink %-f ") then
        return sh(string.format('readlink -f "%s"', target))
    end
    if cmd:match("^\"" .. TOOL_BIN:gsub("%p", "%%%0") .. "\" ") or cmd:match("^" .. TOOL_BIN:gsub("%p", "%%%0") .. " ") then
        -- `--add-rpath "<dir>" "<lib>"`: the lib is the SECOND quoted string.
        local dir, lib = cmd:match('%-%-add%-rpath "([^"]+)" "([^"]+)"')
        if dir then
            -- The simulated no-op: exit status 0, nothing written. A real
            -- patchelf that cannot write (read-only payload, full disk) is
            -- observable only through the read-back.
            local f = io.open(lib .. ".add-noop", "rb")
            if f then f:close(); return "" end
            local r = io.open(lib .. ".rpath", "rb")
            local cur = r and r:read("*a") or ""
            if r then r:close() end
            cur = cur:gsub("%s+$", "")
            local w = io.open(lib .. ".rpath", "wb")
            w:write(cur == "" and dir or cur .. ":" .. dir)
            w:close()
            return ""
        end
        if cmd:match("%-%-print%-rpath") then
            local f = io.open(target .. ".rpath", "rb")
            if not f then return "" end       -- the tool did not run
            local out = f:read("*a"); f:close(); return out
        end
    end
    return ""
end

system = { run = function(cmd) return { out = fake_tool("system.run", cmd) } end }
os.exec = function(cmd) fake_tool("os.exec", cmd) return 0 end

-- ── fs, over the scratch directory ──────────────────────────────────────
os.isfile = function(p)
    local f = io.open(p, "rb")
    if f then f:close(); return true end
    return false
end
os.isdir = function(p) return sh(string.format('test -d "%s" && echo y', p)):match("y") ~= nil end

fs = {}
fs.is_file = os.isfile
fs.is_dir  = os.isdir
function fs.read(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local out = f:read("*a"); f:close(); return out
end
function fs.write(p, content)
    local f = io.open(p, "wb")
    if not f then return false end
    f:write(content); f:close(); return true
end
function fs.mkdir(p) sh(string.format('mkdir -p "%s"', p)) end
function fs.remove(p) sh(string.format('rm -f "%s"', p)) end
function fs.symlink(target, link)
    sh(string.format('ln -sfn "%s" "%s"', target, link))
end
-- Same entry shape as the real one: { name, type = "dir" | "file", path }.
function fs.list(dir)
    local out = {}
    for typ, name in sh(string.format(
            'find "%s" -mindepth 1 -maxdepth 1 -printf "%%y|%%f\\n"', dir)):gmatch("(%a)|([^\n]+)") do
        table.insert(out, { type = typ == "d" and "dir" or "file", name = name,
                            path = path.join(dir, name) })
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- ── what the hook may ask about packages ────────────────────────────────
-- payload directories by package name; a name absent from the table, or
-- mapped to nil, is "not installed in this home".
local payload = {}
-- nil means patchelf cannot be resolved: the `no-patchelf` state.
local build_dep_answer

pkginfo = {}
function pkginfo.install_dir() return FIX .. "/graphics" end
function pkginfo.dep_install_dir(name)
    local d = payload[name]
    if not d or d == "" or not os.isdir(d) then return nil end
    return d
end
function pkginfo.build_dep(name, version)
    -- The real client in config(): no XLINGS_BUILDDEP_* environment, so the
    -- fallback scan needs the declared version. Measured 2026-12-10:
    -- ("xim:patchelf", "0.18.0") resolved; every name-only form returned nil.
    if version ~= "0.18.0" then return nil end
    if name ~= "xim:patchelf" and name ~= "patchelf" then return nil end
    if not build_dep_answer then return nil end
    return { bin = path.directory(TOOL_BIN) }
end

local INFO, WARN, ERR = {}, {}, {}
log = {
    info  = function(fmt, ...) table.insert(INFO, string.format(fmt, ...)) end,
    warn  = function(fmt, ...) table.insert(WARN, string.format(fmt, ...)) end,
    error = function(fmt, ...) table.insert(ERR, string.format(fmt, ...)) end,
}
xvm = { add = function() end, remove = function() end }

-- `import` is a libxpkg-sandbox global. Every module it pulls in here is
-- provided above as a real-enough table, so it answers with the globals.
function import(_) end

-- Global, as the recipe sees it: it is the module `import` hands a hook.
graphics = dofile(ROOT .. "/libs/graphics.lua")
assert(type(graphics) == "table", "libs/graphics.lua must return its module table")

-- ── assertions ──────────────────────────────────────────────────────────
local failures = 0
local function check(name, got, want)
    if got ~= want then
        failures = failures + 1
        print(string.format("FAIL %-46s got=%s want=%s",
                            name, tostring(got), tostring(want)))
    else
        print(string.format("ok   %-46s %s", name, tostring(got)))
    end
end
local function count_calls(pattern)
    local n = 0
    for _, c in ipairs(calls) do if c:find(pattern, 1, true) then n = n + 1 end end
    return n
end
local function rpath_of(lib)
    local f = io.open(lib .. ".rpath", "rb")
    if not f then return "" end
    local out = f:read("*a"); f:close()
    return (out:gsub("%s+$", ""))
end
local function put(p, content)
    fs.mkdir(path.directory(p))
    local f = assert(io.open(p, "wb"))
    f:write(content); f:close()
end

local MESA  = FIX .. "/mesa payload"       -- a space, on purpose
local BRIDGE = FIX .. "/wsl bridge"
local LIBDIR = BRIDGE .. "/lib"
local GALLIUM = MESA .. "/lib/libgallium-25.0.7.so"

-- Build one home's worth of payloads. `host` is the sentinel's answer, nil
-- for "no marker file"; `rpath` is what `--print-rpath` answers first, nil
-- for "the tool printed nothing".
local function build(home)
    sh(string.format('rm -rf "%s/xpkgs" && mkdir -p "%s/xpkgs"', FIX, FIX))
    -- `xpkgs` in the path: the recipe's vendor probe calls a library that
    -- resolves inside the store "ours" (`native`) by that name.
    local X = FIX .. "/xpkgs/fixtures"
    MESA, BRIDGE, GALLIUM = X .. "/mesa payload", X .. "/wsl bridge", nil
    GALLIUM = MESA .. "/lib/libgallium-25.0.7.so"
    LIBDIR = BRIDGE .. "/lib"
    TOOL_BIN = X .. "/tool bin/patchelf"
    payload, build_dep_answer = {}, nil
    calls, INFO, WARN, ERR = {}, {}, {}, {}

    put(X .. "/glvnd/lib/libGLX.so.0", "")
    payload["xim:libglvnd"] = X .. "/glvnd"
    if home.with_mesa ~= false then
        -- mesa's own vendor: our build, so config() records it `native`.
        put(MESA .. "/lib/libGLX_mesa.so.0", "")
        put(MESA .. "/lib/libGLX_mesa.so.0.readelf",
            " 0x0000000000000001 (NEEDED) Shared library: [libc.so.6]\n")
        if home.with_gallium ~= false then put(GALLIUM, "") end
        -- a function, because the path names this home's directories
        if home.rpath then put(GALLIUM .. ".rpath", type(home.rpath) == "function" and home.rpath() or home.rpath) end
        payload["xim:mesa"] = MESA
    end
    if home.noop then put(GALLIUM .. ".add-noop", "") end
    put(BRIDGE .. "/lib/libd3d12.so", "")
    if not home.no_dxcore then put(BRIDGE .. "/lib/libdxcore.so", "") end
    if home.host then put(BRIDGE .. "/.wsl-host", home.host) end
    payload["xim:wsl-gl-host-link"] = BRIDGE
    build_dep_answer = not home.no_patchelf
    put(X .. "/tool bin/patchelf", "")
end

local function wire()
    -- What the recipe passes: the build dependency it declared, with the
    -- declared version (see pkgs/g/graphics.lua).
    return graphics.wire_host_bridge{ bridge = BRIDGE, caller_dir = MESA,
        patchelf = pkginfo.build_dep("xim:patchelf", "0.18.0") }
end

-- ── the function ────────────────────────────────────────────────────────
print("-- graphics.wire_host_bridge")

-- 1. Not WSL2: the sentinel said `no`. Nothing is touched -- not even a read.
build{ host = "no\n" }
local line, v = wire()
check("host=no -> state", v.state, "absent")
check("host=no -> line", line, "bridge=wsl-gl-host-link state=absent payload=" .. MESA)
check("host=no -> no tool ran", #calls, 0)

-- 2. No marker at all (an older sentinel payload): still absent, still quiet.
build{}
line, v = wire()
check("no marker -> state", v.state, "absent")
check("no marker -> no tool ran", #calls, 0)

-- 3. The first line decides; a `yes` further down does not.
build{ host = "no\nyes\n" }
_, v = wire()
check("first line `no` -> state", v.state, "absent")
check("first line `no` -> no tool ran", #calls, 0)

-- 4. WSL2, but this mesa has no libgallium to patch.
build{ host = "yes\n", with_gallium = false }
line, v = wire()
check("no libgallium -> state", v.state, "unverified")
check("no libgallium -> reason", v.reason, "no-caller")
check("no libgallium -> payload last", line, "bridge=wsl-gl-host-link state=unverified reason=no-caller payload=" .. MESA)
check("no libgallium -> no patchelf call", count_calls("patchelf"), 0)

-- 5. patchelf cannot be resolved as a build dependency.
build{ host = "yes\n", no_patchelf = true }
line, v = wire()
check("no patchelf -> state", v.state, "unverified")
check("no patchelf -> reason", v.reason, "no-patchelf")
check("no patchelf -> line", line, "bridge=wsl-gl-host-link state=unverified reason=no-patchelf payload=" .. MESA)
check("no patchelf -> no patchelf call", count_calls("patchelf"), 0)

-- 6. The healthy case: one entry added, read back, both libraries present.
build{ host = "yes\n", rpath = "$ORIGIN\n" }
line, v = wire()
check("fresh -> state", v.state, "wired")
check("fresh -> line", line, "bridge=wsl-gl-host-link state=wired payload=" .. MESA)
check("fresh -> one --add-rpath", count_calls("--add-rpath"), 1)
check("fresh -> add went through system.run", count_calls("system.run \"" .. TOOL_BIN .. "\" --add-rpath"), 1)
check("fresh -> no --force-rpath", count_calls("--force-rpath"), 0)
check("fresh -> RUNPATH kept, entry appended", rpath_of(GALLIUM), "$ORIGIN:" .. LIBDIR)

-- 7. Running it again adds nothing. Measured: `--add-rpath` is not idempotent.
line, v = wire()
check("again -> state", v.state, "wired")
check("again -> still one --add-rpath", count_calls("--add-rpath"), 1)
check("again -> entry exactly once", rpath_of(GALLIUM), "$ORIGIN:" .. LIBDIR)

-- 8. Already on the path with other entries around it: still no second add.
build{ host = "yes\n", rpath = "/a:$ORIGIN:" .. LIBDIR .. ":/b\n" }
_, v = wire()
check("entry present elsewhere -> state", v.state, "wired")
check("entry present elsewhere -> no add", count_calls("--add-rpath"), 0)

-- 9. patchelf answered 0 and wrote nothing. The exit status would have
--    called this wired; the read-back does not.
build{ host = "yes\n", rpath = "$ORIGIN\n", noop = true }
line, v = wire()
check("add was a no-op -> state", v.state, "broken")
check("add was a no-op -> reason", v.reason, "runpath-not-set")
check("add was a no-op -> line", line, "bridge=wsl-gl-host-link state=broken reason=runpath-not-set payload=" .. MESA)

-- 10. patchelf printed nothing on the first read. The tool did not run, and
--     that is `unverified` -- the one state that may never be `wired`.
build{ host = "yes\n" }
line, v = wire()
check("tool printed nothing -> state", v.state, "unverified")
check("tool printed nothing -> reason", v.reason, "tool-did-not-run")
check("tool printed nothing -> line", line, "bridge=wsl-gl-host-link state=unverified reason=tool-did-not-run payload=" .. MESA)
check("tool printed nothing -> nothing added", count_calls("--add-rpath"), 0)

-- 11. An entry that is there twice is not "on the path once": an earlier run
--     appended to a path that already had it.
build{ host = "yes\n", rpath = function() return LIBDIR .. ":" .. LIBDIR .. "\n" end }
line, v = wire()
check("entry twice -> state", v.state, "broken")
check("entry twice -> reason", v.reason, "runpath-not-set")
check("entry twice -> no add", count_calls("--add-rpath"), 0)

-- 12. On the path, but a library the driver opens is not in the directory.
build{ host = "yes\n", rpath = "$ORIGIN\n", no_dxcore = true }
line, v = wire()
check("no libdxcore -> state", v.state, "broken")
check("no libdxcore -> missing", v.missing, "libdxcore.so")
check("no libdxcore -> line", line, "bridge=wsl-gl-host-link state=broken missing=libdxcore.so payload=" .. MESA)

-- 13. `payload=` is last and takes the whole rest: the caller dir has a space.
build{ host = "yes\n", rpath = "$ORIGIN\n" }
line = wire()
local head, tail = line:match("^(bridge=wsl%-gl%-host%-link .-) payload=(.+)$")
check("payload last -> head", head, "bridge=wsl-gl-host-link state=wired")
check("payload last -> whole rest, space kept", tail, MESA)
check("payload last -> no field after it", tail:find(" payload=", 1, true), nil)

-- 14. Every state's line: one record line, payload last, no reason on a pass.
build{ host = "yes\n", rpath = "$ORIGIN\n" }
local _, w = wire()
check("wired carries no reason", w.reason, nil)
check("wired carries nothing missing", w.missing, nil)

-- ── the recipe ──────────────────────────────────────────────────────────
print("-- pkgs/g/graphics.lua config()")

local RECORD = FIX .. "/xpkgs/fixtures/glvnd/lib/glx-vendor/.wiring"
local function configure()
    package = nil
    dofile(ROOT .. "/pkgs/g/graphics.lua")
    assert(type(package) == "table" and type(config) == "function", "recipe did not load")
    return config()
end
local function join(t) return table.concat(t, "\n") end
local function record() return fs.read(RECORD) or "" end
local function banner_says_gpu()
    for _, l in ipairs(INFO) do if l:find("GL renders on the Windows GPU", 1, true) then return true end end
    return false
end
local function banner_says_cairo()
    for _, l in ipairs(INFO) do if l:find("GTK renders with Cairo", 1, true) then return true end end
    return false
end

-- A. Not WSL2: absent, no error, no patchelf, the line is in the record.
build{ host = "no\n" }
check("config, not WSL2 -> returns", configure(), true)
check("config, not WSL2 -> no error", #ERR, 0)
check("config, not WSL2 -> banner does not claim the GPU", banner_says_gpu(), false)
check("config, not WSL2 -> no patchelf call", count_calls("patchelf"), 0)
check("config, not WSL2 -> record has the bridge line",
      record():find("\nbridge=wsl-gl-host-link state=absent payload=" .. MESA .. "\n", 1, true) ~= nil, true)

-- B. WSL2, wired: the banner may say the GPU, and nothing is an error.
build{ host = "yes\n", rpath = "$ORIGIN\n" }
check("config, wired -> returns", configure(), true)
check("config, wired -> no error", #ERR, 0)
check("config, wired -> banner claims the GPU", banner_says_gpu(), true)
check("config, wired -> no Cairo sentence", banner_says_cairo(), false)
local rec = record()
check("config, wired -> dispatch is the first line", rec:match("^([^\n]*)"), "dispatch=" .. FIX .. "/xpkgs/fixtures/glvnd")
check("config, wired -> record has the bridge line",
      rec:find("\nbridge=wsl-gl-host-link state=wired payload=" .. MESA .. "\n", 1, true) ~= nil, true)
check("config, wired -> one record line only", select(2, rec:gsub("\nbridge=", "")), 1)
check("config, wired -> vendor lines still recorded", rec:find("vendor=libGLX_mesa.so.0 state=native", 1, true) ~= nil, true)

-- C. WSL2, broken: NOT a failed config (D12) -- an error line and a banner
--    that says what is actually true.
build{ host = "yes\n", rpath = "$ORIGIN\n", noop = true }
check("config, broken -> returns", configure(), true)
check("config, broken -> one error line", #ERR, 1)
check("config, broken -> error names the state", ERR[1]:find("state=broken", 1, true) ~= nil, true)
check("config, broken -> error names the reason", ERR[1]:find("reason=runpath-not-set", 1, true) ~= nil, true)
check("config, broken -> error names the fallback", ERR[1]:find("Cairo", 1, true) ~= nil, true)
check("config, broken -> banner does not claim the GPU", banner_says_gpu(), false)
check("config, broken -> banner says Cairo", banner_says_cairo(), true)
check("config, broken -> banner names the state", join(INFO):find("state=broken", 1, true) ~= nil, true)
check("config, broken -> record says broken",
      record():find("\nbridge=wsl-gl-host-link state=broken reason=runpath-not-set payload=" .. MESA .. "\n", 1, true) ~= nil, true)

-- D. WSL2, unverified: patchelf cannot be resolved.
build{ host = "yes\n", no_patchelf = true }
check("config, unverified -> returns", configure(), true)
check("config, unverified -> one error line", #ERR, 1)
check("config, unverified -> error names the state", ERR[1]:find("state=unverified", 1, true) ~= nil, true)
check("config, unverified -> error names the reason", ERR[1]:find("reason=no-patchelf", 1, true) ~= nil, true)
check("config, unverified -> banner does not claim the GPU", banner_says_gpu(), false)
check("config, unverified -> banner says Cairo", banner_says_cairo(), true)

-- E. WSL2, broken because a library is missing: the error names it.
build{ host = "yes\n", rpath = "$ORIGIN\n", no_dxcore = true }
check("config, missing lib -> returns", configure(), true)
check("config, missing lib -> error names the state", ERR[1]:find("state=broken", 1, true) ~= nil, true)
check("config, missing lib -> error names the library", ERR[1]:find("missing=libdxcore.so", 1, true) ~= nil, true)
check("config, missing lib -> banner does not claim the GPU", banner_says_gpu(), false)

-- F. WSL2 but no mesa payload: no line to write (no path to record), and
--    the banner still does not claim the GPU.
build{ host = "yes\n", with_mesa = false }
check("config, no mesa -> returns", configure(), true)
check("config, no mesa -> no bridge line", record():find("bridge=", 1, true), nil)
check("config, no mesa -> banner does not claim the GPU", banner_says_gpu(), false)

-- G. What DOES fail config(): no dispatch payload to register a vendor in.
build{ host = "yes\n", rpath = "$ORIGIN\n" }
payload["xim:libglvnd"] = nil
check("config, no glvnd -> returns", configure(), false)
check("config, no glvnd -> nothing patched", count_calls("--add-rpath"), 0)

-- H. A host without the sentinel payload at all: no line, no error.
build{ host = "no\n" }
payload["xim:wsl-gl-host-link"] = nil
check("config, no sentinel -> returns", configure(), true)
check("config, no sentinel -> no bridge line", record():find("bridge=", 1, true), nil)
check("config, no sentinel -> no error", #ERR, 0)

if failures > 0 then
    print(string.format("%d case(s) failed", failures))
    os.exit(1)
end
print("all cases passed")
