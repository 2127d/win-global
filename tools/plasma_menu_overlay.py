#!/usr/bin/env python3
"""Build menu delegates for a Plasma-shell-only QML import directory."""
import argparse
from pathlib import Path
from textwrap import indent

from quick_islands import QML, ROOT, background, replace


def menu_item(source, plasma):
    # Keep KDE's delegates, including check indicators, shortcuts and mnemonics.
    # Retain Plasma's theme metrics without recoloring its shared list artwork.
    source = replace(source, '    id: controlRoot', '''    id: controlRoot
    readonly property bool accentActive: enabled && (highlighted || hovered || down || visualFocus)
    readonly property color menuForeground: accentActive ? "white" : Kirigami.Theme.textColor''')
    if plasma:
        source = replace(source, '            id: label', '''            id: label
            color: controlRoot.menuForeground''')
        source = replace(source, '            source: controlRoot.icon ?', '''            color: controlRoot.menuForeground
            source: controlRoot.icon ?''')
    else:
        source = replace(source, 'color: controlRoot.pressed ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor',
                         'color: controlRoot.menuForeground')
        source = replace(source, 'color: controlRoot.icon.color',
                         'color: controlRoot.accentActive ? "white" : controlRoot.icon.color')
        source = replace(source, 'selected: controlRoot.pressed', 'selected: false')
    source = replace(source, '    arrow: Kirigami.Icon {', '''    arrow: Kirigami.Icon {
        color: controlRoot.menuForeground''')
    accent = (ROOT / 'desktop/components/popups/MenuAccent.qml').read_text()
    body = accent[accent.index('Rectangle {'):]
    body = body.replace('Rectangle {', '''Rectangle {
    implicitWidth: Kirigami.Units.gridUnit * 8
    visible: controlRoot.accentActive''', 1)
    if plasma:
        body = body.rstrip()[:-1] + '''    KSvg.FrameSvgItem {
        id: highlight
        imagePath: "widgets/viewitem"
        prefix: "hover"
        visible: false
    }
}'''
    return background(source, indent('background: ' + body.rstrip(), '    '))


def build(destination, base=None):
    for module in ('org/kde/desktop', 'org/kde/plasma/components'):
        # Reuse any installed motion/tooltip customizations in this module.
        src = base / module if base and (base / module / 'qmldir').exists() else QML / module
        dst = destination / module
        item = menu_item((src / 'MenuItem.qml').read_text(), module.endswith('components'))
        dst.mkdir(parents=True, exist_ok=False)
        for path in src.iterdir():
            target = dst / path.name
            if path.name == 'MenuItem.qml':
                target.write_text(item + '\n')
            elif path.name == 'qmldir':
                # Resolve the local delegate before the plugin's embedded one.
                target.write_text(''.join(line for line in path.read_text().splitlines(True)
                                          if not line.startswith('prefer ')))
            else:
                target.symlink_to(path, target_is_directory=path.is_dir())


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True, help='Empty staging directory for plasmashell')
    parser.add_argument('--base', type=Path, help='Existing Plasma QML import directory to layer over')
    args = parser.parse_args()
    build(args.output, args.base.resolve() if args.base else None)
