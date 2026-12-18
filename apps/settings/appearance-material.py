#!/usr/bin/env python3
"""Narrow, journaled Sequoia surface trial. No layout, icon, font or wallpaper edits."""
import argparse
import configparser
import fcntl
import json
import os
from pathlib import Path
import selectors
import shutil
import signal
import subprocess
import sys
import time

CONFIG = Path(os.environ.get('XDG_CONFIG_HOME', Path.home() / '.config'))
DATA = Path(os.environ.get('XDG_DATA_HOME', Path.home() / '.local/share'))
STATE = Path(os.environ.get('XDG_STATE_HOME', Path.home() / '.local/state')) / 'sequoia-eleven/appearance-hub'
QDBUS = shutil.which('qdbus-qt6') or shutil.which('qdbus6') or 'qdbus'
EFFECT = 'sequoia_liquid_glass_v6'


def data_file(relative):
    roots = [DATA, *(Path(path) for path in os.environ.get('XDG_DATA_DIRS', '/usr/local/share:/usr/share').split(':') if path)]
    return next((root / relative for root in roots if (root / relative).is_file()), None)


def read(file, group, key):
    config = configparser.ConfigParser(interpolation=None, strict=False, allow_no_value=True)
    config.optionxform = str
    config.read(CONFIG / file)
    return config.get(group, key, fallback=None)


def write(entry, value):
    # Plasma Theme and KWin use KConfigWatcher. Writing a file alone leaves
    # their cached theme/color state unchanged (even after KWin.reconfigure).
    command = ['kwriteconfig6', '--notify', '--file', entry['file'], '--group', entry['group'], '--key', entry['key']]
    subprocess.run(command + (['--delete'] if value is None else [value]), check=True, timeout=5, stdout=subprocess.DEVNULL, env={**os.environ, 'XDG_CONFIG_HOME': str(CONFIG)})
    if value is None:
        path = CONFIG / entry['file']
        lines = path.read_text().splitlines(keepends=True)
        section, kept = None, []
        for line in lines:
            stripped = line.strip()
            if stripped.startswith('[') and stripped.endswith(']'): section = stripped[1:-1]
            if section == entry['group'] and stripped in (entry['key'] + '[$d]', entry['key'] + '[$d]='): continue
            kept.append(line)
        if kept != lines:
            temp = path.with_suffix('.appearance-tmp'); temp.write_text(''.join(kept)); temp.replace(path)


def changed_entries(desired):
    # Only journal keys this switch owns. An unchanged value must never be
    # rewritten on Apply, Undo or recovery after an interrupted preview.
    changes = []
    for (file, group, key), value in {(f, g, k): v for f, g, k, v in desired}.items():
        before = read(file, group, key)
        if before != value:
            changes.append(dict(file=file, group=group, key=key, before=before, after=value))
    return changes


def plan(material, color_mode='current'):
    if material not in ('solid', 'transparent', 'glass'):
        raise ValueError('Unknown material')
    color = read('kdeglobals', 'Colors:Window', 'BackgroundNormal') or '242,243,245'
    channels = color.split(',')
    translucent = len(channels) == 4 and int(channels[3]) < 255
    rgb = [int(v) for v in channels[:3]]
    dark = sum(rgb) < 384
    if color_mode not in ('current', 'light', 'dark'):
        raise ValueError('Unknown color mode')
    mode = ('dark' if dark else 'light') if color_mode == 'current' else color_mode
    dark = mode == 'dark'
    palette = {}
    if color_mode != 'current':
        scheme = 'SequoiaEleven' + mode.title() + ('Solid' if material == 'solid' else 'Transparent')
        source = data_file(Path('color-schemes') / (scheme + '.colors'))
        if source is None:
            raise RuntimeError('The matching Sequoia color scheme is not installed.')
        config = configparser.ConfigParser(interpolation=None, strict=False)
        config.optionxform = str
        config.read(source)
        for group in config.sections():
            if group.startswith('Colors:') or group in ('ColorEffects:Disabled', 'ColorEffects:Inactive', 'WM'):
                for key, value in config.items(group): palette[(group, key)] = value
        color = palette.get(('Colors:Window', 'BackgroundNormal'), color)
    style = 'SequoiaElevenGlass' if material == 'glass' else 'SequoiaEleven'
    decoration = 'org.kde.sequoiaeleven.' + ('glass-adjustable' if material == 'glass' else material)
    theme = 'sequoia-eleven-' + ('glass-' if material == 'glass' else '') + mode
    from PySide6.QtCore import QLibraryInfo
    plugins = Path(QLibraryInfo.path(QLibraryInfo.LibraryPath.PluginsPath))
    plugin = plugins / 'org.kde.kdecoration3' / (decoration + '.so')
    if not plugin.is_file():
        raise RuntimeError(f'The Sequoia window decoration {decoration} is not installed.')
    if data_file(Path('plasma/desktoptheme') / theme / 'metadata.json') is None:
        raise RuntimeError(f'The Plasma theme {theme} is not installed. Reinstall Appearance Hub to restore its Light and Dark themes.')
    desired = [('kdeglobals', 'KDE', 'widgetStyle', style),
               ('kwinrc', 'org.kde.kdecoration2', 'library', decoration),
               ('kwinrc', 'Plugins', EFFECT + 'Enabled', str(material == 'glass').lower()),
               # Solid applies to application surfaces. Plasma panels retain
               # translucent artwork and still need their compositor blur.
               ('kwinrc', 'Plugins', 'blurEnabled', str(material != 'glass').lower()),
               ('plasmarc', 'Theme', 'name', theme)]
    # Transparent and Liquid Glass share the existing translucent canvas.
    # Switch installed components only. Reapplying a palette here would replace
    # custom window/header tints, and MenuOpacity belongs to the native style.
    if translucent and material != 'solid':
        if color_mode == 'current':
            return changed_entries(desired)
    else:
        opacity = {'solid': '100', 'transparent': '72', 'glass': '44'}[material]
        desired.append(('sequoiaelevenrc', 'Style', 'MenuOpacity', opacity))

    alpha = 255 if material == 'solid' else (192 if dark else 184) if material == 'transparent' else (168 if dark else 148)
    if color_mode != 'current':
        desired.extend(('kdeglobals', group, key, value) for (group, key), value in palette.items())
        desired.extend([('kdeglobals', 'General', 'ColorScheme', scheme),
                        ('kdeglobals', 'KDE', 'AutomaticLookAndFeel', 'false')])
    else:
        current_scheme = read('kdeglobals', 'General', 'ColorScheme')
        sequoia_schemes = {'SequoiaEleven' + tone + surface
                          for tone in ('Light', 'Dark') for surface in ('', 'Solid', 'Transparent')}
        if current_scheme in sequoia_schemes:
            # The native menu style also reads this identifier. Leaving it on
            # Transparent overrides MenuOpacity=100 after a Solid transition.
            # Change only the identifier; keep custom RGB/accent colors intact.
            scheme = 'SequoiaEleven' + mode.title() + ('Solid' if material == 'solid' else 'Transparent')
            desired.append(('kdeglobals', 'General', 'ColorScheme', scheme))
    for group in ('Colors:Window', 'Colors:Header'):
        for key in ('BackgroundNormal', 'BackgroundAlternate'):
            original = palette.get((group, key)) or read('kdeglobals', group, key) or color
            desired.append(('kdeglobals', group, key, ','.join(original.split(',')[:3] + [str(alpha)])))
    for key in ('activeBackground', 'inactiveBackground'):
        original = palette.get(('WM', key)) or read('kdeglobals', 'WM', key) or color
        desired.append(('kdeglobals', 'WM', key, ','.join(original.split(',')[:3] + [str(alpha)])))
    return changed_entries(desired)


def effect_call(method, *args):
    return subprocess.check_output([QDBUS, 'org.kde.KWin', '/Effects', 'org.kde.kwin.Effects.' + method, *args], text=True, timeout=8).strip()


def loaded_effects():
    # A bare property name makes qdbus probe a nonexistent method first.
    command = [QDBUS, 'org.kde.KWin', '/Effects', 'org.freedesktop.DBus.Properties.Get',
               'org.kde.kwin.Effects', 'loadedEffects']
    return set(subprocess.check_output(command, text=True, timeout=8).splitlines())


def sync_effects():
    # These are mutually exclusive providers. Disable the outgoing provider
    # before attempting the incoming one; Glass::supported() checks stock Blur.
    loaded = loaded_effects()
    glass = read('kwinrc', 'Plugins', EFFECT + 'Enabled') == 'true'
    blur_value = read('kwinrc', 'Plugins', 'blurEnabled')
    blur = blur_value != 'false' and not glass  # Stock Blur's inherited default.
    desired = {EFFECT} if glass else {'blur'} if blur else set()
    providers = {EFFECT, 'blur'}
    for name in sorted((loaded & providers) - desired):
        effect_call('unloadEffect', name)
    loaded = loaded_effects()
    for name in sorted(desired - loaded):
        if effect_call('loadEffect', name) != 'true' and name not in loaded_effects():
            raise RuntimeError('KWin could not load ' + name)
    actual = loaded_effects() & providers
    if actual != desired:
        raise RuntimeError('KWin material providers did not reach the requested state.')
    return glass


def verify_glass(info):
    # Older plugins use the same v6 ID. Check the actual compiled programs.
    if not {'fineRimShaderReady: true', 'islandShaderReady: true'} <= set(info.splitlines()):
        raise RuntimeError('KWin needs the updated Sequoia Liquid Glass effect with the soft window and panel edges.')


def refresh(*, material=None, unchanged=False):
    glass = sync_effects()
    if not unchanged:
        subprocess.run([QDBUS, 'org.kde.KWin', '/KWin', 'org.kde.KWin.reconfigure'], check=True, timeout=8, stdout=subprocess.DEVNULL)
        glass = sync_effects()
    # Verify the requested provider after KWin reloads. During rollback the
    # previous provider must remain restorable, even if it is an older build.
    if material is not None:
        if glass != (material == 'glass'):
            raise RuntimeError('KWin did not activate the selected material.')
        if glass:
            verify_glass(effect_call('supportInformation', EFFECT))
    if unchanged:
        return
    subprocess.run(['dbus-send', '--session', '--type=signal', '/KGlobalSettings', 'org.kde.KGlobalSettings.notifyChange', 'int32:0', 'int32:0'], check=True, timeout=5)
    subprocess.run(['dbus-send', '--session', '--type=signal', '/KGlobalSettings', 'org.kde.KGlobalSettings.notifyChange', 'int32:2', 'int32:0'], check=True, timeout=5)
    subprocess.run(['dbus-send', '--session', '--type=signal', '/SequoiaElevenStyle', 'org.kde.SequoiaEleven.Style.reparseConfiguration'], check=True, timeout=5)


def save(state):
    temp = STATE / 'receipt.tmp'
    temp.write_text(json.dumps(state, indent=2) + '\n')
    temp.chmod(0o600)
    temp.replace(STATE / 'receipt.json')


def kwin_running():
    from PySide6.QtDBus import QDBusConnection
    bus = QDBusConnection.sessionBus()
    if not bus.isConnected():
        return False
    reply = bus.interface().isServiceRegistered('org.kde.KWin')
    if not reply.isValid():
        raise RuntimeError('Could not check KWin availability: ' + reply.error().message())
    return reply.value()


def restore(state, *, allow_offline=False):
    if state['config'] != str(CONFIG):
        raise RuntimeError('This receipt belongs to another configuration directory.')
    for entry in reversed(state['changes']):
        # A manual edit made during the trial wins over the saved baseline.
        if read(entry['file'], entry['group'], entry['key']) == entry['after']:
            write(entry, entry['before'])
    # During removal outside Plasma the next session reads the restored files.
    # Keep live refresh failures fatal so the journal remains retryable.
    if not allow_offline or kwin_running():
        refresh()
    state['status'] = 'restored'
    save(state)


def emit(message, seconds=0):
    try:
        print(json.dumps(dict(message=message, seconds=seconds)), flush=True)
    except BrokenPipeError:
        pass  # Parent died; still complete restoration.


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('material', choices=('solid', 'transparent', 'glass', 'restore', 'recover'))
    parser.add_argument('--mode', choices=('current', 'light', 'dark'), default='current')
    parser.add_argument('--allow-offline', action='store_true', help='Allow restore without a running KWin session.')
    args = parser.parse_args()
    if args.allow_offline and args.material != 'restore':
        parser.error('--allow-offline requires restore')
    STATE.mkdir(parents=True, exist_ok=True, mode=0o700)
    with (STATE / 'lock').open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        receipt = STATE / 'receipt.json'
        previous = json.loads(receipt.read_text()) if receipt.exists() else None
        if previous and (previous['status'] == 'pending' or (args.material == 'restore' and previous['status'] == 'kept')):
            restore(previous, allow_offline=args.allow_offline)
            emit('Previous material restored. Some apps may need reopening.')
        if args.material in ('restore', 'recover'):
            if not previous or previous['status'] == 'restored': emit('No pending material test to restore.')
            return
        state = dict(version=1, config=str(CONFIG), status='pending', changes=plan(args.material, args.mode))
        if not state['changes']:
            refresh(material=args.material, unchanged=True)
            emit('The selected material is already active.')
            return
        save(state)  # Journal before the first mutation, including interrupted application.
        canceled = False
        def stop(signum, frame):
            nonlocal canceled
            canceled = True
        signal.signal(signal.SIGTERM, stop)
        signal.signal(signal.SIGINT, stop)
        try:
            for entry in state['changes']:
                write(entry, entry['after'])
            refresh(material=args.material)
            selector = selectors.DefaultSelector()
            selector.register(sys.stdin, selectors.EVENT_READ)
            deadline = time.monotonic() + 15
            last = -1
            while not canceled:
                remaining = max(0, int(deadline - time.monotonic() + 0.999))
                if remaining != last:
                    emit('Keep this material, or the previous look returns automatically.', remaining)
                    last = remaining
                if not remaining:
                    break
                if selector.select(min(1, deadline - time.monotonic())):
                    command = sys.stdin.readline().strip()
                    if command == 'keep':
                        state['status'] = 'kept'
                        save(state)
                        emit('Material kept. Undo last test can restore the previous look.')
                        return
                    break  # Revert, EOF (parent crash), or unexpected input.
        finally:
            if state['status'] == 'pending':
                restore(state)
                emit('Previous material restored. Some apps may need reopening.')


if __name__ == '__main__':
    try:
        main()
    except Exception as error:
        print(str(error), file=sys.stderr)
        raise SystemExit(1)
