#!/usr/bin/env python3
"""Render Plasma and installed sample windows in a private compositor/configuration."""
import argparse
import configparser
import ctypes
import importlib.util
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import signal
import select
import subprocess
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
CONFIG_FILES = ('kdeglobals', 'kwinrc', 'plasmarc', 'plasmashellrc',
                'plasma-org.kde.plasma.desktop-appletsrc', 'sequoiaelevenrc',
                'gwenviewrc', 'kweather/kweatherrc', 'plasma-localerc', 'kactivitymanagerdrc', 'kactivitymanagerdstaterc')
STATE_FILES = ('gwenviewstaterc', 'kweatherstaterc')

def config(path):
    result = configparser.ConfigParser(interpolation=None, strict=False, allow_no_value=True)
    result.optionxform = str
    result.read(path)
    return result

def set_entry(cfg, group, key, value):
    if not cfg.has_section(group): cfg.add_section(group)
    cfg.set(group, key, str(value))

def save(cfg, path):
    with path.open('w') as stream: cfg.write(stream, space_around_delimiters=False)

def material_helper():
    spec = importlib.util.spec_from_file_location('appearance_material', HERE/'appearance-material.py')
    material = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(material)
    return material


def prepare(root, args, source_config, source_data):
    for kind in ('config', 'data', 'cache', 'state', 'runtime'):
        (root/kind).mkdir(mode=0o700)
    for name in CONFIG_FILES:
        if (source_config/name).is_file():
            destination = root/'config'/name
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source_config/name, destination)
    # Forecasts and image preferences are read from a private copy; preview
    # applications must never write back to the user's running session.
    source_state = Path(os.environ.get('XDG_STATE_HOME', Path.home()/'.local/state'))
    for name in STATE_FILES:
        if (source_state/name).is_file(): shutil.copy2(source_state/name, root/'state'/name)
    source_cache = Path(os.environ.get('XDG_CACHE_HOME', Path.home()/'.cache'))
    if (source_cache/'kweather/cache').is_dir():
        shutil.copytree(source_cache/'kweather/cache', root/'cache/kweather/cache')
    # Only this display's containments, plus their nested tray containments.
    layout = config(root/'config/plasma-org.kde.plasma.desktop-appletsrc')
    keep = set()
    for section in layout.sections():
        match = re.fullmatch(r'Containments\]\[(\d+)', section)
        if match and layout.getint(section, 'lastScreen', fallback=-1) == args.screen:
            keep.add(match[1])
    for section in layout.sections():
        if any(section.startswith(f'Containments][{cid}][Applets]') for cid in keep):
            nested = layout.get(section, 'SystrayContainmentId', fallback='')
            if nested: keep.add(nested)
    for section in list(layout.sections()):
        match = re.match(r'Containments\]\[(\d+)(?:\]|$)', section)
        if match and match[1] not in keep: layout.remove_section(section)
    # Before Plasma's first save the primary desktop has no containments yet.
    # Let the private shell initialize its default layout in that case.
    if not keep and (args.screen != 0 or (source_config/'plasma-org.kde.plasma.desktop-appletsrc').is_file()):
        raise RuntimeError('No desktop layout was found for this display.')
    for cid in keep:
        section = f'Containments][{cid}'
        if layout.getint(section, 'lastScreen', fallback=-1) >= 0:
            set_entry(layout, section, 'lastScreen', 0)
    save(layout, root/'config/plasma-org.kde.plasma.desktop-appletsrc')
    material = material_helper()
    material.CONFIG, material.DATA = root/'config', source_data
    files = {}
    colors=config(root/'config/kdeglobals')
    kwin_source=config(root/'config/kwinrc')
    rgba=colors.get('Colors:Window','BackgroundNormal',fallback='242,243,245').split(',')
    translucent=len(rgba)>3 and int(rgba[3])<255
    active='solid' if not translucent else 'glass' if kwin_source.getboolean('Plugins',material.EFFECT+'Enabled',fallback=False) else 'transparent'
    # An unchanged selection must show existing custom colors/components;
    # staged choices use exactly the same recipe as the Apply action.
    changes=[] if args.material==active and args.mode=='current' else material.plan(args.material,args.mode)
    for entry in changes:
        name = entry['file']
        cfg = files.setdefault(name, config(root/'config'/name))
        set_entry(cfg, entry['group'], entry['key'], entry['after'])
    kwin = files.setdefault('kwinrc', config(root/'config/kwinrc'))
    # Capture a settled desktop without the session-entry animation.
    if kwin.has_section('Plugins'):
        for key in list(kwin['Plugins']):
            if key.startswith('sequoia-motion-'):
                set_entry(kwin, 'Plugins', key, 'false')
    set_entry(kwin, 'Windows', 'Placement', 'Centered')
    for name, cfg in files.items(): save(cfg, root/'config'/name)
    gwenview = config(root/'config/gwenviewrc')
    set_entry(gwenview, 'MainWindow', 'MenuBar', 'Disabled')
    save(gwenview, root/'config/gwenviewrc')
    weather = config(root/'config/kweather/kweatherrc')
    set_entry(weather, 'General', 'forecastStyle', 'Flat')
    (root/'config/kweather').mkdir(exist_ok=True)
    save(weather, root/'config/kweather/kweatherrc')


def sample_applications(data):
    roots = [data, *(Path(path) for path in os.environ.get('XDG_DATA_DIRS', '/usr/local/share:/usr/share').split(':') if path)]
    def installed(relative):
        for root in roots:
            if (root/relative).is_file() and os.access(root/relative, os.X_OK):
                return root/relative
        return None

    gwenview = installed('sequoia-eleven/gwenview/gwenview')
    weather_binary = installed('sequoia-eleven/kweather/bin/kweather')
    if not (gwenview and weather_binary):
        # App makeovers are optional. The Hub is already installed, and
        # disabling its renderer prevents recursive preview sessions.
        hub = HERE/'systemsettings'
        if not hub.is_file():
            hub = installed('sequoia-eleven/settings-hub-preview/systemsettings')
        if not hub:
            raise RuntimeError('Install Appearance Hub to render the desktop sample.')
        return [dict(name='hub', command=[str(hub)], geometry=[.14, .12, .72, .76],
                     environment={'SEQUOIA_APPEARANCE_HUB': '1', 'SEQUOIA_DESKTOP_RENDERING': '0'})]

    weather = weather_binary.parent.parent
    return [
        dict(name='gwenview', command=[str(gwenview)], geometry=[.07, .14, .42, .756], environment={}),
        dict(name='weather', command=[str(weather/'bin/kweather')], geometry=[.505, .14, .42, .756],
             environment={'QML_IMPORT_PATH': str(weather/'lib/qml'),
                          'XDG_DATA_DIRS': str(weather/'share') + ':' + str(data) + ':' + os.environ.get('XDG_DATA_DIRS','/usr/local/share:/usr/share')}),
    ]

class PreviewCancelled(Exception):
    """Unwind the private renderer without interrupting dependency cleanup."""


def stop_process(process, timeout=2):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
    print(f'preview-stop: {Path(process.args[0]).name} pid={process.pid} exit={process.returncode}', flush=True)


def signal_worker(root):
    # The private worker records its birth time as well as its PID, so a stale
    # marker can never target an unrelated process after PID reuse.
    try:
        record = json.loads((root/'worker.json').read_text())
        pid = int(record['pid'])
        fd = os.pidfd_open(pid)
        try:
            birth = Path(f'/proc/{pid}/stat').read_text().rsplit(')', 1)[1].split()[19]
            if birth == record['birth']:
                signal.pidfd_send_signal(fd, signal.SIGTERM)
                return pid
        finally:
            os.close(fd)
    except (FileNotFoundError, ProcessLookupError):
        pass


def kill_remaining_clients(group, worker_pid=None):
    # Last resort after the worker's grace period. Keep the compositor and bus
    # alive until remaining clients are dead, even if the worker itself hung.
    stopped = []
    worker_fd = None
    for entry in Path('/proc').iterdir():
        if not entry.name.isdigit() or int(entry.name) == group:
            continue
        try:
            fd = os.pidfd_open(int(entry.name))
            try:
                fields = (entry/'stat').read_text().rsplit(')', 1)[1].split()
                if int(fields[2]) == group:
                    if int(entry.name) == worker_pid:
                        worker_fd = os.dup(fd)
                    else:
                        signal.pidfd_send_signal(fd, signal.SIGKILL)
                        stopped.append(os.dup(fd))
            finally:
                os.close(fd)
        except (FileNotFoundError, ProcessLookupError, PermissionError):
            pass

    # pidfds become readable only after exit; don't remove dependencies while a
    # signaled client is still running its last instructions.
    try:
        deadline = time.monotonic() + 2
        pending = list(stopped)
        while pending and time.monotonic() < deadline:
            ready, _, _ = select.select(pending, [], [], max(0, deadline - time.monotonic()))
            pending = [fd for fd in pending if fd not in ready]
        if pending:
            print('preview-stop: some killed clients did not exit within two seconds', flush=True)
    finally:
        for fd in stopped:
            os.close(fd)
        # KWin exits when its session worker exits. Keep even a hung worker
        # alive until its clients are gone so the compositor cannot leave first.
        if worker_fd is not None:
            try:
                signal.pidfd_send_signal(worker_fd, signal.SIGKILL)
                select.select([worker_fd], [], [], 2)
            except ProcessLookupError:
                pass
            finally:
                os.close(worker_fd)


def stop_session(process, root):
    if process.poll() is not None:
        print(f'preview-stop: kwin_wayland pid={process.pid} exit={process.returncode}', flush=True)
        return
    (root/'cancel').touch()
    worker_pid = signal_worker(root)
    try:
        # --exit-with-session lets KWin exit only after the worker has reaped
        # its applications, Plasma, and Activity Manager, in that order.
        process.wait(timeout=12)
    except subprocess.TimeoutExpired:
        print('preview-stop: worker grace period expired; stopping remaining private clients', flush=True)
        kill_remaining_clients(process.pid, worker_pid)
        try:
            process.wait(timeout=2)
        except subprocess.TimeoutExpired:
            stop_process(process)
    print(f'preview-stop: kwin_wayland pid={process.pid} exit={process.returncode}', flush=True)


def inside(request_path):
    request = json.loads(Path(request_path).read_text())
    root = Path(request['root'])
    if (os.environ.get('XDG_CONFIG_HOME') != str(root/'config')
            or os.environ.get('WAYLAND_DISPLAY') != 'appearance-preview'
            or str(root/'runtime') not in os.environ.get('DBUS_SESSION_BUS_ADDRESS', '')):
        raise RuntimeError('Desktop renderer must run in its private session.')
    cancelled = False
    def cancel(signum=None, frame=None):
        nonlocal cancelled
        cancelled = True
    def check_cancelled():
        if cancelled:
            raise PreviewCancelled()
    signal.signal(signal.SIGTERM, cancel)
    signal.signal(signal.SIGINT, cancel)
    marker = root/'worker.json'
    temporary = marker.with_suffix('.new')
    birth = Path('/proc/self/stat').read_text().rsplit(')', 1)[1].split()[19]
    temporary.write_text(json.dumps({'pid': os.getpid(), 'birth': birth}))
    temporary.replace(marker)
    if cancelled or (root/'cancel').exists():
        marker.unlink(missing_ok=True)
        return
    import dbus
    from PySide6.QtGui import QGuiApplication, QImage
    from PySide6.QtCore import QObject, Slot, ClassInfo
    from PySide6.QtDBus import QDBusConnection
    app = QGuiApplication([])
    bus = dbus.SessionBus()
    @ClassInfo(**{"D-Bus Interface":"org.sequoia.DesktopRenderer"})
    class ReadyProbe(QObject):
        payload = None
        @Slot(str)
        def ready(self, value):
            if self.payload is None: self.payload = {}
            item = json.loads(value)
            self.payload[item['name']] = item
    probe=ReadyProbe()
    qtbus=QDBusConnection.sessionBus()
    if not qtbus.registerObject('/DesktopRenderer',probe,QDBusConnection.ExportAllSlots):
        raise RuntimeError('Cannot verify the rendered application window.')
    children = []
    def launch(command, environment=None):
        process = subprocess.Popen(command, env={**os.environ, **(environment or {})})
        children.append(process)
        # Check only after registering the child: a signal during Popen must
        # never leave an application outside our orderly cleanup sequence.
        check_cancelled()
        return process
    def wait_service(name, timeout=15):
        end = time.monotonic()+timeout
        while time.monotonic()<end:
            check_cancelled()
            if bus.name_has_owner(name): return
            time.sleep(.1)
        raise RuntimeError(f'{name} did not start in the desktop renderer.')
    try:
        check_cancelled()
        launch(['/usr/libexec/kactivitymanagerd'])
        wait_service('org.kde.ActivityManager')
        launch(['/usr/bin/plasmashell', '--no-respawn', '--shell-plugin', 'org.kde.plasma.desktop'])
        wait_service('org.kde.plasmashell')
        shell = dbus.Interface(bus.get_object('org.kde.plasmashell','/PlasmaShell'), 'org.kde.PlasmaShell')
        # Render readiness is checked against actual desktop/panel objects.
        for attempt in range(80):
            check_cancelled()
            try:
                inventory = json.loads(str(shell.evaluateScript('print(JSON.stringify({desktops:desktops().length,panels:panels().length}));')))
                if inventory['desktops'] > 0: break
            except (dbus.DBusException, ValueError): pass
            time.sleep(.1)
        else: raise RuntimeError('The cloned Plasma desktop did not become ready.')
        width, height = request['width'], request['height']
        applications = request['applications']
        for application in applications:
            process = launch(application['command'], application['environment'])
            application['pid'] = process.pid
        script = root/'place-app.js'
        # Match the reference: Gwenview on the left, Weather active on the right.
        # Let the real apps draw every surface using the selected native theme.
        placements = []
        for application in applications:
            x, y, w, h = application['geometry']
            placements.append(dict(name=application['name'], pid=application['pid'],
                                   geometry=dict(x=round(width*x), y=round(height*y), width=round(width*w), height=round(height*h))))
        script.write_text("const samples=" + json.dumps(placements) + ";" +
            "function report(w,sample) { callDBus('" + qtbus.baseService() + "','/DesktopRenderer','org.sequoia.DesktopRenderer','ready',"
            "JSON.stringify({name:sample.name,application:w.resourceClass,geometry:w.frameGeometry})); } "
            "function place(w) { const sample=samples.find(s=>s.pid===w.pid); if (!sample || !w.normalWindow) return; "
            "w.frameGeometryChanged.connect(()=>report(w,sample)); "
            "w.setMaximize(false,false); w.frameGeometry=sample.geometry; "
            "if(sample.name==='weather') workspace.activeWindow=w; " +
            "report(w,sample); } "
            "workspace.windowAdded.connect(place); for (const w of workspace.windowList()) place(w);")
        sid = bus.call_blocking('org.kde.KWin','/Scripting','org.kde.kwin.Scripting','loadScript','ss',(str(script),'appearance-sample-placement'))
        dbus.Interface(bus.get_object('org.kde.KWin',f'/Scripting/Script{sid}'),'org.kde.kwin.Script').run()
        for attempt in range(300):
            check_cancelled()
            app.processEvents()
            if probe.payload and len(probe.payload) == len(applications): break
            time.sleep(.05)
        else: raise RuntimeError('The desktop preview windows did not become ready.')
        for attempt in range(60):
            check_cancelled()
            app.processEvents()
            time.sleep(.05)
        effects = dbus.Interface(bus.get_object('org.kde.KWin','/Effects'),'org.freedesktop.DBus.Properties')
        loaded = list(effects.Get('org.kde.kwin.Effects','loadedEffects'))
        if request['material'] == 'glass':
            material = material_helper()
            if material.EFFECT not in loaded or 'blur' in loaded:
                raise RuntimeError('Liquid Glass did not load exclusively in the renderer.')
            provider = dbus.Interface(bus.get_object('org.kde.KWin','/Effects'), 'org.kde.kwin.Effects')
            material.verify_glass(provider.supportInformation(material.EFFECT))
        with tempfile.TemporaryFile() as stream:
            capture = dbus.Interface(bus.get_object('org.kde.KWin.ScreenShot2','/org/kde/KWin/ScreenShot2'),'org.kde.KWin.ScreenShot2')
            result = capture.CaptureWorkspace(dbus.Dictionary({'include-cursor':False},signature='sv'),dbus.types.UnixFd(stream.fileno()))
            size = int(result['height'])*int(result['stride'])
            for attempt in range(100):
                check_cancelled()
                if os.fstat(stream.fileno()).st_size >= size: break
                time.sleep(.02)
            stream.seek(0); pixels=stream.read()
            if len(pixels)!=size: raise RuntimeError('Incomplete rendered desktop frame.')
            image=QImage(pixels,int(result['width']),int(result['height']),int(result['stride']),QImage.Format(int(result['format']))).copy()
            temporary=request['output']+'.new.png'
            if image.isNull() or not image.save(temporary): raise RuntimeError('Could not save rendered desktop.')
            os.replace(temporary,request['output'])
        Path(request['output']+'.json').write_text(json.dumps({'material':request['material'],'mode':request['mode'],'width':width,'height':height,'desktop':inventory,'renderer':'KWin + Plasma + ' + ('Appearance Hub' if 'hub' in probe.payload else 'Gwenview + Weather'),'effects':loaded,'applications':probe.payload,'palette':QGuiApplication.palette().window().color().getRgb()}))
    finally:
        # Repeated refresh/close requests must not interrupt this sequence.
        signal.signal(signal.SIGTERM, signal.SIG_IGN)
        signal.signal(signal.SIGINT, signal.SIG_IGN)
        qtbus.unregisterObject('/DesktopRenderer')
        for process in reversed(children):
            stop_process(process)
        marker.unlink(missing_ok=True)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--session')
    parser.add_argument('--material',choices=['solid','transparent','glass'])
    parser.add_argument('--mode',choices=['current','light','dark'])
    parser.add_argument('--output',type=Path)
    parser.add_argument('--screen',type=int,default=0)
    parser.add_argument('--width',type=int,default=1600)
    parser.add_argument('--height',type=int,default=900)
    args=parser.parse_args()
    if args.session:
        try:
            inside(args.session)
        except PreviewCancelled:
            pass
        return
    if not args.material or not args.mode or not args.output: parser.error('Material, mode and output are required.')
    if not (640<=args.width<=7680 and 480<=args.height<=4320): parser.error('Invalid preview dimensions.')
    args.output=args.output.resolve();args.output.parent.mkdir(parents=True,exist_ok=True)
    # Cancellation is handled by the supervisor, never by signaling the whole
    # process group (which would tear down D-Bus beneath still-running clients).
    cancelled = 0
    def cancel(signum, frame):
        nonlocal cancelled
        cancelled = signum
    signal.signal(signal.SIGTERM, cancel)
    signal.signal(signal.SIGINT, cancel)
    parent=os.getppid()
    ctypes.CDLL(None).prctl(1,signal.SIGTERM,0,0,0)
    if os.getppid()!=parent: raise SystemExit(1)
    source_config=Path(os.environ.get('XDG_CONFIG_HOME',Path.home()/'.config'))
    source_data=Path(os.environ.get('XDG_DATA_HOME',Path.home()/'.local/share'))
    with tempfile.TemporaryDirectory(prefix='appearance-desktop-') as temp:
        root=Path(temp)
        prepare(root,args,source_config,source_data)
        request=dict(root=str(root),output=str(args.output),material=args.material,mode=args.mode,width=args.width,height=args.height,applications=sample_applications(source_data))
        (root/'request.json').write_text(json.dumps(request))
        env=dict(os.environ)
        for key in ('LD_PRELOAD','QT_STYLE_OVERRIDE','QML_IMPORT_PATH','QT_PLUGIN_PATH','QT_SCALE_FACTOR','QT_QUICK_BACKEND','SEQUOIA_APPEARANCE_HUB'):
            env.pop(key,None)
        for kind in ('CONFIG','DATA','CACHE','STATE','RUNTIME'): env[f'XDG_{kind}_HOME' if kind!='RUNTIME' else 'XDG_RUNTIME_DIR']=str(root/kind.lower())
        env.update(XDG_DATA_DIRS=str(source_data)+':'+os.environ.get('XDG_DATA_DIRS','/usr/local/share:/usr/share'),QT_QPA_PLATFORM='offscreen',QT_QPA_PLATFORMTHEME='kde',XDG_CURRENT_DESKTOP='KDE',KWIN_COMPOSE='O2',LIBGL_ALWAYS_SOFTWARE='1',KWIN_SCREENSHOT_NO_PERMISSION_CHECKS='1')
        launch=root/'session.sh'
        launch.write_text('#!/bin/sh\nexport QT_QPA_PLATFORM=wayland\nexec '+shlex.join([sys.executable,str(Path(__file__).resolve()),'--session',str(root/'request.json')])+'\n')
        launch.chmod(0o700)
        bus=root/'bus.conf'
        bus.write_text('<busconfig><type>session</type><listen>unix:tmpdir='+str(root/'runtime')+'</listen><policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy></busconfig>')
        command=['kwin_wayland','--virtual','--width',str(args.width),'--height',str(args.height),'--inputmethod','/bin/true','--no-lockscreen','--no-global-shortcuts','--no-kactivities','--socket','appearance-preview','--exit-with-session',str(launch)]
        with Path(str(args.output)+'.log').open('w') as log:
            # Own D-Bus separately: it must be the last process stopped, both
            # after successful captures and on refresh, close, or timeout.
            daemon = subprocess.Popen(['dbus-daemon', '--nofork', '--config-file='+str(bus), '--print-address=1'],
                                      stdout=subprocess.PIPE, stderr=log, text=True, start_new_session=True)
            process = None
            try:
                if not select.select([daemon.stdout], [], [], 5)[0]:
                    raise RuntimeError('The private preview bus did not start.')
                address = daemon.stdout.readline().strip()
                if not address or daemon.poll() is not None:
                    raise RuntimeError('The private preview bus failed to start.')
                env['DBUS_SESSION_BUS_ADDRESS'] = address
                if not cancelled:
                    process = subprocess.Popen(command, env=env, stdout=log, stderr=log, start_new_session=True)
                    deadline = time.monotonic() + 75
                    while process.poll() is None and not cancelled and time.monotonic() < deadline:
                        time.sleep(.1)
                    if not cancelled:
                        if process.poll() is None:
                            raise RuntimeError('The isolated desktop renderer timed out.')
                        if process.returncode or not args.output.is_file():
                            raise RuntimeError('The isolated desktop renderer failed. See '+str(args.output)+'.log')
            finally:
                if process is not None:
                    stop_session(process, root)
                    # Reap ancillary clients left behind by normally exiting apps.
                    kill_remaining_clients(process.pid)
                stop_process(daemon)
                daemon.stdout.close()
            if cancelled:
                raise SystemExit(128 + cancelled)
        print(json.dumps({'image':str(args.output),'material':args.material,'mode':args.mode}))

if __name__=='__main__': main()
