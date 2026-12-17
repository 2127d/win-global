"""Shared read-only Qt, KWin and overlay checks for the installer and CLI."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

STYLES = {'sequoiaeleven6': 'SequoiaEleven', 'sequoiaeleven_glass6': 'SequoiaElevenGlass'}
EFFECTS = ('sequoia_liquid_glass_v6', 'sequoia_modal_dimming', 'sequoia_firefox_blur_v2')
RETIRED = ('sequoia_firefox_blur', 'sequoia_liquid_glass',
           *(f'sequoia_liquid_glass_v{i}' for i in range(2, 6)))
APP_BINARIES = {
    'settings': 'settings-navigation/systemsettings',
    'appearance-hub': 'settings-hub-preview/systemsettings',
    'gwenview': 'gwenview/gwenview',
    'kcalc': 'kcalc/kcalc',
    'qrca': 'qrca/qrca',
    'kweather': 'kweather/bin/kweather',
}


def private_versions(path):
    # Inspect the ELF version table without loading or executing the binary.
    output = subprocess.check_output(['readelf', '--version-info', '--wide', path],
                                     env=dict(os.environ, LC_ALL='C'), text=True)
    return set(re.findall(r'Name: Qt_([0-9.]+)_PRIVATE_API\b', output))


def inspect_runtime(data, plugins, info=print, present=None):
    """Yield (component, problem, review only). Never load a plugin into the installer."""
    from PySide6.QtCore import QPluginLoader, qVersion

    qt = '.'.join(qVersion().split('.')[:2])
    kwin = subprocess.check_output(['kwin_wayland', '--version'], text=True, timeout=15).split()[-1]
    info(f'Qt {qVersion()}, KWin {kwin}')
    checked = set()
    for name in (*STYLES, *EFFECTS, *RETIRED):
        effect = name not in STYLES
        key = {'sequoiaeleven6': 'application-style', 'sequoia_modal_dimming': 'modal-dimming',
               'sequoiaeleven_glass6': 'liquid-glass', 'sequoia_liquid_glass_v6': 'liquid-glass'}.get(name, 'plugins')
        relative = Path('kwin/effects/plugins' if effect else 'styles') / (name + '.so')
        system, local = plugins / relative, data / 'downloads-style' / relative
        if local.is_file() and system.is_file() and not local.samefile(system):
            yield key, f'{local} shadows {system}', True
        for path in (system, local):
            if path.is_symlink() and not path.is_file():
                yield key, f'Broken plugin link: {path}', True
            if not path.is_file() or path.resolve() in checked:
                continue
            checked.add(path.resolve())
            if present is not None:
                present.add(key)
            if name in RETIRED:
                yield key, f'Obsolete effect: {path}', True
                continue
            manual = key == 'plugins' or path == local or path.is_symlink()
            metadata = QPluginLoader(str(path)).metaData()
            if not metadata:
                yield key, f'Cannot read Qt plugin metadata: {path}', True
            elif effect and metadata.get('IID') != 'org.kde.kwin.EffectPluginFactory' + kwin:
                yield key, f'{path.name} needs rebuilding for KWin {kwin}', manual
            elif name == 'sequoia_liquid_glass_v6' and b'fineRimShaderReady' not in path.read_bytes():
                yield key, f'{path.name} needs the updated Liquid Glass shaders', manual
            elif not effect:
                keys = metadata.get('MetaData', {}).get('Keys', [])
                if metadata.get('IID') != 'org.qt-project.Qt.QStyleFactoryInterface' or STYLES[name] not in keys:
                    yield key, f'{path}: expected style {STYLES[name]}, found {keys}', True
                if private_versions(path):
                    yield key, f'{path.name} imports private Qt symbols', manual
    info(f'Inspected {len(checked)} distinct style and effect files')

    targets = [*APP_BINARIES.items(), ('gwenview', 'gwenview/libgwenviewlib.so.5'),
               ('quick-style', 'quick-islands/qml/merkuro-qml.so'),
               ('quick-style', 'quick-islands/qml/discover-qml.so')]
    for key, name in targets:
        path = data / name
        if path.is_file():
            try:
                versions = private_versions(path)
            except subprocess.CalledProcessError:
                yield key, f'Invalid binary: {path}', True
                continue
            if versions - {qt} or (versions and key != 'quick-style'):
                yield key, f'Rebuild {name} to remove its dependency on private Qt {", ".join(sorted(versions))} symbols.', False
            elif versions:
                info(f'Qt {qt} rebuild needed on minor upgrade: {name}')

    for key, filename in [('quick-style', 'quick-islands/qml/manifest.json'),
                          ('appearance-hub', 'settings-hub-preview/qml/org/kde/desktop/sequoia-popups.json')]:
        manifest = data / filename
        if manifest.is_file():
            try:
                sources = json.loads(manifest.read_text())['sources']
                for name, expected in sources.items():
                    source = Path(name)
                    if not source.is_file() or hashlib.sha256(source.read_bytes()).hexdigest() != expected:
                        yield key, f'QML source changed: {name}', False
                info(f'Checked {len(sources)} {key} sources')
            except (OSError, ValueError, TypeError, KeyError, AttributeError):
                yield key, f'Cannot verify {manifest}', True
