"""Render Blue Hour stills from the same QML scene as the live wallpaper."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
WALLPAPER_ID = DEFAULT_WALLPAPER_ID = 'SequoiaEleven'
LIVE_WALLPAPER_ID = 'org.sequoia.eleven.live'


def migrate_retired_settings(data, config, retired_ids):
    """Replace only retired Image selections through Plasma, or KConfig offline."""
    settings = config / 'plasma-org.kde.plasma.desktop-appletsrc'
    if not settings.is_file():
        return
    pattern = re.compile(r'(?:^|/)(' + '|'.join(map(re.escape, retired_ids)) + r')(?=/|#|$)')
    groups, edits = [], []
    for line in settings.read_text().splitlines():
        if line.startswith('['):
            groups = re.findall(r'\[([^]]+)\]', line)
        elif groups and line.startswith('Image=') and pattern.search(line[6:]):
            edits.append((groups, line[6:]))
    replacement = (data / 'wallpapers' / WALLPAPER_ID).resolve().as_uri() + '/'
    if not edits:
        return
    if os.environ.get('DBUS_SESSION_BUS_ADDRESS'):
        script = []
        for groups, old in edits:
            script.append('var c=ConfigFile("plasma-org.kde.plasma.desktop-appletsrc",' + json.dumps(groups[0]) + ');')
            for group in groups[1:]:
                script.append('c=ConfigFile(c,' + json.dumps(group) + ');')
            script.append('if(c.readEntry("Image","")===' + json.dumps(old) + ')c.writeEntry("Image",' + json.dumps(replacement) + ');')
        # Update live wallpaper objects as well as inactive/saved groups.
        script.insert(0, 'desktops().forEach(d=>{d.currentConfigGroup=["Wallpaper","org.kde.image","General"];'
                      'if(new RegExp(' + json.dumps(pattern.pattern) + ').test(d.readConfig("Image","")))'
                      '{d.writeConfig("Image",' + json.dumps(replacement) + ');d.writeConfig("DynamicMode",0);}});')
        subprocess.run(['qdbus-qt6', 'org.kde.plasmashell', '/PlasmaShell',
                        'org.kde.PlasmaShell.evaluateScript', '\n'.join(script)], check=True)
    else:
        for groups, _ in edits:
            command = ['kwriteconfig6', '--file', str(settings)]
            for group in groups:
                command += ['--group', group]
            subprocess.run([*command, '--key', 'Image', replacement], check=True)


def capture_scene(scene):
    """Render the item directly. Offscreen GL windows can have an empty framebuffer."""
    from PySide6.QtTest import QSignalSpy
    result = scene.grabToImage()
    if not result or not QSignalSpy(result.ready).wait(10000):
        raise RuntimeError('Blue Hour scene capture timed out')
    image = result.image()
    if image.isNull() or not image.pixelColor(0, 0).alpha():
        raise RuntimeError('Blue Hour scene capture returned an empty frame')
    return image


def build_wallpaper():
    os.environ.update(QT_QPA_PLATFORM='offscreen', QT_QPA_PLATFORMTHEME='generic',
                      QT_STYLE_OVERRIDE='Fusion', QT_NO_XDG_DESKTOP_PORTAL='1',
                      QSG_RENDER_LOOP='basic', QSG_RHI_BACKEND='opengl',
                      QT_QUICK_BACKEND='rhi', LIBGL_ALWAYS_SOFTWARE='1')
    from PySide6.QtCore import QUrl, Qt, QEvent
    from PySide6.QtGui import QGuiApplication
    from PySide6.QtQuick import QQuickView
    from PySide6.QtTest import QTest

    app = QGuiApplication.instance() or QGuiApplication([])
    package = ROOT / 'themes/wallpapers' / WALLPAPER_ID
    package.mkdir(parents=True, exist_ok=True)
    # Retire the old vector backdrop; Blue Hour's shader/QML is the source now.
    shutil.rmtree(package / 'contents/sources', ignore_errors=True)
    (package / 'LICENSE').write_text((ROOT / 'LICENSE').read_text())
    scene = ROOT / 'desktop/wallpapers' / LIVE_WALLPAPER_ID / 'contents/ui/BlueHour.qml'
    for mode in ('light', 'dark'):
        view = QQuickView()
        view.setResizeMode(QQuickView.SizeRootObjectToView)
        view.setSource(QUrl.fromLocalFile(str(scene)))
        if view.status() != QQuickView.Ready:
            raise RuntimeError(str(view.errors()))
        view.resize(3840, 2160)
        view.rootObject().setProperty('animate', False)
        view.rootObject().setProperty('darkMode', mode == 'dark')
        view.rootObject().setProperty('phase', 0.047)
        view.show()
        QTest.qWait(250)
        image = capture_scene(view.rootObject())
        if image.isNull() or not view.rootObject().property('accelerated'):
            raise RuntimeError('Blue Hour stills require the Qt shader renderer')
        folder = package / 'contents' / ('images_dark' if mode == 'dark' else 'images')
        folder.mkdir(parents=True, exist_ok=True)
        for width, height in ((3840, 2160), (1920, 1080)):
            scaled = image.scaled(width, height, Qt.KeepAspectRatio, Qt.SmoothTransformation)
            if not scaled.save(str(folder / f'{width}x{height}.png')):
                raise RuntimeError('Could not save Blue Hour still')
        preview = ROOT / 'preview' / f'wallpaper-{mode}.png'
        preview.parent.mkdir(parents=True, exist_ok=True)
        image.scaled(960, 540, Qt.KeepAspectRatio, Qt.SmoothTransformation).save(str(preview))
        view.close()
        view.deleteLater()
        app.sendPostedEvents(None, QEvent.DeferredDelete)
    (package / 'metadata.json').write_text(json.dumps({
        'KPackageStructure': 'Wallpaper/Images',
        'KPlugin': {
            'Id': WALLPAPER_ID, 'Name': 'Sequoia Eleven — Blue Hour (Still)',
            'Description': 'Blue Hour glass lettering and blue/violet gradients, with matching light and dark appearances.',
            'License': 'MIT', 'Version': '2.0.0',
        },
        'X-KDE-PlasmaImageWallpaper-AccentColor': {'Light': '#3478f6', 'Dark': '#8db3ff'},
    }, indent=2) + '\n')
    return package


if __name__ == '__main__':
    print('Built wallpaper:', build_wallpaper())
