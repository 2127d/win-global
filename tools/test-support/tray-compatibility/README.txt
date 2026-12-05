Unmodified KDE Plasma Workspace ExpandedRepresentation.qml fixtures.

Source for each version:
https://github.com/KDE/plasma-workspace/blob/v<VERSION>/applets/systemtray/qml/ExpandedRepresentation.qml

SPDX-License-Identifier: LGPL-2.0-or-later
Copyright notices are preserved in each file. License text is included.

6.6.5 and 6.7.0 reproduce the missing showAsMenu binding;
6.8.3 covers newer alwaysShowAsMenu behavior.

The details-6.7.5 and details-6.8.3 directories contain selected QML files
extracted from the installed Kubuntu 26.10 and Fedora 45 applet resources,
after the installer's shared style_details transformation and before the
individual Bluetooth, printer, battery, and clipboard transformations.
They preserve upstream copyright notices and the LGPL-2.0-or-later license.
Run tools/verify-tray-details-compatibility.py to check both input variants.
