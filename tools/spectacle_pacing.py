"""Build and manage a version-checked, Spectacle-only KPipeWire correction."""
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import tarfile

from theme_files import Receipt, payload_files

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'desktop/spectacle-pacing'
VERSION = '6.8.3'
TREE = 'sequoia-eleven/spectacle-pacing'
STATE = 'sequoia-eleven/spectacle-pacing-installation'
DESKTOP = 'applications/org.kde.spectacle.desktop'
DROPIN = 'systemd/user/app-org.kde.spectacle.service.d/70-sequoia-spectacle-pacing.conf'
LIBRARIES = ('KPipeWire', 'KPipeWireRecord', 'KPipeWireDmaBuf')
GUARDED = (*LIBRARIES, 'Qt6Core', 'Qt6Gui', 'Qt6Quick')


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def data_allowed(name):
    return name == DESKTOP or name.startswith(TREE + '/')


def config_home():
    return Path(os.environ.get('XDG_CONFIG_HOME') or Path.home() / '.config').absolute()


def live_install(prefix, system_root):
    return (Path(system_root) == Path('/') and Path(prefix).absolute()
            == Path(os.environ.get('XDG_DATA_HOME') or Path.home() / '.local/share').absolute())


def receipts(prefix, config=None):
    return (Receipt(prefix, STATE, data_allowed),
            Receipt(config, STATE, lambda name: name == DROPIN) if config else None)


def system_files(executable=Path('/usr/bin/spectacle')):
    if not executable.is_file():
        return None, 'Spectacle is not installed.'
    env = dict(os.environ)
    env.pop('LD_LIBRARY_PATH', None)
    env.pop('LD_PRELOAD', None)
    try:
        output = subprocess.check_output(['ldd', str(executable)], text=True, env=env, stderr=subprocess.STDOUT)
    except (OSError, subprocess.CalledProcessError) as error:
        return None, f'Cannot inspect Spectacle libraries: {error}'
    found = {}
    for name in GUARDED:
        match = re.search(r'^\s*lib' + re.escape(name) + r'\.so\.\d+\s+=>\s+(/\S+)', output, re.M)
        if not match:
            return None, f'Cannot locate Spectacle’s {name} library.'
        found[name] = Path(match[1])
    if any(not found[name].resolve().name.endswith('.so.' + VERSION) for name in LIBRARIES):
        return None, f'This patch supports KPipeWire {VERSION}; the installed version is different.'
    # FFmpeg and Qt use private APIs here. Also retire the override when one of
    # those dependencies changes, even if the KPipeWire package has not changed.
    for match in re.finditer(r'^\s*(lib(?:Qt6|av|sw)[\w-]*\.so\.\d+)\s+=>\s+(/\S+)', output, re.M):
        found[match[1]] = Path(match[2])
    return {str(path): digest(path) for path in (*found.values(), executable)}, None


def applicable():
    files, reason = system_files()
    if not files:
        print('Skipping Spectacle recording fix: ' + reason, flush=True)
        print('SKIPPED: capture-fix', flush=True)
    return files is not None


def run(command, **kwargs):
    print('+', shlex.join(map(str, command)), flush=True)
    subprocess.run(list(map(str, command)), check=True, **kwargs)


def quoted(path):
    # Desktop Exec quoting is decoded after the desktop string-value escapes.
    value = str(path)
    if any(c in value for c in ('\n', '\r', '\t')):
        raise RuntimeError('Spectacle launcher path cannot contain control characters.')
    for char in ('\\', '"', '`', '$'):
        value = value.replace(char, '\\' + char)
    return '"' + value.replace('\\', '\\\\').replace('%', '%%') + '"'


def service_command(launcher):
    # ':' disables environment substitution; '%%' quotes systemd specifiers.
    value = str(launcher).replace('\\', '\\\\').replace('"', '\\"').replace('%', '%%')
    return ':/usr/bin/python3 "' + value + '" --dbus'


def launcher_text(original, launcher):
    lines = []
    changed = False
    replacement = quoted(launcher)
    for line in original.splitlines(keepends=True):
        if line.startswith('Exec='):
            command = line[5:].strip()
            if command == replacement or command.startswith(replacement + ' '):
                tail = command[len(replacement):]
            else:
                parts = shlex.split(command)
                if not parts or (parts[0] not in ('spectacle', '/usr/bin/spectacle')
                                 and not parts[0].endswith('/sequoia-eleven/capture-fix/launch-spectacle.py')):
                    raise RuntimeError('Custom Spectacle launcher is not recognized; preserve it before installing the recording fix.')
                # Preserve flags and desktop field codes after the executable.
                tail = re.match(r'^(?:"(?:\\.|[^"])*"|\S+)(.*)$', command).group(1)
            line = 'Exec=' + replacement + tail + '\n'
            changed = True
        lines.append(line)
    if not changed:
        raise RuntimeError('Spectacle desktop file has no Exec entry.')
    return ''.join(lines)


def prepare(stage, prefix, config=None, force=False):
    files, reason = system_files()
    if not files:
        print('Skipping Spectacle recording fix: ' + reason, flush=True)
        print('SKIPPED: capture-fix', flush=True)
        return None
    stage = Path(stage)
    stage.mkdir(parents=True)
    source = stage / 'source'
    source.mkdir()
    info = json.loads((SOURCE / 'source.json').read_text())
    archive = SOURCE / 'vendor' / f'kpipewire-{VERSION}.tar.xz'
    patch = SOURCE / 'kpipewire-nanosecond-pacing.patch'
    if digest(archive) != info['archive_sha256'] or digest(patch) != info['patch_sha256']:
        raise RuntimeError('Bundled KPipeWire source or patch checksum mismatch.')
    with tarfile.open(archive) as bundle:
        bundle.extractall(source, filter='data')
    run(['patch', '--batch', '--forward', '-p1', '-i', patch], cwd=source)
    build = stage / 'build'
    run(['cmake', '-S', source, '-B', build, '-G', 'Ninja', '-DCMAKE_BUILD_TYPE=Release',
         '-DBUILD_TESTING=OFF', '-DCMAKE_SKIP_RPATH=ON'])
    run(['cmake', '--build', build, '--target', 'KPipeWire', 'KPipeWireRecord', 'KPipeWireDmaBuf',
         '-j', str(min(os.cpu_count() or 2, 4))])
    data = stage / 'data'
    private = data / TREE
    libdir = private / 'lib64'
    libdir.mkdir(parents=True)
    for name in LIBRARIES:
        soname = 'lib' + name + '.so.6'
        shutil.copy2(build / 'bin' / soname, libdir / soname)
    env = dict(os.environ, LD_LIBRARY_PATH=str(libdir))
    for library in libdir.iterdir():
        linked = subprocess.check_output(['ldd', str(library)], text=True, env=env)
        if 'not found' in linked:
            raise RuntimeError(f'Unresolved recording-fix library dependencies: {linked}')
    current, _ = system_files()
    if current != files:
        raise RuntimeError('System libraries changed while building; rerun the installer.')
    (private / 'runtime.json').write_text(json.dumps({
        'version': VERSION, 'system_files': files,
        'private_files': {path.name: digest(path) for path in libdir.iterdir()},
    }, indent=2) + '\n')
    shutil.copy2(SOURCE / 'launch-spectacle.py', private / 'launch-spectacle.py')
    (private / 'launch-spectacle.py').chmod(0o755)
    shutil.copytree(source / 'LICENSES', private / 'LICENSES')
    shutil.copy2(patch, private / patch.name)
    shutil.copy2(SOURCE / 'source.json', private / 'source.json')
    shutil.copy2(archive, private / archive.name)
    launcher = Path(prefix) / TREE / 'launch-spectacle.py'
    desktop = Path(prefix) / DESKTOP
    Receipt.check_parents(desktop)
    original = desktop if desktop.exists() else Path('/usr/share/applications/org.kde.spectacle.desktop')
    (data / DESKTOP).parent.mkdir(parents=True)
    (data / DESKTOP).write_text(launcher_text(original.read_text(), launcher))
    if config:
        dropin = stage / 'config' / DROPIN
        dropin.parent.mkdir(parents=True)
        dropin.write_text('# Sequoia Spectacle recording fix\n[Service]\nExecStart=\nExecStart=' + service_command(launcher) + '\n')
    data_receipt, config_receipt = receipts(prefix, config)
    data_receipt.validate(payload_files(data), force=force)
    if config_receipt:
        config_receipt.validate(payload_files(stage / 'config'), force=force)
    return stage


def install(stage, prefix, config=None, force=False):
    if stage is None:
        return
    data, settings = receipts(prefix, config)
    data.validate(payload_files(stage / 'data'), force=force)
    if settings:
        settings.validate(payload_files(stage / 'config'), force=force)
    data.install(stage / 'data', force=force)
    if settings:
        settings.install(stage / 'config', force=force)
        run(['systemctl', '--user', 'daemon-reload'])
    print('Installed Spectacle recording fix. Close Spectacle completely and reopen it from the application menu. '
          'Library updates automatically return Spectacle to the system libraries until this component is rebuilt.', flush=True)


def remove(prefix, config=None, check=False, force=False):
    data, settings = receipts(prefix, config)
    data.validate(force=force)
    if settings:
        settings.validate(force=force)
    if check:
        return
    # Remove activation first, then restore the user's original launcher and data.
    if settings and settings.manifest.exists():
        settings.uninstall(force=force)
        run(['systemctl', '--user', 'daemon-reload'])
    if data.manifest.exists():
        data.uninstall(force=force)
