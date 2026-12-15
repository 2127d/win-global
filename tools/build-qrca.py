#!/usr/bin/env python3
"""Build QRCA with a private copy of the shared Sequoia components."""
import argparse
from pathlib import Path
import shutil
import subprocess
from installer_platform import QRCA_VERSIONS, application_version, build_jobs
ROOT = Path(__file__).resolve().parents[1]
VERSION = '26.08.3'

def installed_version():
    return application_version('qrca')

def supported_version():
    version = installed_version()
    if version not in QRCA_VERSIONS:
        raise RuntimeError(f'QRCA {version} is unsupported. Expected {" or ".join(QRCA_VERSIONS)}.')
    return version

def prepare_sources(folder, version):
    base = ROOT / 'apps/qrca'
    source = base / ('qrca-' + VERSION)
    if version == VERSION:
        return source
    mirror = folder / 'sequoia-source'
    target = mirror / ('qrca-' + version)
    if target.exists():
        shutil.rmtree(target)
    shutil.copytree(source, target, ignore=shutil.ignore_patterns('.gradle'))
    shutil.copytree(base / 'tests', mirror / 'tests', dirs_exist_ok=True)
    subprocess.run(['patch', '-p1', '--batch', '--forward', '--fuzz=0',
                    '-i', str(base / f'qrca-{version}.patch')], cwd=target, check=True)
    return target

def build(folder, sdk=None, verify=False):
    source = prepare_sources(folder, supported_version())
    # Ship QML sources so Qt can cache them at runtime without private AOT imports.
    command = ['cmake', '--fresh', '-S', str(source),
        '-B', str(folder), '-G', 'Ninja', '-DQT_QML_NO_CACHEGEN=ON', '-DCMAKE_BUILD_TYPE=Release',
        '-DCMAKE_INSTALL_PREFIX=/usr', '-DCMAKE_SKIP_RPATH=ON',
        '-DBUILD_TESTING=' + ('ON' if verify else 'OFF'),
        '-DSEQUOIA_QRCA_VERIFY=' + ('ON' if verify else 'OFF'),
        '-DSEQUOIA_COMPONENT_SOURCE=' + str(ROOT / 'desktop/components/library')]
    if sdk:
        command.append('-DCMAKE_PREFIX_PATH=' + str(sdk.resolve()))
    subprocess.run(command, check=True)
    subprocess.run(['cmake', '--build', str(folder), '--target', 'qrca',
        *(['qrcatest'] if verify else []), '--parallel', str(build_jobs())], check=True)
    return folder / 'bin/qrca'

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', type=Path, default=ROOT/'apps/qrca/.build')
    parser.add_argument('--sdk', type=Path)
    parser.add_argument('--verify', action='store_true')
    args = parser.parse_args()
    print(build(args.build_dir.resolve(), args.sdk, args.verify))
