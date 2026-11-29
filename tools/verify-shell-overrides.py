#!/usr/bin/env python3
"""Check selective installation/removal of the shared launcher/lock-screen shell."""
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import shell_overrides as shell
import widget_picker
from theme_files import Receipt, payload_files, fingerprint

spec = importlib.util.spec_from_file_location('installer', Path(__file__).with_name('install-theme.py'))
installer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(installer)

class ShellTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='sequoia-shell-test-')
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.live = self.base / 'user data'
        self.count = 0

    def receipt(self):
        return Receipt(self.live, installer.USER_STATE, installer.user_allowed)

    def install(self, *components):
        self.count += 1
        stage = self.base / f'stage-{self.count}'
        installer.stage_user(stage, self.live, set(components))
        self.receipt().install(stage, scope=lambda n: installer.user_scope(n, components))
        self.receipt().validate()

    def remove(self, *components):
        command = [sys.executable, str(installer.ROOT / 'tools/install-theme.py'), 'uninstall',
                   '--prefix', str(self.live), '--keep-system', '--components', *components]
        subprocess.run([*command, '--check'], check=True, capture_output=True)
        result = subprocess.run(command, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def read(self, name):
        return (self.live / shell.SHELL / name).read_bytes()

    def test_style_only_keeps_stock_lock_screen_and_removes_cleanly(self):
        self.install('plasma-style')
        self.assertEqual(shell.installed(self.receipt().data['files']), {'plasma-style'})
        self.assertIn(b'squareLauncher', self.read(shell.COMPACT))
        self.assertIn(b'centeredPicker', self.read(widget_picker.FILES[0]))
        self.assertIn(b'sequoiaWidgetGrid', self.read(widget_picker.FILES[1]))
        self.assertEqual(self.read('contents/lockscreen/LockScreenUi.qml'), (shell.SYSTEM_SHELL / 'contents/lockscreen/LockScreenUi.qml').read_bytes())
        self.remove('plasma-style')
        self.assertFalse(payload_files(self.live / shell.SHELL))
        self.assertFalse(self.receipt().manifest.exists())

    def test_remove_style_retains_lock_screen_and_refresh(self):
        self.install('lockscreen')
        original = self.read('contents/lockscreen/LockScreenUi.qml')
        self.install('plasma-style')
        self.assertEqual(self.read('contents/lockscreen/LockScreenUi.qml'), original)
        self.remove('plasma-style')
        self.assertEqual(shell.installed(self.receipt().data['files']), {'lockscreen'})
        self.assertEqual(self.read('contents/lockscreen/LockScreenUi.qml'), original)
        self.assertEqual(self.read(shell.COMPACT), (shell.SYSTEM_SHELL / shell.COMPACT).read_bytes())
        for name in widget_picker.UPSTREAM_FILES:
            self.assertEqual(self.read(name), (shell.SYSTEM_SHELL / name).read_bytes())
        self.assertFalse((self.live / shell.SHELL / 'contents/explorer/grid').exists())
        self.install('plasma-style')
        self.remove('plasma-style', 'lockscreen')
        self.assertFalse(payload_files(self.live / shell.SHELL))

    def test_last_shell_removal_prunes_untracked_empty_legacy_directories(self):
        self.install('plasma-style', 'lockscreen')
        receipt = self.receipt()
        # Older installers did not record pre-existing shell directories.
        receipt.data['directories'] = [name for name in receipt.data['directories']
                                       if name != shell.SHELL and not shell.is_shell(name)]
        receipt.save()
        (self.live / shell.SHELL / 'contents/legacy/empty').mkdir(parents=True)
        self.remove('plasma-style')
        self.assertTrue((self.live / shell.SHELL / 'metadata.json').is_file())
        self.remove('lockscreen')
        self.assertFalse((self.live / shell.SHELL).exists(),
                         'An empty user package must not shadow the system shell')

    def test_empty_shell_cleanup_preserves_custom_files_and_symlinks(self):
        root = self.live / shell.SHELL
        (root / 'contents/empty').mkdir(parents=True)
        custom = root / 'contents/custom.qml'
        custom.write_text('// user content\n')
        outside = self.base / 'outside'
        (outside / 'keep-empty').mkdir(parents=True)
        link = root / 'linked-directory'
        link.symlink_to(outside, target_is_directory=True)
        shell.prune_empty_shell(self.live)
        self.assertEqual(custom.read_text(), '// user content\n')
        self.assertTrue(link.is_symlink())
        self.assertTrue((outside / 'keep-empty').is_dir())
        self.assertFalse((root / 'contents/empty').exists())

    def test_remove_lock_screen_retains_launcher_and_refresh(self):
        self.install('plasma-style')
        original = self.read(shell.COMPACT)
        picker = {name: self.read(name) for name in widget_picker.FILES}
        self.install('lockscreen')
        self.assertEqual(self.read(shell.COMPACT), original)
        for name, content in picker.items():
            self.assertEqual(self.read(name), content)
        self.remove('lockscreen')
        self.assertEqual(shell.installed(self.receipt().data['files']), {'plasma-style'})
        self.assertEqual(self.read(shell.COMPACT), original)
        for name, content in picker.items():
            self.assertEqual(self.read(name), content)
        self.assertEqual(self.read('contents/lockscreen/LockScreenUi.qml'), (shell.SYSTEM_SHELL / 'contents/lockscreen/LockScreenUi.qml').read_bytes())
        self.assertFalse((self.live / shell.SHELL / 'contents/lockscreen/SequoiaClock.qml').exists())
        self.install('plasma-style')
        self.remove('plasma-style')
        self.assertFalse(payload_files(self.live / shell.SHELL))

    def test_custom_shell_and_changed_upstream_are_rejected(self):
        (self.live / shell.SHELL).mkdir(parents=True)
        with self.assertRaisesRegex(RuntimeError, 'custom Plasma shell'):
            self.install('plasma-style')
        with self.assertRaisesRegex(RuntimeError, 'CompactApplet has changed'):
            shell.patch_launcher('unrecognized upstream')

    def test_partial_removal_rebuilds_retained_panel_after_upgrade(self):
        self.install('plasma-style', 'lockscreen')
        name = shell.SHELL + '/contents/views/Panel.qml'
        path = self.live / name
        path.write_text('import org.kde.plasma.shell.panel as Panel\n// old installed shell\n')
        receipt = self.receipt()
        receipt.data['files'][name]['installed'] = fingerprint(path)
        receipt.save()
        self.remove('lockscreen')
        self.assertEqual(path.read_text(), widget_picker.panel(
            (shell.SYSTEM_SHELL / 'contents/views/Panel.qml').read_text()))
        self.receipt().validate()

    def test_modified_shell_stops_before_removal(self):
        self.install('plasma-style', 'lockscreen')
        path = self.live / shell.SHELL / shell.COMPACT
        path.write_text(path.read_text() + '\n// local edit\n')
        result = subprocess.run([sys.executable, str(installer.ROOT / 'tools/install-theme.py'), 'uninstall',
                                 '--prefix', str(self.live), '--keep-system', '--components', 'lockscreen'], capture_output=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertTrue((self.live / shell.SHELL / shell.MARKERS['lockscreen']).exists())
        self.assertTrue(path.read_text().endswith('// local edit\n'))

    def test_cli_refresh_accepts_shell_matching_current_payload(self):
        self.install('lockscreen', 'plasma-style')
        receipt = self.receipt()
        name = shell.SHELL + '/contents/lockscreen/SequoiaMediaCard.qml'
        # Model a standalone refresh that left the unified receipt behind.
        receipt.data['files'][name]['installed'] = 'sha256:old-version'
        receipt.save()
        command = [sys.executable, str(installer.ROOT / 'tools/install-theme.py'), 'install',
                   '--prefix', str(self.live), '--system-root', str(self.base / 'system'),
                   '--skip-deps', '--components', 'lockscreen', 'plasma-style']
        result = subprocess.run(command, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.receipt().validate()
        target = self.live / name
        target.write_text(target.read_text() + '\n// local edit\n')
        result = subprocess.run(command, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        backup, = (self.live / (installer.USER_STATE + '-modified-backups')).iterdir()
        self.assertTrue((backup / 'files' / name).read_text().endswith('// local edit\n'))
        self.assertFalse(target.read_text().endswith('// local edit\n'))
        self.assertIn(str(backup), result.stdout)
        self.receipt().validate()

    def test_picker_refresh_preserves_unrelated_local_edits_and_receipts(self):
        self.install('plasma-style', 'lockscreen')
        name = shell.SHELL + '/contents/lockscreen/LockScreenUi.qml'
        target = self.live / name
        original = target.read_bytes()
        target.write_bytes(original + b'\n// intentional local lock-screen edit\n')
        before = self.receipt().data
        subprocess.run([sys.executable, str(installer.ROOT / 'tools/install-widget-picker.py'),
                        '--prefix', str(self.live)], check=True, capture_output=True)
        after = self.receipt().data
        changed = {shell.SHELL + '/' + name for name in widget_picker.FILES}
        self.assertEqual({n: v for n, v in before['files'].items() if n not in changed},
                         {n: v for n, v in after['files'].items() if n not in changed})
        self.assertEqual(target.read_bytes(), original + b'\n// intentional local lock-screen edit\n')
        backup = next((self.live / 'sequoia-eleven/widget-picker-backups').iterdir())
        self.assertEqual(json.loads((backup / 'manifest.json').read_text()), before)
        target.write_bytes(original)
        self.receipt().validate()
        self.remove('plasma-style', 'lockscreen')

    def test_grid_test_widget_is_tracked_separately_from_shell(self):
        self.install('plasma-style')
        command = [sys.executable, str(installer.ROOT / 'tools/install-widget-picker.py'),
                   '--prefix', str(self.live), '--with-test-widget']
        before = self.receipt().manifest.read_bytes()
        subprocess.run([*command, '--check'], check=True, capture_output=True)
        self.assertEqual(self.receipt().manifest.read_bytes(), before)
        subprocess.run(command, check=True, capture_output=True)
        widget = 'plasma/plasmoids/org.sequoia.gridtest'
        self.assertIn(widget + '/metadata.json', self.receipt().data['files'])
        self.receipt().validate()
        self.remove('plasma-style')
        self.assertTrue((self.live / widget / 'metadata.json').is_file())
        self.remove('widgets')
        self.assertFalse((self.live / widget / 'metadata.json').exists())

    def test_analog_clock_installs_with_picker_and_removes_independently(self):
        self.install('plasma-style')
        command = [sys.executable, str(installer.ROOT / 'tools/install-widget-picker.py'),
                   '--prefix', str(self.live), '--with-widget', 'org.sequoia.analogclock']
        before = self.receipt().manifest.read_bytes()
        subprocess.run([*command, '--check'], check=True, capture_output=True)
        self.assertEqual(self.receipt().manifest.read_bytes(), before)
        subprocess.run(command, check=True, capture_output=True)
        widget = 'plasma/plasmoids/org.sequoia.analogclock'
        self.assertIn(widget + '/contents/ui/ClockFace.qml', self.receipt().data['files'])
        self.receipt().validate()
        self.assertFalse((self.live / 'plasma/plasmoids/org.kde.plasma.analogclock').exists())
        self.remove('widgets')
        self.assertFalse((self.live / widget).exists())
        self.assertTrue((self.live / shell.SHELL / 'contents/explorer/grid/PlacementWizard.qml').is_file())
        self.remove('plasma-style')

if __name__ == '__main__':
    unittest.main()
