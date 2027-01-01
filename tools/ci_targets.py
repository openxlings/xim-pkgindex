"""Validated xlings execution environments shared by CI planners."""


def native_runner(platform, arch):
    # Upstream assets do not imply xlings release support. These known targets
    # retain resource verification, but must not create native installation jobs.
    # 32-bit x86 (esbuild's linux-ia32, windows-ia32) has no xlings release.
    if (platform, arch) in {('macosx', 'x86_64'), ('windows', 'aarch64'), ('linux', 'x86'), ('windows', 'x86')}:
        return None
    runner = {'linux': {'x86_64': 'ubuntu-latest', 'aarch64': 'ubuntu-24.04-arm'},
              'macosx': {'aarch64': 'macos-latest'},
              'windows': {'x86_64': 'windows-latest'}}.get(platform, {}).get(arch)
    if not runner:
        from xpkgindex_update.lua_edit import Invalid
        raise Invalid(f'no validated xlings execution environment for {platform}/{arch}')
    return runner


# Where an image starts: every system this index's CI installs on.
IMAGE_HOSTS = (('linux', 'x86_64'), ('linux', 'aarch64'), ('macosx', 'aarch64'), ('windows', 'x86_64'))


def runners(platform, arch):
    """The machines a release of `platform` for `arch` is tried on: one, or none this CI has; for an image each system that
    has that architecture."""
    hosts = [h for h in IMAGE_HOSTS if h[1] == arch] if platform == 'openkal' else [(platform, arch)]
    return [runner for runner in (native_runner(*host) for host in hosts) if runner]
