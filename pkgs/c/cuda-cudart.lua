-- cuda-cudart — the NVIDIA CUDA redistributable component `cuda_cudart`.
--
-- WHY ONE PACKAGE PER UPSTREAM COMPONENT
--
-- NVIDIA publishes the toolkit as independently versioned components with a
-- machine-readable manifest (redistrib_<release>.json) carrying each one's
-- URL, size and SHA-256. Mirroring that split means a consumer installs what
-- it uses: a build that only compiles device code takes nvcc and its back end,
-- and does not take a 336 MB profiler.
--
-- WHY NO CROSS-COMPONENT `deps`
--
-- The set a working nvcc needs is not the same across releases. In the 12.x
-- line `cuda_nvcc` carries its own NVVM back end; in 13.x that became a
-- separate `libnvvm`, alongside `cuda_crt`, `libnvptxcompiler` and
-- `cuda_culibos`. `xpm.<platform>.deps` is declared per platform and cannot
-- vary per version, so encoding either shape here would be wrong for the other
-- line.
--
-- The closure is therefore discovered rather than declared: `nvcc --dryrun`
-- states the stages it will invoke and the search path it will use, and mcpp
-- reads that plan and reports the first stage that does not resolve, naming
-- the component to install. Knowledge of the vendor's component layout belongs
-- to the rule package that drives nvcc, not to this recipe.
--
-- VERSION
--
-- The version is upstream's, verbatim from the manifest's `version` field.
-- Two release lines are carried on purpose: the CUDA runtime a binary is built
-- against must not be newer than the host driver, and the driver is the one
-- component that cannot be redistributed. A machine whose driver reports CUDA
-- 12.4 builds against the 12.x line; 13.x requires a newer driver.
--
-- LICENCE
--
-- Upstream states `CUDA Toolkit` for this component. The URL below points at
-- NVIDIA's own distribution host, so nothing is re-hosted here.
package = {
    -- THE WINDOWS SECTION CARRIES THE 12.x LINE ONLY, AND THAT IS A DECISION
    -- ABOUT THE RELEASE LINE RATHER THAN ABOUT THIS COMPONENT.
    --
    -- These components are versioned together upstream, and a consumer chooses
    -- a line rather than a component: nvcc 12.9 with cudart 13.3 is not a
    -- pairing NVIDIA publishes or supports. On the 13.x line `cuda_nvcc` no
    -- longer contains its own back end -- `nvvm/` and `crt/` were split into
    -- four separately published components, which this index reunites with
    -- symlinks, and `ln` is not a command on Windows. Until that reunification
    -- has a Windows form, 13.x cannot be published there; and publishing 13.x
    -- for the components that individually could would offer a Windows
    -- `latest` that pairs with an nvcc which does not exist on that host.
    --
    -- Declared rather than left to be read off the file, so this is visibly a
    -- decision and not a bump that landed in one section and was forgotten in
    -- the other.
    platform_versions_diverge = true,
    spec = "1",

    name = "cuda-cudart",
    description = "CUDA cuda_cudart: the CUDA runtime library and its headers",

    maintainers = {"NVIDIA"},
    licenses = {"CUDA Toolkit"},
    repo = "https://developer.download.nvidia.com/compute/cuda/redist",
    docs = "https://docs.nvidia.com/cuda",

    type = "package",
    archs = {"x86_64", "aarch64"},
    status = "stable",
    categories = {"compiler", "gpu", "nvidia", "cuda"},
    keywords = {"cuda", "nvidia", "gpu", "cuda_cudart"},

    xvm_enable = true,

    xpm = {
        linux = {
            -- `sbsa` is upstream's name for 64-bit Arm servers; xlings spells
            -- the same architecture `aarch64`. The alias absorbs the
            -- difference rather than a second source line.
            source = "https://developer.download.nvidia.com/compute/cuda/redist/"
                  .. "cuda_cudart/linux-${arch_alias}/"
                  .. "cuda_cudart-linux-${arch_alias}-${version}-archive.tar.xz",
            -- libcudart.so and its siblings name libgcc_s.so.1 (some libstdc++.so.6 too) in DT_NEEDED
            -- (readelf, the x86_64 archive of the newest version). A toolchain whose runtime is not
            -- GCC's supplies neither, so the package declares the GCC runtime itself and the
            -- seal's DT_RUNPATH reaches it.
            deps = { "xim:gcc-runtime" },
            ["latest"] = { ref = "13.3.29" },
            ["13.3.29"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "sbsa" },
                -- 1: the archive unchanged; the GCC runtime is declared (deps above).
                revision = 1,
                floor = 1,
                sha256 = {
                    aarch64  = "0cdd73d11885062daf3aa98ad4d7b8bd84f89b398be11f7054edea9ed31f597d",
                    x86_64   = "1e59c4888267d27ba1a9bd0f3669a6439db1334a96e754cd9013c7c73e18dc9d",
                },
            },
            ["12.9.79"] = {
                arch_alias = { x86_64 = "x86_64", aarch64 = "sbsa" },
                -- 1: the archive unchanged; the GCC runtime is declared (deps above).
                revision = 1,
                floor = 1,
                sha256 = {
                    aarch64  = "8b422a3b2cb8452cb678181b0bf9d7aa7342df168b5319c5488ae3b8514101fc",
                    x86_64   = "1f6ad42d4f530b24bfa35894ccf6b7209d2354f59101fd62ec4a6192a184ce99",
                },
            },
        },

        -- WINDOWS CARRIES THE 12.9 LINE ONLY, and the reason is the 13.x back
        -- end rather than the platform. Upstream split `nvvm/` and `crt/` out
        -- of `cuda_nvcc` on the 13.x line into four separate components, which
        -- this index installs as four more packages and then reunites; porting
        -- that here means Windows blocks for `libnvvm`, `cuda-crt`,
        -- `libnvptxcompiler` and `cuda-culibos` and a reunification nothing in
        -- CI can check on Windows yet. 12.9 keeps its back end inside the
        -- component, so it needs none of that.
        --
        -- `latest` therefore differs per platform. A consumer that pins -- which
        -- is what the rule packages do -- never sees it; one that does not gets
        -- the line this platform has been verified on.
        windows = {
            source = "https://developer.download.nvidia.com/compute/cuda/redist/"
                  .. "cuda_cudart/windows-x86_64/"
                  .. "cuda_cudart-windows-x86_64-${version}-archive.zip",
            ["latest"] = { ref = "12.9.79" },
            ["12.9.79"] = {
                sha256 = { x86_64 = "179e9c43b0735ffe67207b3da556eb5a0c50f3047961882b7657d3b822d34ef8" },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.libxpkg.log")

-- The archive unpacks to `cuda_cudart-linux-<arch>-<version>-archive/`.
-- Locate it by scanning rather than by rebuilding the name: a re-pack or a
-- stray sibling would otherwise install the wrong tree silently.
local function payload_root()
    local file = pkginfo.install_file() or ""
    local base = path.directory(file)
    -- `.zip` as well as `.tar.xz`: the Windows components are published as
    -- zips, and a stem that still carries its extension matches no directory,
    -- so the lookup would fall through to the scan below -- which searches a
    -- SHARED download directory and would return whichever sibling package
    -- happened to unpack a `bin/` there first.
    local stem = (file:match("[^/\\]+$") or ""):gsub("%.tar%.xz$", ""):gsub("%.zip$", "")
    if stem ~= "" and os.isdir(path.join(base, stem)) then
        return path.join(base, stem)
    end
    for _, d in ipairs(os.dirs(path.join(base, "*"))) do
        if os.isfile(path.join(d, "LICENSE")) or os.isdir(path.join(d, "bin"))
           or os.isdir(path.join(d, "include")) or os.isdir(path.join(d, "lib")) then
            return d
        end
    end
    return nil
end

function install()
    local src = payload_root()
    if not src then
        error("cuda-cudart: the downloaded archive did not unpack to a recognisable "
              .. "component directory")
    end
    local dir = pkginfo.install_dir()
    os.tryrm(dir)
    os.mv(src, dir)
    log.info("cuda-cudart installed to %s", dir)
    return true
end

-- WHAT GETS REGISTERED, AND WHY IT IS SCANNED
--
-- These components differ in shape, and the differences are not guessable:
--
--   cuda-nvcc        bin/ and nvvm/bin/
--   cuda-cudart      lib/ and include/, no programs at all
--   cuda-gdb         bin/, and one of its programs is named after the package
--   nsight-compute   NO bin/ -- `ncu` and `ncu-ui` sit at the payload root,
--                    beside host/ and target/
--
-- A hand-written list per component would be a table to keep in step with
-- upstream, and upstream has already moved files between components once
-- between the 12.x and 13.x lines. So the payload is scanned, in the four
-- places these layouts put things.
--
-- ⚠️ A PROGRAM NAMED AFTER ITS PACKAGE IS REGISTERED ONCE, NOT TWICE.
-- `xvm.add(package.name)` names the root, which is what `xlings use <pkg>
-- <version>` switches. `cuda-gdb` ships `bin/cuda-gdb`, so adding that as a
-- program as well trips xvm's duplicate-registration check and the whole
-- config hook fails -- which is exactly what CI reported before this. The root
-- therefore carries the binding when such a program exists, and is added bare
-- otherwise.
local function scan_dir(dir, kind)
    local out = {}
    if not os.isdir(dir) then return out end
    -- `io.popen` rather than `os.files`: the recipe sandbox does not expose the
    -- latter in `config()` (`attempt to call a nil value (field 'files')`), and
    -- `io.popen` is what this index's other payload recipes use for the job.
    -- ⚠️ `-type f` WOULD SKIP SYMLINKS, AND SOME PAYLOADS SHIP ONLY SYMLINKS
    -- IN `bin/`. nsight-systems is that case: `bin/nsys` and `bin/nsys-ui`
    -- point at `../target-linux-x64/nsys` and `../host-linux-x64/nsys-ui`, and
    -- a scan restricted to regular files reported the payload as containing no
    -- programs -- which is what CI said, twice.
    --
    -- `-executable` asks the question that is actually being asked, and it
    -- follows the link. Libraries are matched by name for the same reason: a
    -- versioned soname is usually a symlink to the real object.
    --
    -- THE WINDOWS LISTING IS A DIFFERENT COMMAND, NOT A DIFFERENT PATTERN.
    -- `find` on a Windows runner is `C:\Windows\System32\find.exe`, which
    -- searches file CONTENTS for a string and rejects every flag used here, so
    -- a shared invocation does not fail loudly -- it prints a usage error to
    -- stderr, which `2>nul` would hide, and returns nothing. A component that
    -- registers nothing looks exactly like a component with no programs.
    --
    -- cmd's `dir` takes several patterns at once and prints bare names under
    -- `/b`, so the directory is prepended below. Backslashes because an
    -- unquoted `/` is a switch character to cmd.
    local cmd, bare
    if is_host("windows") then
        bare = true
        if kind == "lib" then return out end
        cmd = string.format([[dir /b /a-d "%s\*.exe" 2>nul]], dir:gsub("/", "\\"))
    elseif kind == "lib" then
        cmd = string.format(
            [[find "%s" -maxdepth 1 \( -name '*.so*' -o -name '*.a' \) 2>/dev/null]], dir)
    else
        cmd = string.format([[find "%s" -maxdepth 1 ! -type d -executable 2>/dev/null]], dir)
    end
    local f = io.popen(cmd)
    if not f then return out end
    for line in f:lines() do
        local full = line:gsub("[\r\n]+$", "")
        if full ~= "" then table.insert(out, bare and path.join(dir, full) or full) end
    end
    f:close()
    return out
end

function config()
    local dir     = pkginfo.install_dir()
    local binding = package.name .. "@" .. pkginfo.version()

    local programs, libs = {}, {}
    for _, d in ipairs({ path.join(dir, "bin"), path.join(dir, "nvvm", "bin"), dir }) do
        for _, f in ipairs(scan_dir(d, "bin")) do table.insert(programs, f) end
    end
    for _, d in ipairs({ path.join(dir, "lib"), path.join(dir, "lib64"),
                         path.join(dir, "nvvm", "lib64") }) do
        for _, f in ipairs(scan_dir(d, "lib")) do table.insert(libs, f) end
    end

    -- Does the payload ship a program named after the package?
    local eponymous = nil
    for _, f in ipairs(programs) do
        if path.filename(f):gsub("%.exe$", "") == package.name then eponymous = f end
    end

    -- ⚠️ NO `binding` ON THE ROOT. The binding names the node a registration
    -- resolves through, and xvm refuses `registration node cannot bind to
    -- itself` -- which is what CI reported. The root carries the bindir
    -- directly, exactly as cmake.lua does for its own eponymous program; the
    -- other programs bind THROUGH the root.
    if eponymous then
        xvm.add(package.name, {
            bindir = path.directory(eponymous),
            alias  = path.filename(eponymous),
        })
    else
        xvm.add(package.name)
    end

    local n = 0
    for _, f in ipairs(programs) do
        local base = path.filename(f)
        if f ~= eponymous then
            xvm.add((base:gsub("%.exe$", "")), {
                bindir = path.directory(f), alias = base, binding = binding,
            })
        end
        n = n + 1
    end
    for _, f in ipairs(libs) do
        local base = path.filename(f)
        xvm.add(base, {
            type = "lib", bindir = path.directory(f), filename = base,
            alias = base, binding = binding,
        })
        n = n + 1
    end

    -- A component that registers nothing and carries no headers is not a
    -- partial result, it is the wrong payload.
    if n == 0 and not os.isdir(path.join(dir, "include")) then
        log.error("%s: payload contains no programs, libraries or headers",
                  package.name)
        return false
    end
    return true
end

function uninstall()
    os.tryrm(pkginfo.install_dir())
    return true
end
