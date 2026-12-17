"""Page-by-page Qt installer; each component runs in its own subprocess."""
import codecs
import liquid_glass
from dataclasses import dataclass, field
import os
from pathlib import Path
import sys

from PySide6.QtCore import QProcess, QProcessEnvironment, Qt, QUrl, QUrlQuery
from PySide6.QtGui import QDesktopServices
from PySide6.QtWidgets import (QApplication, QButtonGroup, QComboBox, QFileDialog, QHBoxLayout,
    QLabel, QMainWindow, QMessageBox, QPlainTextEdit, QProgressBar, QPushButton,
    QRadioButton, QStackedWidget, QVBoxLayout, QWidget)

from installer_platform import (APPS, COMPONENTS, DISTROS, dependency_commands, detected_distro,
                                login_available, packages_for, resolve_components)

ROOT = Path(__file__).resolve().parents[1]
BUG_URL = 'https://github.com/2127d/win-global/issues/new'
DETAILS = {
    'global-theme': ('Install coordinated light and dark presets, splash screens, and a top bar/dock layout. '
                     'This also installs the styles, artwork, fonts, and widgets those presets need. '
                     'Their later pages will be marked installed. Skip this page to choose each piece individually.\n\n'
                     'After installation, choose Sequoia Eleven in System Settings → Colors & Themes → Global Theme. '
                     'Enable Desktop layout there only if you want to replace your current panel layout.'),
    'application-style': ('Install the native style for application controls, menus, toolbars, and floating surfaces. '
                          'This builds a Qt plugin and requests administrator permission for shared files.\n\n'
                          'Choose a Sequoia Eleven style in System Settings → Application Style, then reopen applications.'),
    'decorations': ('Install rounded window borders and title-bar buttons, including solid and transparent finishes. '
                    'This builds a native decoration plugin and requests administrator permission.\n\n'
                    'Choose a Sequoia Eleven decoration in System Settings → Window Decorations.'),
    'liquid-glass': ('Build the Liquid Glass application style, window decoration, rim controls and KWin effect. '
                     'Install soft light and dark panel artwork without activating a new theme. '
                     'Requires KWin 6.8.2–6.8.4 and administrator permission.\n\n'
                     'For all material choices install Global Theme and Appearance Hub (BETA). '
                     'Sign out and back in after updating loaded plugins, then select Liquid Glass in Appearance Hub.'),
    'plasma-style': ('Install the panel and widget artwork, launcher geometry, and centered widget picker. '
                     'Your panel arrangement stays in place.\n\n'
                     'Choose Sequoia Eleven in System Settings → Plasma Style. The desktop shell restarts after installation.'),
    'colors': ('Install light and dark color schemes with solid and transparent finishes.\n\n'
               'Choose a Sequoia Eleven palette in System Settings → Colors. This page can be installed on its own.'),
    'icons': ('Install the Sequoia Tahoe icon family for KDE. Native and Flatpak GTK applications use Adwaita, '
              'including GTK 3 apps. Automatic KDE-to-GTK appearance syncing is disabled; uninstalling Icons restores it.\n\n'
              'Choose Sequoia Tahoe in System Settings → Icons, then reopen applications.'),
    'appearance-hub': ('Install Appearance Hub (BETA) alongside KDE System Settings. The separate launcher leaves your '
                       'default settings app in place. The Settings makeover is optional.\n\n'
                       'Switch between Transparent and Liquid Glass while keeping your tint and opacity. Install Global Theme for the styles and the matching KWin effect on supported versions. '
                       'This beta may change as Plasma evolves. Open Appearance Hub (BETA) from the application menu.'),
    'wallpaper': ('Install the full Blue Hour Plasma wallpaper plugin. Choose Blue Hour, Violet, Rose, Amber, '
                  'Emerald, Teal or Graphite in light or dark. Preview colors and adjust animation, speed, intensity and title visibility.\n\n'
                  'In Desktop and Wallpaper, select Sequoia Eleven — Blue Hour as the wallpaper type. '
                  'For automatic light and dark stills, select Blue Hour (Still) under Image.'),
    'fonts': ('Install the bundled Adwaita Sans and Nunito font families for your account.\n\n'
              'Choose your preferred font in System Settings → Fonts. Applications may need to be reopened to see new fonts.'),
    'widgets': ('Install the custom tray, trash, animated task manager, Start Menu, Folder Stack, Dock Separator, '
                'Kpple Menu, and Window Title Fork. Native widgets are built for your installed Plasma version.\n\n'
                'Add them through Add Widgets, or apply the Global Theme’s desktop layout. Installing widgets alone keeps your layout.'),
    'lockscreen': ('Install the Sequoia clock, password-field presentation, wallpaper, and media controls for the lock screen. '
                   'Authentication remains handled by KDE.\n\n'
                   'Lock your screen after installation to see the new appearance.'),
    'quick-style': ('Install shared Sequoia surfaces and controls for supported KDE Qt Quick applications, '
                    'with reversible application launchers.\n\n'
                    'Close and reopen affected applications from the application menu after installation.'),
    'capture-fix': ('Improve Spectacle recording smoothness with the KPipeWire 6.8.3 frame-pacing fix. '
                    'Other KPipeWire versions and computers without Spectacle are skipped.\n\n'
                    'Builds for your computer and affects only Spectacle. Close Spectacle completely and reopen it after installation. '
                    'System library updates automatically disable the fix until this component is rebuilt. '
                    'Remove it through the uninstaller to restore the previous launcher. Hardware encoding still requires working drivers.'),
    'login': ('Install the login-screen theme for Plasma Login Manager. This requires administrator permission '
              'and does not replace SDDM.\n\nThe new login screen takes effect after reboot.'),
    'modal-dimming': ('Build and enable the KWin effect that dims windows behind modal dialogs. Requires Plasma 6.7 or newer '
                      'and administrator permission for the shared plugin. Weather also supports its embedded dialogs.\n\n'
                      'This page enables the effect immediately. Removing it restores the previous setting.'),
}


def label(text, size=None):
    widget = QLabel(text)
    widget.setWordWrap(True)
    widget.setTextFormat(Qt.PlainText)
    if size:
        font = widget.font()
        font.setPointSize(size)
        font.setBold(True)
        widget.setFont(font)
    return widget


@dataclass
class InstallStep:
    key: str
    kind: str
    title: str
    description: str
    state: str = 'pending'
    completed: list = field(default_factory=list)
    installed_by: str = ''


class InstallerWindow(QMainWindow):
    def __init__(self):
        super().__init__()
        self.setWindowTitle('Sequoia Eleven • Installer')
        self.resize(900, 790)
        self.setMinimumSize(660, 580)
        self.process = None
        self.running_step = None
        self.attempt_output = ''
        self.decoder = codecs.getincrementaldecoder('utf-8')('replace')
        self.detected = detected_distro()
        self.login_available = login_available()
        self.distro_buttons = {}
        order = ['global-theme', *(key for key in COMPONENTS if key != 'global-theme')]
        self.install_steps = [InstallStep(key, 'component', *COMPONENTS[key]) for key in order]
        self.install_steps += [InstallStep(key, 'app', *value) for key, value in APPS.items()]
        self.step_widgets = {}
        outer = QWidget()
        self.setCentralWidget(outer)
        layout = QVBoxLayout(outer)
        layout.setContentsMargins(30, 24, 30, 24)
        layout.setSpacing(16)
        layout.addWidget(label('SEQUOIA ELEVEN', 11))
        self.steps = label('')
        layout.addWidget(self.steps)
        self.pages = QStackedWidget()
        layout.addWidget(self.pages, 1)
        self.make_distro_page()
        self.make_dependencies_page()
        self.component_page_start = self.pages.count()
        for step in self.install_steps:
            self.make_component_page(step)
        self.make_summary_page()
        footer = QHBoxLayout()
        self.back = QPushButton('Back')
        self.back.clicked.connect(self.go_back)
        footer.addWidget(self.back)
        self.repair = QPushButton('Repair installation…')
        self.repair.setToolTip('Check installed components and rebuild selected items')
        self.repair.clicked.connect(self.open_repair)
        footer.addWidget(self.repair)
        footer.addStretch()
        self.report = QPushButton('Report bug')
        self.report.clicked.connect(self.report_bug)
        footer.addWidget(self.report)
        self.install = QPushButton('Install')
        self.install.clicked.connect(self.start_install)
        footer.addWidget(self.install)
        self.next = QPushButton('Continue')
        self.next.clicked.connect(self.advance)
        footer.addWidget(self.next)
        layout.addLayout(footer)
        self.sync()

    def page(self, title, subtitle):
        widget = QWidget()
        layout = QVBoxLayout(widget)
        layout.setContentsMargins(0, 4, 0, 0)
        layout.setSpacing(14)
        layout.addWidget(label(title, 24))
        layout.addWidget(label(subtitle))
        self.pages.addWidget(widget)
        return layout

    def open_repair(self):
        from repair_gui import RepairDialog
        dialog = RepairDialog(self.distro(), self)
        dialog.exec()
        dialog.deleteLater()

    def make_distro_page(self):
        layout = self.page('Which distribution do you use?',
                           'Choose the Linux distribution installed on this computer. We’ll use its package manager for dependencies.')
        group = QButtonGroup(self)
        for key, title in DISTROS.items():
            button = QRadioButton(title + ('  ·  Detected' if key == self.detected else ''))
            button.setMinimumHeight(58)
            group.addButton(button)
            self.distro_buttons[key] = button
            layout.addWidget(button)
            button.setChecked(key == self.detected)
            button.toggled.connect(self.sync)
        self.distro_note = label('')
        layout.addWidget(self.distro_note)
        layout.addStretch()
        layout.addWidget(label('Designed for KDE Plasma 6. Fedora 45 is supported; Fedora 44 is no longer supported. '
                               'Available components depend on your installed KDE and Qt versions.'))

    def make_dependencies_page(self):
        layout = self.page('Dependencies',
                           'Install packages yourself before continuing. Choose what you plan to install, '
                           'copy the command, and run it in your terminal. Then return here and continue.')
        self.dependency_scope = QComboBox()
        self.dependency_scope.setAccessibleName('Dependencies for')
        for step in self.install_steps:
            self.dependency_scope.addItem(step.title, (step.kind, step.key))
        self.dependency_scope.addItem('All components and app makeovers', ('all', ''))
        layout.addWidget(label('Show dependencies for:'))
        layout.addWidget(self.dependency_scope)
        self.dependency_note = label('')
        layout.addWidget(self.dependency_note)
        self.dependency_packages = QPlainTextEdit()
        self.dependency_packages.setReadOnly(True)
        self.dependency_packages.setAccessibleName('Dependency package names')
        layout.addWidget(self.dependency_packages, 1)
        self.dependency_command = QPlainTextEdit()
        self.dependency_command.setReadOnly(True)
        self.dependency_command.setAccessibleName('Dependency installation command')
        layout.addWidget(self.dependency_command, 1)
        buttons = QHBoxLayout()
        self.copy_dependency_command = QPushButton('Copy command')
        self.copy_dependency_command.clicked.connect(lambda: self.copy_dependencies(command=True))
        buttons.addWidget(self.copy_dependency_command)
        self.copy_dependency_packages = QPushButton('Copy package list')
        self.copy_dependency_packages.clicked.connect(lambda: self.copy_dependencies(command=False))
        buttons.addWidget(self.copy_dependency_packages)
        buttons.addStretch()
        self.dependency_copy_status = label('')
        buttons.addWidget(self.dependency_copy_status)
        layout.addLayout(buttons)
        layout.addWidget(label('This page does not install anything or select later components. '
                               'The installer still checks for missing packages when you install each component. '
                               'Package availability and required KDE/Qt versions depend on your distribution release. '
                               'App makeovers also require the application versions shown on their pages.'))
        self.dependency_scope.currentIndexChanged.connect(self.sync)

    def refresh_dependencies(self):
        distro = self.distro()
        kind, key = self.dependency_scope.currentData()
        components = list(COMPONENTS) if kind == 'all' else [key] if kind == 'component' else []
        apps = list(APPS) if kind == 'all' else [key] if kind == 'app' else []
        packages = packages_for(distro, components, apps) if distro in DISTROS else []
        command = dependency_commands(distro, components, apps) if distro in DISTROS else ''
        self.dependency_note.setText(f'{DISTROS.get(distro, "Choose a distribution")} · {len(packages)} packages'
                                     + (' · Includes the styles, fonts, artwork and widgets required by Global Theme.'
                                        if key == 'global-theme' else ''))
        self.dependency_packages.setPlainText('\n'.join(packages) or 'No additional packages required.')
        self.dependency_command.setPlainText(command)
        self.dependency_command.setPlaceholderText('No installation command needed for this component.')
        self.copy_dependency_command.setEnabled(bool(command))
        self.copy_dependency_packages.setEnabled(bool(packages))
        self.dependency_copy_status.setText('')

    def copy_dependencies(self, *, command):
        widget = self.dependency_command if command else self.dependency_packages
        QApplication.clipboard().setText(widget.toPlainText())
        self.dependency_copy_status.setText('Command copied' if command else 'Package list copied')

    def make_component_page(self, step):
        layout = self.page(step.title, step.description)
        details = QPlainTextEdit()
        details.setReadOnly(True)
        details.setAccessibleName(step.title + ' installation details')
        details.setMaximumHeight(235)
        layout.addWidget(details)
        status = label('Ready to install', 14)
        layout.addWidget(status)
        progress = QProgressBar()
        progress.setRange(0, 1)
        progress.setValue(0)
        progress.hide()
        layout.addWidget(progress)
        log = QPlainTextEdit()
        log.setReadOnly(True)
        log.setAccessibleName(step.title + ' installation log')
        log.setPlaceholderText('Install this component to see its progress here, or choose Skip to continue.')
        layout.addWidget(log, 1)
        save = QPushButton('Save log…')
        save.clicked.connect(self.save_log)
        layout.addWidget(save, alignment=Qt.AlignLeft)
        self.step_widgets[step.key] = dict(details=details, status=status, progress=progress, log=log)

    def make_summary_page(self):
        layout = self.page('Installation summary', 'Review what was installed, skipped, or needs attention. Use Back to revisit any page.')
        self.summary = QPlainTextEdit()
        self.summary.setReadOnly(True)
        self.summary.setAccessibleName('Installation summary')
        layout.addWidget(self.summary, 1)
        save = QPushButton('Save all logs…')
        save.clicked.connect(self.save_log)
        layout.addWidget(save, alignment=Qt.AlignLeft)

    def current_step(self):
        index = self.pages.currentIndex() - self.component_page_start
        return self.install_steps[index] if 0 <= index < len(self.install_steps) else None

    def distro(self):
        return next((key for key, button in self.distro_buttons.items() if button.isChecked()), None)

    def selection(self, step=None):
        step = step or self.current_step()
        if not step:
            return [], []
        return (resolve_components([step.key]), []) if step.kind == 'component' else ([], [step.key])

    def sync(self):
        if not hasattr(self, 'next'):
            return
        page = self.pages.currentIndex()
        step = self.current_step()
        running = self.running_step is not None
        distro = self.distro()
        matches = bool(distro and distro == self.detected)
        self.distro_note.setText('' if matches else 'Choose the distribution detected on this computer. '
                                f'Detected: {DISTROS.get(self.detected, self.detected or "unknown")}.')
        self.repair.setVisible(page == 0)
        self.repair.setEnabled(matches and not running)
        self.back.setVisible(page > 0)
        self.back.setEnabled(not running)
        self.report.setVisible(page > 0)
        self.install.setVisible(step is not None)
        unavailable = step and ((step.key == 'login' and not self.login_available)
                                or (step.key == 'liquid-glass' and not liquid_glass.available()))
        self.install.setEnabled(bool(step and step.state != 'installed' and not running and matches and not unavailable))
        self.install.setText('Installing…' if running else 'Install')
        self.next.setEnabled(not running and (page != 0 or matches))
        self.next.setDefault(step is None)
        self.install.setDefault(step is not None and self.install.isEnabled())
        if page == 0:
            self.steps.setText('1  Distribution  /  2  Dependencies  /  3  Components  /  4  Summary')
            self.next.setText('Continue')
        elif page == 1:
            self.steps.setText('2  Dependencies  ·  ' + DISTROS.get(distro, ''))
            self.next.setText('Continue')
            self.refresh_dependencies()
        elif step:
            self.steps.setText(f'Component {page - self.component_page_start + 1} of {len(self.install_steps)}  ·  {DISTROS.get(distro, "")}')
            self.next.setText('Next' if step.state == 'installed' else 'Skip')
            components, apps = self.selection(step)
            text = DETAILS.get(step.key, step.description + '\n\n'
                               'Build a private Sequoia makeover while retaining the original application. '
                               'Compatibility is checked before installing dependencies. Reopen the application after installation.')
            if step.key == 'global-theme':
                text += '\n\nAlso installs: ' + ', '.join(COMPONENTS[key][0] for key in components if key != step.key) + '.'
            if step.key in ('global-theme', 'liquid-glass') and not liquid_glass.available():
                text += f'\n\nLiquid Glass unavailable for KWin {liquid_glass.kwin_version()}. Standard styles remain available.'
            if step.key == 'login' and not self.login_available:
                text += '\n\nUnavailable on this computer: Plasma Login Manager is not installed. Choose Skip to continue.'
            packages = packages_for(distro, components, apps) if distro in DISTROS else []
            text += '\n\nDependencies (only missing packages are installed):\n' + (', '.join(packages) or 'None')
            text += '\n\nAdministrator permission is requested only when needed.'
            if step.key not in ('capture-fix', 'appearance-hub'):
                text += ' The desktop shell restarts after this page installs.'
            widgets = self.step_widgets[step.key]
            widgets['details'].setPlainText(text)
            if step.state == 'installed':
                widgets['status'].setText('Installed' + (' with ' + step.installed_by if step.installed_by else '') + ' — choose Next')
            elif step.state == 'pending' or step.state == 'skipped':
                widgets['status'].setText('Unavailable — choose Skip' if unavailable
                                          else 'Ready to install' if step.state == 'pending' else 'Skipped — you can still install this component')
        else:
            self.steps.setText('Installation summary')
            self.next.setText('Close')
            self.summary.setPlainText('\n'.join(f'{step.title}: ' + {
                'installed': 'Installed' + (' with ' + step.installed_by if step.installed_by else ''),
                'failed': 'Failed — see this page’s log; earlier completed work remains',
                'skipped': 'Skipped', 'pending': 'Not visited', 'running': 'Installing',
            }[step.state] for step in self.install_steps)
                + '\n\nChoose installed theme components in System Settings. Reopen apps to load their makeovers.'
                + (' Reboot to load the login screen.' if any(s.key == 'login' and s.state == 'installed' for s in self.install_steps) else ''))

    def go_back(self):
        if self.running_step is None and self.pages.currentIndex() > 0:
            self.pages.setCurrentIndex(self.pages.currentIndex() - 1)
            self.sync()

    def advance(self):
        if self.running_step is not None or not self.next.isEnabled():
            return
        if self.pages.currentIndex() == self.pages.count() - 1:
            self.close()
            return
        step = self.current_step()
        if step and step.state in ('pending', 'skipped'):
            step.state = 'skipped'
        self.pages.setCurrentIndex(self.pages.currentIndex() + 1)
        self.sync()

    def start_install(self):
        step = self.current_step()
        if not step or self.running_step is not None or not self.install.isEnabled():
            return
        components, apps = self.selection(step)
        step.state = 'running'
        step.completed.clear()
        widgets = self.step_widgets[step.key]
        if widgets['log'].toPlainText():
            widgets['log'].appendPlainText('\n— Retrying installation —\n')
        widgets['status'].setText('Preparing…')
        widgets['progress'].setRange(0, 0)
        widgets['progress'].show()
        self.running_step = step
        self.attempt_output = ''
        self.decoder = codecs.getincrementaldecoder('utf-8')('replace')
        if self.process:
            self.process.deleteLater()
        process = QProcess(self)
        self.process = process
        process.setProcessChannelMode(QProcess.MergedChannels)
        environment = QProcessEnvironment.systemEnvironment()
        environment.insert('SEQUOIA_GUI', '1')
        environment.insert('SUDO_ASKPASS', str(ROOT / 'tools/installer-askpass.py'))
        environment.insert('PYTHONUNBUFFERED', '1')
        process.setProcessEnvironment(environment)
        process.setWorkingDirectory(str(ROOT))
        process.readyReadStandardOutput.connect(lambda: self.read_output(process))
        process.finished.connect(lambda code, status: self.finished(code, status, process))
        process.errorOccurred.connect(lambda error: self.process_error(error, process))
        self.sync()
        process.start('/usr/bin/python3', ['-u', str(ROOT / 'tools/installer_run.py'),
                                        '--distro', self.distro(), '--components', *components, '--apps', *apps])

    def read_output(self, process=None):
        process = process or self.process
        if process is not self.process or not self.running_step:
            return
        step = self.running_step
        widgets = self.step_widgets[step.key]
        text = self.decoder.decode(bytes(process.readAllStandardOutput()))
        self.attempt_output += text
        cursor = widgets['log'].textCursor()
        cursor.movePosition(cursor.MoveOperation.End)
        cursor.insertText(text)
        widgets['log'].setTextCursor(cursor)
        for line in self.attempt_output.splitlines():
            if line.startswith('STEP: '):
                widgets['status'].setText(line[6:])
            if line.startswith('COMPLETED: ') and line[11:] not in step.completed:
                step.completed.append(line[11:])

    def process_error(self, error, process=None):
        process = process or self.process
        if process is self.process and self.running_step and error == QProcess.FailedToStart:
            self.step_widgets[self.running_step.key]['log'].appendPlainText(process.errorString())
            self.finished(1, QProcess.CrashExit, process)

    def finished(self, code, exit_status, process=None):
        process = process or self.process
        if process is not self.process or not self.running_step:
            return
        self.read_output(process)
        step = self.running_step
        widgets = self.step_widgets[step.key]
        success = code == 0 and exit_status == QProcess.NormalExit
        widgets['progress'].setRange(0, 1)
        widgets['progress'].setValue(1 if success else 0)
        skipped = success and ('SKIPPED: ' + step.key) in self.attempt_output.splitlines()
        step.state = 'skipped' if skipped else 'installed' if success else 'failed'
        if skipped:
            widgets['log'].appendPlainText('\nThis component is not applicable on this computer. Choose Skip to continue.')
        elif success:
            components, apps = self.selection(step)
            for other in self.install_steps:
                if other is not step and other.kind == 'component' and other.key in components and other.state != 'installed':
                    other.state = 'installed'
                    other.installed_by = step.title
                    self.step_widgets[other.key]['log'].appendPlainText(
                        'Installed with ' + step.title + '. See that page’s log for details.')
            widgets['log'].appendPlainText('\nInstallation complete. Choose Next to continue.'
                + (' Reboot to load the login screen.' if step.key == 'login' else '')
                + (' Open “Appearance Hub (BETA)” from the application menu.' if step.key == 'appearance-hub' else '')
                + (' Open “System Settings (Sequoia Eleven)” from the application menu.' if step.key == 'settings' else ''))
        else:
            widgets['status'].setText('Installation failed — retry, report a bug, or skip this page')
            widgets['log'].appendPlainText('\nCompleted in this attempt: ' + (', '.join(step.completed) or 'No complete installation steps.')
                + '\nEarlier completed steps and installed dependencies remain. Choose Install to retry, '
                'or Skip to continue with other components.')
        self.running_step = None
        self.sync()

    def all_logs(self):
        sections = [f'Sequoia Eleven installer — {DISTROS.get(self.distro(), "Unknown distribution")}']
        for step in self.install_steps:
            log = self.step_widgets[step.key]['log'].toPlainText()
            sections.append(f'\n=== {step.title} [{step.state}] ===\n' + log)
        return '\n'.join(sections)

    def save_log(self):
        filename, _ = QFileDialog.getSaveFileName(self, 'Save installation log', 'sequoia-install.log', 'Log files (*.log)')
        if filename:
            try:
                Path(filename).write_text(self.all_logs())
            except OSError as error:
                QMessageBox.warning(self, 'Could not save log', str(error))

    def report_bug(self):
        step = self.current_step()
        dependencies = self.pages.currentIndex() == 1
        title = step.title if step else 'Dependencies' if dependencies else 'Installation summary'
        url = QUrl(BUG_URL)
        query = QUrlQuery()
        query.addQueryItem('title', 'Installer: ' + title)
        query.addQueryItem('body', f'Component: {title}\nDistribution: {DISTROS.get(self.distro(), "Unknown")}\n'
                           f'Status: {step.state if step else "reviewing dependencies" if dependencies else "summary"}\n\n'
                           'What happened?\n\nWhat did you expect?\n\n'
                           'Use Save log in the installer and attach the log here after reviewing it.')
        url.setQuery(query)
        if not QDesktopServices.openUrl(url):
            QMessageBox.warning(self, 'Could not open bug report', 'Open ' + BUG_URL + ' in your browser and attach the saved installation log.')

    def closeEvent(self, event):
        if self.running_step is not None:
            QMessageBox.information(self, 'Installation is running', 'Wait for this component to finish before closing the window.')
            event.ignore()
        else:
            event.accept()


def main():
    app = QApplication(sys.argv)
    app.setApplicationName('Sequoia Eleven Installer')
    if os.geteuid() == 0:
        QMessageBox.critical(None, 'Open as your desktop user',
                             'Start the installer without sudo. It requests administrator permission when needed.')
        sys.exit(1)
    window = InstallerWindow()
    window.show()
    sys.exit(app.exec())
