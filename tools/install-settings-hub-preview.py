#!/usr/bin/env python3
"""Install Appearance Hub (BETA) alongside KDE System Settings."""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from installer_platform import SETTINGS_VERSIONS, application_version
from theme_files import Receipt

ROOT = Path(__file__).resolve().parents[1]
DATA = Path(os.environ.get('XDG_DATA_HOME') or Path.home() / '.local/share')


def build(sdk):
    spec = importlib.util.spec_from_file_location('settings_build', ROOT / 'tools/build-settings-navigation.py')
    builder = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(builder)
    return builder.build(ROOT / '.staging/settings-hub-build', sdk)


def stage_runtime(binary, runtime, version):
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QPA_PLATFORMTHEME='generic', QT_STYLE_OVERRIDE='Fusion')
    env.pop('LD_PRELOAD', None)
    built = subprocess.check_output([binary, '--version'], env=env, text=True, timeout=15).split()[-1]
    if built != version:
        raise RuntimeError(f'Appearance Hub {built} does not match System Settings {version}.')
    subprocess.run([sys.executable, ROOT / 'tools/check-runtime.py', '--public-qt', binary], check=True)
    runtime.mkdir(parents=True)
    shutil.copy2(binary, runtime / 'systemsettings')
    for name in ('appearance-material.py', 'appearance-desktop-render.py'):
        shutil.copy2(ROOT / 'apps/settings' / name, runtime / name)
    for name in ('components', 'glass'):
        module = Path('qml/org/sequoia') / name
        source = binary.parent / module
        if not (source / 'qmldir').is_file() or not (source / f'libsequoia{name}plugin.so').is_file():
            raise RuntimeError(f'Build the shared {name} module with Appearance Hub first.')
        shutil.copytree(source, runtime / module)
    from settings_popup_style import build as build_popups
    build_popups(runtime / 'qml/org/kde/desktop')
    manifest = {
        'version': version,
        'upstream_sha256': hashlib.sha256(Path('/usr/bin/systemsettings').read_bytes()).hexdigest(),
        'binary_sha256': hashlib.sha256(binary.read_bytes()).hexdigest(),
    }
    (runtime / 'build.json').write_text(json.dumps(manifest, indent=2) + '\n')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--binary', type=Path, help='Use a matching prebuilt Hub and adjacent QML modules.')
    parser.add_argument('--sdk', type=Path)
    parser.add_argument('--prefix', type=Path, default=DATA)
    parser.add_argument('--bin-prefix', type=Path, default=Path.home() / '.local/bin')
    parser.add_argument('--remove', action='store_true')
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--force', action='store_true')
    args = parser.parse_args()
    if args.check and not args.remove:
        parser.error('--check requires --remove')
    data, bins = args.prefix.absolute(), args.bin_prefix.absolute()
    root = Path(os.path.commonpath([data, bins]))
    # Keep the existing desktop ID and command so pinned preview launchers survive.
    target = data.relative_to(root) / 'sequoia-eleven/settings-hub-preview'
    launcher = bins.relative_to(root) / 'settings-appearance-preview'
    desktop = data.relative_to(root) / 'applications/org.sequoia.AppearanceHubPreview.desktop'
    allowed = {launcher, desktop, *(target / name for name in
               ('systemsettings', 'appearance-material.py', 'appearance-desktop-render.py', 'build.json'))}
    receipt = Receipt(root, str(target / 'installation'),
                      lambda name: Path(name) in allowed or Path(name).is_relative_to(target / 'qml'))
    receipt.validate(force=args.force)
    if args.check:
        return
    if args.remove:
        if receipt.data['files'] and data == DATA.absolute():
            # Undo the Hub's pending or kept changes even outside a Plasma session.
            subprocess.run([sys.executable, ROOT / 'apps/settings/appearance-material.py',
                            'restore', '--allow-offline'], check=True)
        receipt.uninstall(force=args.force)
        print('Removed the managed Appearance Hub beta. System Settings was left in place.')
        return

    version = application_version('systemsettings')
    if version not in SETTINGS_VERSIONS:
        raise RuntimeError(f'Appearance Hub requires System Settings {" or ".join(SETTINGS_VERSIONS)}.')
    binary = args.binary.resolve() if args.binary else build(args.sdk)
    with tempfile.TemporaryDirectory(prefix='sequoia-hub-') as directory:
        stage = Path(directory)
        stage_runtime(binary, stage / target, version)
        command = stage / launcher
        command.parent.mkdir(parents=True, exist_ok=True)
        source = (ROOT / 'apps/settings/launch-hub.py').read_text()
        command.write_text(source.replace("'__SEQUOIA_HUB_TARGET__'", repr(str(root / target))))
        command.chmod(0o755)
        quoted = str(root / launcher).replace('\\', '\\\\').replace('"', '\\"').replace('`', '\\`').replace('$', '\\$')
        (stage / desktop).parent.mkdir(parents=True, exist_ok=True)
        (stage / desktop).write_text(
            '[Desktop Entry]\nType=Application\nName=Appearance Hub (BETA)\n'
            'Comment=Customize your desktop and manage Plasma settings\n'
            'Icon=preferences-desktop-theme\nExec="' + quoted + '"\nTerminal=false\n'
            'Categories=Settings;DesktopSettings;\nStartupNotify=true\n')
        # Shared desktop assets can remain active when the beta is removed.
        from glass_surfaces import ensure_appearance_themes
        ensure_appearance_themes(data)
        receipt.install(stage, force=args.force)
    print('Open Appearance Hub (BETA) from the application menu.')


if __name__ == '__main__':
    main()
