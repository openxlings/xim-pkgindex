-- Official archives carry the binary and Apache/third-party license notices.
-- The web UI, default configuration and translations are embedded in answer.
-- Installation does not run init, create a database/account, or start a service.
-- Users select their writable data directory with answer init/run --data-path.
package = {
    spec = "2",
    name = "answer",
    description = "Apache Answer question-and-answer community server",
    homepage = "https://answer.apache.org/",
    repo = "https://github.com/apache/answer",
    docs = "https://answer.apache.org/docs/",
    authors = { "Apache Software Foundation" },
    licenses = { "Apache-2.0" },
    type = "package",
    archs = { "x86_64", "aarch64" },
    status = "stable",
    categories = { "tools", "server" },
    keywords = { "question", "answer", "community", "knowledge-base" },
    programs = { "answer" },
    xvm_enable = true,
    ci = { mirror = true },
    extensions = {
        autoupdate = {
            source = "https://github.com/apache/answer/releases",
            resources = {
                GLOBAL = { url = {
                    linux = {
                        x86_64 = "https://github.com/apache/answer/releases/download/${tag}/apache-answer-${version}-bin-linux-amd64.tar.gz",
                        aarch64 = "https://github.com/apache/answer/releases/download/${tag}/apache-answer-${version}-bin-linux-arm64.tar.gz",
                    },
                    macosx = {
                        x86_64 = "https://github.com/apache/answer/releases/download/${tag}/apache-answer-${version}-bin-darwin-amd64.tar.gz",
                        aarch64 = "https://github.com/apache/answer/releases/download/${tag}/apache-answer-${version}-bin-darwin-arm64.tar.gz",
                    },
                    windows = {
                        x86_64 = "https://github.com/apache/answer/releases/download/${tag}/apache-answer-${version}-bin-windows-amd64.tar.gz",
                    },
                } },
            },
        },
    },
    xpm = {
        linux = {
            source = "https://github.com/apache/answer/releases/download/v${version}/apache-answer-${version}-bin-linux-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.0.3" },
            ["2.0.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "a0196013cb2a8805ca75ebb89b45dfbe784483661f6e0b495f15f04d0277fcfa",
                    aarch64 = "294b86f31d8b43651b8ac5c8369942f92f3174acc9b490f546c5166af8a700ef",
                },
            },
        },
        macosx = {
            source = "https://github.com/apache/answer/releases/download/v${version}/apache-answer-${version}-bin-darwin-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.0.3" },
            ["2.0.3"] = {
                arch_alias = { x86_64 = "amd64", aarch64 = "arm64" },
                sha256 = {
                    x86_64 = "3498a5e8be4124e9563419260f6e57132037b53ad6041b430334fefa60530800",
                    aarch64 = "85ddf21c65e5a3d25c26906e19d893d0ea1f212171fe3dc4314d7314170295ff",
                },
            },
        },
        windows = {
            source = "https://github.com/apache/answer/releases/download/v${version}/apache-answer-${version}-bin-windows-${arch_alias}.tar.gz",
            ["latest"] = { ref = "2.0.3" },
            ["2.0.3"] = {
                arch_alias = { x86_64 = "amd64" },
                sha256 = {
                    x86_64 = "84324da1567866aa825b1c79d2d9180c7fe3043af20b950ebeed07d08cfeb909",
                },
            },
        },
    },
}

import("xim.libxpkg.pkginfo")
import("xim.libxpkg.xvm")
import("xim.pkgindex.payload")

local function required_files()
    return {
        pkginfo.platform() == "windows" and "answer.exe" or "answer",
        "LICENSE", "NOTICE", "licenses/LICENSE-cznic-sqlite.txt",
    }
end

function installed()
    return payload.present(required_files())
end

function install()
    local archive = tostring(pkginfo.install_file()):gsub("\\", "/")
    local root = assert(archive:match("([^/]+)%.tar%.gz$"), "answer: expected an official tar.gz archive")
    payload.unpack { extracted = root }
    payload.require(required_files())
    return true
end

function config()
    xvm.add("answer", { bindir = pkginfo.install_dir() })
    return true
end

function uninstall()
    xvm.remove("answer")
    return true
end
