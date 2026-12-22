#!/usr/bin/env python3
"""Test tray focus and popup count in a private panel, with optional candidate archives."""
import argparse
import json
import os
from pathlib import Path
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from widget_payload import module, NAMES

ROOT = Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--folder',type=Path)
cases = parser.add_mutually_exclusive_group()
cases.add_argument('--levels', choices=['Light','Dark'], help='Check volume and brightness in the private Plasma OSD')
cases.add_argument('--islands', type=Path, metavar='PACKAGE',
                    help='Test a Panel Islands .plasmoid against the shared Control Center popup')
parser.add_argument('--glass-build', type=Path, help='Require independent refraction with this KWin Liquid Glass build')
parser.add_argument('--applets', default='brightness,volume,notifications,clipboard',
                    help='Comma-separated Sequoia applets to open in the private panel')
parser.add_argument('--child',type=Path,help=argparse.SUPPRESS)
args=parser.parse_args()
if args.child:
    base=args.child
    compositor=shell=player=None
    try:
        with (base/'kwin.log').open('w') as log:
            compositor=subprocess.Popen(['kwin_wayland','--virtual','--width','1280','--height','800',
                '--no-lockscreen','--no-global-shortcuts','--socket','tray-test'],stdout=log,stderr=log)
        for _ in range(100):
            if (base/'run/tray-test').exists(): break
            if compositor.poll() is not None: raise RuntimeError((base/'kwin.log').read_text())
            time.sleep(.1)
        if args.islands:
            # Plasma loads the media controller only while an MPRIS service exists.
            player=subprocess.Popen([sys.executable, str(ROOT/'tools/verify-media-popup.py'), '--player',
                                     'VLC', (ROOT/'themes/wallpapers/sequoia-forest.jpg').as_uri(), str(base/'actions')],
                                    env=dict(os.environ,SEQUOIA_PRIVATE_PREVIEW=str(base)))
        env=dict(os.environ,QT_QPA_PLATFORM='wayland',WAYLAND_DISPLAY='tray-test',
                 LD_PRELOAD=str(base/'probe.so'),SEQUOIA_TRAY_POPUP_TEST='1')
        with (base/'shell.log').open('w') as log:
            shell=subprocess.Popen(['plasmashell','--no-respawn'],env=env,stdout=log,stderr=log)
            result=shell.wait(timeout=75)
        output=(base/'shell.log').read_text()
        print(output[-14000:],flush=True)
        marker = 'PASS: panel islands' if args.islands else 'PASS: repeated single-click'
        if args.levels: marker = 'PASS: level OSD'
        if result or marker not in output: raise SystemExit(1)
    finally:
        for p in (shell,player,compositor):
            if p and p.poll() is None:
                p.terminate()
                try: p.wait(timeout=4)
                except subprocess.TimeoutExpired: p.kill();p.wait()
    raise SystemExit(0)

with tempfile.TemporaryDirectory(prefix='sequoia-tray-popup-',ignore_cleanup_errors=True) as temporary:
    base=Path(temporary)
    for name in ('data','config','cache','state','run','services'): (base/name).mkdir(mode=0o700)
    (base/'data/plasma').mkdir()
    (base/'data/plasma/desktoptheme').symlink_to(ROOT/'themes/plasma/desktoptheme', target_is_directory=True)
    plugin_dir=module('install-widget-archives').plugin_directory()
    if args.folder:
        installer=module('install-widget-archives')
        packages=installer.unpack_archives(args.folder.resolve(),base/'unpack')
        installer.install_files(packages,base/'system')
    else:
        for name in NAMES:
            source=Path('/usr/share/plasma/plasmoids')/name
            if source.exists(): shutil.copytree(source,base/'system/usr/share/plasma/plasmoids'/name)
            source=plugin_dir/(name+'.so')
            if source.exists():
                dest=base/'system'/source.relative_to('/');dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(source,dest)
    known=','.join([p.stem for p in plugin_dir.glob('*.so')]+list(NAMES))
    enabled=','.join('org.sequoia.'+n for n in args.applets.split(','))
    order = '2'
    policy = f'shownItems={enabled}\nshowAllItems=true'
    extra = ''
    saved_size = ''
    if args.islands:
        subprocess.run(['kpackagetool6', '--type', 'Plasma/Applet', '--install', args.islands.resolve()],
                       env=dict(os.environ, HOME=str(base), XDG_DATA_HOME=str(base/'data'),
                                XDG_CONFIG_HOME=str(base/'config'), XDG_CACHE_HOME=str(base/'cache'),
                                DBUS_SESSION_BUS_ADDRESS='unix:path='+str(base/'no-session')), check=True)
        order = '2;3;4'
        # Reproduce an existing panel after login. AppletPopup stores these
        # directly on the tray containment, outside the General group.
        saved_size = 'popupWidth=320\npopupHeight=404\n'
        enabled = ','.join('org.sequoia.' + name for name in ('volume', 'clipboard', 'bluetooth', 'mediacontroller'))
        shown = ','.join('org.sequoia.' + name for name in (
            'brightness', 'notifications', 'weather', 'battery', 'networkmanagement', 'devicenotifier'))
        # Pin the test layout so newly discovered system applets cannot change the result.
        tiles = ['bluetooth', 'focus', 'microphone', 'volume', 'output', 'tray:org.sequoia.clipboard']
        layout = json.dumps({'version': 1, 'tiles': [{'id': name, 'w': 4 if name in ('volume', 'output') else 3, 'h': 1} for name in tiles]})
        policy = f'shownItems={shown}\nhiddenItems={enabled}\nshowAllItems=false\ncontrolCenterHeight=351\nquickSettingsLayout={layout}'
        enabled += ',' + shown
        extra = (
            '[Containments][1][Applets][3]\nplugin=org.sequoia.panelislands\n'
            '[Containments][1][Applets][4]\nplugin=org.kde.plasma.digitalclock\n'
            '[Containments][5]\nplugin=org.kde.panel\nlocation=4\nformfactor=2\nlastScreen=0\n'
            '[Containments][5][General]\nAppletOrder=6\n'
            '[Containments][5][Applets][6]\nplugin=org.sequoia.panelislands\n'
            '[Containments][5][Applets][6][Configuration][General]\nislandsEnabled=true\n')
        (base/'config/plasmarc').write_text('[Theme]\nname=sequoia-eleven-light\n')
    (base/'config/plasma-org.kde.plasma.desktop-appletsrc').write_text(
        '[Containments][1]\nplugin=org.kde.panel\nlocation=3\nformfactor=2\nlastScreen=0\n'
        f'[Containments][1][General]\nAppletOrder={order}\n'
        f'[Containments][1][Applets][2]\nplugin=org.sequoia.systemtray\n{saved_size}'
        f'[Containments][1][Applets][2][General]\nknownItems={known}\nextraItems={enabled}\n{policy}\npin=false\n'
        + extra)
    (base/'config/plasmashellrc').write_text('[PlasmaViews][Panel 1]\nlengthMode=0\n[PlasmaViews][Panel 1][Defaults]\nthickness=40\n')
    (base/'config/kdeglobals').write_text('[KDE]\nwidgetStyle=Breeze\n[Icons]\nTheme=breeze\n')
    if args.levels:
        colors=(ROOT/f'themes/color-schemes/SequoiaEleven{args.levels}Solid.colors').read_text()
        (base/'config/kdeglobals').write_text(colors+'\n[Icons]\nTheme=breeze\n')
        (base/'config/plasmarc').write_text(f'[Theme]\nname=sequoia-eleven-{args.levels.lower()}\n')
    flags=shlex.split(subprocess.check_output(['pkg-config','--cflags','--libs','Qt6Quick','Qt6Widgets','Qt6Test','Qt6DBus'],text=True))
    probe = 'verify-panel-islands.cpp' if args.islands else 'verify-tray-popups.cpp'
    if args.levels: probe = 'verify-level-osd.cpp'
    subprocess.run(['c++','-std=c++17','-shared','-fPIC',str(ROOT/'tools'/probe),'-o',str(base/'probe.so'),*flags],check=True)
    shutil.copy2('/usr/share/dbus-1/services/org.kde.ActivityManager.service',base/'services')
    bus=base/'bus.conf'
    bus.write_text('<busconfig><type>session</type><listen>unix:tmpdir='+str(base)+'</listen><servicedir>'+str(base/'services')+'</servicedir><policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy></busconfig>')
    env=dict(os.environ,HOME=str(base),XDG_CONFIG_HOME=str(base/'config'),XDG_DATA_HOME=str(base/'data'),
        XDG_CACHE_HOME=str(base/'cache'),XDG_STATE_HOME=str(base/'state'),XDG_RUNTIME_DIR=str(base/'run'),
        XDG_DATA_DIRS=str(base/'system/usr/share')+':/usr/share',
        QT_PLUGIN_PATH=str(base/'system'/plugin_dir.relative_to('/').parent.parent),
        QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',QT_STYLE_OVERRIDE='Fusion',
        QT_QPA_PLATFORMTHEME='generic',QT_FORCE_STDERR_LOGGING='1',KWIN_COMPOSE='O2',
        SEQUOIA_TEST_APPLETS=enabled)
    if args.glass_build:
        plugins = args.glass_build.resolve() / 'lib'
        if not (args.islands or args.levels) or not (plugins / 'kwin/effects/plugins/sequoia_liquid_glass_v6.so').is_file():
            parser.error('--glass-build requires --islands or --levels and a built Sequoia Liquid Glass effect')
        env['QT_PLUGIN_PATH'] = str(plugins) + os.pathsep + env['QT_PLUGIN_PATH']
        env['SEQUOIA_TEST_LENSES'] = '1'
    for key in ('DISPLAY','WAYLAND_DISPLAY','LD_PRELOAD'): env.pop(key,None)
    log=ROOT/'.staging'/('panel-islands-test.log' if args.islands else 'tray-popup-test.log')
    log.parent.mkdir(exist_ok=True)
    options=['--islands',str(args.islands)] if args.islands else []
    if args.levels: options=['--levels',args.levels]
    with log.open('w') as output:
        proc=subprocess.Popen(['dbus-run-session','--config-file='+str(bus),'--',sys.executable,str(Path(__file__).resolve()),'--child',str(base),*options],env=env,stdout=output,stderr=output,start_new_session=True)
        try: result=proc.wait(timeout=90)
        finally:
            try: os.killpg(proc.pid,signal.SIGTERM)
            except ProcessLookupError: pass
            proc.wait()
    print(log.read_text()[-14000:])
    raise SystemExit(result)
