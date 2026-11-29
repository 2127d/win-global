#!/usr/bin/env python3
"""Recording-fix integration checks; no packages or live desktop changes."""
import contextlib
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import installer_platform as platform
import installer_run as runner
import spectacle_pacing as pacing


def module(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


launcher = module('pacing_launcher', pacing.SOURCE / 'launch-spectacle.py')
installer = module('theme_installer', pacing.ROOT / 'tools/install-theme.py')


class PacingTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix='sequoia pacing test ')
        self.addCleanup(temporary.cleanup)
        self.base = Path(temporary.name)
        self.prefix = self.base / 'user data'
        self.config = self.base / 'user config'
        self.desktop = self.prefix / pacing.DESKTOP
        self.desktop.parent.mkdir(parents=True)
        self.original = ('[Desktop Entry]\nType=Application\nName=Spectacle\n'
                         'Exec=spectacle --launchonly %U\nDBusActivatable=true\n'
                         '[Desktop Action FullScreen]\nExec=/usr/bin/spectacle -f\n')
        self.desktop.write_text(self.original)
        self.system = self.base / 'system-library.so'
        self.system.write_bytes(b'system original')
        self.files = {str(self.system): pacing.digest(self.system)}

    def fake_build(self, command, **kwargs):
        if command[:2] == ['cmake', '--build']:
            output = Path(command[2]) / 'bin'
            output.mkdir(parents=True)
            for name in pacing.LIBRARIES:
                (output / ('lib' + name + '.so.6')).write_bytes(name.encode())

    def prepare(self, name='stage', config=True):
        with patch.object(pacing, 'system_files', return_value=(self.files, None)), \
                patch.object(pacing, 'run', side_effect=self.fake_build), \
                patch.object(pacing.subprocess, 'check_output', return_value='all resolved'):
            return pacing.prepare(self.base / name, self.prefix, self.config if config else None)

    def test_source_and_patch_checksums(self):
        info = json.loads((pacing.SOURCE / 'source.json').read_text())
        self.assertEqual(pacing.digest(pacing.SOURCE / 'vendor' / f'kpipewire-{pacing.VERSION}.tar.xz'), info['archive_sha256'])
        self.assertEqual(pacing.digest(pacing.SOURCE / 'kpipewire-nanosecond-pacing.patch'), info['patch_sha256'])

    def test_system_probe_requires_exact_version_and_guards_ffmpeg(self):
        executable = self.base / 'spectacle'
        self.assertEqual(pacing.system_files(executable), (None, 'Spectacle is not installed.'))
        executable.write_bytes(b'executable')
        # ldd paths never contain spaces on supported system library layouts.
        with tempfile.TemporaryDirectory(prefix='pacing-libs-') as libraries:
            output = []
            for name in (*pacing.GUARDED, 'avcodec'):
                target = Path(libraries) / ('lib' + name + '.so.6.8.3')
                target.write_bytes(name.encode())
                soname = target.with_name('lib' + name + '.so.6')
                soname.symlink_to(target.name)
                output.append(f'lib{name}.so.6 => {soname} (0x1234)')
            with patch.object(pacing.subprocess, 'check_output', return_value='\n'.join(output)):
                files, reason = pacing.system_files(executable)
                self.assertIsNone(reason)
                self.assertIn(str(Path(libraries) / 'libavcodec.so.6'), files)
                soname = Path(libraries) / 'libKPipeWire.so.6'
                soname.unlink()
                soname.symlink_to('libKPipeWire.so.6.8.4')
                files, reason = pacing.system_files(executable)
                self.assertIsNone(files)
                self.assertIn('different', reason)

    def test_install_refresh_remove_restores_both_originals(self):
        dropin = self.config / pacing.DROPIN
        dropin.parent.mkdir(parents=True)
        dropin.write_text('# existing user configuration\n')
        stage = self.prepare()
        with patch.object(pacing, 'run') as run:
            pacing.install(stage, self.prefix, self.config)
            self.assertIn(str(self.prefix), self.desktop.read_text())
            self.assertIn('--launchonly %U', self.desktop.read_text())
            self.assertIn('DBusActivatable=true', self.desktop.read_text())
            self.assertIn(':/usr/bin/python3', dropin.read_text())
            run.assert_called_once_with(['systemctl', '--user', 'daemon-reload'])
            second = self.prepare('refresh')
            pacing.install(second, self.prefix, self.config)
            pacing.remove(self.prefix, self.config, check=True)
            self.assertTrue((self.prefix / pacing.TREE).exists())
            pacing.remove(self.prefix, self.config)
        self.assertEqual(self.desktop.read_text(), self.original)
        self.assertEqual(dropin.read_text(), '# existing user configuration\n')
        self.assertFalse((self.prefix / pacing.TREE).exists())

    def test_removal_rejects_edits_before_removing_activation(self):
        stage = self.prepare()
        with patch.object(pacing, 'run'):
            pacing.install(stage, self.prefix, self.config)
            self.desktop.write_text('local edit')
            dropin = self.config / pacing.DROPIN
            before = dropin.read_bytes()
            with self.assertRaisesRegex(RuntimeError, 'edited'):
                pacing.remove(self.prefix, self.config)
            self.assertEqual(dropin.read_bytes(), before)
            pacing.remove(self.prefix, self.config, force=True)
        self.assertEqual(self.desktop.read_text(), self.original)
        self.assertFalse(dropin.exists())

    def test_config_conflict_rejected_before_data_changes(self):
        stage = self.prepare()
        with patch.object(pacing, 'run'):
            pacing.install(stage, self.prefix, self.config)
        (self.config / pacing.DROPIN).write_text('local service edit')
        before = self.desktop.read_bytes()
        (stage / 'data' / pacing.DESKTOP).write_text('replacement')
        with self.assertRaisesRegex(RuntimeError, 'edited'):
            pacing.install(stage, self.prefix, self.config)
        self.assertEqual(self.desktop.read_bytes(), before)

    def test_build_failure_leaves_destinations_alone(self):
        with patch.object(pacing, 'system_files', return_value=(self.files, None)), \
                patch.object(pacing, 'run', side_effect=subprocess.CalledProcessError(1, 'cmake')):
            with self.assertRaises(subprocess.CalledProcessError):
                pacing.prepare(self.base / 'failed', self.prefix, self.config)
        self.assertEqual(self.desktop.read_text(), self.original)
        self.assertFalse(self.config.exists())
        self.assertFalse((self.prefix / pacing.STATE).exists())

    def test_unsupported_version_is_skipped_without_build_or_dependencies(self):
        with patch.object(pacing, 'system_files', return_value=(None, 'Unsupported version')), \
                patch.object(pacing, 'run') as build, \
                patch.object(runner, 'install_dependencies') as deps, \
                patch.object(runner, 'run') as execute, contextlib.redirect_stdout(io.StringIO()) as output:
            self.assertIsNone(pacing.prepare(self.base / 'skip', self.prefix))
            with patch.object(sys, 'argv', ['installer_run.py', '--distro', 'fedora', '--components', 'capture-fix']):
                runner.main()
            self.assertIn('SKIPPED: capture-fix', output.getvalue())
            build.assert_not_called()
            deps.assert_not_called()
            execute.assert_not_called()
        self.assertFalse((self.base / 'skip').exists())

    def test_runner_does_not_restart_plasma_for_capture_only(self):
        with patch.object(pacing, 'applicable', return_value=True), \
                patch.object(runner, 'install_dependencies'), patch.object(runner, 'run') as execute, \
                patch.object(sys, 'argv', ['installer_run.py', '--distro', 'fedora', '--components', 'capture-fix']):
            runner.main()
        self.assertEqual(execute.call_count, 1)
        self.assertIn('capture-fix', execute.call_args.args[0])
        self.assertNotIn('systemctl', execute.call_args.args[0])

    def test_runtime_guard_falls_back_after_update_missing_or_corrupt_data(self):
        root = self.prepare(config=False) / 'data' / pacing.TREE
        env = {'PATH': '/usr/bin', 'LD_LIBRARY_PATH': '/user/other'}
        self.assertTrue(launcher.matches(root))
        private_env = launcher.environment(root, env)
        self.assertEqual(private_env['LD_LIBRARY_PATH'], str(root / 'lib64') + ':/user/other')
        self.assertEqual(env['LD_LIBRARY_PATH'], '/user/other')
        manifest = (root / 'runtime.json').read_text()
        self.system.write_bytes(b'updated package')
        self.assertEqual(launcher.environment(root, private_env), env)
        self.system.write_bytes(b'system original')
        library = next((root / 'lib64').iterdir())
        library.unlink()
        self.assertFalse(launcher.matches(root))
        for content in ('{', '{}', '[]', '{"system_files": [1]}', manifest):
            (root / 'runtime.json').write_text(content)
            self.assertFalse(launcher.matches(root))

    def test_launcher_preserves_flags_and_roundtrips_special_paths(self):
        for suffix in ('space path', '100% done', '$user`literal`', 'quote"and\\slash'):
            path = self.prefix / suffix / 'launch-spectacle.py'
            result = pacing.launcher_text(self.original, path)
            self.assertEqual(pacing.launcher_text(result, path), result)
            self.assertIn(' --launchonly %U\n', result)
            self.assertIn(' -f\n', result)
        with self.assertRaisesRegex(RuntimeError, 'not recognized'):
            pacing.launcher_text('Exec=custom-spectacle --flag\n', path)

    def test_alternate_destinations_do_not_change_live_config(self):
        self.assertFalse(pacing.live_install(self.prefix, Path('/')))
        stage = self.prepare(config=False)
        with patch.object(pacing, 'run') as run:
            pacing.install(stage, self.prefix)
            pacing.remove(self.prefix)
            run.assert_not_called()
        self.assertFalse(self.config.exists())

    def test_cli_install_and_removal_route_only_selected_component(self):
        from types import SimpleNamespace
        args = SimpleNamespace(prefix=self.prefix, system_root=self.base / 'system', action='install',
                               components=['capture-fix'], force=False, check=False, keep_system=True)
        with patch.object(pacing, 'prepare', return_value=None) as prepare, \
                patch.object(pacing, 'install') as install, patch.object(installer, 'refresh'), \
                patch.object(installer, 'system_action') as native:
            installer.perform(args)
            prepare.assert_called_once()
            install.assert_called_once_with(None, self.prefix, None, False)
            native.assert_not_called()
        args.action = 'uninstall'
        with patch.object(pacing, 'remove') as remove, patch.object(installer, 'refresh'):
            installer.perform(args)
            self.assertEqual(remove.call_count, 2)
            self.assertTrue(remove.call_args_list[0].kwargs['check'])
        args.components = ['colors']
        with patch.object(pacing, 'remove') as remove, patch.object(installer, 'refresh'):
            installer.perform(args)
            remove.assert_not_called()

    def test_component_dependencies_and_scope(self):
        self.assertIn('capture-fix', platform.default_components())
        self.assertEqual(platform.resolve_components(['capture-fix']), ['capture-fix'])
        self.assertEqual(platform.resolve_removals(['capture-fix']), ['capture-fix'])
        self.assertNotIn('capture-fix', platform.resolve_components(['global-theme']))
        for distro in platform.DISTROS:
            self.assertIn('patch', platform.packages_for(distro, ['capture-fix']))
            self.assertIn('cmake', platform.packages_for(distro, ['capture-fix']))
        self.assertIn('pkgconfig(libavcodec)', platform.packages_for('fedora', ['capture-fix']))


if __name__ == '__main__':
    unittest.main()
