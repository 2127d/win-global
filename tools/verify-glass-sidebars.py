#!/usr/bin/env python3
"""Compare native sidebar and toolbar surfaces during live material changes."""
import os
from pathlib import Path
import tempfile

config = tempfile.TemporaryDirectory(prefix='sequoia-sidebars-')
root = Path(config.name)
os.environ.update(XDG_CONFIG_HOME=config.name, XDG_CONFIG_DIRS=config.name,
                  QT_QPA_PLATFORM='offscreen', QT_QPA_PLATFORMTHEME='generic', QT_STYLE_OVERRIDE='Fusion')

from PySide6.QtCore import QMetaObject, QPoint, Qt
from PySide6.QtGui import QColor, QImage, QPalette, QRegion
from PySide6.QtWidgets import QApplication, QDockWidget, QFrame, QListWidget, QMainWindow, QWidget


def frame(widget):
    image = QImage(widget.size(), QImage.Format_ARGB32_Premultiplied)
    image.fill(Qt.transparent)
    widget.render(image, QPoint(), QRegion(), QWidget.RenderFlags())
    return image


def check(style, dark):
    assert app.setStyle(style)
    window = QMainWindow()
    window.resize(840, 540)
    bar = window.addToolBar('Navigation')
    action = bar.addAction('Open')
    dock = QDockWidget('Places')
    title = QWidget()
    title.setFixedHeight(0)
    dock.setTitleBarWidget(title)
    places = QListWidget()
    places.setFrameShape(QFrame.NoFrame)
    places.addItems([f'Folder {n}' for n in range(50)])
    dock.setWidget(places)
    window.addDockWidget(Qt.LeftDockWidgetArea, dock)
    nav = QListWidget()
    nav.setFrameShape(QFrame.NoFrame)
    nav.setProperty('_kde_side_panel_view', True)
    nav.resize(220, 300)
    content = QListWidget()
    window.setCentralWidget(content)
    window.show()
    nav.show()
    app.processEvents()
    app.processEvents()
    palette = QPalette()
    palette.setColor(QPalette.Window, QColor(37, 38, 41, 168) if dark else QColor(242, 243, 245, 148))
    palette.setColor(QPalette.WindowText, QColor('white' if dark else 'black'))
    for widget in (dock, nav, bar, content):
        widget.setPalette(palette)
    alpha = 89 if dark else 38
    for glass, sidebars, toolbars in ((True, True, True), (True, False, True), (True, False, False),
                                      (True, True, False), (False, True, True), (True, True, True)):
        (root / 'kwinrc').write_text(f'[Plugins]\nsequoia_liquid_glass_v6Enabled={str(glass).lower()}\n')
        (root / 'sequoiaelevenrc').write_text(
            f'[Style]\nGlassSidebars={str(sidebars).lower()}\nGlassToolBars={str(toolbars).lower()}\n')
        assert QMetaObject.invokeMethod(app.style(), 'configurationChanged', Qt.DirectConnection)
        app.processEvents()
        toolbar = frame(bar).pixelColor(bar.actionGeometry(action).center())
        assert toolbar.alpha() == (alpha if glass and toolbars else 255), toolbar
        if not toolbars:
            assert toolbar == (QColor(37, 38, 41) if dark else QColor('white')), toolbar
        for widget in (dock, nav):
            image = frame(widget)
            center = image.pixelColor(widget.rect().center())
            if glass and sidebars:
                assert center.alpha() == alpha, (widget, center)
                if toolbars:
                    assert center == toolbar, (widget, center, toolbar)
            else:
                assert center.alpha() == 255, (widget, center)
                if not toolbars:
                    for y in (40, image.height() // 2, image.height() - 40):
                        assert image.pixelColor(image.width() // 2, y) == toolbar, 'Sidebar tint differs from toolbar'
            # A 22px radius leaves this point outside the fill even in solid mode.
            assert image.pixelColor(10, 10).alpha() < 32, 'Sidebar corners too square'
        assert frame(content).pixelColor(content.rect().center()).alpha() == 255, 'Content became translucent'
    for area in (Qt.LeftDockWidgetArea, Qt.RightDockWidgetArea):
        window.addDockWidget(area, dock)
        window.resize(720, 280)
        app.processEvents()
        places.scrollToBottom()
        app.processEvents()
        assert places.viewport().mapTo(dock, QPoint()).y() >= 12, 'Rows escape the top edge'
        assert frame(dock).pixelColor(dock.rect().center()).alpha() == alpha
    window.addDockWidget(Qt.BottomDockWidgetArea, dock)
    app.processEvents()
    app.processEvents()
    assert frame(dock).pixelColor(dock.rect().center()).alpha() == 255, 'Bottom dock changed'
    app.setStyle('Fusion')
    app.processEvents()
    assert places.frameShape() == QFrame.NoFrame and nav.frameShape() == QFrame.NoFrame
    window.close()
    nav.close()
    print('PASS', style, 'dark' if dark else 'light', 'glass, rounded corners, solid override, scrolling and docking')


app = QApplication([])
for name in ('SequoiaEleven', 'SequoiaElevenGlass'):
    for mode in (False, True):
        check(name, mode)
