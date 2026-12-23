#!/usr/bin/env python3
"""Exercise detail transforms against installed Plasma 6.7 and 6.8 QML."""
import importlib.util
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import Mock, patch

from control_center_bluetooth import style_bluetooth
from control_center_printers import style_printers
from control_center_power import style_power
from control_center_clipboard import style_clipboard
from control_center_dwell import style_dwell
from control_center_display import style_display

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / 'tools/test-support/tray-compatibility'
SOURCE = ROOT / 'desktop/control-center'
spec = importlib.util.spec_from_file_location('tray', ROOT / 'tools/install-control-center.py')
tray = importlib.util.module_from_spec(spec)
with patch('subprocess.check_output', return_value='/test/qt6/plugins\n'):
    spec.loader.exec_module(tray)


class DetailCompatibilityTests(unittest.TestCase):
    def test_native_models_actions_and_layout_survive(self):
        for version in ('6.7.5', '6.8.3'):
            with self.subTest(version=version), tempfile.TemporaryDirectory() as temp:
                destination = Path(temp) / 'details'
                shutil.copytree(FIXTURES / ('details-' + version), destination)
                for transform in (style_bluetooth, style_printers, style_power, style_clipboard, style_display):
                    transform(destination, SOURCE, tray.replace)
                display = (destination / 'brightness/main.qml').read_text()
                self.assertIn('screenBrightnessControl: ', display)
                self.assertIn('keyboardBrightnessControl: ', display)
                popup = (destination / 'brightness/PopupDialog.qml').read_text()
                control_type = 'DBus.Properties' if version == '6.7.5' else 'NightLightItem.NightLightControl'
                self.assertIn('required property ' + control_type + ' nightLightControl', popup)
                toolbar = (destination / 'bluetooth/Toolbar.qml').read_text()
                actions = '[root.toggleBadgeAction, root.configureAction]' if version == '6.7.5' else '[root.toggleBadgeAction]'
                self.assertIn('nativeActions: ' + actions, toolbar)
                printers = (destination / 'printmanager/main.qml').read_text()
                for binding in ('serverUnavailable: root.serverUnavailable', 'printersModel: printersModelId',
                                'printersModelError: root.printersModelError', 'printerJobsModel: jobsModel',
                                'onModelReset: root.printerCount = rowCount()'):
                    self.assertIn(binding, printers)
                if version == '6.7.5':
                    self.assertIn('property alias serverUnavailable: printersModelId.serverUnavailable', printers)
                inhibition = (destination / 'battery/InhibitionItem.qml').read_text()
                self.assertEqual(inhibition.count('visible: !root.detailsOnly'), 2)
                self.assertIn('signal inhibitionAllowedRequested(', inhibition)
                self.assertEqual(inhibition.count('onClicked: root.inhibitionAllowedRequested('), 2)
                for button in ('suppressInhibitionMenuButton', 'allowInhibitionMenuButton'):
                    self.assertIn(f'PowerActionButton {{\n                        id: {button}\n                        compact: true', inhibition)
                self.assertNotIn('pmControl.', inhibition)
                self.assertIn('inhibitionControl.setInhibitionAllowed(name, reason, allowed)',
                              (destination / 'battery/main.qml').read_text())
                clipboard = (destination / 'clipboard/views/ClipboardMenu.qml').read_text()
                self.assertEqual(clipboard.count('\n        spacing: 10\n'), 1)
                self.assertNotIn('\n        spacing: Kirigami.Units.smallSpacing\n', clipboard)
                self.assertIn('clipboardMenu.model.sourceCount', clipboard)
                if version == '6.7.5':
                    self.assertIn('topMargin: 6', clipboard)
                else:
                    self.assertIn('header: Item { implicitHeight: 6 }', clipboard)

    def test_unknown_bluetooth_menu_still_fails(self):
        with tempfile.TemporaryDirectory() as temp:
            destination = Path(temp) / 'details'
            shutil.copytree(FIXTURES / 'details-6.7.5', destination)
            path = destination / 'bluetooth/Toolbar.qml'
            path.write_text(path.read_text().replace('action: configureAction', 'action: unknownAction'))
            with self.assertRaisesRegex(RuntimeError, 'integration anchor'):
                style_bluetooth(destination, SOURCE, tray.replace)

    def test_missing_optional_dwell_does_not_load_plugin(self):
        with tempfile.TemporaryDirectory() as temp:
            extract = Mock()
            self.assertEqual(style_dwell(Path(temp), SOURCE, Path(temp), extract, tray.replace), [])
            extract.assert_not_called()


if __name__ == '__main__':
    unittest.main()
