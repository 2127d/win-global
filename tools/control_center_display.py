# SPDX-License-Identifier: MIT
"""Display spotlight, using Plasma brightness, theme, and Night Light controls."""
import shutil


def style_display(destination, source, replace):
    directory = destination / 'brightness'
    for path in (source / 'display').iterdir():
        if path.suffix in ('.qml', '.js') and path.name != 'Preview.qml':
            shutil.copy2(path, directory / path.name)
    path = directory / 'main.qml'
    text = replace(path.read_text(), '    id: brightnessAndColorControl\n',
                   '    id: brightnessAndColorControl\n    readonly property bool sequoiaFooterActions: true\n')
    text = replace(text, 'Plasmoid.title: i18n("Brightness & Color")',
                   'Plasmoid.title: i18n("Display")')
    text = replace(text, 'Layout.preferredWidth: Kirigami.Units.gridUnit * 20',
                   'Layout.preferredWidth: 418')
    if '        screenBrightnessControl: screenBrightnessControl' not in text:
        # Plasma 6.7 exposes the controllers through the outer QML context.
        # Pass explicit inputs to our representation without shadowing those ids.
        text = replace(text, '    id: brightnessAndColorControl\n',
                       '    id: brightnessAndColorControl\n'
                       '    readonly property var sequoiaScreenBrightness: screenBrightnessControl\n'
                       '    readonly property var sequoiaKeyboardBrightness: keyboardBrightnessControl\n')
        text = replace(text, '        readonly property var appletInterface: brightnessAndColorControl',
                       '        screenBrightnessControl: brightnessAndColorControl.sequoiaScreenBrightness\n'
                       '        keyboardBrightnessControl: brightnessAndColorControl.sequoiaKeyboardBrightness')
        popup = directory / 'PopupDialog.qml'
        popup.write_text(replace(popup.read_text(),
                                'required property NightLightItem.NightLightControl nightLightControl',
                                'required property DBus.Properties nightLightControl'))
    path.write_text(text)

    config = directory / 'main.xml'
    if not config.exists():
        config.write_text('<?xml version="1.0"?><kcfg xmlns="http://www.kde.org/standards/kcfg/1.0"><kcfgfile name=""/><group name="General"></group></kcfg>')
    text = config.read_text()
    text = replace(text, '<group name="General">', '<group name="General"><entry name="displayLayout" type="String"><default>spotlight</default></entry>')
    config.write_text(text)
