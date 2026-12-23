# SPDX-License-Identifier: MIT
"""Power presentation using native battery, profile, and inhibition controls."""
import shutil


def style_power(destination, source, replace):
    directory = destination / 'battery'
    for path in (source / 'power').glob('*.qml'):
        if path.name != 'Preview.qml':
            shutil.copy2(path, directory / path.name)
    path = directory / 'main.qml'
    text = replace(path.read_text(), '    id: batterymonitor\n',
                   '    id: batterymonitor\n    readonly property bool sequoiaFooterActions: true\n')
    if 'onInhibitionAllowedRequested:' not in text:
        text = replace(text, '        onInhibitionChangeRequested: inhibit => {',
                       '        onInhibitionAllowedRequested: (name, reason, allowed) => {\n'
                       '            inhibitionControl.setInhibitionAllowed(name, reason, allowed);\n'
                       '        }\n\n'
                       '        onInhibitionChangeRequested: inhibit => {')
    path.write_text(text)
    # Keep KDE's per-application allow/unblock behavior, reasons and lid warning.
    # The redesigned view supplies the manual control and its explanatory text.
    path = directory / 'InhibitionItem.qml'
    text = replace(path.read_text(), '    id: root\n', '''    id: root
    property bool detailsOnly: false
    leftPadding: detailsOnly ? 0 : 12
    rightPadding: detailsOnly ? 0 : 12
    topPadding: detailsOnly ? 0 : 10
    bottomPadding: detailsOnly ? 0 : 10
''')
    text = replace(text, '    background.visible: true', '    background.visible: !detailsOnly')
    if 'signal inhibitionAllowedRequested(' not in text:
        text = replace(text, '    signal inhibitionChangeRequested(bool inhibit)',
                       '    signal inhibitionChangeRequested(bool inhibit)\n'
                       '    signal inhibitionAllowedRequested(string name, string reason, bool allowed)')
        for allowed in ('false', 'true'):
            text = replace(text, f'pmControl.setInhibitionAllowed(appName, reason, {allowed})',
                           f'root.inhibitionAllowedRequested(appName, reason, {allowed})')
    # Plasma 6.7 calls this icon "icon"; 6.8 gives it a specific id.
    icon_id = 'inhibitionIcon' if '            id: inhibitionIcon\n' in text else 'icon'
    text = replace(text, f'            id: {icon_id}\n', f'            id: {icon_id}\n            visible: !root.detailsOnly\n')
    text = replace(text, '                id: inhibitionSwitch\n', '                id: inhibitionSwitch\n                visible: !root.detailsOnly\n')
    text = replace(text, '                visible: root.isManuallyInhibited\n', '                visible: root.isManuallyInhibited && !root.detailsOnly\n')
    # Use the same padded glass pills as the power modes. The native hint
    # label wraps while the action keeps enough space for its icon and text.
    text = replace(text, '            spacing: Kirigami.Units.smallSpacing\n',
                   '            spacing: root.detailsOnly ? 6 : Kirigami.Units.smallSpacing\n')
    text = replace(text, '                    required property var behaviors\n',
                   '                    required property var behaviors\n                    spacing: 5\n')
    for button in ('suppressInhibitionMenuButton', 'allowInhibitionMenuButton'):
        text = replace(text, f'                    Details.DetailButton {{\n                        id: {button}\n',
                       f'                    PowerActionButton {{\n                        id: {button}\n'
                       '                        compact: true\n'
                       '                        Layout.minimumWidth: implicitWidth\n')
    path.write_text(text)
