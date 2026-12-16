#!/usr/bin/env python3
"""Build the Panel Islands QML extension for the destination's Plasma and Qt."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
PLUGIN = 'org.sequoia.panelislands'
LIBRARY = 'libsequoiapanelislands.so'


def build_helper(package):
    with tempfile.TemporaryDirectory(prefix='sequoia-islands-build-') as temporary:
        subprocess.run(['cmake', '-S', ROOT / 'desktop/panel-islands', '-B', temporary,
                        '-DCMAKE_BUILD_TYPE=Release'], check=True)
        subprocess.run(['cmake', '--build', temporary, '--parallel', '2'], check=True)
        shutil.copy2(Path(temporary) / LIBRARY, package / 'contents/ui/native' / LIBRARY)


def archive(output):
    with tempfile.TemporaryDirectory(prefix='sequoia-islands-package-') as temporary:
        package = Path(temporary) / PLUGIN
        shutil.copytree(ROOT / 'widgets/plasmoids' / PLUGIN, package)
        build_helper(package)
        output.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(output, 'w', compression=zipfile.ZIP_DEFLATED) as widget:
            widget.write(ROOT / 'LICENSE', 'LICENSE')
            for entry in sorted(package.rglob('*')):
                if entry.is_file():
                    widget.write(entry, entry.relative_to(package))
    print(f'Built {output}')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=ROOT / '.staging/sequoia-panel-islands.plasmoid')
    archive(parser.parse_args().output)
