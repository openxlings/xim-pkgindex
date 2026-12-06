package = {
    spec = "3",
    -- base info
    name = "wsl-ubuntu",
    description = "Windows Subsystem for Linux (WSL) Ubuntu",
    repo = "https://github.com/openxlings/xim-pkgindex",

    -- xim pkg info
    type = "config",
    archs = {"x86_64"},
    status = "stable", -- dev, stable, deprecated
    categories = {"windows", "subsystem", "ubuntu"},
    keywords = {"linux", "subsystem", "ubuntu"},

    -- `wsl --install` enables a Windows feature: an administrator's step and,
    -- the first time, a reboot. A hosted runner takes neither (it ran twenty
    -- minutes there), so CI reads the recipe and does not install it.
    ci = { install = false, why = "wsl --install needs an administrator and a reboot" },

    xpm = {
        windows = {
            -- No dependency: `wsl --install` installs WSL where it is missing.
            -- `wsl@winget` was the host package manager's name (pmwrapper.lua),
            -- which no client resolves.
            ["latest"] = { },
        },
    },
}

import("xim.libxpkg.log")
import("xim.libxpkg.system")

-- Whether WSL has an Ubuntu distribution. wsl.exe writes UTF-16 unless
-- WSL_UTF8=1 asks for UTF-8 (WSL 0.64 and later); the NULs an older one still
-- writes are dropped. A WSL that does not answer has none.
local function has_ubuntu()
    local r = system.run({ "wsl", "--list", "--quiet" }, { env = { WSL_UTF8 = "1" } })
    if not r.ok then return false end
    return r.out:gsub("%z", ""):find("Ubuntu", 1, true) ~= nil
end

local function guide_wsl_setup()
    log.debug([[

[xlings]: WSL Ubuntu 初步指导:

    0. 运行 `wsl -d Ubuntu`（或在命令行窗口顶部的下拉菜单 v 按钮中选择 ubuntu）
    1. 等待 Ubuntu 初始化完成
    2. 创建一个新的 UNIX 用户名（不需要跟 Windows 用户名相同）
    3. 设置密码（输入时不会显示）
    4. 确认密码

注意:
- 首次安装需要重启电脑才能生效
- 用户名只能使用小写字母
- 密码输入时屏幕上不会显示任何内容
- 请记住您设置的密码，后续会用到

    ]])
end

function installed()
    return has_ubuntu() and "latest" or nil
end

function install()
    if has_ubuntu() then
        log.info("WSL already has an Ubuntu distribution")
        return true
    end
    -- An administrator's step, declared: xlings asks once after the install
    -- (Windows shows its own prompt), or keeps it for `xlings self doctor --fix`.
    -- --no-launch: the distribution's first start asks for a user name, which
    -- is the user's to answer -- `wsl -d Ubuntu` starts it.
    system.admin_step({ "wsl", "--install", "-d", "Ubuntu", "--no-launch" },
        "install WSL and its Ubuntu distribution")
    log.warn("WSL Ubuntu: restart Windows if it asks, then run `wsl -d Ubuntu` to create your Linux user")
    guide_wsl_setup()
    return true
end

-- The distribution holds the user's files: removing this package does not
-- delete them. `wsl --unregister Ubuntu` does, and is the user's to run.
function uninstall()
    if has_ubuntu() then
        log.warn("WSL Ubuntu and its files stay; `wsl --unregister Ubuntu` deletes them")
    end
    return true
end
