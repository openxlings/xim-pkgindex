# Per-package Windows install / uninstall test, invoked from the
# windows-test CI job. Takes a space-separated list of changed .lua
# paths and exercises each one end-to-end:
#
#   1. parse meta (name, has_windows, is_ref) via parse-xpkg-meta.py
#   2. skip if the package is a thin ref or has no windows branch
#   3. register: `xlings config --add-xpkg <file>`
#   4. snapshot shim + xpkgs state, install, verify new artifacts
#   5. uninstall, verify artifacts are gone

param(
    [Parameter(Mandatory=$true)]
    [string]$ChangedFiles,

    [Parameter(Mandatory=$true)]
    [string]$WorkspaceRoot,

    # The recipes placed in the index before any is installed: the whole plan for this platform
    # when the plan is sharded (a dependency the PR changes may be another shard's).
    [string]$OverlayFiles = ""
)

$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false

function Log-Step  { Write-Host "`n==> $args" -ForegroundColor Cyan }
function Log-Info  { Write-Host "  $args" -ForegroundColor Gray }
function Log-Pass  { Write-Host "  [PASS] $args" -ForegroundColor Green }
function Log-Fail  { Write-Host "  [FAIL] $args" -ForegroundColor Red }

$xlingsHome = $env:XLINGS_HOME
if (-not $xlingsHome) { throw "XLINGS_HOME not set" }
$shimDir  = Join-Path $xlingsHome "subos\default\bin"
$xpkgsDir = Join-Path $xlingsHome "data\xpkgs"
$xlingsCmd = Join-Path $xlingsHome "bin\xlings.exe"
if (-not (Test-Path $xlingsCmd)) {
    $resolved = Get-Command xlings -ErrorAction SilentlyContinue
    if ($resolved) { $xlingsCmd = $resolved.Source }
}
if (-not (Test-Path $xlingsCmd)) {
    throw "xlings command not found"
}

function Get-ShimSet {
    if (-not (Test-Path $shimDir)) { return @{} }
    $set = @{}
    foreach ($entry in Get-ChildItem $shimDir -File -ErrorAction SilentlyContinue) {
        $set[$entry.Name] = $true
    }
    return $set
}

function Get-PkgInstallDirs([string]$pkgName) {
    if (-not (Test-Path $xpkgsDir)) { return @() }
    # xlings stores installs under <xpkgs>/<ns>-x-<name>/<version>/
    return Get-ChildItem $xpkgsDir -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match "^[A-Za-z0-9_.-]+-x-$([regex]::Escape($pkgName))$" }
}

function Test-MetadataOnlyOwnerMigration([string]$relFile) {
    $diff = git -C $WorkspaceRoot diff --unified=0 HEAD^ -- $relFile 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $diff) { return $false }

    $changed = @($diff | Where-Object {
        ($_ -match '^[+-]') -and ($_ -notmatch '^(---|\+\+\+)')
    })
    if ($changed.Count -eq 0) { return $false }

    foreach ($line in $changed) {
        $content = $line.Substring(1)
        if ($content -match '^\s*$') { continue }
        if ($content -match '^\s*(repo|homepage|contributors)\s*=') { continue }
        # A comment changes nothing a recipe does (a graphics-ok note, a TODO).
        if ($content -match '^\s*--') { continue }
        return $false
    }
    return $true
}

$files = $ChangedFiles -split '\s+' | Where-Object { $_ -and $_.Trim() -ne "" }
if (-not $files -or $files.Count -eq 0) {
    Write-Host "No changed .lua files. Nothing to test." -ForegroundColor Yellow
    exit 0
}

$failures = @()
# Removals the client refused because another package of this run still needs the package, retried
# after the loop, dependents first (posix-test.sh does the same: a client from 2026.12.17.1 guards
# reverse dependencies, and the plan installs a package and its dependents in file order).
$deferredRemovals = @()
$tested   = 0
$skipped  = 0

# Register official sub-indexes so packages that delegate to them resolve
# (see posix-test.sh for rationale: xim:linux-headers -> scode:linux-headers).
# Best-effort.
& $xlingsCmd config --index-repo "scode:https://github.com/openxlings/xim-pkgindex-scode.git" 2>&1 | Out-Null

# A PACKAGE THE PR ADDS, OVERLAID INTO THE xim INDEX -- the Windows half of
# posix-test.sh's `overlay_recipe` (see its comment for the measurement behind
# it, xim-pkgindex#680). A new recipe registered through `--add-xpkg` resolves
# only as `local:<name>`, so a second new recipe in the same PR that depends on
# it as `xim:<name>` fails with "package 'xim:<name>' not found" -- measured on
# the PR that adds qt and qt-addons together. Copying the recipe into the
# index tree and dropping the index's entry cache makes it resolve as
# `xim:<name>`; when it still does not, the caller falls back to `--add-xpkg`.
$indexDir = Join-Path $xlingsHome "data\xim-pkgindex"
function Add-RecipeOverlay([string]$relFile) {
    if (-not (Test-Path $indexDir -PathType Container)) { return $false }
    $dst = Join-Path $indexDir $relFile
    $isNew = -not (Test-Path $dst)
    New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
    Copy-Item -Force (Join-Path $WorkspaceRoot $relFile) $dst
    if (-not $isNew) { return $true }
    Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $indexDir ".xlings-index-cache.json")
    $name = [System.IO.Path]::GetFileNameWithoutExtension($relFile)
    $found = (& $xlingsCmd search $name 2>$null | Out-String) -match "xim:$([regex]::Escape($name))([^A-Za-z0-9._+-]|$)"
    if ($found) { return $true }
    Remove-Item -Force -ErrorAction SilentlyContinue $dst
    return $false
}

# The PR's libs/ go with its recipes, as in posix-test.sh: an overlaid recipe
# imports `xim.pkgindex.*` from the index it sits in.
if ((Test-Path (Join-Path $WorkspaceRoot "libs")) -and (Test-Path $indexDir -PathType Container)) {
    New-Item -ItemType Directory -Force -Path (Join-Path $indexDir "libs") | Out-Null
    Copy-Item -Force -ErrorAction SilentlyContinue (Join-Path $WorkspaceRoot "libs\*.lua") (Join-Path $indexDir "libs")
}

# Every changed recipe is placed before any is installed, so a dependency the
# PR adds resolves whichever order -- and whichever shard -- the files are tested in.
# (A name of its own: PowerShell's names ignore case, and $OverlayFiles is a [string] parameter, so
# the list assigned to it would be joined back into one string.)
$placedFirst = if ($OverlayFiles) { @($OverlayFiles -split '\s+' | Where-Object { $_ -and $_.Trim() -ne "" }) } else { $files }
foreach ($f in $placedFirst) {
    $rel = $f -replace '/', '\'
    if (-not (Test-Path (Join-Path $WorkspaceRoot $rel))) { continue }
    if (Add-RecipeOverlay $rel) {
        Write-Host "  placed in the index: $rel"
    } else {
        Write-Host "  placed through --add-xpkg (it did not resolve under xim:): $rel"
        & $xlingsCmd config --add-xpkg (Join-Path $WorkspaceRoot $rel) 2>&1 | Out-Null
    }
}

# Run xlings with a wall-clock limit, and make a hang report itself.
#
# `& $xlingsCmd install ... | Write-Host` has no timeout. When a hook blocks --
# an interactive prompt, a GUI-mode script host, an installer waiting on a
# dialog -- the job sits there until GitHub's 6-hour ceiling, and because
# GitHub serves no logs for an in-progress job there is NOTHING to look at
# while it happens. That is how vc6 cost two full runs: the visible log ended
# mid-package and "slow" was indistinguishable from "stuck".
#
# So: redirect to a file, wait with a limit, then always print what was
# captured. On timeout, kill the tree and fail with the package name and the
# tail -- the tail is the evidence, because the last line before the stall is
# the call that stalled.
function Invoke-XlingsWithTimeout {
    param(
        [Parameter(Mandatory=$true)][string]$XlingsCmd,
        [Parameter(Mandatory=$true)][string[]]$XlingsArgs,
        [int]$TimeoutSec = 1200,
        [string]$Label = "xlings"
    )

    $script:LastXlingsOutput = ""
    $out = [System.IO.Path]::GetTempFileName()
    $err = [System.IO.Path]::GetTempFileName()
    $proc = Start-Process -FilePath $XlingsCmd -ArgumentList $XlingsArgs `
                          -NoNewWindow -PassThru `
                          -RedirectStandardOutput $out -RedirectStandardError $err

    # Stream while waiting, instead of printing only at the end.
    #
    # Redirecting to a file bounded the run but destroyed live output: the log
    # showed "==> [vc6] install" and then nothing for as long as the install
    # took, which is the exact ambiguity the bound was added to remove -- just
    # moved. So tail the file as it grows.
    $shown = 0
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while (-not $proc.HasExited) {
        if ((Get-Date) -gt $deadline) { break }
        Start-Sleep -Milliseconds 500
        try {
            $all = @(Get-Content $out -ErrorAction SilentlyContinue)
            if ($all.Count -gt $shown) {
                $all[$shown..($all.Count - 1)] | ForEach-Object { Write-Host $_ }
                $shown = $all.Count
            }
        } catch { }
    }

    if (-not $proc.HasExited) {
        Write-Host ""
        Write-Host "[TIMEOUT] $Label did not finish within $TimeoutSec s" -ForegroundColor Red
        Write-Host "          last 40 lines of its output -- the stall is at the end:" -ForegroundColor Red
        try { Get-Content $out -Tail 40 | ForEach-Object { Write-Host "    $_" } } catch { }
        try { Get-Content $err -Tail 20 | ForEach-Object { Write-Host "    [err] $_" } } catch { }
        # Kill the tree: the blocked thing is usually a CHILD (cscript, an
        # installer), so killing only xlings leaves the runner occupied.
        try { taskkill /T /F /PID $proc.Id 2>&1 | Out-Null } catch { }
        Remove-Item $out, $err -ErrorAction SilentlyContinue
        return 124
    }

    # Only the tail the streaming loop had not reached yet -- it exits as soon as
    # the process does, so a final burst can still be unread.
    try {
        $all = @(Get-Content $out -ErrorAction SilentlyContinue)
        if ($all.Count -gt $shown) { $all[$shown..($all.Count - 1)] | ForEach-Object { Write-Host $_ } }
    } catch { }
    try { Get-Content $err -ErrorAction SilentlyContinue | ForEach-Object { Write-Host $_ } } catch { }
    # What the run said, for a caller that reads a refusal (the deferred removals below).
    try {
        $script:LastXlingsOutput = (@(Get-Content $out -ErrorAction SilentlyContinue) +
                                    @(Get-Content $err -ErrorAction SilentlyContinue)) -join "`n"
    } catch { }
    $code = $proc.ExitCode
    Remove-Item $out, $err -ErrorAction SilentlyContinue
    return $code
}

# Preserve real console input on Windows. Lip Gloss's eager background query
# reopens CONIN$ for a pipe, bypassing its cancellable standard-input reader.
function Invoke-ProgramProbe {
    param(
        [string]$FilePath,
        [string[]]$ProbeArgs,
        [int]$TimeoutMs = 30000,
        # Standard input at its end instead of the console: a server that reads
        # its protocol there (a language server) exits when the input ends,
        # and waits forever on a console nobody types into.
        [switch]$StdinAtEnd
    )

    $proc = [System.Diagnostics.Process]::new()
    $proc.StartInfo.FileName = $FilePath
    $proc.StartInfo.UseShellExecute = $false
    $proc.StartInfo.CreateNoWindow = -not $IsWindows
    $proc.StartInfo.RedirectStandardInput = $StdinAtEnd -or -not $IsWindows
    $proc.StartInfo.RedirectStandardOutput = $true
    $proc.StartInfo.RedirectStandardError = $true
    foreach ($arg in $ProbeArgs) { $proc.StartInfo.ArgumentList.Add($arg) }
    try {
        $consoleInput = $null
        $restoreInput = $false
        try {
            if ($IsWindows -and -not $StdinAtEnd) {
                if (-not ("ProgramProbeConsole" -as [type])) {
                    Add-Type @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class ProgramProbeConsole {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr GetStdHandle(int kind);
    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SetStdHandle(int kind, IntPtr handle);
    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SetHandleInformation(SafeFileHandle handle, uint mask, uint flags);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern SafeFileHandle CreateFile(string name, uint access,
        uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
}
'@
                }
                $consoleInput = [ProgramProbeConsole]::CreateFile(
                    "CONIN$", 3221225472, 3, [IntPtr]::Zero, 3, 0, [IntPtr]::Zero)
                if ($consoleInput.IsInvalid) {
                    throw [System.ComponentModel.Win32Exception]::new(
                        [Runtime.InteropServices.Marshal]::GetLastWin32Error())
                }
                # Process.Start passes the standard handle to CreateProcess
                # unchanged. CreateFile with null security made it non-inheritable.
                if (-not [ProgramProbeConsole]::SetHandleInformation($consoleInput, 1, 1)) {
                    throw [System.ComponentModel.Win32Exception]::new(
                        [Runtime.InteropServices.Marshal]::GetLastWin32Error())
                }
                $previousInput = [ProgramProbeConsole]::GetStdHandle(-10)
                if (-not [ProgramProbeConsole]::SetStdHandle(-10, $consoleInput.DangerousGetHandle())) {
                    throw [System.ComponentModel.Win32Exception]::new(
                        [Runtime.InteropServices.Marshal]::GetLastWin32Error())
                }
                $restoreInput = $true
            }
            $started = $proc.Start()
        } catch {
            return @{ Status = "not-executable"; Output = $_.Exception.Message }
        } finally {
            if ($restoreInput) { [ProgramProbeConsole]::SetStdHandle(-10, $previousInput) | Out-Null }
            if ($consoleInput) { $consoleInput.Dispose() }
        }
        if (-not $started) { return @{ Status = "not-executable"; Output = "Process did not start" } }
        if ($proc.StartInfo.RedirectStandardInput) { $proc.StandardInput.Close() }
        $stdout = $proc.StandardOutput.ReadToEndAsync()
        $stderr = $proc.StandardError.ReadToEndAsync()
        if (-not $proc.WaitForExit($TimeoutMs)) {
            # A program of the Windows GUI subsystem is a window: it runs until
            # someone closes it, so being open at the end of the probe is what
            # it does when it works (Dev-C++, a Tauri app). A console program
            # still running is a hang. The shim starts the program as its
            # child, so the tree is read before it is stopped. conhost and
            # WerFault are GUI images the system starts beside a console
            # program or a crash; they are not the program.
            $window = $null
            if ($IsWindows) {
                function Get-PeSubsystem([string]$Path) {
                    try {
                        $stream = [System.IO.File]::OpenRead($Path)
                        try {
                            $reader = [System.IO.BinaryReader]::new($stream)
                            $stream.Position = 0x3C
                            # PE signature (4) + COFF header (20); Subsystem is at
                            # offset 68 of the optional header, PE32 and PE32+ alike.
                            $stream.Position = $reader.ReadInt32() + 4 + 20 + 68
                            return [int]$reader.ReadUInt16()
                        } finally { $stream.Dispose() }
                    } catch { return 0 }
                }
                # Of the processes started since the probe's own: a process records its
                # parent by number, and Windows gives the number of one that has ended to
                # another. A system process whose ancestor ended at boot (lsass.exe) was
                # read as a descendant of the probe.
                $since = $proc.StartTime.AddMilliseconds(-1)
                $all = @(Get-CimInstance Win32_Process | Where-Object { $_.CreationDate -ge $since })
                $tree = @([uint32]$proc.Id)
                do {
                    $more = @($all | Where-Object {
                        $tree -contains $_.ParentProcessId -and $tree -notcontains $_.ProcessId
                    } | ForEach-Object { $_.ProcessId })
                    $tree += $more
                } while ($more.Count -gt 0)
                foreach ($member in $all | Where-Object { $tree -contains $_.ProcessId -and $_.ExecutablePath }) {
                    if ($member.Name -in @("conhost.exe", "OpenConsole.exe", "WerFault.exe")) { continue }
                    if ((Get-PeSubsystem $member.ExecutablePath) -eq 2) { $window = $member.Name; break }
                }
            }
            # The shim launches the real executable as a child. Killing only
            # the shim leaves a TUI alive, holding the console/payload open.
            $proc.Kill($true)
            if (-not $proc.WaitForExit(5000)) { throw "Timed-out probe tree did not stop: $FilePath" }
            [System.Threading.Tasks.Task]::WaitAll(
                [System.Threading.Tasks.Task[]]@($stdout, $stderr), 5000) | Out-Null
            $output = "Probe exceeded $TimeoutMs ms"
            if ($stdout.IsCompletedSuccessfully) { $output += "`n" + $stdout.Result }
            if ($stderr.IsCompletedSuccessfully) { $output += "`n" + $stderr.Result }
            if ($window) {
                return @{ Status = "window"; Output = "$window is a window program, open after $TimeoutMs ms (stopped)`n$output" }
            }
            return @{ Status = "timeout"; Output = $output }
        }
        if (-not [System.Threading.Tasks.Task]::WaitAll(
            [System.Threading.Tasks.Task[]]@($stdout, $stderr), 5000)) {
            return @{ Status = "timeout"; Output = "Probe output streams did not close" }
        }
        $output = $stdout.Result + $stderr.Result
        # Ordinary usage errors are fine, but Windows loader failures are not:
        # invalid image, missing DLL/entry point, or DLL initialization failure.
        $status = if (([long]$proc.ExitCode -band 0xffffffffL) -in @(
            0xc000007bL, 0xc0000135L, 0xc0000139L, 0xc0000142L
        )) { "not-executable" } else { "exited" }
        return @{ Status = $status; ExitCode = $proc.ExitCode; Output = $output }
    } finally {
        $proc.Dispose()
    }
}

foreach ($relFile in $files) {
    $luaFile = Join-Path $WorkspaceRoot $relFile
    if (-not (Test-Path $luaFile)) {
        Log-Info "skip (path does not exist): $relFile"
        continue
    }
    if ($luaFile -notlike "*.lua") {
        Log-Info "skip (not a .lua file): $relFile"
        continue
    }
    if (Test-MetadataOnlyOwnerMigration -relFile $relFile) {
        Log-Info "skip (metadata or comments only): $relFile"
        $skipped++
        continue
    }
    # Luban's own packages are made, booted and checked by
    # luban-agent-workspace.yml, with the xlings they are written for.
    if (($relFile -replace '\\', '/') -like "pkgs/luban/*") {
        Log-Info "skip (a Luban package: luban-agent-workspace.yml tests it): $relFile"
        $skipped++
        continue
    }

    Log-Step "Parsing meta: $relFile"
    $metaJson = python "$WorkspaceRoot\.github\scripts\parse-xpkg-meta.py" $luaFile
    if ($LASTEXITCODE -ne 0) {
        Log-Fail "parser failed"
        $failures += $relFile
        continue
    }
    $meta = $metaJson | ConvertFrom-Json
    $pkgNs = if ($meta.namespace) { $meta.namespace } else { "local" }
    Log-Info "name=$($meta.name)  namespace=$pkgNs  programs=[$($meta.programs -join ',')]  is_ref=$($meta.is_ref)  has_windows=$($meta.has_windows)"

    if ($meta.is_ref) {
        Log-Info "skip (ref package)"
        $skipped++
        continue
    }
    if (-not $meta.has_windows) {
        Log-Info "skip (no windows branch)"
        $skipped++
        continue
    }
    if (-not $meta.name) {
        Log-Fail "package name not parseable"
        $failures += $relFile
        continue
    }

    $tested++
    $pkg = $meta.name
    # Package types that are expected to produce an install dir and (when
    # `programs = {...}` is declared) shims via xvm.add. Other types —
    # bugfix, config, courses, plugin, script — may legitimately install
    # without touching xpkgs/ or subos/bin/, so we only log their state
    # rather than asserting specific artifacts.
    $pkgType = if ($meta.type) { $meta.type } else { "package" }
    $expectArtifacts = $pkgType -in @("package", "app", "lib")
    $latestVersion = $null
    if ($meta.latest -and $meta.latest.windows) {
        $latestVersion = [string]$meta.latest.windows
    }

    # --- register ---
    # Overlay wins; `--add-xpkg` is the fallback, and `pkgNs` follows whichever ran.
    Log-Step "[$pkg] register (type=$pkgType)"
    if (Add-RecipeOverlay ($relFile -replace '/', '\')) {
        if ($pkgNs -eq "local") { $pkgNs = "xim" }
        Log-Info "overlaid into the index as ${pkgNs}:${pkg}"
    } else {
        & $xlingsCmd config --add-xpkg $luaFile 2>&1 | Write-Host
        if ($LASTEXITCODE -ne 0) {
            Log-Fail "config --add-xpkg failed"
            $failures += "$relFile (register)"
            continue
        }
    }

    # `namespace = "config"` is not a package — it's a bundle of system-side
    # configuration steps (hosts files, fontconfig, PowerShell policy,
    # .vscode/settings.json, mirror endpoints, etc.). The install/uninstall
    # lifecycle assertion is not the right shape for it, and it also collides
    # with the xim global repo on config:<name>@<ver> after merge (both repos
    # carry the same spec, no way to disambiguate by repo). Register-only is
    # enough; the static/isolation/index suites still validate the xpkg shape.
    # Other namespaces remain full lifecycle tests.
    if ($pkgNs -eq "config") {
        Log-Info "skip (install/uninstall not asserted for namespace='config')"
        continue
    }
    # `ci = { install = false, why = ... }`: what its install does a hosted
    # runner cannot take (an administrator's step and a reboot). Registered
    # above; the static suite requires the reason.
    if ($meta.ci_install -eq $false) {
        $why = if ($meta.ci_why) { $meta.ci_why } else { "no reason given" }
        Log-Info "skip (ci.install = false: $why)"
        continue
    }

    # --- snapshot pre-install state ---
    $shimsBefore = Get-ShimSet
    Log-Info "shims before install: $($shimsBefore.Count)"

    $pkgSpec = "${pkgNs}:${pkg}"
    $installSpec = $pkgSpec
    if ($latestVersion) {
        $installSpec = "${installSpec}@${latestVersion}"
    }

    # --- install ---
    Log-Step "[$pkg] install ($installSpec)"
    $rc = Invoke-XlingsWithTimeout -XlingsCmd $xlingsCmd `
              -XlingsArgs @("install", $installSpec, "-y") -Label "[$pkg] install"
    if ($rc -eq 124) {
        Log-Fail "install TIMED OUT (a hook is blocking; see the tail above)"
        $failures += "$relFile (install-timeout)"
        continue
    }
    # An entry that does not list this machine is refused before the download (arm-mingw-gcc is an ARM64
    # machine's alone): not this recipe's failure here, as in posix-test.sh.
    if ($rc -ne 0 -and $script:LastXlingsOutput -match 'E_UNSUPPORTED_TARGET') {
        Log-Info "unsupported here ($env:PROCESSOR_ARCHITECTURE)"
        $tested--
        continue
    }
    if ($rc -ne 0) {
        Log-Fail "install failed"
        $failures += "$relFile (install)"
        continue
    }

    # --- post-install checks ---
    Log-Step "[$pkg] post-install checks"
    $installedVersion = ""
    $installDirs = @(Get-PkgInstallDirs -pkgName $pkg)
    if ($installDirs.Count -eq 0) {
        if ($expectArtifacts) {
            Log-Fail "no install dir matching '*-x-$pkg' found under $xpkgsDir"
            $failures += "$relFile (install-dir-missing)"
        } else {
            Log-Info "no install dir (expected for type '$pkgType')"
        }
    } else {
        foreach ($d in $installDirs) {
            $versions = @(Get-ChildItem $d.FullName -Directory -ErrorAction SilentlyContinue)
            if ($versions.Count -eq 0) {
                if ($expectArtifacts) {
                    Log-Fail "install dir has no version subdir: $($d.FullName)"
                    $failures += "$relFile (install-dir-empty)"
                } else {
                    Log-Info "install dir exists but has no version subdir: $($d.FullName)"
                }
            } else {
                foreach ($v in $versions) { Log-Pass "install dir: $($v.FullName)" }
                if (-not $installedVersion) { $installedVersion = $versions[0].Name }
            }
        }
    }

    $shimsAfter = Get-ShimSet
    $newShims = $shimsAfter.Keys | Where-Object { -not $shimsBefore.ContainsKey($_) }
    if ($newShims -and $newShims.Count -gt 0) {
        foreach ($s in $newShims) { Log-Pass "new shim: $s" }
    }

    # The presence check is "every declared program has a shim post-install",
    # NOT "every declared program is in the new-shim set". Re-installs and
    # self-installs (e.g. the CI runner already has an xlings shim because
    # it just used xlings to drive the test) leave $newShims empty even
    # though the install did its job — the shim names already existed and
    # were re-pointed at the freshly installed binaries.
    if ($expectArtifacts -and $meta.programs -and $meta.programs.Count -gt 0) {
        foreach ($prog in $meta.programs) {
            $matched = $shimsAfter.Keys | Where-Object { $_ -eq $prog -or $_ -eq "$prog.exe" -or $_ -eq "$prog.cmd" }
            if (-not $matched) {
                Log-Fail "declared program '$prog' has no shim in $shimDir"
                $failures += "$relFile (missing-shim:$prog)"
            }
        }
    }
    if (-not $newShims -or $newShims.Count -eq 0) {
        Log-Info "no new shim appeared (type='$pkgType'; declared programs may have been re-pointed)"
    }

    # --- run what the package advertises -------------------------------
    #
    # WHY THIS STEP EXISTS. Everything above proves the payload UNPACKED: a
    # directory is there, a shim name is there. Nothing had ever RUN the
    # thing, and that is a different question.
    #
    # It cost a full day. `cl.exe` spawns `vctip.exe`, a background telemetry
    # uploader that outlives it and holds a DLL open INSIDE the payload, so
    # the package became impossible to uninstall for anyone who had actually
    # compiled something. This script's own "post-uninstall checks" went green
    # through all of it, because it uninstalled a toolset that had never
    # compiled anything.
    #
    # Exit codes are deliberately ignored: `rc.exe` with no arguments is a
    # usage error, and that is fine — the claim being tested is "this binary
    # executes on this machine, and whatever it starts, we uninstall around
    # it", not "it accepts these flags".
    if ($expectArtifacts -and $meta.programs -and $meta.programs.Count -gt 0) {
        Log-Step "[$pkg] run declared programs (they must EXECUTE, not just exist)"
        foreach ($prog in $meta.programs) {
            $exe = $shimsAfter.Keys | Where-Object {
                $_ -eq $prog -or $_ -eq "$prog.exe" -or $_ -eq "$prog.cmd" } |
                Select-Object -First 1
            if (-not $exe) { continue }
            $full = Join-Path $shimDir $exe
            # Prefer a noninteractive CLI flag. /? is a positional filename
            # to many cross-platform tools, so reserve it for the fallback.
            $result = Invoke-ProgramProbe -FilePath $full -ProbeArgs @("--version")
            if ($result.Status -eq "timeout") {
                if ($result.Output) { Log-Info $result.Output }
                Log-Info "$prog --version timed out; stopped its process tree, trying /?"
                $result = Invoke-ProgramProbe -FilePath $full -ProbeArgs @("/?")
            }
            if ($result.Status -eq "timeout") {
                if ($result.Output) { Log-Info $result.Output }
                Log-Info "$prog /? timed out; trying --version with standard input at its end"
                $result = Invoke-ProgramProbe -FilePath $full -ProbeArgs @("--version") -StdinAtEnd
            }
            if ($result.Output) { Log-Info $result.Output }
            if ($result.Status -eq "exited") {
                Log-Pass "ran $prog (exit $($result.ExitCode))"
            } elseif ($result.Status -eq "window") {
                Log-Pass "ran $prog (a window program: open until closed)"
            } elseif ($result.Status -eq "not-executable") {
                Log-Fail "declared program '$prog' could not be executed (exit $($result.ExitCode))"
                $failures += "$relFile (program-not-executable:$prog)"
            } else {
                Log-Fail "declared program '$prog' did not exit within 30s on any probe"
                $failures += "$relFile (program-hangs:$prog)"
            }
        }
    }

    # --- uninstall ---
    # Remove exactly what this test installed, not "whatever is active".
    #
    # A bare `remove <name>` makes xim look up the ACTIVE version of that
    # target, and for a package registered as part of a binding group that
    # value can carry a provider annotation — `15.1.0(mingw-w64-13.0.0)` — which
    # is a DISPLAY form. Fed back as a lookup key it yields
    # `package 'gcc@15.1.0(mingw-w64-13.0.0)' not found`.
    #
    # Naming the version is also what a lifecycle test should do: it installed
    # one specific thing, so it should uninstall that thing rather than depend
    # on ambient active-version state it does not control.
    $removeSpec = if ($installedVersion) { "${pkgSpec}@${installedVersion}" } else { $pkgSpec }
    Log-Step "[$pkg] uninstall ($removeSpec)"
    $rc = Invoke-XlingsWithTimeout -XlingsCmd $xlingsCmd `
              -XlingsArgs @("remove", $removeSpec, "-y") -Label "[$pkg] uninstall"
    if ($rc -eq 124) {
        Log-Fail "uninstall TIMED OUT (a hook is blocking; see the tail above)"
        $failures += "$relFile (uninstall-timeout)"
        continue
    }
    if ($rc -ne 0) {
        # A recipe that DELEGATES its Windows install registers no xvm version of
        # its own, so there is nothing for removal to select:
        #
        #   uninstall failed: xvm removal selection failed for local:gcc@15.1.0:
        #   exact removal version is not registered (target='gcc', version='local:15.1.0')
        #
        # gcc.lua is the case: on Windows install() is `pkgmanager.install(
        # "mingw-w64@...")` and config() returns early with "config in
        # mingw-w64.lua", so every shim under the name `gcc` belongs to
        # mingw-w64 (mingw-w64.lua:99 `xvm.add("gcc", config)`). The install half
        # passes — the log shows the shims appearing — and only removal has
        # nothing to point at.
        #
        # Pre-existing, and newly VISIBLE rather than newly broken: this file's
        # tests only run for recipes in the changed set, and before now gcc.lua
        # had never been in it while this assertion existed. The same shape as
        # openxlings/xlings#503, filed as openxlings/xlings#506; whether `remove`
        # should succeed as a no-op against a delegated package is an xlings-side
        # question, not this test's.
        #
        # Narrow on purpose, mirroring the `type = "config"` tolerance in
        # posix-test.sh: the recipe must actually delegate (a `pkgmanager.install`
        # call in its source) AND the failure must be in uninstall, which is the
        # only branch this sits in. Keying on "uninstall failed" alone would
        # swallow a genuine removal bug in any delegating recipe, and a tolerance
        # that hides the case it was not written for is how a skipped assertion
        # becomes permanent.
        $delegates = $false
        try {
            $delegates = (Get-Content $luaFile -Raw) -match 'pkgmanager\.install\('
        } catch { }
        if ($delegates) {
            Log-Info "uninstall not asserted: this recipe delegates its Windows install"
            Log-Info "  ($removeSpec registers no xvm version of its own -- see the note in this script)"
            continue
        }
        # Removing xlings when it is the only installed version is refused by
        # design (exit 2): that binary is the one running the command, and
        # `xlings self uninstall` exists for it. Same tolerance posix-test.sh
        # has carried since #543, and for the same reason: #878 made this
        # script overlay the changed recipe into the index too, so a bump PR
        # now installs `xim:xlings` -- the runner's own package -- where it
        # used to install `local:xlings`, which the guard does not match.
        # #876 (local:xlings@2026.9.26.2) passed; #883 (xim:xlings@2026.9.26.3)
        # hit the guard with nothing about xlings or its recipe to blame.
        if ($pkg -eq "xlings" -and $rc -eq 2) {
            Log-Info "uninstall not asserted: this IS the running xlings, and it is"
            Log-Info "  the only installed version (use ``xlings self uninstall``)"
            continue
        }
        Log-Info "uninstall deferred: another package of this run may still need $removeSpec"
        $deferredRemovals += [pscustomobject]@{ Spec = $removeSpec; Pkg = $pkg; RelFile = $relFile; Out = $script:LastXlingsOutput }
        continue
    }

    # --- post-uninstall checks ---
    Log-Step "[$pkg] post-uninstall checks"
    $shimsFinal = Get-ShimSet
    $survived = $newShims | Where-Object { $shimsFinal.ContainsKey($_) }

    # Only flag survivals that are owned by this package — i.e. shims
    # whose name appears in the package's `programs` list. Shims that
    # arrived as a side effect of installing the package's `deps` are
    # the deps' own lifecycle (they remain installed even when this
    # package goes away) and are not a leak.
    $leftover = @()
    if ($survived -and $meta.programs -and $meta.programs.Count -gt 0) {
        $progSet = @{}
        foreach ($prog in $meta.programs) { $progSet[$prog] = $true }
        $leftover = $survived | Where-Object { $progSet.ContainsKey($_) }
    }

    if ($leftover -and $leftover.Count -gt 0) {
        Log-Fail "shims still present after uninstall: $($leftover -join ',')"
        $failures += "$relFile (leftover-shim)"
    } else {
        Log-Pass "all shims cleaned"
    }
}

# Deferred removals, to a fixed point: each pass removes what no installed package needs any more,
# the last installed first, and a removal that succeeds unblocks its dependents for the next pass.
#
# The terminal state is read the way posix-test.sh reads it. This harness removes only the package
# under test and leaves its dependencies installed, so a changed library that a resident package
# still needs (qt, while qt-addons' payload sits in the store after its own removal passed) cannot
# come out here however many passes run: the client's reverse-dependency guard is right, and the
# refusal is not a defect of the recipe under test. A removal is a failure when it is refused by
# another removal of this run that is itself still pending and not stuck -- an ordering bug or a
# cycle in the change set -- or when it fails for another reason.
function Get-Blockers([string]$text) {
    @([regex]::Matches($text, '(?m)^\s+(?:[^:\s@]+:)?([^@\s]+)@') |
        ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
}
if ($deferredRemovals.Count -gt 0) {
    Log-Step "deferred uninstalls (dependents first)"
    $pending = @($deferredRemovals)
    while ($pending.Count -gt 0) {
        $still = @()
        for ($i = $pending.Count - 1; $i -ge 0; $i--) {
            $d = $pending[$i]
            $rc = Invoke-XlingsWithTimeout -XlingsCmd $xlingsCmd `
                      -XlingsArgs @("remove", $d.Spec, "-y") -Label "[$($d.Pkg)] deferred uninstall"
            if ($rc -eq 0) {
                Log-Pass "[$($d.Pkg)] uninstalled ($($d.Spec))"
            } else {
                $d.Out = $script:LastXlingsOutput
                $still = @($d) + $still
            }
        }
        if ($still.Count -eq $pending.Count) { break }
        $pending = $still
    }

    # Structural immovability is transitive: a removal refused only by packages that are not pending,
    # or by pending ones that are stuck themselves, is stuck for a reason no ordering changes.
    $stuck = @{}
    do {
        $added = $false
        foreach ($d in $pending) {
            if ($stuck.ContainsKey($d.Pkg) -or $d.Out -notmatch 'is required by .* installed package') { continue }
            $open = @(Get-Blockers $d.Out | Where-Object {
                $_ -ne $d.Pkg -and ($pending.Pkg -contains $_) -and -not $stuck.ContainsKey($_) })
            if ($open.Count -eq 0) { $stuck[$d.Pkg] = $true; $added = $true }
        }
    } while ($added)

    foreach ($d in $pending) {
        if ($stuck.ContainsKey($d.Pkg)) {
            Log-Info "[$($d.Pkg)] uninstall not asserted: still required by installed package(s) ($((Get-Blockers $d.Out) -join ' '))"
            Log-Info "  outside the change set, or removed already and left in the store as a dependency of a later"
            Log-Info "  package: the reverse-dependency guard working as designed, as in posix-test.sh"
        } elseif ($d.Out -match 'is required by .* installed package') {
            Log-Fail "uninstall refused after the fixed point, still required by: $((Get-Blockers $d.Out) -join ' ')"
            $failures += "$($d.RelFile) (uninstall-blocked)"
        } else {
            Log-Fail "uninstall failed: $($d.Spec)"
            $failures += "$($d.RelFile) (uninstall)"
        }
    }
}

Write-Host ""
Write-Host "==================================" -ForegroundColor Cyan
Write-Host " Windows test summary" -ForegroundColor Cyan
Write-Host "==================================" -ForegroundColor Cyan
Write-Host "  tested:   $tested"
Write-Host "  skipped:  $skipped"
Write-Host "  failures: $($failures.Count)"
if ($failures.Count -gt 0) {
    foreach ($f in $failures) { Write-Host "    - $f" -ForegroundColor Red }
    exit 1
}
exit 0
