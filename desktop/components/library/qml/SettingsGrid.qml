// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Layouts

// Controlled component: the host owns values and persistence, including Apply/Reset.
GridLayout {
    id: grid
    property Theme theme: Theme {}
    required property Item backdropItem
    property var model: []
    property int maximumColumns: 3
    property real minimumCellWidth: 160
    signal settingEdited(string key, var value)
    signal actionRequested(string key)
    columns: Math.max(1, Math.min(maximumColumns, Math.floor((width + columnSpacing) / (minimumCellWidth + columnSpacing))))
    columnSpacing: Tokens.gap
    rowSpacing: Tokens.gap
    uniformCellWidths: true
    Repeater {
        model: grid.model.length
        SettingTile {
            required property int index
            spec: grid.model[index]
            theme: grid.theme
            backdropItem: grid.backdropItem
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            onEdited: function(value) { grid.settingEdited(spec.key, value); }
            onActionRequested: grid.actionRequested(spec.key)
        }
    }
}
