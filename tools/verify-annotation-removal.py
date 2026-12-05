#!/usr/bin/env python3
"""Exercise per-item removal against the built private annotation engine."""
import os
from pathlib import Path
import shlex
import subprocess
import tempfile
ROOT = Path(__file__).resolve().parents[1]
engine = ROOT / 'apps/gwenview/annotation-engine'
build = ROOT / '.staging/gwenview-build/bin'
with tempfile.TemporaryDirectory(prefix='annotation-removal-') as temporary:
    output = Path(temporary) / 'check'
    flags = shlex.split(subprocess.check_output(['pkg-config', '--cflags', '--libs', 'Qt6Widgets', 'Qt6Svg'], text=True))
    subprocess.run(['c++', '-std=c++17', str(ROOT / 'tools/test-support/annotation-removal-check.cpp'),
                    '-I'+str(engine), '-I'+str(engine/'include'), '-o', str(output),
                    '-L'+str(build), '-lgwenviewlib', '-Wl,-rpath,'+str(build), *flags], check=True)
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QPA_PLATFORMTHEME='generic', QT_STYLE_OVERRIDE='Fusion',
               XDG_CONFIG_HOME=temporary, XDG_CACHE_HOME=temporary)
    subprocess.run([str(output)], env=env, check=True)
