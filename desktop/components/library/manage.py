#!/usr/bin/env python3
"""Build, inspect, and install the shared Sequoia Qt Quick component library."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import shlex
import signal
SOURCE=Path(__file__).resolve().parent
BUILD=SOURCE/'.build'
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--check',action='store_true')
parser.add_argument('--capture',type=Path)
parser.add_argument('--install',action='store_true')
parser.add_argument('--package',action='store_true')
parser.add_argument('--runtime',type=Path,help='Check an extracted runtime package instead of the build output')
args=parser.parse_args()
subprocess.run(['cmake','-S',str(SOURCE),'-B',str(BUILD),'-G','Ninja','-DCMAKE_BUILD_TYPE=Release'],check=True)
subprocess.run(['cmake','--build',str(BUILD),'--parallel','4'],check=True)
command=[str(BUILD/'bin/sequoia-component-catalog'),'--catalog',str(SOURCE/'catalog/Main.qml')]
if args.runtime:command=[sys.executable,str(args.runtime.resolve()/'run.py')]
env=dict(os.environ)
if args.check:
    env.update(QSG_RHI_BACKEND='opengl',LIBGL_ALWAYS_SOFTWARE='1')
    env.pop('QT_QUICK_BACKEND',None)
    command.append('--check')
if args.capture:command.extend(['--capture',str(args.capture.resolve())])
if args.check or args.capture:
    # Offscreen Qt can silently choose software rendering and skip ShaderEffect.
    # A private Wayland compositor exercises the real GPU scene graph instead.
    with tempfile.TemporaryDirectory(prefix='sequoia-component-session-') as temp:
        root=Path(temp)
        source_data=env.get('XDG_DATA_HOME',str(Path.home()/'.local/share'))
        for kind in ('CONFIG','DATA','CACHE','STATE','RUNTIME'):
            folder=root/kind.lower();folder.mkdir(mode=0o700)
            env['XDG_RUNTIME_DIR' if kind=='RUNTIME' else f'XDG_{kind}_HOME']=str(folder)
        env.update(QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='rhi',KWIN_COMPOSE='O2',LIBGL_ALWAYS_SOFTWARE='1',QSG_RHI_BACKEND='opengl',XDG_DATA_DIRS=source_data+':'+env.get('XDG_DATA_DIRS','/usr/local/share:/usr/share'))
        launch=root/'launch.sh'
        launch.write_text('#!/bin/sh\nexport QT_QPA_PLATFORM=wayland\nexec '+shlex.join(command)+'\n');launch.chmod(0o700)
        session=['dbus-run-session','--','kwin_wayland','--virtual','--width','1600','--height','1600','--inputmethod','/bin/true','--no-lockscreen','--no-global-shortcuts','--no-kactivities','--socket','sequoia-component-catalog','--exit-with-session',str(launch)]
        process=subprocess.Popen(session,env=env,start_new_session=True)
        try:
            process.wait(timeout=150)
            if process.returncode:raise subprocess.CalledProcessError(process.returncode,session)
        finally:
            try:os.killpg(process.pid,signal.SIGTERM)
            except ProcessLookupError:pass

if args.install or args.package:
    from package_support import stage,finish
    runtime=stage(SOURCE,[(BUILD/'bin/qml','qml'),(SOURCE/'catalog','catalog'),(SOURCE/'catalog.json','catalog.json'),(BUILD/'bin/sequoia-component-catalog','sequoia-component-catalog')])
    finish(SOURCE,runtime,args.install,args.package)
elif not args.check and not args.capture:
    os.execv(command[0],command)
