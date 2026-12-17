"""Read-only repair inventory. Installation is handled by installer_run.py."""
from collections import defaultdict
import hashlib
import json
import os
from pathlib import Path
import subprocess

from installer_platform import APPS, COMPONENTS, app_problem, gwenview_library
from runtime_checks import APP_BINARIES, inspect_runtime
import liquid_glass
import shell_overrides
from theme_files import Receipt, fingerprint
from widget_payload import module

THEME = module('install-theme')
TITLES = {key: value[0] for key, value in {**COMPONENTS, **APPS}.items()}
TITLES.update(settings='System Settings makeover', plugins='Other native plugins', theme='Theme receipt', shell='Plasma shell overrides')
ERRORS = (OSError, ValueError, KeyError, AttributeError, TypeError, RuntimeError, subprocess.SubprocessError)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_app(key, folder, data, bins, add):
    root = Path(os.path.commonpath([data, bins]))
    state = folder / 'installation'
    if not (state / 'manifest.json').is_file():
        if (folder / 'build.json').exists():
            add(key, 'No installer receipt. Review the existing installation.', True)
        return
    # Only inspect files within this app and its launcher locations. The actual
    # installer enforces its own narrower list and validates every original.
    def allowed(name):
        path = root / name
        return path.is_relative_to(folder) or path.parent in (data / 'applications', bins)

    files = Receipt(root, state.relative_to(root), allowed).data['files']
    if not files:
        return
    add(key)
    check_files(root, state, files, lambda _: key, add)
    problem = app_problem(key)
    if problem:
        add(key, problem, True)
        return
    binary = data / 'sequoia-eleven' / APP_BINARIES[key]
    if not os.access(binary, os.X_OK):
        add(key, 'Application binary is missing or not executable.')
    if key == 'appearance-hub':
        source = Path(__file__).resolve().parents[1] / 'apps/settings'
        for helper in ('appearance-material.py', 'appearance-desktop-render.py'):
            if not (folder / helper).is_file() or digest(folder / helper) != digest(source / helper):
                add(key, f'Update Appearance Hub material controls ({helper}).')
    manifest = folder / 'build.json'
    if not manifest.is_file():
        add(key, 'Missing application build record.')
        return
    build = json.loads(manifest.read_text())
    if key != 'kweather' and build['upstream_sha256'] != digest(Path('/usr/bin') / binary.name):
        add(key, 'KDE application changed since this build.')
    if key == 'gwenview' and build.get('upstream_library_sha256') != digest(gwenview_library()):
        add(key, 'Gwenview library changed since this build.')


def check_files(root, state, files, owner, add):
    issues = defaultdict(list)
    for name, entry in files.items():
        key = owner(name)
        if not key:
            continue
        add(key)
        current = fingerprint(root / name)
        if current is None:
            issues[key, 'missing'].append(name)
        elif current != entry['installed']:
            issues[key, 'changed'].append(name)
        elif (root / name).parent == root / 'bin' and not os.access(root / name, os.X_OK):
            issues[key, 'not executable'].append(name)
        if entry['original'] and not os.path.lexists(state / 'originals' / entry['original']):
            issues[key, 'missing backup'].append(name)
    for (key, kind), names in issues.items():
        add(key, f'{len(names)} {kind} · {names[0]}', kind in ('changed', 'missing backup'))


def scan(data=None, bins=None, plugins=None):
    data = Path(data or os.environ.get('XDG_DATA_HOME') or Path.home() / '.local/share').absolute()
    bins = Path(bins or Path.home() / '.local/bin').absolute()
    if plugins is None:
        from PySide6.QtCore import QLibraryInfo
        plugins = Path(QLibraryInfo.path(QLibraryInfo.LibraryPath.PluginsPath))
    base = data / 'sequoia-eleven'
    results = {}
    notes = []

    def add(key, message='', review=False):
        row = results.setdefault(key, dict(key=key, title=TITLES[key], status='ok', reasons=[]))
        if message:
            row['reasons'].append(message)
            if row['status'] != 'review':
                row['status'] = 'review' if review else 'repair'

    for key, binary in APP_BINARIES.items():
        try:
            check_app(key, base / binary.split('/')[0], data, bins, add)
        except ERRORS as error:
            add(key, f'Cannot verify application: {error}', True)

    try:
        receipt = Receipt(data, THEME.USER_STATE, THEME.user_allowed)
        files = receipt.data['files']
        layers = shell_overrides.installed(files)

        def owner(name):
            if shell_overrides.is_shell(name):
                return 'shell'
            return THEME.component_for(name)

        check_files(data, receipt.state, files, owner, add)
        if 'liquid-glass' in results:
            if not liquid_glass.available():
                add('liquid-glass', 'The installed KWin version is unsupported by this Glass build.', True)
            for name in liquid_glass.PLUGINS:
                if not (plugins / name).is_file():
                    add('liquid-glass', f'Missing Liquid Glass plugin: {name}')
        # Both layers share a complete Plasma shell. Refreshing one can
        # overwrite an independently customized lock screen or widget picker.
        if 'shell' in results and results['shell']['reasons']:
            add('shell', 'Shared shell differs from its receipt. Check custom overrides before reinstalling.', True)
            for key in layers & results.keys():
                if results[key]['reasons']:
                    add(key, 'Uses the modified Plasma shell.', True)
        if 'global-theme' in results and results['global-theme']['reasons']:
            add('global-theme', 'Review the full preset and its dependencies on the Global Theme page.', True)
    except ERRORS as error:
        add('theme', f'Cannot verify theme installation: {error}', True)
        for key in results.keys() & COMPONENTS.keys():
            add(key, 'Theme ownership could not be verified.', True)

    present = set()
    for key, message, manual in inspect_runtime(base, plugins, notes.append, present):
        if key not in results and key not in ('application-style', 'modal-dimming'):
            manual = True
        add(key, message, manual)

    for key in present:
        add(key)

    order = {'repair': 0, 'review': 1, 'ok': 2}
    rows = sorted(results.values(), key=lambda row: (order[row['status']], row['title']))
    return dict(items=rows, notes=notes)


def verify_selection(keys, *, after=False):
    report = scan()
    expected = 'ok' if after else 'repair'
    found = {row['key']: row for row in report['items']}
    for key in keys:
        row = found.get(key)
        if not row or row['status'] != expected:
            reason = '; '.join(row['reasons'][:3]) if row else 'No installation found'
            what = 'Verification failed' if after else 'Selection changed. Scan again'
            raise RuntimeError(f'{what} — {TITLES[key]}. {reason or "No repair needed."}')


if __name__ == '__main__':
    print(json.dumps(scan()))
