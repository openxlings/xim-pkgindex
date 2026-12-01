"""Validated xlings execution environments shared by CI planners."""


def native_runner(platform, arch):
    # Upstream assets do not imply xlings release support. These known targets
    # retain resource verification, but must not create native installation jobs.
    if (platform, arch) in {('macosx', 'x86_64'), ('windows', 'aarch64')}:
        return None
    runner = {'linux': {'x86_64': 'ubuntu-latest', 'aarch64': 'ubuntu-24.04-arm'},
              'macosx': {'aarch64': 'macos-latest'},
              'windows': {'x86_64': 'windows-latest'}}.get(platform, {}).get(arch)
    if not runner:
        from xpkgindex_update.lua_edit import Invalid
        raise Invalid(f'no validated xlings execution environment for {platform}/{arch}')
    return runner
