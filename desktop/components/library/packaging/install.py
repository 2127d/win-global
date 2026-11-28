#!/usr/bin/env python3
"""Install this extracted application package into a standard desktop prefix."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
ROOT=Path(__file__).resolve().parent
meta=json.loads((ROOT/'package.json').read_text())
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--prefix',type=Path,help='Installation prefix; defaults to this account’s ~/.local')
args=parser.parse_args()
prefix=(args.prefix or Path.home()/'.local').resolve()
data=prefix/'share' if args.prefix else Path(os.environ.get('XDG_DATA_HOME',prefix/'share'))
target=data/'sequoia-eleven'/meta['name'].removeprefix('sequoia-')
# Retain the existing Component Library installation path.
if meta['name']=='sequoia-component-library':target=data/'sequoia-eleven/component-library'
for source in ROOT.rglob('*'):
    if not source.is_file() or '__pycache__' in source.parts:continue
    destination=target/source.relative_to(ROOT)
    destination.parent.mkdir(parents=True,exist_ok=True)
    temporary=destination.with_name(destination.name+'.new')
    shutil.copy2(source,temporary);temporary.replace(destination)
launcher=prefix/'bin'/meta['command'];launcher.parent.mkdir(parents=True,exist_ok=True)
launcher.write_text('#!/usr/bin/env python3\nimport os,sys\nos.execv(sys.executable,[sys.executable,'+repr(str(target/'run.py'))+',*sys.argv[1:]])\n')
launcher.chmod(0o755)
icon=data/'icons/hicolor/scalable/apps'/(meta['app_id']+'.svg');icon.parent.mkdir(parents=True,exist_ok=True)
shutil.copy2(target/'assets/icon.svg',icon)
quote=lambda value:'"'+str(value).replace('\\','\\\\').replace('"','\\"').replace('`','\\`').replace('$','\\$').replace('%','%%')+'"'
desktop=data/'applications'/(meta['app_id']+'.desktop');desktop.parent.mkdir(parents=True,exist_ok=True)
desktop.write_text('[Desktop Entry]\nVersion=1.0\nType=Application\nName='+meta['display_name']+'\nComment='+meta['description']+'\nExec='+quote(launcher)+'\nIcon='+meta['app_id']+'\nTerminal=false\nCategories=Development;\nStartupNotify=true\nStartupWMClass='+meta['app_id']+'\n')
if shutil.which('desktop-file-validate'):subprocess.run(['desktop-file-validate',str(desktop)],check=True)
if shutil.which('update-desktop-database'):subprocess.run(['update-desktop-database',str(data/'applications')],check=False)
print('Installed:',launcher)
print('Application menu:',meta['display_name'])
