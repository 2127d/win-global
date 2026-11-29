#!/usr/bin/env python3
"""Select the private pacing libraries only while the installed ABI still matches."""
import hashlib
import json
import os
from pathlib import Path
import sys


def matches(root):
    try:
        manifest = json.loads((root / 'runtime.json').read_text())
        return bool(manifest['system_files']) and bool(manifest['private_files']) and all(
            hashlib.sha256(Path(path).read_bytes()).hexdigest() == digest
            for path, digest in manifest['system_files'].items()) and all(
            hashlib.sha256((root / 'lib64' / name).read_bytes()).hexdigest() == digest
            for name, digest in manifest['private_files'].items())
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return False


def environment(root, original):
    env = dict(original)
    private = str(root / 'lib64')
    if 'LD_LIBRARY_PATH' in env:
        remaining = [part for part in env['LD_LIBRARY_PATH'].split(':') if part != private]
        if remaining:
            env['LD_LIBRARY_PATH'] = ':'.join(remaining)
        else:
            env.pop('LD_LIBRARY_PATH')
    if matches(root):
        env['LD_LIBRARY_PATH'] = private + (':' + env['LD_LIBRARY_PATH'] if env.get('LD_LIBRARY_PATH') else '')
    return env


if __name__ == '__main__':
    root = Path(__file__).resolve().parent
    os.execve('/usr/bin/spectacle', ['/usr/bin/spectacle', *sys.argv[1:]], environment(root, os.environ))
