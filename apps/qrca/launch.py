#!/usr/bin/env python3
"""Use the private Sequoia presentation, with a stock fallback after upgrades."""
import hashlib
import json
import os
from pathlib import Path
import sys
INSTALL_DATA = Path('__SEQUOIA_QRCA_DATA__')
STOCK = Path('/usr/bin/qrca')

def command(data, stock, arguments):
    target = data / 'sequoia-eleven/qrca'
    binary = target / 'qrca'
    try:
        manifest = json.loads((target / 'build.json').read_text())
        valid = (os.access(binary, os.X_OK)
            and manifest['upstream_sha256'] == hashlib.sha256(stock.read_bytes()).hexdigest()
            and all(hashlib.sha256((target / name).read_bytes()).hexdigest() == digest
                    for name, digest in manifest['files'].items()))
    except (OSError, ValueError, KeyError):
        valid = False
    if not valid:
        print('The QRCA makeover needs rebuilding. Opening the installed KDE version.', file=sys.stderr)
    return [str(binary if valid else stock), *arguments]

if __name__ == '__main__':
    argv = command(INSTALL_DATA, STOCK, sys.argv[1:])
    os.execv(argv[0], argv)
