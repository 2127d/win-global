#!/usr/bin/env python3
"""Check complete tray transformations and execute the generated menu handlers."""
import importlib.util
import json
from pathlib import Path
import re
import unittest
from unittest.mock import patch

from PySide6.QtCore import QCoreApplication
from PySide6.QtQml import QJSEngine

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / 'tools/test-support/tray-compatibility'
# Loading this transform must not require a Plasma plugin or qtpaths in unit tests.
spec = importlib.util.spec_from_file_location('tray_installer', ROOT / 'tools/install-control-center.py')
tray = importlib.util.module_from_spec(spec)
with patch('subprocess.check_output', return_value='/test/qt6/plugins\n'):
    spec.loader.exec_module(tray)
APP = QCoreApplication.instance() or QCoreApplication([])


def expression(text, name):
    match = re.search(r'^\s*(?:(?:readonly )?property [\w.]+ )?' + re.escape(name) + r': (.+)$', text, re.M)
    if not match:
        raise AssertionError('Missing generated binding: ' + name)
    return match[1]


def handler(text, name):
    start = text.index(name + ': {') + len(name + ': ')
    depth = 0
    for end in range(start, len(text)):
        if text[end] == '{':
            depth += 1
        elif text[end] == '}':
            depth -= 1
            if not depth:
                return text[start:end + 1]
    raise AssertionError('Unterminated handler: ' + name)


def action_button(text):
    start = text.index('                id: actionsButton')
    end = text.index('                id: configureButton', start)
    return text[start:end]


class TrayCompatibilityTests(unittest.TestCase):
    def transformed(self):
        for path in sorted(FIXTURES.glob('ExpandedRepresentation-*.qml')):
            yield path.name, tray.style_expanded_representation(path.read_text())

    def test_complete_kde_sources_transform(self):
        self.assertEqual(len(list(FIXTURES.glob('ExpandedRepresentation-*.qml'))), 3)
        for version, text in self.transformed():
            with self.subTest(version=version):
                self.assertEqual(text.count('property bool showAsMenu:'), 1)
                self.assertIn('primaryActionButtons.overflow.concat(regularActions)', text)
                self.assertIn('visibleActions === 1 ? actions[0] : null', text)
                self.assertIn('popup.goHome()', text)
                self.assertIn('actionsButton.applet?.plasmoid.internalAction("configure")?.text ?? ""', text)
                self.assertIn('ControlNavigation {', text)
                self.assertIn('animateChanges: popup.navigating', text)
                self.assertIn('actionsButton.hasNativeSubmenus ? actionsButton.actions : []', text)
                if '6.8.3' in version:
                    self.assertIn('singleAction.alwaysShowAsMenu === true', text)
                    self.assertIn('systemTrayState.activeApplet?.backAction.trigger()', text)
                else:
                    self.assertNotIn('if (visibleActions > 1)', text)

    def test_generated_menu_bindings_and_handlers(self):
        for version, text in self.transformed():
            button = action_button(text)
            for count, overflow, forced, native, enabled in (
                (0, 0, False, False, False),
                (1, 0, False, False, True),
                (1, 0, False, False, False),
                (2, 0, False, False, True),
                (1, 1, False, False, True),
                (1, 1, False, True, True),
                (2, 0, False, True, True),
                (1, 0, True, False, True),
            ):
                with self.subTest(version=version, count=count, overflow=overflow,
                                  forced=forced, native=native, enabled=enabled):
                    engine = QJSEngine()
                    def evaluate(script):
                        value = engine.evaluate(script)
                        self.assertFalse(value.isError(), value.toString())
                        return value
                    state = dict(enabled=enabled, checkable=True, checked=True,
                                 alwaysShowAsMenu=forced, text='Example', menu={} if native else None)
                    evaluate('var triggerCount = 0, quickOpens = 0, nativeOpens = 0, closes = 0;'
                             'var action = ' + json.dumps(state) + '; action.trigger = () => ++triggerCount;'
                             f'var actions = Array({count}).fill(action);'
                             f'var primaryActionButtons = {{overflow: Array({overflow}).fill(action)}};'
                             'var visibleActions = actions.length;'
                             'var actionsButton = {};'
                             'var headerMenu = {visible: false, openFor: () => ++quickOpens, close: () => ++closes};'
                             'var configMenu = {openRelative: () => ++nativeOpens, close: () => ++closes};')
                    for name in ('singleAction', 'showAsMenu', 'hasNativeSubmenus'):
                        evaluate('var ' + name + ' = ' + expression(button, name) + ';')
                    expected_menu = bool(overflow or count > 1 or (forced and '6.8.3' in version))
                    self.assertEqual(evaluate('showAsMenu').toBool(), expected_menu)
                    self.assertEqual(evaluate(expression(button, 'enabled')).toBool(), expected_menu or (count == 1 and enabled))
                    self.assertEqual(evaluate(expression(button, 'checkable')).toBool(), expected_menu or count == 1)
                    evaluate('var checked = true; (function() ' + handler(button, 'onToggled') + ')();')
                    evaluate('(function() ' + handler(button, 'onClicked') + ')();')
                    self.assertEqual(evaluate('quickOpens').toInt(), int(expected_menu and not native))
                    self.assertEqual(evaluate('nativeOpens').toInt(), int(expected_menu and native))
                    self.assertEqual(evaluate('triggerCount').toInt(), int(count == 1 and not expected_menu))
                    evaluate('checked = false; (function() ' + handler(button, 'onToggled') + ')();')
                    self.assertEqual(evaluate('closes').toInt(), 2 if expected_menu else 0)

    def test_unknown_and_duplicate_anchors_still_fail(self):
        text = (FIXTURES / 'ExpandedRepresentation-6.7.0.qml').read_text()
        for changed in (text.replace('enabled: visibleActions > 1 ||', 'enabled: newMenuPolicy ||'),
                        text + '\nenabled: visibleActions > 1 || unexpected\n'):
            with self.assertRaisesRegex(RuntimeError, 'integration anchor'):
                tray.style_expanded_representation(changed)

    def test_newer_native_menu_policy_is_preserved(self):
        text = (FIXTURES / 'ExpandedRepresentation-6.8.3.qml').read_text()
        self.assertEqual(tray.normalize_tray_actions(text), text)


if __name__ == '__main__':
    unittest.main()
