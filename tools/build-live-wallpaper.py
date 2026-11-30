#!/usr/bin/env python3
"""Compile and package the Sequoia Eleven Blue Hour live wallpaper."""
import hashlib
from pathlib import Path
import shutil
import subprocess
import tarfile

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = ROOT / 'desktop/wallpapers/org.sequoia.eleven.live'


def build():
    qsb = shutil.which('qsb-qt6') or shutil.which('qsb')
    if not qsb:
        binaries = subprocess.check_output(['qtpaths6', '--query', 'QT_INSTALL_BINS'], text=True).strip()
        qsb = str(Path(binaries) / 'qsb')
    shader = PACKAGE / 'contents/shaders/blue-hour.frag'
    subprocess.run([qsb, '--qt6', '--qsbversion', '64', '-o', str(shader) + '.qsb', str(shader)], check=True)
    output = ROOT / 'dist/wallpapers/sequoia-eleven-live.tar.gz'
    output.parent.mkdir(parents=True, exist_ok=True)
    with tarfile.open(output, 'w:gz') as archive:
        archive.add(PACKAGE, arcname=PACKAGE.name)
    output.with_name(output.name + '.sha256').write_text(
        hashlib.sha256(output.read_bytes()).hexdigest() + '  ' + output.name + '\n')
    print('Packaged:', output)


if __name__ == '__main__':
    build()
