#!/usr/bin/env python3
"""Exercise repair planning, edit protection and the GUI without touching the desktop."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

os.environ.update(QT_QPA_PLATFORM='offscreen', QT_QPA_PLATFORMTHEME='generic', QT_STYLE_OVERRIDE='Fusion')
from PySide6.QtCore import Qt
from PySide6.QtWidgets import QApplication

import installer_gui
import installer_platform
import installer_run
import repair
from repair_gui import RepairDialog
import runtime_checks
from theme_files import Receipt

APP = QApplication.instance() or QApplication([])
ROOT = Path(__file__).resolve().parents[1]


class RepairTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix='sequoia repair ')
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.data = self.root / 'data'
        self.bins = self.root / 'bin'
        self.stage = self.root / 'stage'
        self.plugins = self.root / 'plugins'
        self.color = 'color-schemes/SequoiaElevenLight.colors'
        self.receipt = Receipt(self.data, repair.THEME.USER_STATE, repair.THEME.user_allowed)

    def rows(self):
        with patch.object(repair, 'inspect_runtime', return_value=[]):
            return {row['key']: row for row in repair.scan(self.data, self.bins, self.plugins)['items']}

    def put(self, name, value='fixture'):
        path = self.stage / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(value)

    def test_absent_missing_and_edited(self):
        self.assertFalse(self.rows())
        self.put(self.color)
        self.receipt.install(self.stage)
        self.assertEqual(self.rows()['colors']['status'], 'ok')
        (self.data / self.color).unlink()
        self.assertEqual(self.rows()['colors']['status'], 'repair')
        (self.data / self.color).write_text('user edit')
        self.assertEqual(self.rows()['colors']['status'], 'review')
        self.assertEqual((self.data / self.color).read_text(), 'user edit')

    def test_real_missing_file_repair_preserves_unselected_changes(self):
        self.put(self.color)
        self.put('wallpapers/SequoiaEleven/metadata.json')
        self.receipt.install(self.stage)
        wallpaper = self.data / 'wallpapers/SequoiaEleven/metadata.json'
        wallpaper.write_text('keep')
        target = self.data / self.color
        target.unlink()
        cmd = [sys.executable, str(ROOT/'tools/install-theme.py'), 'install', '--protect-edits',
               '--skip-deps', '--skip-restart', '--system-root', str(self.root/'system'),
               '--prefix', str(self.data), '--components', 'colors']
        env = dict(os.environ, HOME=str(self.root), XDG_DATA_HOME=str(self.root/'isolated'),
                   XDG_CACHE_HOME=str(self.root/'cache'), DBUS_SESSION_BUS_ADDRESS='unix:path=/nonexistent')
        subprocess.run(cmd, env=env, capture_output=True, check=True, timeout=60)
        self.assertEqual(target.read_bytes(), (ROOT/'themes'/self.color).read_bytes())
        self.assertEqual(self.rows()['colors']['status'], 'ok')
        self.assertEqual(wallpaper.read_text(), 'keep')
        target.write_text('edited after selection')
        result = subprocess.run(cmd, env=env, capture_output=True, timeout=60)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(target.read_text(), 'edited after selection')

    def test_glass_repair_checks_managed_native_plugins(self):
        self.put(repair.liquid_glass.THEMES[0] + '/metadata.json')
        self.receipt.install(self.stage)
        with patch.object(repair.liquid_glass, 'available', return_value=True):
            self.assertEqual(self.rows()['liquid-glass']['status'], 'repair')
            for plugin in repair.liquid_glass.PLUGINS:
                path = self.plugins / plugin
                path.parent.mkdir(parents=True, exist_ok=True)
                path.touch()
            self.assertEqual(self.rows()['liquid-glass']['status'], 'ok')
        with patch.object(repair.liquid_glass, 'available', return_value=False):
            self.assertEqual(self.rows()['liquid-glass']['status'], 'review')

    def test_hub_older_helpers_are_repairable_but_user_edits_need_review(self):
        folder = 'data/sequoia-eleven/settings-hub-preview'
        self.put(folder + '/systemsettings')
        (self.stage / folder / 'systemsettings').chmod(0o755)
        self.put(folder + '/build.json', json.dumps({'upstream_sha256': 'test'}))
        self.put(folder + '/appearance-material.py', 'old')
        Receipt(self.root, folder + '/installation', lambda name: True).install(self.stage)
        with patch.object(repair, 'app_problem', return_value=''), patch.object(repair, 'digest', return_value='test'):
            self.assertEqual(self.rows()['appearance-hub']['status'], 'repair')
            (self.root / folder / 'appearance-material.py').write_text('edited')
            self.assertEqual(self.rows()['appearance-hub']['status'], 'review')

    def test_shared_shell_requires_review(self):
        name = repair.shell_overrides.SHELL + '/contents/lockscreen/MainBlock.qml'
        self.put(name)
        self.receipt.install(self.stage)
        (self.data / name).unlink()
        self.assertEqual(self.rows()['shell']['status'], 'review')

    def test_settings_binary_and_upstream_upgrade(self):
        self.put('data/sequoia-eleven/settings-navigation/systemsettings')
        self.put('data/sequoia-eleven/settings-navigation/build.json',
                 json.dumps({'upstream_sha256': hashlib.sha256(b'old version').hexdigest()}))
        Receipt(self.root, 'data/sequoia-eleven/settings-navigation/installation', lambda name: True).install(self.stage)
        (self.data/'sequoia-eleven/settings-navigation/systemsettings').chmod(0o755)
        with patch.object(repair, 'app_problem', return_value=''), patch.object(repair, 'digest', return_value='changed'):
            self.assertEqual(self.rows()['settings']['status'], 'repair')
        with patch.object(repair, 'app_problem', return_value='Unsupported release'):
            self.assertEqual(self.rows()['settings']['status'], 'review')

    def test_runtime_covers_retired_effects_and_both_settings_builds(self):
        for path in ('settings-navigation/systemsettings', 'settings-hub-preview/systemsettings'):
            (self.data/path).parent.mkdir(parents=True)
            (self.data/path).touch()
        plugin = self.plugins/'kwin/effects/plugins/sequoia_liquid_glass_v5.so'
        plugin.parent.mkdir(parents=True)
        plugin.touch()
        with patch.object(runtime_checks, 'private_versions', return_value={'6.11'}), \
                patch.object(subprocess, 'check_output', return_value='kwin 6.8.4'):
            issues = list(runtime_checks.inspect_runtime(self.data, self.plugins, lambda text: None))
        self.assertEqual({key for key, _, _ in issues}, {'settings', 'appearance-hub', 'plugins'})
        self.assertTrue(all(manual == (key == 'plugins') for key, _, manual in issues))

    def test_kcalc_supported_versions(self):
        for version in ('26.08.3', '26.12.0', '26.12.1'):
            with patch.object(installer_platform, 'application_version', return_value=version):
                self.assertEqual(bool(installer_platform.app_problem('kcalc')), version == '26.12.1')

    def test_stale_selection_aborts_before_packages(self):
        with (patch.object(sys, 'argv', ['runner','--distro','fedora','--repair','--apps','settings']),
              patch.object(repair, 'scan', return_value={'items': []}),
              patch.object(installer_run, 'install_dependencies') as deps,
              patch.object(installer_run, 'run') as run):
            with self.assertRaisesRegex(RuntimeError, 'Scan again'):
                installer_run.main()
            deps.assert_not_called()
            run.assert_not_called()

    def test_only_selected_app_and_no_shell_restart(self):
        with (patch.object(sys, 'argv', ['runner','--distro','fedora','--repair','--apps','kcalc']),
              patch.object(repair, 'verify_selection') as verify,
              patch.object(installer_run, 'app_problem', return_value=''),
              patch.object(installer_run, 'install_dependencies') as deps,
              patch.object(installer_run, 'run') as run):
            installer_run.main()
            deps.assert_called_once_with('fedora', [], ['kcalc'])
            run.assert_called_once()
            self.assertEqual(Path(run.call_args.args[0][-1]).name, 'install-kcalc.py')
            verify.assert_called_with(['kcalc'], after=True)

    def test_gui_only_offers_repairable_rows(self):
        with patch.object(installer_gui, 'detected_distro', return_value='fedora'):
            window = installer_gui.InstallerWindow()
        self.addCleanup(window.close)
        self.assertFalse(window.repair.isHidden())
        self.assertTrue(window.repair.isEnabled())
        with patch.object(RepairDialog, 'scan'):
            dialog = RepairDialog('fedora', window)
        self.addCleanup(dialog.close)
        rows = [dict(key=key, title=key, status=status, reasons=['reason'])
                for key, status in [('settings','repair'), ('wallpaper','review'), ('kcalc','ok')]]
        dialog.display(dict(items=rows, notes=[]), False)
        dialog.update_actions()
        self.assertEqual(dialog.selected(), ['settings'])
        self.assertFalse(dialog.listing.topLevelItem(1).flags() & Qt.ItemIsUserCheckable)
        with patch.object(dialog, 'start') as start:
            dialog.apply.click()
            self.assertEqual(start.call_args.args[0][-2:], ['--apps', 'settings'])
        dialog.listing.topLevelItem(0).setCheckState(0, Qt.Unchecked)
        self.assertFalse(dialog.apply.isEnabled())


if __name__ == '__main__':
    unittest.main()
