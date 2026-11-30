#!/usr/bin/env python3
"""Render and exercise Blue Hour with Qt; optionally export a short motion preview."""
import argparse
import os
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = ROOT / 'desktop/wallpapers/org.sequoia.eleven.live'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--video', type=Path)
    parser.add_argument('--dark', action='store_true', help='Verify and preview the midnight palette')
    args = parser.parse_args()
    os.environ.update(QT_QPA_PLATFORM=os.environ.get('SEQUOIA_WALLPAPER_PLATFORM', 'offscreen'),
                      QT_QPA_PLATFORMTHEME='generic', QT_STYLE_OVERRIDE='Fusion',
                      QT_NO_XDG_DESKTOP_PORTAL='1', QSG_RENDER_LOOP='basic',
                      QSG_RHI_BACKEND='opengl', QT_QUICK_BACKEND='rhi', LIBGL_ALWAYS_SOFTWARE='1')
    from PySide6.QtCore import QUrl, QElapsedTimer, QEvent, QObject
    from PySide6.QtGui import QGuiApplication, QImage
    from PySide6.QtQml import QQmlComponent, QQmlPropertyMap
    from PySide6.QtQuick import QQuickView
    from PySide6.QtTest import QTest, QSignalSpy
    app = QGuiApplication([])
    def close_view(view):
        view.close()
        view.deleteLater()
        # Dispose of the previous GL surface before creating another monitor.
        app.sendPostedEvents(None, QEvent.DeferredDelete)

    def make_view(w, h):
        view = QQuickView()
        view.setSource(QUrl.fromLocalFile(str(PACKAGE / 'contents/ui/BlueHour.qml')))
        assert view.status() == QQuickView.Ready, view.errors()
        view.setResizeMode(QQuickView.SizeRootObjectToView)
        view.resize(w, h)
        view.rootObject().setProperty('animate', False)
        view.rootObject().setProperty('darkMode', args.dark)
        view.show()
        QTest.qWait(200)
        return view, view.rootObject()

    view, scene = make_view(1280, 720)
    assert scene.property('accelerated')

    def capture(phase):
        scene.setProperty('phase', phase)
        QTest.qWait(80)
        image = view.grabWindow()
        assert not image.isNull()
        return image

    def difference(a, b):
        values = []
        for y in range(0, a.height(), 12):
            for x in range(0, a.width(), 12):
                ca, cb = a.pixelColor(x, y), b.pixelColor(x, y)
                values.append(sum(abs(ca.getRgb()[i] - cb.getRgb()[i]) for i in range(3))/3)
        return sum(values)/len(values)

    start = capture(0)
    bloom = capture(0.047)
    assert difference(start, bloom) > (3 if args.dark else 8), 'Blue bloom does not visibly expand'
    if args.dark:
        scene.setProperty('darkMode', False)
        light = capture(0)
        assert difference(start, light) > 70, 'Dark palette is not substantially darker'
        scene.setProperty('darkMode', True)
    assert difference(start, capture(1)) < 0.1, 'Animation loop has a visible seam'
    scene.setProperty('showTitle', False)
    no_title = capture(0)
    assert difference(start, no_title) > 0.25, 'Glass title does not render or cannot be hidden'
    scene.setProperty('showTitle', True)
    scene.setProperty('intensity', 0.3)
    assert difference(start, capture(0)) > 3, 'Pulse intensity has no effect'
    scene.setProperty('intensity', 1.0)
    scene.setProperty('animate', True)
    QTest.qWait(120)
    scene.setProperty('animate', False)
    paused_phase = scene.property('phase')
    QTest.qWait(120)
    assert abs(scene.property('phase') - paused_phase) < 0.00001, 'Paused wallpaper keeps advancing'
    scene.setProperty('animate', True)
    QTest.qWait(180)
    assert paused_phase < scene.property('phase') < paused_phase + 0.01, 'Resume jumps or fails to animate'
    scene.setProperty('animate', False)
    print('PASS: rendered pulse, seamless loop, glass title, intensity, pause and continuous resume')

    # Count actual phase changes and check real-time speed, including a late tick.
    scene.setProperty('phase', 0)
    changes = QSignalSpy(scene.phaseChanged)
    elapsed = QElapsedTimer()
    elapsed.start()
    scene.setProperty('animate', True)
    QTest.qWait(1000)
    scene.setProperty('animate', False)
    seconds = elapsed.elapsed() / 1000
    assert 5 <= changes.count() <= seconds * 30 + 1, changes.count()
    assert abs(scene.property('phase') * 120 - seconds) < 0.15, 'Animation speed depends on frame rate'
    print(f'PASS: bounded animation ({changes.count()/seconds:.1f} updates/s), elapsed-time motion')

    scene.setProperty('speed', 2)
    scene.setProperty('phase', 0)
    scene.setProperty('animate', True)
    QTest.qWait(60)
    before_delay = scene.property('phase')
    QTest.qSleep(150)  # Simulate a busy GUI thread without processing timer events.
    QTest.qWait(40)
    scene.setProperty('animate', False)
    assert 0.20 < (scene.property('phase') - before_delay) * 120 < 0.50, 'Late tick fails to preserve configured speed'
    scene.setProperty('speed', 1)

    for w, h in ((1600, 900), (1720, 720), (720, 1280)):
        # Qt's offscreen GL surface keeps its initial framebuffer dimensions.
        # Create a fresh desktop surface for each monitor shape.
        close_view(view)
        view, scene = make_view(w, h)
        image = capture(0.047)
        assert image.width() == w and image.height() == h
        # All corners must be painted, including on portrait/ultrawide desktops.
        corners = [image.pixelColor(x,y).alpha() for x,y in ((0,0),(w-1,0),(0,h-1),(w-1,h-1))]
        assert all(a == 255 for a in corners), (w,h,corners,scene.width(),scene.height())
        if w == 1600:
            name = 'blue-hour-dark-bloom.png' if args.dark else 'blue-hour-bloom.png'
            (ROOT / 'preview').mkdir(exist_ok=True)
            assert image.save(str(ROOT/'preview'/name))
    print('PASS: widescreen, ultrawide and portrait rendering')

    view.engine().rootContext().setContextProperty('parentLayout', None)
    component = QQmlComponent(view.engine(), QUrl.fromLocalFile(str(PACKAGE/'contents/ui/config.qml')))
    # Match the initial properties passed by Plasma's appearance settings page.
    # Merely creating the component misses host integration errors.
    dialog = QObject()
    wallpaper_config = QQmlPropertyMap()
    warnings = []
    def collect_warnings(errors):
        warnings.extend(error.toString() for error in errors)
    view.engine().warnings.connect(collect_warnings)
    config = component.createWithInitialProperties({
        'configDialog': dialog, 'wallpaperConfiguration': wallpaper_config,
        'cfg_DarkMode': args.dark,
    })
    assert config is not None, component.errors()
    assert config.property('configDialog') == dialog
    assert config.property('wallpaperConfiguration') == wallpaper_config
    assert not warnings, warnings
    view.engine().warnings.disconnect(collect_warnings)
    for key, value in {'Animate': True, 'Speed': 100, 'Intensity': 100, 'ShowTitle': True, 'DarkMode': args.dark}.items():
        assert config.setProperty('cfg_'+key, value)
        assert config.property('cfg_'+key) == value
    config.deleteLater()
    print('PASS: native wallpaper settings load and round-trip values')

    if args.video:
        close_view(view)
        view, scene = make_view(1280, 720)
        args.video.parent.mkdir(parents=True, exist_ok=True)
        # Pipe the actual Qt renders to ffmpeg; no intermediate frame files.
        encoders = subprocess.check_output(['ffmpeg', '-hide_banner', '-encoders'], text=True, stderr=subprocess.DEVNULL)
        codec = (['-c:v','libx264','-preset','fast','-crf','19'] if 'libx264' in encoders
                 else ['-c:v','libopenh264','-b:v','8M'])
        encoder = subprocess.Popen(['ffmpeg','-hide_banner','-loglevel','error','-y',
            '-f','rawvideo','-pixel_format','rgba','-video_size','1280x720','-framerate','24',
            '-i','-','-an',*codec,'-pix_fmt','yuv420p',
            '-movflags','+faststart',str(args.video.resolve())], stdin=subprocess.PIPE)
        try:
            for frame in range(24 * 16):
                image = capture(frame / (24 * 120)).convertToFormat(QImage.Format_RGBA8888)
                encoder.stdin.write(bytes(image.constBits()))
            encoder.stdin.close()
            assert encoder.wait(timeout=30) == 0
        finally:
            if encoder.poll() is None: encoder.kill(); encoder.wait()
        print('Preview:', args.video.resolve())
    close_view(view)


if __name__ == '__main__':
    main()
