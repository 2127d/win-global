# SPDX-License-Identifier: MIT
"""Keep KDE's printer/job models and restyle their presentation."""
import re
import shutil


def style_printers(destination, source, replace):
    directory = destination / 'printmanager'
    for path in (source / 'printers').glob('*.qml'):
        if path.name != 'Preview.qml':
            shutil.copy2(path, directory / path.name)
    path = directory / 'main.qml'
    text = path.read_text()
    if '    id: root\n' not in text:
        # Plasma 6.7 used implicit context properties. Our detail page declares
        # required inputs, so supply those explicitly while keeping its old
        # serverUnavailable API and the native printer/job model instances.
        text = replace(text, 'PlasmoidItem {\n', 'PlasmoidItem {\n    id: root\n')
        text = re.sub(r'\bprintersModel\b', 'printersModelId', text)
        for handler in ('onRowsInserted', 'onRowsRemoved'):
            text = replace(text, handler + ': printerCount = rowCount()',
                           handler + ': root.printerCount = rowCount()')
        text = replace(text, '            printersModelError = errorTitle;',
                       '            root.printersModelError = errorTitle;')
        text = replace(text, '        printerJobsModel: jobsModel',
                       '        printerJobsModel: jobsModel\n'
                       '        serverUnavailable: root.serverUnavailable\n'
                       '        printersModel: printersModelId\n'
                       '        printersModelError: root.printersModelError')
    text = replace(text, '    id: root\n', '    id: root\n    readonly property bool sequoiaFooterActions: true\n')
    text = replace(text, '        onRowsRemoved: root.printerCount = rowCount()', '''        onRowsRemoved: root.printerCount = rowCount()
        onModelReset: root.printerCount = rowCount()
        Component.onCompleted: root.printerCount = rowCount()''')
    path.write_text(text)
