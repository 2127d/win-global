"""Select and repair existing Sequoia components without entering the install wizard."""
import json
from pathlib import Path

from PySide6.QtCore import QProcess, QProcessEnvironment, QSize, Qt
from PySide6.QtGui import QIcon
from PySide6.QtWidgets import (QDialog, QFileDialog, QHBoxLayout, QHeaderView, QLabel,
                               QMessageBox, QPlainTextEdit, QProgressBar, QPushButton,
                               QTreeWidget, QTreeWidgetItem, QVBoxLayout)
from installer_platform import APPS, COMPONENTS

TOOLS = Path(__file__).resolve().parent
STATUS = {'repair': 'Needs repair', 'review': 'Review only', 'ok': 'Passed checks'}


class RepairDialog(QDialog):
    def __init__(self, distro, parent=None):
        super().__init__(parent)
        self.distro = distro
        self.worker = None
        self.log = ''
        self.setWindowTitle('Repair Sequoia Eleven')
        self.resize(780, 620)
        layout = QVBoxLayout(self)
        layout.setContentsMargins(24, 20, 24, 20)
        layout.setSpacing(12)
        title = QLabel('Repair installation')
        font = title.font()
        font.setPointSize(19)
        font.setBold(True)
        title.setFont(font)
        layout.addWidget(title)
        intro = QLabel('Check installed apps, theme files and native plugins. Select an item to see details. '
                       'Files with local changes stay untouched.')
        intro.setWordWrap(True)
        layout.addWidget(intro)
        self.status = QLabel()
        self.status.setWordWrap(True)
        self.status.setTextFormat(Qt.PlainText)
        layout.addWidget(self.status)
        self.listing = QTreeWidget()
        self.listing.setAccessibleName('Installed components')
        self.listing.setHeaderLabels(['Component', 'Status'])
        self.listing.setRootIsDecorated(False)
        self.listing.setAlternatingRowColors(True)
        self.listing.header().setStretchLastSection(False)
        self.listing.header().setSectionResizeMode(0, QHeaderView.Stretch)
        self.listing.header().setSectionResizeMode(1, QHeaderView.ResizeToContents)
        self.listing.currentItemChanged.connect(self.show_details)
        self.listing.itemChanged.connect(self.update_actions)
        layout.addWidget(self.listing, 3)
        self.details = QPlainTextEdit()
        self.details.setReadOnly(True)
        self.details.setAccessibleName('Check details and repair progress')
        layout.addWidget(self.details, 1)
        self.notice = QLabel()
        self.notice.setWordWrap(True)
        layout.addWidget(self.notice)
        self.progress = QProgressBar()
        self.progress.setRange(0, 0)
        layout.addWidget(self.progress)
        actions = QHBoxLayout()
        layout.addLayout(actions)
        self.rescan = QPushButton('Scan again')
        self.rescan.clicked.connect(self.scan)
        actions.addWidget(self.rescan)
        self.save = QPushButton('Save log…')
        self.save.clicked.connect(self.save_log)
        actions.addWidget(self.save)
        actions.addStretch()
        self.close_button = QPushButton('Close')
        self.close_button.clicked.connect(self.reject)
        actions.addWidget(self.close_button)
        self.apply = QPushButton('Repair selected')
        self.apply.clicked.connect(self.repair)
        self.apply.setAutoDefault(False)
        actions.addWidget(self.apply)
        self.scan()

    def selected(self):
        return [item.data(0, Qt.UserRole)['key'] for item in
                (self.listing.topLevelItem(i) for i in range(self.listing.topLevelItemCount()))
                if item.checkState(0) == Qt.Checked]

    def update_actions(self):
        idle = self.worker is None
        for widget in (self.listing, self.close_button, self.rescan):
            widget.setEnabled(idle)
        self.progress.setVisible(not idle)
        self.save.setEnabled(bool(self.log))
        keys = self.selected()
        self.apply.setEnabled(idle and bool(keys))
        self.apply.setText(f'Repair selected ({len(keys)})' if keys else 'Repair selected')
        text = ''
        if keys:
            text = 'Dependencies and system plugins may require administrator access. '
            text += ('Plasma Shell will restart after theme repairs.' if COMPONENTS.keys() & set(keys)
                     else 'Reopen repaired apps afterward.')
        self.notice.setText(text)
        self.notice.setVisible(bool(text))

    def show_details(self, item):
        if item and self.worker is None:
            row = item.data(0, Qt.UserRole)
            details = row['reasons'] or ['No issues detected in the checked files.']
            if row['status'] == 'review':
                details = ['Excluded from automatic repair. Local differences can be intentional.', *details]
            self.details.setPlainText('\n'.join(details))

    def scan(self, checked=False, *, repaired=False):
        self.listing.clear()
        self.details.clear()
        self.status.setText('Checking installed components…')
        self.start(['repair.py'], scanning=True, repaired=repaired)

    def display(self, report, repaired):
        rows = report['items']
        for row in rows:
            item = QTreeWidgetItem([row['title'], STATUS[row['status']]])
            item.setData(0, Qt.UserRole, row)
            item.setSizeHint(0, QSize(0, self.fontMetrics().height() + 10))
            icon = {'ok': 'emblem-ok-symbolic', 'review': 'dialog-information-symbolic',
                    'repair': 'tools-symbolic'}[row['status']]
            item.setIcon(1, QIcon.fromTheme(icon))
            if row['status'] == 'repair':
                item.setCheckState(0, Qt.Checked)
            else:
                item.setFlags(item.flags() & ~Qt.ItemIsUserCheckable)
            self.listing.addTopLevelItem(item)
        if rows:
            self.listing.setCurrentItem(self.listing.topLevelItem(0))
        counts = [sum(row['status'] == status for row in rows) for status in STATUS]
        summary = f'{counts[0]} to repair   ·   {counts[1]} for review   ·   {counts[2]} passed'
        if not rows:
            summary = 'No managed components found. Use the installer to add components.'
        self.status.setText(('Repair verified. ' if repaired else '') + summary)
        self.log += '\n' + '\n'.join(report['notes']) + '\n'
        for row in rows:
            self.log += row['title'] + ' — ' + STATUS[row['status']] + '\n' + '\n'.join(row['reasons']) + '\n'

    def repair(self):
        keys = self.selected()
        if self.worker or not keys:
            return
        self.status.setText('Rechecking the selection and repairing installed files…')
        self.details.clear()
        self.start(['installer_run.py', '--repair', '--distro', self.distro,
                    '--components', *(k for k in keys if k in COMPONENTS),
                    '--apps', *(k for k in keys if k in APPS)], scanning=False)

    def start(self, args, *, scanning, repaired=False):
        worker = QProcess(self)
        self.worker = worker
        self.update_actions()
        env = QProcessEnvironment.systemEnvironment()
        env.insert('SEQUOIA_GUI', '1')
        env.insert('SUDO_ASKPASS', str(TOOLS / 'installer-askpass.py'))
        worker.setProcessEnvironment(env)
        worker.setWorkingDirectory(str(TOOLS.parent))
        if not scanning:
            worker.setProcessChannelMode(QProcess.MergedChannels)
            worker.readyReadStandardOutput.connect(self.read_progress)

        def finish(code, status):
            if self.worker is not worker:
                return
            if not scanning:
                self.read_progress()
            self.worker = None
            worker.deleteLater()
            if code or status != QProcess.NormalExit:
                self.status.setText('Check failed.' if scanning else 'Repair stopped. Check the log and scan again.')
                if scanning or worker.error() == QProcess.FailedToStart:
                    error = bytes(worker.readAllStandardError()).decode(errors='replace') or worker.errorString()
                    self.details.setPlainText(error)
                    self.log += error
            elif scanning:
                try:
                    self.display(json.loads(bytes(worker.readAllStandardOutput())), repaired)
                except (ValueError, KeyError, TypeError) as error:
                    self.listing.clear()
                    self.status.setText(f'Could not read check results. {error}')
            else:
                self.scan(repaired=True)
                return
            self.update_actions()

        worker.finished.connect(finish)
        worker.errorOccurred.connect(lambda err: finish(1, QProcess.CrashExit) if err == QProcess.FailedToStart else None)
        worker.start('/usr/bin/python3', ['-u', str(TOOLS / args[0]), *args[1:]])

    def read_progress(self):
        text = bytes(self.worker.readAllStandardOutput()).decode(errors='replace')
        self.log += text
        if text:
            self.details.appendPlainText(text.rstrip())

    def save_log(self):
        name, _ = QFileDialog.getSaveFileName(self, 'Save repair log', 'sequoia-repair.log')
        if name:
            try:
                Path(name).write_text(self.log)
            except OSError as error:
                QMessageBox.warning(self, 'Could not save log', str(error))

    def reject(self):
        if self.worker is None:
            super().reject()

    def closeEvent(self, event):
        if self.worker:
            event.ignore()
        else:
            super().closeEvent(event)
