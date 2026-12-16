#!/usr/bin/env python3
"""Validate and capture Sequoia Digital Clock using private XDG paths and D-Bus."""
import os
import hashlib
import json
import re
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile

ROOT = Path(__file__).resolve().parents[1]
PLUGIN = 'org.sequoia.digitalclock'


def native_child(library):
    compositor = subprocess.Popen(['kwin_wayland', '--virtual', '--width', '1280', '--height', '900',
                                   '--no-lockscreen', '--no-global-shortcuts', '--socket', 'sequoia-clock-test'])
    try:
        socket = Path(os.environ['XDG_RUNTIME_DIR']) / 'sequoia-clock-test'
        for _ in range(100):
            if socket.exists():
                break
            if compositor.poll() is not None:
                raise RuntimeError('Private clock compositor exited')
            time.sleep(.1)
        assert socket.exists(), 'Private clock compositor did not start'
        env = dict(os.environ, QT_QPA_PLATFORM='wayland', WAYLAND_DISPLAY='sequoia-clock-test',
                   QT_QUICK_BACKEND='rhi', QSG_RHI_BACKEND='opengl', LIBGL_ALWAYS_SOFTWARE='1', LD_PRELOAD=library)
        return subprocess.run(['plasmawindowed', PLUGIN], env=env, timeout=25).returncode
    finally:
        compositor.terminate()
        try:
            compositor.wait(timeout=5)
        except subprocess.TimeoutExpired:
            compositor.kill()
            compositor.wait()


def main():
    subprocess.run([sys.executable, str(ROOT / 'tools/build-digital-clock.py')], check=True)
    subprocess.run([sys.executable, str(ROOT / 'tools/verify-digital-clock-compatibility.py')], check=True)
    test_name = 'verify-clock-sidebar' if '--sidebar' in sys.argv else 'verify-digital-clock'
    library = ROOT / f'.staging/{test_name}.so'
    library.parent.mkdir(exist_ok=True)
    flags = shlex.split(subprocess.check_output(
        ['pkg-config', '--cflags', '--libs', 'Qt6Quick', 'Qt6Widgets', 'Qt6Test'], text=True))
    subprocess.run(['c++', '-std=c++17', '-fPIC', '-shared',
                    str(ROOT / f'tools/{test_name}.cpp'), '-o', str(library), *flags,
                    *(['-lnotificationmanager'] if '--sidebar' in sys.argv else [])], check=True)
    for mode in ('light', 'dark'):
        capture_name = 'clock-sidebar' if '--sidebar' in sys.argv else 'digital-clock'
        with tempfile.TemporaryDirectory(prefix='sequoia-clock-', ignore_cleanup_errors=True) as temporary:
            stage = Path(temporary)
            env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
                       QT_QPA_PLATFORMTHEME='generic', QT_STYLE_OVERRIDE='Fusion', QT_NO_XDG_DESKTOP_PORTAL='1', QT_FORCE_STDERR_LOGGING='1',
                       SEQUOIA_CLOCK_CAPTURE=str(ROOT / f'preview/{capture_name}-{mode}'))
            if '--desktop-style' in sys.argv or '--built-style' in sys.argv:
                env.update(QT_QPA_PLATFORMTHEME='kde', QT_STYLE_OVERRIDE='SequoiaEleven',
                           QT_QUICK_CONTROLS_STYLE='org.kde.desktop')
            for key in ('DISPLAY', 'WAYLAND_DISPLAY', 'LD_PRELOAD', 'QML_IMPORT_PATH', 'QT_PLUGIN_PATH'):
                env.pop(key, None)
            if '--built-style' in sys.argv:
                plugin_dir = subprocess.check_output(['qtpaths6', '--query', 'QT_INSTALL_PLUGINS'], text=True).strip()
                staged_plugins = ROOT / '.staging/desktop' / plugin_dir.lstrip('/')
                assert (staged_plugins / 'styles/sequoiaeleven6.so').exists(), 'Build the desktop style first'
                env['QT_PLUGIN_PATH'] = str(staged_plugins)
            for kind in ('CONFIG', 'DATA', 'STATE', 'CACHE', 'RUNTIME'):
                directory = stage / kind.lower()
                directory.mkdir(mode=0o700)
                env[f'XDG_{kind}_' + ('DIR' if kind == 'RUNTIME' else 'HOME')] = str(directory)
            if '--sidebar' in sys.argv:
                # Deterministic weather fixture: no network or user's KWeather data.
                weather_config = stage / 'config/kweather/kweatherrc'
                weather_config.parent.mkdir()
                weather_config.write_text('[General]\ntemperatureUnits=Fahrenheit\n[WeatherLocations][test]\nindex=0\nlocationName=Tooele\nlatitude=40.53078\nlongitude=-112.29828\n')
                location = dict(city='Tooele', latitude=40.53078, longitude=-112.29828, fahrenheit=True, source='KWeather')
                key = hashlib.sha256(json.dumps(location, sort_keys=True).encode()).hexdigest()[:20]
                cache = stage / 'cache/sequoia-clock'
                cache.mkdir()
                (cache / (key + '.json')).write_text(json.dumps(dict(location, temperature=34, unit='°F', high=44, low=29,
                    description='Cloudy', icon='weather-overcast', fetched=time.time(), stale=False,
                    hourly=[dict(hour=(22+i)%24, temperature=34-i, icon='weather-overcast') for i in range(6)])))
            with zipfile.ZipFile(ROOT / 'dist/widgets/sequoia-digital-clock.plasmoid') as archive:
                archive.extractall(stage / f'data/plasma/plasmoids/{PLUGIN}')
            shutil.copytree(ROOT / f'themes/plasma/desktoptheme/sequoia-eleven-{mode}',
                            stage / f'data/plasma/desktoptheme/sequoia-eleven-{mode}')
            (stage / 'config/plasmarc').write_text(f'[Theme]\nname=sequoia-eleven-{mode}\n')
            material = 'Transparent' if '--transparent' in sys.argv else ''
            shutil.copy2(ROOT / f'themes/color-schemes/SequoiaEleven{mode.title()}{material}.colors', stage / 'config/kdeglobals')
            (stage / 'data/icons').symlink_to(ROOT / 'themes/icons')
            with (stage / 'config/kdeglobals').open('a') as config:
                config.write(f'\n[Icons]\nTheme=SequoiaTahoe{"-dark" if mode == "dark" else ""}\n')
            logfile = ROOT / f'preview/{capture_name}-{mode}.log'
            command = (['dbus-run-session', '--', sys.executable, str(Path(__file__).resolve()), '--native-child', str(library)]
                       if '--native' in sys.argv else
                       ['dbus-run-session', '--', 'env', f'LD_PRELOAD={library}', 'plasmawindowed', PLUGIN])
            with logfile.open('w') as log:
                result = subprocess.run(command, env=env, stdout=log, stderr=log, timeout=60)
            output = logfile.read_text()
            errors = [line for line in output.splitlines() if any(word in line for word in
                      ('ReferenceError:', 'TypeError:', 'Cannot assign', 'Unable to assign [undefined]', 'Binding loop detected', 'is not a type', 'unavailable'))
                      # Plasma's nested Time Zones PageRow has no global header.
                      # Reproduced with the unmodified settings frame; insertion and
                      # removal both warn, even though the page and its controls work.
                      and not re.fullmatch(r'file:///usr/lib64/qt6/qml/org/kde/kirigami/controls/PageRow.qml:(1126|1132|1133|1139): TypeError: Value is null and could not be converted to an object', line)]
            if result.returncode or errors or 'PASS:' not in output:
                raise RuntimeError(output)
            print('\n'.join(mode + ': ' + line for line in output.splitlines() if line.startswith('PASS:')))


if __name__ == '__main__':
    if '--native-child' in sys.argv:
        raise SystemExit(native_child(sys.argv[-1]))
    main()
