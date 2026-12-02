#!/usr/bin/env python3
"""Check generated search imports and load the native weather settings page."""
import argparse
import os
from pathlib import Path
import tempfile

from preview_session import ensure_private_session
ensure_private_session()

from control_center_search import style_search_fields

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--source', type=Path, required=True,
                    help='Generated weather QML directory, with ../details beside it')
args = parser.parse_args()

with tempfile.TemporaryDirectory(prefix='sequoia-search-imports-') as temporary:
    directory = Path(temporary)
    (directory / 'details').mkdir()
    for index, search_type in enumerate(('Kirigami.SearchField', 'PlasmaExtras.SearchField', 'PE.SearchField')):
        page = directory / f'widget{index}/nested/Config.qml'
        page.parent.mkdir(parents=True)
        page.write_text('// License\nimport QtQuick 2.15\n' + search_type + ' {}\n')
    style_search_fields(directory)
    first = {p: p.read_text() for p in directory.rglob('*.qml')}
    for text in first.values():
        assert 'import "../../details" as Details\nimport QtQuick 2.15\n' in text
        assert not any(ord(c) < 32 and c not in '\n\r\t' for c in text)
    style_search_fields(directory)
    assert first == {p: p.read_text() for p in first}, 'Styling must be idempotent'

os.environ.update(QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
                  QT_QPA_PLATFORMTHEME='generic', QT_STYLE_OVERRIDE='Fusion')
from PySide6.QtCore import QObject, Slot, QUrl, QPluginLoader
from PySide6.QtQml import QQmlComponent, QQmlEngine, QQmlExpression
from PySide6.QtWidgets import QApplication


class Translations(QObject):
    @Slot(str, result=str)
    def i18n(self, text): return text

    @Slot(str, str, result=str)
    @Slot(str, str, str, result=str)
    @Slot(str, str, str, str, result=str)
    def i18nc(self, context, text, *values):
        for index, value in enumerate(values, 1):
            text = text.replace(f'%{index}', str(value))
        return text

    @Slot(str, str, int, result=str)
    def i18np(self, one, many, count): return (one if count == 1 else many).replace('%1', str(count))


app = QApplication([])
plugin = QPluginLoader('/usr/lib64/qt6/plugins/plasma/applets/org.kde.plasma.weather.so')
assert plugin.load(), plugin.errorString()
engine = QQmlEngine()
engine.addImportPath('qrc:/qt/qml')
translations = Translations()
engine.rootContext().setContextObject(translations)
components = []
for filename in ('ConfigWeatherStation.qml', 'ConfigAppearance.qml', 'ConfigUnits.qml'):
    component = QQmlComponent(engine, QUrl.fromLocalFile(str(args.source.resolve() / filename)))
    assert component.status() == QQmlComponent.Ready, component.errors()
    components.append(component)

page = components[0].createWithInitialProperties({
    'cfg_provider': '', 'cfg_placeInfo': '', 'cfg_placeDisplayName': '', 'cfg_updateInterval': 30,
})
assert page is not None, components[0].errors()


def evaluate(script):
    expression = QQmlExpression(QQmlEngine.contextForObject(page), page, script)
    value, _ = expression.evaluate()
    assert not expression.hasError(), expression.error().toString()
    return value


assert evaluate('locationListModel.hasProviders'), 'Native weather providers unavailable'
assert evaluate('searchStringEdit.enabled'), 'Station search must be enabled'
assert not page.property('hasSource')
for name, value in [('cfg_provider', 'noaa'), ('cfg_placeInfo', 'test-station'),
                    ('cfg_placeDisplayName', 'Test station')]:
    page.setProperty(name, value)
assert page.property('hasSource')
assert evaluate('weatherStationConfigPage.cfg_placeDisplayName') == 'Test station'
evaluate('updateIntervalSpin.value = 60')
assert page.property('cfg_updateInterval') == 60
page.deleteLater()
print('PASS: search imports preserved/idempotent; all three weather settings pages compile; '
      'station page instantiates with native providers, enabled search and configuration bindings.')
