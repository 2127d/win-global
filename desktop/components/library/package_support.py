# SPDX-License-Identifier: MIT
"""Build an independent runtime archive and install it without checkout paths."""
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tarfile

def stage(root, payload):
    meta=json.loads((root/'package.json').read_text())
    destination=root/'.build/package'/meta['name']
    if destination.exists():shutil.rmtree(destination)
    destination.mkdir(parents=True)
    for source,relative in payload:
        target=destination/relative
        target.parent.mkdir(parents=True,exist_ok=True)
        if source.is_dir():shutil.copytree(source,target,ignore=shutil.ignore_patterns('__pycache__'))
        else:shutil.copy2(source,target)
    for name in ('package.json','README.md','LICENSE','assets'):
        source=root/name;target=destination/name
        if source.is_dir():shutil.copytree(source,target)
        else:shutil.copy2(source,target)
    if (root/'LICENSES').exists():shutil.copytree(root/'LICENSES',destination/'LICENSES')
    shutil.copy2(root/'packaging/install.py',destination/'install.py')
    (destination/'run.py').write_text('''#!/usr/bin/env python3
import json,os,sys
from pathlib import Path
root=Path(__file__).resolve().parent
meta=json.loads((root/'package.json').read_text())
command=[sys.executable if part=='{python}' else str(root/part) for part in meta['entry']]
os.execv(command[0],[*command,*sys.argv[1:]])
''')
    (destination/'run.py').chmod(0o755)
    return destination

def finish(root,runtime,install=False,package=False):
    meta=json.loads((root/'package.json').read_text())
    if package:
        dist=root/'dist';dist.mkdir(exist_ok=True)
        arch='noarch' if '{python}' in meta['entry'] else platform.machine()
        archive=dist/(meta['name']+'-'+meta['version']+'-linux-'+arch+'.tar.gz')
        with tarfile.open(archive,'w:gz') as out:out.add(runtime,arcname=meta['name'])
        print('Package:',archive)
    if install:subprocess.run([sys.executable,str(runtime/'install.py')],check=True)
