#!/usr/bin/env python3
"""Headless wizard, distro dispatch, preflight and process-failure checks. No sudo."""
import os
os.environ['QT_QPA_PLATFORM'] = 'offscreen'
os.environ['QT_QPA_PLATFORMTHEME'] = 'generic'
os.environ['QT_STYLE_OVERRIDE'] = 'Fusion'

from pathlib import Path
import importlib.util
import json
import shutil
import shlex
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from PySide6.QtCore import QProcess
from PySide6.QtWidgets import QApplication
import installer_gui as gui
import installer_platform as platform
import installer_run as runner

APP = QApplication([])

class WizardTests(unittest.TestCase):
    def setUp(self):
        with patch.object(gui, 'detected_distro', return_value='fedora'):
            self.window = gui.InstallerWindow()
        self.addCleanup(self.cleanup)

    def cleanup(self):
        self.window.running_step = None
        self.window.close()

    def visit(self, key):
        window = self.window
        window.pages.setCurrentIndex(window.component_page_start + next(i for i, step in enumerate(window.install_steps) if step.key == key))
        window.sync()
        return window.current_step()

    def start_fake(self):
        with patch.object(gui.QProcess, 'start') as start:
            self.window.start_install()
        return start

    def finish_fake(self, code=0):
        from PySide6.QtCore import QByteArray
        with patch.object(self.window.process, 'readAllStandardOutput', return_value=QByteArray()):
            self.window.finished(code, QProcess.NormalExit)

    def test_dependencies_follow_distribution_before_global_theme(self):
        window = self.window
        self.assertEqual(set(window.distro_buttons), {'arch', 'fedora', 'ubuntu', 'debian'})
        self.assertEqual(window.pages.currentIndex(), 0)
        self.assertTrue(window.report.isHidden())
        self.assertTrue(window.install.isHidden())
        window.distro_buttons['arch'].setChecked(True)
        self.assertFalse(window.next.isEnabled())
        window.advance()
        self.assertEqual(window.pages.currentIndex(), 0)
        window.distro_buttons['fedora'].setChecked(True)
        window.advance()
        self.assertEqual(window.pages.currentIndex(), 1)
        self.assertIsNone(window.current_step())
        self.assertTrue(window.install.isHidden())
        self.assertEqual(window.next.text(), 'Continue')
        window.advance()
        self.assertEqual(window.current_step().key, 'global-theme')
        self.assertEqual(window.next.text(), 'Skip')
        self.assertEqual(window.install.text(), 'Install')
        self.assertFalse(window.report.isHidden())
        self.assertEqual([step.key for step in window.install_steps],
                         ['global-theme', *[key for key in platform.COMPONENTS if key != 'global-theme'], *platform.APPS])

    def test_glass_included_only_with_supported_kwin(self):
        for version, supported in [('6.8.2', True), ('6.8.4', True), ('6.9.0', False), ('unknown', False)]:
            with self.subTest(version=version), patch.object(gui.liquid_glass, 'kwin_version', return_value=version):
                step = self.visit('global-theme')
                self.assertEqual('liquid-glass' in self.window.selection(step)[0], supported)
                self.assertEqual('liquid-glass' in platform.default_components(), supported)
                self.assertTrue(self.window.install.isEnabled())
                self.visit('liquid-glass')
                self.assertEqual(self.window.install.isEnabled(), supported)
        self.assertIn('kwin-devel', platform.packages_for('fedora', ['liquid-glass']))
        self.assertNotIn('kwin-devel', platform.packages_for('fedora', ['application-style']))

    def test_hub_beta_and_blue_hour_pages(self):
        hub = self.visit('appearance-hub')
        self.assertEqual(hub.title, 'Appearance Hub (BETA)')
        self.assertEqual(self.window.selection(hub), ([], ['appearance-hub']))
        self.assertEqual(set(platform.APPS), set(platform.APP_INSTALLERS))
        with patch.object(platform, 'application_version', return_value='6.8.4') as version:
            self.assertEqual(platform.app_problem(hub.key), '')
            version.assert_called_once_with('systemsettings')
        with patch.object(platform, 'application_version', return_value='6.9.0'):
            self.assertIn('6.9.0', platform.app_problem(hub.key))
        wallpaper = self.visit('wallpaper')
        self.assertIn('Blue Hour', wallpaper.title)
        self.assertEqual(self.window.selection(wallpaper), (['wallpaper'], []))
        self.assertIn('Graphite', self.window.step_widgets['wallpaper']['details'].toPlainText())

    def test_skip_never_installs_and_back_preserves_page_state(self):
        window = self.window
        window.advance()
        window.advance()
        with patch.object(gui.QProcess, 'start') as start:
            window.advance()
            self.assertEqual(window.current_step().key, 'application-style')
            window.go_back()
            self.assertEqual(window.current_step().state, 'skipped')
            self.assertTrue(window.install.isEnabled())
            start.assert_not_called()

    def test_dependency_commands_and_clipboard_follow_distro_and_scope(self):
        window = self.window
        window.advance()
        with patch.object(gui.QProcess, 'start') as start, patch.dict(os.environ, {'SEQUOIA_GUI': '1'}):
            for distro in platform.DISTROS:
                window.distro_buttons[distro].setChecked(True)
                window.dependency_scope.setCurrentIndex(0)
                window.sync()
                packages = platform.packages_for(distro, ['global-theme'])
                self.assertEqual(window.dependency_packages.toPlainText().splitlines(), packages)
                command = window.dependency_command.toPlainText()
                self.assertEqual(command, platform.dependency_commands(distro, ['global-theme']))
                self.assertNotIn('-A', shlex.split(command))
                self.assertNotIn(str(gui.ROOT), command)
                window.copy_dependency_command.click()
                self.assertEqual(APP.clipboard().text(), command)
                window.copy_dependency_packages.click()
                self.assertEqual(APP.clipboard().text(), '\n'.join(packages))
            for key in ('colors', 'gwenview'):
                index = next(i for i in range(window.dependency_scope.count())
                             if window.dependency_scope.itemData(i)[1] == key)
                window.dependency_scope.setCurrentIndex(index)
                if key == 'colors':
                    self.assertEqual(window.dependency_command.toPlainText(), '')
                    self.assertFalse(window.copy_dependency_command.isEnabled())
                    self.assertFalse(window.copy_dependency_packages.isEnabled())
                else:
                    self.assertEqual(window.dependency_packages.toPlainText().splitlines(),
                                     platform.packages_for('debian', [], ['gwenview']))
            window.dependency_scope.setCurrentIndex(window.dependency_scope.count() - 1)
            self.assertEqual(window.dependency_packages.toPlainText().splitlines(),
                             platform.packages_for('debian', platform.COMPONENTS, platform.APPS))
            window.go_back()
            window.detected = 'ubuntu'
            window.distro_buttons['ubuntu'].setChecked(True)
            window.advance()
            self.assertIn('sudo apt-get update &&', window.dependency_command.toPlainText())
            self.assertTrue(all(step.state == 'pending' for step in window.install_steps))
            start.assert_not_called()

    def test_single_component_and_app_commands(self):
        window = self.window
        for key, expected in [('colors', ['--components', 'colors', '--apps']),
                              ('gwenview', ['--components', '--apps', 'gwenview'])]:
            with self.subTest(key=key):
                self.visit(key)
                start = self.start_fake()
                command, args = start.call_args.args
                self.assertEqual(command, '/usr/bin/python3')
                self.assertEqual(args[2:], ['--distro', 'fedora', *expected])
                self.assertEqual(window.process.processEnvironment().value('SEQUOIA_GUI'), '1')
                self.assertTrue(window.process.processEnvironment().value('SUDO_ASKPASS').endswith('installer-askpass.py'))
                self.assertFalse(window.next.isEnabled())
                self.assertFalse(window.back.isEnabled())
                self.assertFalse(window.install.isEnabled())
                page = window.pages.currentIndex()
                window.go_back(); window.advance(); window.start_install()
                self.assertEqual(window.pages.currentIndex(), page)
                self.finish_fake()
                self.assertEqual(window.next.text(), 'Next')
                self.assertFalse(window.install.isEnabled())

    def test_global_theme_discloses_and_completes_required_pages(self):
        window = self.window
        self.visit('global-theme')
        self.assertIn('Also installs:', window.step_widgets['global-theme']['details'].toPlainText())
        self.assertIn('Desktop layout', window.step_widgets['global-theme']['details'].toPlainText())
        self.start_fake(); self.finish_fake()
        installed = {step.key for step in window.install_steps if step.state == 'installed'}
        self.assertEqual(installed, set(platform.resolve_components(['global-theme'])))
        window.advance()
        self.assertEqual(window.current_step().key, 'application-style')
        self.assertEqual(window.next.text(), 'Next')
        self.assertFalse(window.install.isEnabled())
        self.assertIn('Global Theme', window.step_widgets['application-style']['status'].text())
        self.visit('lockscreen')
        self.assertEqual(window.next.text(), 'Skip')
        self.assertTrue(window.install.isEnabled())

    def test_failure_can_retry_or_skip_without_losing_logs(self):
        window = self.window
        step = self.visit('colors')
        self.start_fake()
        window.process.start('/usr/bin/python3', ['-c',
            'print("COMPLETED: Dependencies"); print("STEP: Color schemes"); raise SystemExit(2)'])
        self.assertTrue(window.process.waitForFinished(5000))
        self.assertEqual(step.state, 'failed')
        self.assertEqual(window.next.text(), 'Skip')
        self.assertTrue(window.install.isEnabled())
        self.assertIn('Dependencies', step.completed)
        self.assertIn('remain', window.all_logs())
        self.start_fake()
        window.process.start('/usr/bin/python3', ['-c', 'print("COMPLETED: Color schemes")'])
        self.assertTrue(window.process.waitForFinished(5000))
        self.assertEqual(step.state, 'installed')
        self.assertEqual(step.completed, ['Color schemes'])
        self.assertEqual(window.next.text(), 'Next')
        self.assertIn('Retrying installation', window.all_logs())
        window.advance(); window.go_back()
        self.assertEqual(window.current_step().state, 'installed')
        self.assertIn('Dependencies', window.all_logs())

    def test_failed_global_theme_does_not_mark_dependencies_installed(self):
        self.visit('global-theme')
        self.start_fake(); self.finish_fake(1)
        self.assertFalse(any(step.state == 'installed' for step in self.window.install_steps))
        self.window.advance()
        self.assertEqual(self.window.current_step().key, 'application-style')
        self.assertTrue(self.window.install.isEnabled())
        self.window.go_back()
        self.assertEqual(self.window.current_step().state, 'failed')

    def test_unsupported_recording_fix_is_skipped_not_installed(self):
        self.visit('capture-fix')
        self.assertIn('KPipeWire 6.8.3', self.window.step_widgets['capture-fix']['details'].toPlainText())
        self.start_fake()
        self.window.attempt_output = 'Skipping Spectacle recording fix: Unsupported version\nSKIPPED: capture-fix\n'
        self.finish_fake()
        self.assertEqual(self.window.current_step().state, 'skipped')
        self.assertEqual(self.window.next.text(), 'Skip')
        self.assertNotIn('Installation complete.', self.window.all_logs())

    def test_failed_process_start_reenables_controls(self):
        self.visit('fonts')
        self.start_fake()
        self.window.process_error(QProcess.FailedToStart)
        self.assertEqual(self.window.current_step().state, 'failed')
        self.assertTrue(self.window.install.isEnabled())
        self.assertTrue(self.window.next.isEnabled())
        self.assertEqual(self.window.next.text(), 'Skip')

    def test_unavailable_login_has_an_explanation_and_can_be_skipped(self):
        self.window.login_available = False
        self.visit('login')
        self.assertFalse(self.window.install.isEnabled())
        self.assertTrue(self.window.next.isEnabled())
        self.assertIn('Unavailable', self.window.step_widgets['login']['details'].toPlainText())
        self.window.advance()
        self.assertEqual(self.window.current_step().key, 'modal-dimming')

    def test_icon_page_explains_gtk_and_summary_distinguishes_results(self):
        self.visit('icons')
        details = self.window.step_widgets['icons']['details'].toPlainText()
        self.assertIn('Adwaita', details)
        self.assertIn('KDE-to-GTK', details)
        self.visit('colors'); self.start_fake(); self.finish_fake()
        self.visit('fonts'); self.start_fake(); self.finish_fake(1)
        self.visit('global-theme')
        while self.window.current_step(): self.window.advance()
        summary = self.window.summary.toPlainText()
        self.assertIn('Color schemes: Installed', summary)
        self.assertIn('Fonts: Failed', summary)
        self.assertIn('Icons: Skipped', summary)
        self.assertEqual(self.window.next.text(), 'Close')

    def test_report_bug_opens_draft_without_submitting_or_attaching_logs(self):
        from PySide6.QtCore import QUrlQuery
        self.visit('fonts')
        self.window.step_widgets['fonts']['log'].setPlainText('private local path')
        with patch.object(gui.QDesktopServices, 'openUrl', return_value=True) as open_url:
            self.window.report_bug()
        url = open_url.call_args.args[0]
        self.assertEqual(url.host(), 'github.com')
        self.assertEqual(url.path(), '/2127d/win-global/issues/new')
        query = QUrlQuery(url)
        self.assertIn('Fonts', query.queryItemValue('title'))
        self.assertIn('Fedora', query.queryItemValue('body'))
        self.assertNotIn('private local path', query.queryItemValue('body'))

    def test_dependencies_bug_report_identifies_page(self):
        from PySide6.QtCore import QUrlQuery
        self.window.advance()
        with patch.object(gui.QDesktopServices, 'openUrl', return_value=True) as open_url:
            self.window.report_bug()
        query = QUrlQuery(open_url.call_args.args[0])
        self.assertEqual(query.queryItemValue('title'), 'Installer: Dependencies')
        self.assertIn('reviewing dependencies', query.queryItemValue('body'))

    def test_save_logs_includes_all_pages(self):
        self.visit('colors')
        self.window.step_widgets['colors']['log'].setPlainText('color output')
        self.window.step_widgets['fonts']['log'].setPlainText('font output')
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / 'install.log'
            with patch.object(gui.QFileDialog, 'getSaveFileName', return_value=(str(path), '')):
                self.window.save_log()
            self.assertIn('color output', path.read_text())
            self.assertIn('font output', path.read_text())

class PlatformTests(unittest.TestCase):
    def test_terminal_dependency_commands_use_package_names_and_shell_quoting(self):
        with patch.dict(os.environ, {'SEQUOIA_GUI': '1'}):
            for distro in platform.DISTROS:
                command = platform.dependency_commands(distro, platform.COMPONENTS, platform.APPS)
                install = command.split('&&\n')[-1]
                argv = shlex.split(install)
                self.assertEqual(argv, platform.package_command(distro,
                    platform.packages_for(distro, platform.COMPONENTS, platform.APPS), terminal=True))
                self.assertEqual(argv[0], 'sudo')
                self.assertNotIn('-A', argv)
                self.assertFalse(any('/' in arg for arg in argv))
                subprocess.run(['bash', '-n'], input=command, text=True, check=True)
                self.assertEqual(platform.dependency_commands(distro, ['colors']), '')
            self.assertIn("'pkgconfig(libavcodec)'", platform.dependency_commands('fedora', ['capture-fix']))
            self.assertIn('-A', platform.package_command('fedora', ['cmake']))

    def test_build_jobs_detection_and_override(self):
        with patch.dict(os.environ, {}, clear=True), \
                patch.object(platform.os, 'sched_getaffinity', return_value=set(range(16))), \
                patch.object(platform.os, 'cpu_count', return_value=32):
            self.assertEqual(platform.build_jobs(), 16)
            with patch.dict(os.environ, BUILD_JOBS='3'):
                self.assertEqual(platform.build_jobs(), 3)
            for value in ('0', '-1', 'auto'):
                with patch.dict(os.environ, BUILD_JOBS=value):
                    with self.assertRaisesRegex(ValueError, 'positive integer'):
                        platform.build_jobs()
            with patch.object(platform.os, 'sched_getaffinity', side_effect=OSError):
                self.assertEqual(platform.build_jobs(), 32)
                with patch.object(platform.os, 'cpu_count', return_value=None):
                    self.assertEqual(platform.build_jobs(), 1)

    def test_app_builders_use_detected_jobs(self):
        for name, target in [('gwenview', 'gwenview'), ('settings-navigation', 'systemsettings'), ('kcalc', 'kcalc')]:
            spec = importlib.util.spec_from_file_location('builder', gui.ROOT / f'tools/build-{name}.py')
            builder = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(builder)
            with patch.object(builder, 'installed_version', return_value=builder.BASE_VERSION if name == 'gwenview' else builder.VERSION), \
                    patch.dict(os.environ, {}, clear=True), \
                    patch.object(platform.os, 'sched_getaffinity', return_value=set(range(12))), \
                    patch.object(builder.subprocess, 'run') as run:
                builder.build(Path('/tmp/build'))
                self.assertEqual(run.call_args.args[0],
                                 ['cmake', '--build', '/tmp/build', '--target', target, '--parallel', '12'])

    def test_desktop_builder_uses_shared_job_count(self):
        with tempfile.TemporaryDirectory(prefix='sequoia-build-jobs-') as temporary:
            root = Path(temporary)
            (root / 'tools').mkdir()
            for name in ('build-desktop.sh', 'installer_platform.py'):
                shutil.copy2(gui.ROOT / 'tools' / name, root / 'tools' / name)
            fake_cmake = root / 'cmake'
            fake_cmake.write_text('#!/bin/sh\nprintf "%s\\n" "$*"\n')
            fake_cmake.chmod(0o755)
            for override in ('', '3'):
                env = dict(os.environ, PATH=str(root) + os.pathsep + os.environ['PATH'], BUILD_JOBS=override)
                result = subprocess.run(['bash', str(root / 'tools/build-desktop.sh')],
                                        env=env, text=True, capture_output=True, check=True)
                with patch.dict(os.environ, BUILD_JOBS=override):
                    jobs = platform.build_jobs()
                self.assertIn(f'--build {root}/build/desktop --parallel {jobs}', result.stdout)

    def test_gwenview_versions_and_patch_dependency(self):
        for version in ('26.08.3', '26.12.0'):
            with patch.object(platform, 'application_version', return_value=version):
                self.assertEqual(platform.app_problem('gwenview'), '')
        with patch.object(platform, 'application_version', return_value='26.12.1'):
            self.assertIn('26.12.1', platform.app_problem('gwenview'))
        for distro in platform.DISTROS:
            self.assertIn('patch', platform.packages_for(distro, [], ['gwenview']))

    def test_wallpaper_metadata_dependencies(self):
        for distro, package in {'fedora': 'exiv2-devel', 'arch': 'exiv2',
                                'ubuntu': 'libexiv2-dev', 'debian': 'libexiv2-dev'}.items():
            for app in ('settings', 'appearance-hub'):
                with self.subTest(distro=distro, app=app):
                    self.assertIn(package, platform.packages_for(distro, [], [app]))

    def test_gwenview_annotation_dependencies_and_fedora_retry(self):
        packages = {'fedora': 'kcolorpicker-qt6-devel', 'arch': 'kcolorpicker',
                    'ubuntu': 'libkcolorpicker-qt6-dev', 'debian': 'libkcolorpicker-qt6-dev'}
        for distro, package in packages.items():
            self.assertIn(package, platform.packages_for(distro, [], ['gwenview']))
            self.assertNotIn(package, platform.packages_for(distro, [], ['settings']))
        # Reproduce the failed host: all previous dependencies are installed,
        # but the Qt 6 color-picker development package is absent.
        def query(args, **kwargs):
            return subprocess.CompletedProcess(args, int(args[-1] == packages['fedora']), '', '')
        with patch.object(platform, 'detected_distro', return_value='fedora'), \
                patch.object(platform.subprocess, 'run', side_effect=query), \
                patch.object(platform, 'run') as install, \
                patch.dict(os.environ, SEQUOIA_GUI='1'):
            platform.install_dependencies('fedora', [], ['gwenview'])
            install.assert_called_once_with(['sudo', '-A', 'dnf', 'install', '-y', packages['fedora']])

    def test_fresh_machine_defaults_and_dependency_closure(self):
        self.assertNotIn('animation-kit', platform.default_components())
        with patch.object(platform, 'login_available', return_value=False):
            self.assertNotIn('login', platform.default_components())
            self.assertIn('widgets', platform.default_components())
        with patch.object(platform, 'login_available', return_value=True):
            self.assertIn('login', platform.default_components())
        for component in platform.COMPONENTS:
            resolved = platform.resolve_components([component])
            self.assertEqual(platform.resolve_components(resolved), resolved)
            if component not in platform.COMPONENT_REQUIRES:
                self.assertEqual(resolved, [component])
        self.assertEqual(platform.resolve_components([]), [])

    def test_widget_and_quick_runtime_dependencies(self):
        for distro in platform.DISTROS:
            widgets = platform.packages_for(distro, ['widgets'])
            self.assertIn('plasma-desktop', widgets)
            if distro in ('ubuntu', 'debian'):
                self.assertIn('plasma-widgets-addons', widgets)
                self.assertNotIn('kdeplasma-addons', widgets)
                self.assertIn('build-essential', widgets)
                self.assertIn('libx11-dev', widgets)
                self.assertIn('libxkbcommon-dev', widgets)
            else:
                self.assertIn('kdeplasma-addons', widgets)
            self.assertIn('bluedevil', widgets)
            self.assertTrue(any('5compat' in p for p in widgets))
            self.assertTrue(any('print-manager' in p for p in widgets))
            preset = platform.packages_for(distro, ['global-theme'])
            self.assertTrue(set(widgets) <= set(preset))
            quick = platform.packages_for(distro, ['quick-style'])
            self.assertIn('cmake', quick)
            self.assertIn({'fedora': 'qt6-qtshadertools', 'arch': 'qt6-shadertools',
                           'ubuntu': 'qt6-shader-baker', 'debian': 'qt6-shader-baker'}[distro], quick)
            self.assertTrue(any('kcmutils' in p for p in quick))
            self.assertTrue(any('kirigami' in p for p in quick))

    def test_unavailable_login_stops_runner_before_dependencies(self):
        with patch.object(sys, 'argv', ['runner', '--distro', 'fedora', '--components', 'login']), \
                patch.object(runner, 'login_available', return_value=False), \
                patch.object(runner, 'install_dependencies') as deps:
            with self.assertRaisesRegex(RuntimeError, 'Plasma Login Manager'):
                runner.main()
            deps.assert_not_called()

    def test_application_package_versions(self):
        for distro, result in [('fedora', '26.08.1'), ('arch', 'gwenview 26.08.1-1\n'),
                              ('debian', '4:26.08.1-1+b1'), ('ubuntu', '4:26.08.1-0ubuntu1')]:
            with patch.object(platform, 'detected_distro', return_value=distro), \
                    patch.object(platform.subprocess, 'check_output', return_value=result) as query:
                self.assertEqual(platform.application_version('gwenview'), '26.08.1')
                if distro == 'fedora':
                    self.assertIn('-qf', query.call_args.args[0])
                    self.assertEqual(query.call_args.args[0][-1], '/usr/bin/gwenview')

    def test_weather_flatpak_versions_and_manifest_are_independent(self):
        with tempfile.TemporaryDirectory(prefix='sequoia weather flatpak ') as temporary:
            location = Path(temporary)
            binary = location / 'files/bin/kweather'
            desktop = location / 'files/share/applications/org.kde.kweather.desktop'
            for path in (binary, desktop):
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text('fixture')
            manifest = location / 'files/manifest.json'
            for version in ('26.08.1', '26.08.3', '27.04.0', 'missing', 'invalid'):
                with self.subTest(version=version), \
                        patch.object(platform.subprocess, 'check_output', return_value=str(location) + '\n'):
                    if version == 'missing':
                        manifest.unlink()
                    elif version == 'invalid':
                        manifest.write_text('not JSON')
                    else:
                        manifest.write_text(json.dumps({'modules': [{'name': 'kweather', 'sources': [
                            {'url': f'https://example.invalid/kweather-{version}.tar.xz'}]}]}))
                    self.assertEqual(platform.app_problem('kweather'), '')
            # The complete runner must reach Weather installation and restart
            # when the Flatpak has updated, without changing the bundled fork.
            with patch.object(platform.subprocess, 'check_output', return_value=str(location)), \
                    patch.object(sys, 'argv', ['runner', '--distro', 'fedora', '--apps', 'kweather']), \
                    patch.object(runner, 'install_dependencies') as deps, patch.object(runner, 'run') as run:
                runner.main()
                deps.assert_called_once()
                self.assertTrue(run.call_args_list[0].args[0][-1].endswith('install-kweather.py'))
                self.assertEqual(run.call_args_list[-1].args[0],
                                 ['systemctl', '--user', 'restart', 'plasma-plasmashell.service'])
            for path in (binary, desktop):
                with self.subTest(missing=path.name), \
                        patch.object(platform.subprocess, 'check_output', return_value=str(location)):
                    path.unlink()
                    self.assertIn('Install or repair the Flatpak', platform.app_problem('kweather'))
                    path.write_text('fixture')

    def test_weather_flatpak_unavailable(self):
        for error in (FileNotFoundError('flatpak'), subprocess.CalledProcessError(1, 'flatpak'),
                      subprocess.TimeoutExpired('flatpak', 15)):
            with self.subTest(error=type(error).__name__), \
                    patch.object(platform.subprocess, 'check_output', side_effect=error):
                self.assertIn('deselect Weather makeover', platform.app_problem('kweather'))
        for location in ('', 'relative/path'):
            with self.subTest(location=location), \
                    patch.object(platform.subprocess, 'check_output', return_value=location):
                self.assertTrue(platform.app_problem('kweather'))

    def test_package_dispatch_and_scope(self):
        for distro, manager in [('arch', 'pacman'), ('fedora', 'dnf'), ('ubuntu', 'apt-get'), ('debian', 'apt-get')]:
            self.assertEqual(platform.package_command(distro, ['example'])[1], manager)
            self.assertEqual(platform.packages_for(distro, ['colors', 'wallpaper']), [])
            self.assertIn('cmake', platform.packages_for(distro, ['application-style']))
            self.assertFalse(any('decoration' in p for p in platform.packages_for(distro, ['application-style'])))
            self.assertTrue(any('decoration' in p for p in platform.packages_for(distro, ['decorations'])))
            self.assertIn('binutils', platform.packages_for(distro, [], ['gwenview']))
        for distro in ('ubuntu', 'debian'):
            packages = platform.packages_for(distro, ['application-style'], ['settings'])
            self.assertIn('libkf6kcmutils-dev', packages)
            self.assertIn('libkf6kio-dev', packages)

    def test_wrong_distribution_never_invokes_package_manager(self):
        with patch.object(platform, 'detected_distro', return_value='fedora'), \
                patch.object(platform.subprocess, 'run') as run:
            with self.assertRaisesRegex(RuntimeError, 'does not match'):
                platform.install_dependencies('debian', ['colors'])
            run.assert_not_called()

    def test_debian_missing_packages_only(self):
        def query(args, **kwargs):
            return subprocess.CompletedProcess(args, 0, 'installed' if args[-1] == 'fontconfig' else 'config-files')
        with patch.object(platform, 'detected_distro', return_value='debian'), \
                patch.object(platform.subprocess, 'run', side_effect=query), \
                patch.object(platform, 'run') as install:
            platform.install_dependencies('debian', ['fonts', 'icons'])
            install.assert_called_once_with(['sudo', 'apt-get', 'install', '-y', 'adwaita-icon-theme',
                                             'gsettings-desktop-schemas', 'gtk-update-icon-cache', 'libglib2.0-bin'])

    def test_paths_and_askpass(self):
        self.assertEqual(platform.native_layout('arch'), ('lib', 'lib/qt6/plugins'))
        with patch.object(platform.sysconfig, 'get_config_var', return_value='aarch64-linux-gnu'):
            self.assertEqual(platform.native_layout('debian'),
                             ('lib/aarch64-linux-gnu', 'lib/aarch64-linux-gnu/qt6/plugins'))
        with patch.dict(os.environ, SEQUOIA_GUI='1'):
            self.assertEqual(platform.sudo_command('dnf', 'install'), ['sudo', '-A', 'dnf', 'install'])

    def test_incompatible_apps_stop_before_dependencies(self):
        with patch.object(sys, 'argv', ['runner', '--distro', 'fedora', '--apps', 'settings']), \
                patch.object(runner, 'app_problem', return_value='Version mismatch'), \
                patch.object(runner, 'install_dependencies') as deps, patch.object(runner, 'run') as run:
            with self.assertRaisesRegex(RuntimeError, 'Version mismatch'):
                runner.main()
            deps.assert_not_called()
            run.assert_not_called()

    def test_plan_is_read_only_for_every_distribution(self):
        for distro in platform.DISTROS:
            with patch.object(sys, 'argv', ['runner', '--distro', distro, '--components', 'icons', '--plan']), \
                    patch.object(runner, 'install_dependencies') as deps, patch.object(runner, 'run') as run:
                runner.main()
                deps.assert_not_called()
                run.assert_not_called()

    def test_hub_installs_independently_without_a_shell_restart(self):
        with (patch.object(sys, 'argv', ['runner', '--distro', 'fedora', '--apps', 'appearance-hub']),
              patch.object(runner, 'app_problem', return_value=''),
              patch.object(runner, 'install_dependencies'), patch.object(runner, 'run') as run):
            runner.main()
            run.assert_called_once()
            self.assertEqual(Path(run.call_args.args[0][-1]).name, 'install-settings-hub-preview.py')

    def test_restart_runs_after_all_installs_and_not_after_failure(self):
        restart = ['systemctl', '--user', 'restart', 'plasma-plasmashell.service']
        for components in ([], ['--components', 'colors']):
            for failed in (False, True):
                with self.subTest(components=components, failed=failed), \
                        patch.object(sys, 'argv', ['runner', '--distro', 'fedora', *components, '--apps', 'kcalc']), \
                        patch.object(runner, 'app_problem', return_value=None), \
                        patch.object(runner, 'install_dependencies'), \
                        patch.object(runner, 'run', side_effect=RuntimeError('failed') if failed else None) as run:
                    if failed:
                        with self.assertRaisesRegex(RuntimeError, 'failed'):
                            runner.main()
                        self.assertNotIn(restart, [call.args[0] for call in run.call_args_list])
                    else:
                        runner.main()
                        commands = [call.args[0] for call in run.call_args_list]
                        self.assertEqual(commands[-1], restart)
                        self.assertTrue(commands[-2][-1].endswith('install-kcalc.py'))
                        if components:
                            self.assertIn('--skip-restart', commands[0])

class AppInstallTests(unittest.TestCase):
    @unittest.skipUnless(os.environ.get('SEQUOIA_APP_INSTALL_TEST') == '1',
                         'Set SEQUOIA_APP_INSTALL_TEST=1 to test existing app binaries in temporary destinations')
    def test_existing_binaries_install_refresh_remove(self):
        for app, script, options, desktop in (
            ('settings', 'install-settings-navigation.py', ['--binary', str(gui.ROOT / '.staging/settings-build/bin/systemsettings')],
             'org.sequoia.eleven.systemsettings.desktop'),
            ('gwenview', 'install-gwenview.py', ['--skip-build'], 'org.kde.gwenview.desktop'),
            ('kcalc', 'install-kcalc.py', ['--skip-build'], 'org.kde.kcalc.desktop'),
        ):
            with self.subTest(app=app), tempfile.TemporaryDirectory(prefix='sequoia-app-gui-test-') as temporary:
                base = Path(temporary)
                data, bins = base / 'data with spaces', base / 'bin with spaces'
                bins.mkdir()
                binary_name = 'systemsettings' if app == 'settings' else app
                launcher = bins / binary_name
                launcher.write_text('#!/bin/sh\necho original\n')
                launcher.chmod(0o755)
                command = ['/usr/bin/python3', str(gui.ROOT / 'tools' / script),
                           '--prefix', str(data), '--bin-prefix', str(bins)]
                for _ in range(2):
                    result = subprocess.run([*command, *options], capture_output=True, text=True, timeout=60)
                    self.assertEqual(result.returncode, 0, result.stderr)
                entry = data / 'applications' / desktop
                self.assertIn(str(launcher), entry.read_text())
                subprocess.run(['desktop-file-validate', str(entry)], check=True)
                subprocess.run([*command, '--remove'], capture_output=True, check=True, timeout=20)
                self.assertEqual(launcher.read_text(), '#!/bin/sh\necho original\n')
                self.assertFalse(entry.exists())

if __name__ == '__main__':
    unittest.main()
