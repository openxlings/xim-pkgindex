-- Official archives contain a single executable at the root. Linux musl
-- builds have no PT_INTERP or DT_NEEDED. Windows binaries exist upstream but
-- await a separately packaged Bash runtime for both Windows architectures.
package = {
    spec = "2",
    name = "argc",
    description = "Bash CLI argument parser, completion generator, and task runner",
    homepage = "https://github.com/sigoden/argc",
    repo = "https://github.com/sigoden/argc",
    docs = "https://github.com/sigoden/argc/tree/main/docs",
    authors = { "sigoden" },
    licenses = { "MIT", "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "cli", "shell", "tools" },
    keywords = { "argc", "bash", "arguments", "task-runner", "completion" },
    programs = { "argc" },
    xvm_enable = true,
    ci = { mirror = true },

    extensions = {
        autoupdate = {
            source = "https://github.com/sigoden/argc/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/sigoden/argc/releases/download/${tag}/argc-${tag}-x86_64-unknown-linux-musl.tar.gz",
                        aarch64 = "https://github.com/sigoden/argc/releases/download/${tag}/argc-${tag}-aarch64-unknown-linux-musl.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/sigoden/argc/releases/download/${tag}/argc-${tag}-x86_64-apple-darwin.tar.gz",
                        aarch64 = "https://github.com/sigoden/argc/releases/download/${tag}/argc-${tag}-aarch64-apple-darwin.tar.gz",
                    },
                } },
            },
        },
    },

    xpm = {
        linux = {
            -- Generated help/error handlers call cat in addition to Bash.
            deps = { "xim:bash@>=5.2.37", "xim:coreutils" },
            source = "https://github.com/sigoden/argc/releases/download/v${version}/argc-v${version}-${arch}-unknown-linux-musl.tar.gz",
            ["latest"] = { ref = "1.25.0" },
            ["1.25.0"] = { sha256 = {
                x86_64 = "cb31d8709a09d382928955ffa32aee0d6948ad771576b9f2c1bfc7a81319631e",
                aarch64 = "1d80f574a871e5a635cfa39c9bdc10870943253943d4072960e324d3a9d94d56",
            } },
        },
        macosx = {
            source = "https://github.com/sigoden/argc/releases/download/v${version}/argc-v${version}-${arch}-apple-darwin.tar.gz",
            ["latest"] = { ref = "1.25.0" },
            ["1.25.0"] = { sha256 = {
                x86_64 = "b304b58c47940dd1d8c6f4ad969e6d3ab7f71cf25bbc73122e5d3542bc9c81b7",
                aarch64 = "4c2a5ab39745acdd93565246dbf1509c7be67e773ccce17e751ac937604c1cca",
            } },
        },
    },
}

import("xim.libxpkg.fs")
import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")
import("xim.pkgindex.shell")

function installed()
    return payload.present({ "argc" })
end

function install()
    local archive = tostring(pkginfo.install_file())
    local dir = pkginfo.install_dir()
    local parent = archive:gsub("\\", "/"):match("^(.*)/[^/]+$") or "."
    os.tryrm(dir)
    fs.mkdir_p(dir)
    if os.isfile(archive) then
        shell.exec({ "tar", "-xzf", archive, "-C", dir })
    else
        os.mv(parent .. "/argc", dir .. "/argc")
    end
    shell.exec({ "chmod", "+x", dir .. "/argc" })
    payload.require({ "argc" })
    return true
end

function config()
    -- Do not let argc find a host interpreter through PATH. macOS ships
    -- /bin/bash; Linux resolves the payload of the declared runtime dependency.
    local interpreter
    if tostring(pkginfo.install_file()):find("apple-darwin", 1, true) then
        interpreter = "/bin/bash"
    else
        local bash = assert(pkginfo.dep_install_dir("xim:bash"),
            "argc: declared xim:bash runtime payload is missing")
        interpreter = bash .. "/bin/bash"
    end
    assert(os.isfile(interpreter), "argc: Bash executable is missing: " .. interpreter)
    xvm.add("argc", {
        bindir = pkginfo.install_dir(),
        envs = { ARGC_SHELL_PATH = interpreter },
    })
    return true
end

function uninstall()
    xvm.remove("argc")
    return true
end
