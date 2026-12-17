"""Build the separate Liquid Glass plugins and artwork without activating them."""
from functools import lru_cache
import os
from pathlib import Path
import subprocess
import tempfile

from installer_platform import build_jobs
from theme_files import copy_file

ROOT = Path(__file__).resolve().parents[1]
VERSIONS = ('6.8.2', '6.8.3', '6.8.4')
EFFECT = 'sequoia_liquid_glass_v6'
STYLE = 'styles/sequoiaeleven_glass6.so'
EFFECT_PLUGIN = f'kwin/effects/plugins/{EFFECT}.so'
PLUGINS = (STYLE, 'org.kde.kdecoration3/org.kde.sequoiaeleven.glass-adjustable.so',
           'org.kde.kdecoration3.kcm/kcm_sequoiaelevenglassrim.so', EFFECT_PLUGIN)
DESKTOP = 'usr/share/applications/kcm_sequoiaelevenglassrim.desktop'
THEMES = tuple(f'plasma/desktoptheme/sequoia-eleven-glass-{mode}' for mode in ('light', 'dark'))


@lru_cache(maxsize=1)
def kwin_version():
    try:
        return subprocess.check_output(['kwin_wayland', '--version'], text=True,
                                       stderr=subprocess.DEVNULL, timeout=10).split()[-1]
    except (OSError, IndexError, subprocess.SubprocessError):
        return 'unknown'


def available():
    return kwin_version() in VERSIONS


def require_supported():
    if not available():
        raise RuntimeError(f'Liquid Glass requires KWin {VERSIONS[0]}–{VERSIONS[-1]}. Detected {kwin_version()}.')


def system_files(plugindir):
    return {DESKTOP, *(f'usr/{plugindir}/{plugin}' for plugin in PLUGINS)}


def stage_themes(stage):
    from glass_surfaces import build_theme
    for tree in THEMES:
        base = ROOT / 'themes' / tree.replace('-glass-', '-')
        build_theme(base, stage / tree, tree.endswith('-dark'))
        (stage / tree / 'colors').unlink(missing_ok=True)


def stage_native(destination, plugindir):
    from PySide6.QtCore import QPluginLoader
    require_supported()
    # This variant also emits common style configuration files. Never publish
    # those over the standard build or take ownership of them in a glass repair.
    with tempfile.TemporaryDirectory(prefix='glass-style-', dir=destination.parent) as directory:
        subprocess.run(['bash', ROOT / 'tools/build-desktop.sh', '--glass'], check=True,
                       env=dict(os.environ, SEQUOIA_STAGE_DIR=directory, SEQUOIA_WITH_DECORATIONS='ON'))
        for name in sorted(system_files(plugindir) - {f'usr/{plugindir}/{EFFECT_PLUGIN}'}):
            target = destination / name
            target.parent.mkdir(parents=True, exist_ok=True)
            copy_file(Path(directory) / name, target)
    plugins = destination / 'usr' / plugindir
    keys = QPluginLoader(str(plugins / STYLE)).metaData().get('MetaData', {}).get('Keys', [])
    if 'SequoiaElevenGlass' not in keys:
        raise RuntimeError('Invalid Liquid Glass application style.')

    build = ROOT / 'build/liquid-glass'
    subprocess.run(['cmake', '--fresh', '-S', ROOT / 'desktop/effects/liquid-glass',
                    '-B', build, '-G', 'Ninja', '-DCMAKE_BUILD_TYPE=Release'], check=True)
    subprocess.run(['cmake', '--build', build, '--target', EFFECT, '--parallel', str(build_jobs())], check=True)
    effect = build / 'lib' / EFFECT_PLUGIN
    if QPluginLoader(str(effect)).metaData().get('IID') != 'org.kde.kwin.EffectPluginFactory' + kwin_version():
        raise RuntimeError('The Liquid Glass build does not match the installed KWin version.')
    if b'fineRimShaderReady' not in effect.read_bytes():
        raise RuntimeError('Liquid Glass is missing the updated rim shader support.')
    (plugins / EFFECT_PLUGIN).parent.mkdir(parents=True, exist_ok=True)
    copy_file(effect, plugins / EFFECT_PLUGIN)
