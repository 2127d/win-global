#!/usr/bin/env python3
"""Build the standalone Sequoia Digital Clock review package."""
import json
from popup_components import sync
from widget_library_components import sync as sync_library
from pathlib import Path
import zipfile
import xml.etree.ElementTree as ET
from dist_packages import checksum

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'widgets/plasmoids/org.sequoia.digitalclock'


def build():
    sync(check=True)
    sync_library(check=True)
    metadata = json.loads((SOURCE / 'metadata.json').read_text())
    assert metadata['KPlugin']['Id'] == SOURCE.name
    ET.parse(SOURCE / 'contents/config/main.xml')
    assert (SOURCE / 'contents/ui/main.qml').is_file()
    destination = ROOT / 'dist/widgets/sequoia-digital-clock.plasmoid'
    destination.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(destination, 'w', zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(SOURCE.rglob('*')):
            if path.is_file() and "__pycache__" not in path.parts and path.suffix not in (".pyc", ".pyo"):
                archive.write(path, path.relative_to(SOURCE))
    with zipfile.ZipFile(destination) as archive:
        assert archive.testzip() is None
    checksum(destination)
    print(f'Packaged {destination}')


if __name__ == '__main__':
    build()
