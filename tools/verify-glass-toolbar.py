#!/usr/bin/env python3
"""Verify native toolbar groups on translucent light and dark canvases."""
import os
from pathlib import Path
import tempfile
config = tempfile.TemporaryDirectory(prefix='sequoia-toolbar-')
os.environ.update(XDG_CONFIG_HOME=config.name, XDG_CONFIG_DIRS=config.name)
os.environ.update(QT_QPA_PLATFORM='offscreen', QT_QPA_PLATFORMTHEME='generic')
from PySide6.QtCore import QMetaObject, Qt
from PySide6.QtGui import QPalette, QColor, QImage, QPainter
from PySide6.QtWidgets import (
    QApplication, QLineEdit, QMainWindow, QSizePolicy, QStyle, QStyleOptionToolBar, QToolBar, QToolButton, QWidget,
)


def paint_background(bar, backdrop=Qt.transparent):
    option = QStyleOptionToolBar()
    option.initFrom(bar)
    image = QImage(bar.size(), QImage.Format_ARGB32_Premultiplied)
    image.fill(backdrop)
    with QPainter(image) as painter:
        bar.style().drawControl(QStyle.CE_ToolBar, option, painter, bar)
    return image


def check_groups(area, direction, expected, glass):
    window = QMainWindow()
    window.resize(680, 680)
    window.setLayoutDirection(direction)
    bar = QToolBar()
    window.addToolBar(area, bar)
    palette = QPalette()
    palette.setColor(QPalette.Window, expected)
    palette.setColor(QPalette.WindowText, QColor('white' if expected.lightness() < 128 else 'black'))
    first = bar.addAction('One')
    second = bar.addAction('Two')
    separator = bar.addSeparator()
    third = bar.addAction('Three')
    spacer = QWidget()
    spacer.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Expanding)
    bar.addWidget(spacer)
    last = bar.addAction('Last')
    window.show()
    app.processEvents()
    bar.setPalette(palette)
    image = paint_background(bar)
    alpha = (89 if expected.lightness() < 128 else 38) if glass else 255
    for action in (first, second, third, last):
        assert image.pixelColor(bar.actionGeometry(action).center()).alpha() == alpha, 'Wrong material opacity'
    between = bar.actionGeometry(first).united(bar.actionGeometry(second)).center()
    assert image.pixelColor(between).alpha() == alpha, 'Adjacent buttons split'
    assert image.pixelColor(bar.actionGeometry(separator).center()).alpha() < 50, 'Separator filled'
    assert image.pixelColor(spacer.geometry().center()).alpha() == 0, 'Spacer filled'
    assert image.pixelColor(bar.actionGeometry(last).topLeft()).alpha() < 100, 'Squared end'
    assert bar.palette().color(QPalette.Window).alpha() == expected.alpha(), 'Canvas alpha changed'

    # The painter must preserve the existing window behind the capsule.
    for backdrop in (QColor('black'), QColor('white')):
        painted = paint_background(bar, backdrop)
        assert painted.pixelColor(between).alpha() == 255
        assert painted.pixelColor(spacer.geometry().center()) == backdrop
        if glass:
            assert abs(painted.pixelColor(between).red() - backdrop.red()) <= alpha

    old_center = bar.actionGeometry(last).center()
    last.setVisible(False)
    app.processEvents()
    assert paint_background(bar).pixelColor(old_center).alpha() == 0, 'Hidden action left an island'
    if area == Qt.TopToolBarArea:
        field = QLineEdit()
        bar.addWidget(field)
        app.processEvents()
        assert field.isVisible() and paint_background(bar).pixelColor(field.geometry().center()).alpha() == 0, 'Double field background'
        for index in range(15):
            bar.addAction(f'Action {index}')
        window.resize(300, 240)
        app.processEvents()
        overflow = bar.findChild(QToolButton, 'qt_toolbar_ext_button')
        assert overflow and overflow.isVisible(), 'Missing overflow button'
        assert paint_background(bar).pixelColor(overflow.geometry().center()).alpha() == alpha, 'Overflow button lost its surface'
    window.close()
    window.deleteLater()


app = QApplication([])
for name in ('SequoiaEleven', 'SequoiaElevenGlass'):
    kwin = Path(config.name) / 'kwinrc'
    kwin.unlink(missing_ok=True)
    assert app.setStyle(name), name
    for dark in (False, True):
        color = QColor(37, 38, 41, 168) if dark else QColor(242, 243, 245, 148)
        for area in (Qt.TopToolBarArea, Qt.LeftToolBarArea):
            for direction in (Qt.LeftToRight, Qt.RightToLeft):
                check_groups(area, direction, color, name.endswith("Glass"))
        print('PASS', name, 'dark' if dark else 'light', 'horizontal and vertical islands, LTR and RTL')
    for enabled in (True, False, True, False):
        kwin.write_text(f'[Plugins]\nsequoia_liquid_glass_v6Enabled={str(enabled).lower()}\n')
        assert QMetaObject.invokeMethod(app.style(), 'configurationChanged', Qt.DirectConnection)
        check_groups(Qt.TopToolBarArea, Qt.LeftToRight, color, enabled)
    print('PASS', name, 'material changes while the original style stays loaded')
