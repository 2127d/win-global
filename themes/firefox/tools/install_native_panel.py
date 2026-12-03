#!/usr/bin/env python3
"""Install the optional native Appearance integration; never replace Firefox binaries."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = '.sequoia-native-install.json'
MANAGED_PATHS = {
    'sequoia-native.cfg',
    'defaults/pref/sequoia-native-autoconfig.js',
    'sequoia-native-panel/Bootstrap.sys.mjs',
    'sequoia-native-panel/SequoiaNativeParent.sys.mjs',
    'sequoia-native-panel/SequoiaNativeChild.sys.mjs',
}


def system_install(directory, remove=False):
    directory = directory.resolve(strict=True)
    if not (directory / 'application.ini').is_file():
        raise ValueError('Choose the Firefox installation directory containing application.ini.')
    receipt = directory / MANIFEST
    old = json.loads(receipt.read_text()) if receipt.exists() else None
    if remove and not old:
        raise ValueError('No Sequoia native loader is installed here.')
    if old:
        if not isinstance(old.get('files'), dict) or set(old['files']) != MANAGED_PATHS:
            raise ValueError('Invalid Sequoia loader receipt; refusing to change files.')
        for name, digest in old['files'].items():
            path = directory / name
            if path.is_symlink() or not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
                raise ValueError(f'Managed loader changed: {path}; refusing to overwrite it.')
    if not remove:
        for pref in (directory / 'defaults/pref').glob('*.js'):
            if old and str(pref.relative_to(directory)) in old['files']:
                continue
            if 'general.config.filename' in pref.read_text(errors='replace'):
                raise ValueError(f'Existing AutoConfig found in {pref}. Refusing to replace another loader.')
    if remove:
        for name in old['files']:
            (directory / name).unlink()
        receipt.unlink()
        folder = directory / 'sequoia-native-panel'
        if folder.is_dir() and not any(folder.iterdir()):
            folder.rmdir()
        print('Sequoia native loader removed. Restart Firefox.')
        return
    files = {'sequoia-native.cfg': ROOT / 'native-panel/sequoia-native.cfg',
             'defaults/pref/sequoia-native-autoconfig.js': ROOT / 'native-panel/sequoia-native-autoconfig.js'}
    files.update({'sequoia-native-panel/' + p.name: p for p in (ROOT / 'native-panel').glob('*.mjs')})
    for name in files:
        path = directory / name
        if path.is_symlink() or (path.exists() and (not old or name not in old['files'])):
            raise ValueError(f'Refusing to replace an unmanaged file: {path}')
    previous = {name: (directory/name).read_bytes() if (directory/name).exists() else None for name in files}
    try:
        for name, source in files.items():
            target=directory/name;target.parent.mkdir(parents=True,exist_ok=True)
            target.write_bytes(source.read_bytes());target.chmod(0o644)
        receipt.write_text(json.dumps({'files':{name:hashlib.sha256(source.read_bytes()).hexdigest() for name,source in files.items()}},indent=2)+'\n')
    except Exception:
        for name,data in previous.items():
            target=directory/name
            if data is None:target.unlink(missing_ok=True)
            else:target.write_bytes(data)
        raise
    print('Native loader installed. Only profiles with native-panel.enabled opt in. Restart Firefox.')


def enable_profile(profile, disable=False):
    profile=profile.expanduser().resolve(strict=True)
    theme=profile/'chrome/sequoia'
    if not (theme/'appearance.css').is_file():
        raise ValueError('Install the Sequoia Firefox theme in this profile first.')
    marker=theme/'native-panel.enabled'
    if disable:marker.unlink(missing_ok=True)
    else:marker.write_text('Sequoia native Appearance panel enabled for this profile.\n')
    receipt=profile/'.sequoia-floating-install.json'
    if receipt.exists():
        state=json.loads(receipt.read_text())
        if disable:state['files'].pop('sequoia/native-panel.enabled',None)
        else:state['files']['sequoia/native-panel.enabled']=hashlib.sha256(marker.read_bytes()).hexdigest()
        receipt.write_text(json.dumps(state,indent=2)+'\n')
    print(('Disabled' if disable else 'Enabled')+' native panel for '+str(profile))


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--firefox-dir',type=Path,default=Path('/usr/lib64/firefox'))
    group=parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--system',action='store_true')
    group.add_argument('--remove-system',action='store_true')
    group.add_argument('--enable-profile',type=Path)
    group.add_argument('--disable-profile',type=Path)
    args=parser.parse_args()
    try:
        if args.system or args.remove_system:system_install(args.firefox_dir,args.remove_system)
        else:enable_profile(args.enable_profile or args.disable_profile,bool(args.disable_profile))
    except (OSError,ValueError,KeyError) as error:parser.exit(1,f'Error: {error}\n')


if __name__=='__main__':main()
