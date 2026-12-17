"""Build separate Plasma glass assets and reversible Quick toolbar file edits.

The compositor supplies refraction for Plasma panels and popups. The same
surface generator paints the rim for those windows and desktop widgets.
"""
import base64
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
from build import build_surfaces

ROOT=Path(__file__).resolve().parents[1]
DATA=Path.home()/'.local/share'


def build_theme(base, destination, dark):
    if destination.exists():shutil.rmtree(destination)
    shutil.copytree(base,destination)
    metadata=json.loads((destination/'metadata.json').read_text())
    metadata['KPlugin'].update(Id=destination.name,Name='Sequoia Eleven Liquid Glass '+('Dark' if dark else 'Light'))
    (destination/'metadata.json').write_text(json.dumps(metadata,indent=2)+'\n')
    build_surfaces(destination, 'dark' if dark else 'light', glass=True)
    return destination.name


def ensure_appearance_themes(data):
    """Supply both Hub choices without replacing an existing/customized theme."""
    themes = data / 'plasma/desktoptheme'
    themes.mkdir(parents=True, exist_ok=True)
    for mode in ('light', 'dark'):
        destination = themes / ('sequoia-eleven-glass-' + mode)
        if (destination / 'metadata.json').is_file():
            continue
        if destination.exists():
            raise RuntimeError(f'Incomplete Plasma theme at {destination}; restore its metadata before installing.')
        base = themes / ('sequoia-eleven-' + mode)
        if not base.is_dir():
            base = ROOT / 'themes/plasma/desktoptheme' / base.name
        # Publish the complete assets together; a preview must not see a
        # half-written theme while the Hub is being installed.
        with tempfile.TemporaryDirectory(prefix='.appearance-themes-', dir=themes) as temp:
            staged = Path(temp) / destination.name
            build_theme(base, staged, mode == 'dark')
            staged.rename(destination)


def prepare(dark):
    name='sequoia-eleven-glass-'+('dark' if dark else 'light')
    base=DATA/'plasma/desktoptheme'/('sequoia-eleven-'+('dark' if dark else 'light'))
    if not base.exists():base=ROOT/'themes/plasma/desktoptheme'/base.name
    build_theme(base,DATA/'plasma/desktoptheme'/name,dark)
    install_rim_module()
    return name, quick_changes()


def install_rim_module():
    build=ROOT/'.staging/glass-material'
    subprocess.run(['cmake','-S',str(ROOT/'desktop/glass-material'),'-B',str(build),'-G','Ninja','-DCMAKE_BUILD_TYPE=Release'],check=True)
    subprocess.run(['cmake','--build',str(build),'--parallel','4'],check=True)
    target=DATA/'sequoia-eleven/quick-islands/qml/org/sequoia/glass'
    target.mkdir(parents=True,exist_ok=True)
    temp=target/'libsequoiaglassplugin.so.tmp'
    shutil.copy2(build/'libsequoiaglassplugin.so',temp);temp.replace(target/'libsequoiaglassplugin.so')
    (target/'qmldir').write_text('module org.sequoia.glass\noptional plugin sequoiaglassplugin\n')


def quick_changes(originals=None):
    from quick_islands import background
    changes=[]
    folder=DATA/'sequoia-eleven/quick-islands/qml/org/kde/desktop'
    for name in ('ToolBar.qml','Popup.qml'):
        path=folder/name
        if not path.exists():continue
        before=(originals or {}).get(str(path),path.read_text())
        text=before.replace('import QtQuick\n','import QtQuick\nimport org.sequoia.glass as Glass\n',1)
        if name=='ToolBar.qml':
            # Keep the shared opaque island, including when upgrading an active
            # trial whose previous override removed its fill.
            after=before
        else:
            needle='        border.width: 1'
            if text.count(needle)!=1:raise RuntimeError('Quick popup changed; review its glass patch.')
            after=text.replace(needle,'        border.width: Kirigami.Theme.backgroundColor.a < 1 ? 0 : 1\n        Glass.Rim {\n            anchors.fill: parent\n            radius: parent.radius\n            visible: Kirigami.Theme.backgroundColor.a < 1\n        }',1)
        changes.append({'path':str(path),'before':base64.b64encode(before.encode()).decode(),'after':base64.b64encode(after.encode()).decode()})
    return changes


def refresh_quick():
    from app_glass import STATE
    if not STATE.exists():return
    install_rim_module()
    state=json.loads(STATE.read_text())
    old={e['path']:e for e in state.get('files',[])}
    for path,e in old.items():
        if Path(path).read_bytes()!=base64.b64decode(e['after']):
            raise RuntimeError('Glass overlay was modified externally: '+path)
    changes=quick_changes({path:base64.b64decode(e['before']).decode() for path,e in old.items()})
    # Keep the original restoration baseline while upgrading the active patch.
    state['files']=[e for e in state.get('files',[]) if e['path'] not in {c['path'] for c in changes}]+changes
    temp=STATE.with_suffix('.tmp');temp.write_text(json.dumps(state,indent=2)+'\n');temp.replace(STATE)
    apply_files(changes)


def apply_files(changes,restore=False):
    for edit in changes:
        path=Path(edit['path']);before=base64.b64decode(edit['before']);after=base64.b64decode(edit['after'])
        if not restore or (path.exists() and path.read_bytes()==after):
            tmp=path.with_suffix('.glass-tmp');tmp.write_bytes(before if restore else after);tmp.replace(path)
