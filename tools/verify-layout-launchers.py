#!/usr/bin/env python3
"""Run the generated desktop preset with representative installed app registries."""
import json
import unittest
from PySide6.QtCore import QCoreApplication
from PySide6.QtQml import QJSEngine
from widget_payload import module

APP = QCoreApplication.instance() or QCoreApplication([])
SCRIPT = module('build-desktop-layout').rendered()

class LauncherTests(unittest.TestCase):
    def run_layout(self, installed, defaults):
        engine = QJSEngine()
        setup = '''
var installed = INSTALLED, defaults = DEFAULTS, written = [];
function applicationExists(id) { return installed.includes(id); }
function defaultApplication(kind, storageId) { if (!storageId) throw Error('Expected desktop ID'); return defaults[kind] || false; }
function ConfigFile() { this.writeEntry = function() {}; }
function Panel() {
    this.id = 1;
    this.addWidget = function(plugin) {
        return {currentConfigGroup: [], readConfig: function() { return 0; }, reloadConfig: function() {},
                writeConfig: function(key, value) { written.push({plugin:plugin, key:key, value:value}); }};
    };
}
function currentActivity() { return 'test'; }
function desktopsForActivity() { return []; }
'''.replace('INSTALLED', json.dumps(installed)).replace('DEFAULTS', json.dumps(defaults))
        result = engine.evaluate(setup + SCRIPT)
        self.assertFalse(result.isError(), result.toString())
        return json.loads(engine.evaluate('JSON.stringify(written)').toString())

    def pins(self, written, key='launchers'):
        return next(entry['value'] for entry in written if entry['key'] == key)

    def test_missing_apps_and_duplicate_default_browser(self):
        written = self.run_layout(['org.mozilla.firefox.desktop', 'org.kde.dolphin.desktop',
                                  'org.kde.konsole.desktop', 'systemsettings.desktop'],
                                 {'browser':'org.mozilla.firefox.desktop', 'filemanager':'org.kde.dolphin.desktop'})
        self.assertEqual(self.pins(written), ['preferred://browser', 'preferred://filemanager',
                                              'applications:org.kde.konsole.desktop', 'applications:systemsettings.desktop'])
        self.assertEqual(self.pins(written, 'favorites'), ['preferred://browser', 'org.kde.dolphin.desktop',
                                                           'org.kde.konsole.desktop', 'systemsettings.desktop'])

    def test_distinct_browser_and_optional_apps_are_retained(self):
        written = self.run_layout(['chromium.desktop', 'org.mozilla.firefox.desktop', 'com.microsoft.VSCode.desktop'],
                                 {'browser':'chromium.desktop'})
        self.assertEqual(self.pins(written), ['preferred://browser', 'applications:org.mozilla.firefox.desktop',
                                              'applications:com.microsoft.VSCode.desktop'])

    def test_absent_or_stale_default_apps_leave_no_broken_pins(self):
        for defaults in ({}, {'browser':'removed.desktop', 'filemanager':'removed.desktop'}):
            with self.subTest(defaults=defaults):
                self.assertEqual(self.pins(self.run_layout([], defaults)), [])

if __name__ == '__main__':
    unittest.main()
