#!/usr/bin/env python3
"""Ensure changing status icons/tooltips does not rebuild the dashboard lists."""
import os
from pathlib import Path
os.environ.setdefault('QT_QPA_PLATFORM', 'offscreen')
from PySide6.QtCore import QAbstractListModel, QModelIndex, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtTest import QSignalSpy

ROOT = Path(__file__).resolve().parents[1]
NAMES = ['itemType', 'Id', 'DataEngineSource', 'Title', 'ToolTipTitle', 'ToolTipSubTitle', 'Icon', 'IconName', 'ItemIsMenu']
ROLES = {int(Qt.UserRole) + i: name.encode() for i, name in enumerate(NAMES)}

class TrayModel(QAbstractListModel):
    def __init__(self):
        super().__init__()
        self.rows = [dict(itemType='StatusNotifier', Id=name, DataEngineSource=name, Title=name,
                          ToolTipTitle=name, ToolTipSubTitle='Ready', Icon='', IconName='media-record', ItemIsMenu=False)
                     for name in ['spectacle', 'other']]
    def roleNames(self): return ROLES
    def rowCount(self, parent=QModelIndex()): return 0 if parent.isValid() else len(self.rows)
    def data(self, index, role=Qt.DisplayRole):
        return self.rows[index.row()].get(ROLES.get(role, b'').decode()) if index.isValid() else None
    def update(self, row, **values):
        self.rows[row].update(values)
        self.dataChanged.emit(self.index(row), self.index(row), [role for role, name in ROLES.items() if name.decode() in values])

app = QGuiApplication([])
engine = QQmlEngine()
model = TrayModel()
configuration = dict(showAllItems=False, shownItems=[], hiddenItems=[], extraItems=[], disabledStatusNotifiers=[])
component = QQmlComponent(engine, QUrl.fromLocalFile(str(ROOT / 'desktop/control-center/ControlItems.qml')))
items = component.createWithInitialProperties(dict(configuration=configuration, sourceModel=model))
assert items is not None, component.errors()
def settle():
    for _ in range(4): app.processEvents()
def entries(): return items.property('availableEntries').toVariant()
settle()
original = entries()
assert len(original) == 2
available_changed = QSignalSpy(items.availableEntriesChanged)
visible_changed = QSignalSpy(items.entriesChanged)
for frame in range(120):
    model.update(0, ToolTipSubTitle=f'Recorded {frame} seconds', IconName='media-record' if frame % 2 else 'media-playback-pause')
    settle()
assert entries() == original, 'Tray entry identity changed during icon/tooltip updates'
assert available_changed.count() == visible_changed.count() == 0, 'Dashboard list was replaced during a cosmetic update'
assert original[0].property('subtitle') == 'Recorded 119 seconds'
assert original[0].property('icon') == 'media-record'
configuration = dict(configuration, shownItems=['spectacle'])
items.setProperty('configuration', configuration)
settle()
assert len(items.property('entries').toVariant()) == 1
assert available_changed.count() == 0
model.beginRemoveRows(QModelIndex(), 0, 0)
model.rows.pop(0)
model.endRemoveRows()
settle()
assert entries() == [original[1]] and entries()[0].property('row') == 0
model.beginInsertRows(QModelIndex(), 1, 1)
model.rows.append(dict(model.rows[0], Id='new', DataEngineSource='new', Title='New'))
model.endInsertRows()
settle()
assert len(entries()) == 2 and entries()[0] == original[1]
print('PASS: 120 live icon/tooltip updates preserve dashboard lists; policy, removal, insertion and row indices remain correct')
