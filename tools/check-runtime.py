#!/usr/bin/env python3
"""Read-only checks for Sequoia's Qt imports, KWin factories and Quick overlay."""
import argparse
import os
from pathlib import Path
import subprocess

from runtime_checks import inspect_runtime, private_versions


def check_installed(data, plugins):
    return [message for _, message, _ in inspect_runtime(data, plugins)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--public-qt', type=Path, nargs='+', metavar='ELF',
                        help='Only check these binaries for private Qt version requirements.')
    args = parser.parse_args()
    if args.public_qt:
        problems = [f'{path}: private Qt {", ".join(sorted(versions))} imports'
                    for path in args.public_qt if (versions := private_versions(path))]
    else:
        data = Path(os.environ.get('XDG_DATA_HOME') or Path.home() / '.local/share')
        plugins = Path(subprocess.check_output(['qtpaths6', '--plugin-dir'], text=True).strip())
        problems = check_installed(data / 'sequoia-eleven', plugins)
    for problem in problems:
        print('FAIL:', problem)
    if not problems:
        print('PASS: no compatibility issues detected in the checked files')
    return int(bool(problems))


if __name__ == '__main__':
    raise SystemExit(main())
