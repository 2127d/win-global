#!/usr/bin/env python3
"""Verify a portable installer after extraction into a path containing spaces."""
import argparse
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--full', action='store_true', help='Also build native components and test install/refresh/removal')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='sequoia extracted installer ') as temporary:
        base = Path(temporary)
        with tarfile.open(args.archive.resolve()) as archive:
            archive.extractall(base, filter='data')
        project = base / 'Sequoia-Eleven'
        for pattern in ('apps/gwenview/*/lib/libjpeg-*/.clang-format', 'apps/*/*/android/build'):
            assert not list(project.glob(pattern)), f'Development files in installer: {pattern}'
        for relative in ('themes/application-style/SequoiaEleven/CMakeLists.txt',
                         'themes/plasma/Splash.qml', 'widgets/plasmoids/org.sequoia.startmenu/metadata.json',
                         'desktop/taskbar/CMakeLists.txt', 'tools/project_paths.py', 'docs/DEPLOYMENT.md',
                         'install.sh', 'install-gui.py', 'uninstall-gui.py', 'tools/gtk_icons.py',
                         'themes/wallpapers/SequoiaEleven/metadata.json',
                         'themes/wallpapers/SequoiaEleven/contents/images/3840x2160.png',
                         'themes/wallpapers/SequoiaEleven/contents/images_dark/3840x2160.png',
                         'desktop/spectacle-pacing/vendor/kpipewire-6.8.3.tar.xz',
                         'desktop/spectacle-pacing/kpipewire-nanosecond-pacing.patch',
                         'desktop/spectacle-pacing/launch-spectacle.py', 'tools/spectacle_pacing.py',
                         'desktop/wallpapers/org.sequoia.eleven.live/contents/shaders/blue-hour.frag.qsb',
                         'desktop/wallpapers/org.sequoia.eleven.live/contents/config/main.xml',
                         'desktop/wallpapers/org.sequoia.eleven.live/contents/ui/config.qml',
                         'desktop/wallpapers/org.sequoia.eleven.live/contents/ui/Palettes.js',
                         'desktop/wallpapers/org.sequoia.eleven.live/contents/ui/BlueHour.qml',
                         'desktop/wallpapers/org.sequoia.eleven.live/contents/ui/main.qml',
                         'tools/liquid_glass.py', 'tools/glass_surfaces.py', 'tools/build-desktop.sh',
                         'desktop/effects/liquid-glass/shaders/glass.glsl', 'desktop/effects/liquid-glass/liquidglass_v6.qrc',
                         'themes/application-style/SequoiaEleven/kstyle/sequoiaeleven-glass.json',
                         'tools/install-settings-hub-preview.py', 'tools/theme_preferences.py', 'apps/settings/launch-hub.py',
                         'apps/settings/appearance-material.py', 'apps/settings/appearance-desktop-render.py',
                         'desktop/components/popups/waylandscale.h', 'tools/check-runtime.py',
                         'apps/qrca/qrca-26.12.0.patch', 'apps/gwenview/gwenview-26.12.0.patch',
                         'tools/repair.py', 'tools/repair_gui.py', 'tools/runtime_checks.py',
                         'tools/build-live-wallpaper.py', 'tools/verify-live-wallpaper.py'):
            assert (project / relative).is_file(), relative
        for name in ('settings', 'gwenview', 'kcalc', 'kweather', 'qrca'):
            assert list((project / 'apps' / name).glob('*/CMakeLists.txt')), name
        for path in project.rglob('*'):
            if path.is_symlink():
                assert path.exists() and path.resolve().is_relative_to(project), path
        env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
                   QT_QPA_PLATFORMTHEME='generic', QT_STYLE_OVERRIDE='Fusion',
                   SEQUOIA_FULL_INSTALL_TEST='1' if args.full else '0')
        home = base / 'guest home'
        home.mkdir()
        env['HOME'] = str(home)
        for kind in ('CONFIG', 'DATA', 'STATE', 'CACHE', 'RUNTIME'):
            directory = home / kind.lower()
            directory.mkdir(mode=0o700)
            env['XDG_' + kind + ('_DIR' if kind == 'RUNTIME' else '_HOME')] = str(directory)
        env['DBUS_SESSION_BUS_ADDRESS'] = 'unix:path=' + str(base / 'no-live-session')
        for name in ('DISPLAY', 'WAYLAND_DISPLAY', 'LD_PRELOAD', 'QT_PLUGIN_PATH', 'QML_IMPORT_PATH', 'PYTHONPATH'):
            env.pop(name, None)
        # Offscreen Qt still needs a GL display for the shader, even with llvmpipe.
        if os.environ.get('DISPLAY'):
            render_env = dict(env, DISPLAY=os.environ['DISPLAY'], QT_FORCE_STDERR_LOGGING='1')
            subprocess.run(['python3', str(project / 'tools/verify-live-wallpaper.py'),
                            '--output', str(base / 'wallpaper captures')], cwd=base,
                           env=render_env, check=True, timeout=120)
        else:
            print('SKIP: no GL display available for wallpaper rendering')
        # Native widget builds validate every generated popup payload, including
        # the Union CSS tokens. This must also work without a complete checkout.
        subprocess.run(['python3', str(project / 'tools/popup_components.py'), '--check'],
                       cwd=base, env=env, check=True, timeout=30)
        for script in ('verify-clone-sources.py', 'verify-tray-compatibility.py', 'verify-tray-details-compatibility.py', 'verify-spectacle-pacing.py', 'verify-gtk-icons.py', 'verify-theme-installer.py', 'verify-installer-gui.py',
                       'verify-repair.py', 'verify-uninstaller-gui.py', 'verify-desktop-layout.py', 'verify-layout-launchers.py'):
            subprocess.run(['python3', str(project / 'tools' / script)], cwd=base,
                           env=env, check=True, timeout=900)
        qt_bins = subprocess.check_output(['qtpaths6', '--query', 'QT_INSTALL_BINS'], text=True).strip()
        subprocess.run([str(Path(qt_bins) / 'qmltestrunner'), '-input',
                        str(project / 'tools/test-support/tst_kpple_menu.qml')],
                       cwd=base, env=env, check=True, timeout=45)
        print('PASS: extracted archive, all app sources, internal symlinks, GUI, installation and removal; paths with spaces')


if __name__ == '__main__':
    main()
