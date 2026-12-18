"""Release KDE selections only when their backing Sequoia assets disappear."""
import os
from pathlib import Path
import subprocess

import liquid_glass


def user_settings():
    for mode in ('light', 'dark'):
        for glass in ('', 'glass-'):
            theme = f'sequoia-eleven-{glass}{mode}'
            yield 'plasmarc', 'Theme', 'name', theme, f'plasma/desktoptheme/{theme}/metadata.json'
        for suffix in ('', '.solid', '.transparent'):
            preset = f'org.sequoia.eleven.{mode}{suffix}'
            asset = f'plasma/look-and-feel/{preset}/metadata.json'
            yield 'kdeglobals', 'KDE', 'LookAndFeelPackage', preset, asset
            yield 'ksplashrc', 'KSplash', 'Theme', preset, asset
            scheme = 'SequoiaEleven' + mode.title() + suffix.lstrip('.').title()
            yield 'kdeglobals', 'General', 'ColorScheme', scheme, f'color-schemes/{scheme}.colors'
    for icons in ('SequoiaTahoe', 'SequoiaTahoe-light', 'SequoiaTahoe-dark'):
        yield 'kdeglobals', 'Icons', 'Theme', icons, f'icons/{icons}/index.theme'


def native_settings():
    yield 'kdeglobals', 'KDE', 'widgetStyle', 'SequoiaEleven', 'styles/sequoiaeleven6.so'
    yield 'kdeglobals', 'KDE', 'widgetStyle', 'SequoiaElevenGlass', liquid_glass.STYLE
    for suffix in ('', '.solid', '.transparent', '.glass-adjustable'):
        library = 'org.kde.sequoiaeleven' + suffix
        yield 'kwinrc', 'org.kde.kdecoration2', 'library', library, f'org.kde.kdecoration3/{library}.so'
    # Both enabled and disabled overrides belong to this one effect.
    yield 'kwinrc', 'Plugins', liquid_glass.EFFECT + 'Enabled', None, liquid_glass.EFFECT_PLUGIN


def candidates(prefix, user_files, system_root, plugin_dir, shared, scope):
    """Record assets before removal. Never edit another prefix's desktop."""
    if prefix != Path(os.environ.get('XDG_DATA_HOME') or Path.home() / '.local/share').absolute():
        return []
    data_dirs = [prefix, *(Path(p) for p in os.environ.get('XDG_DATA_DIRS', '/usr/local/share:/usr/share').split(':') if p)]
    entries = []
    for *setting, asset in user_settings():
        if asset in user_files and scope(asset):
            entries.append((setting, [root / asset for root in data_dirs]))
    if shared:
        for *setting, asset in native_settings():
            relative = Path('usr') / plugin_dir / asset
            # The administrator owns the native receipt. Only consider plugins
            # present before the transaction and actually gone afterwards.
            if scope(str(relative)) and (system_root / relative).is_file():
                entries.append((setting, [system_root / relative, Path('/') / relative]))
    return entries


def clear_removed(entries):
    config = Path(os.environ.get('XDG_CONFIG_HOME') or Path.home() / '.config').absolute()
    for (filename, group, key, expected), paths in entries:
        if any(path.exists() for path in paths):
            continue  # Retained component, restored backup or system fallback.
        for directory in (config, config / 'kdedefaults'):
            path = directory / filename
            if not path.is_file() or path.is_symlink() or directory.is_symlink():
                continue
            args = ['--file', str(path), '--group', group, '--key', key]
            current = subprocess.check_output(['kreadconfig6', *args], text=True, timeout=5).strip()
            if current and (expected is None or current.casefold() == expected.casefold()):
                subprocess.run(['kwriteconfig6', *args, '--delete', '--notify'], check=True, timeout=5)
                print(f'Cleared removed theme selection in {path.name} [{group}] {key}.')
