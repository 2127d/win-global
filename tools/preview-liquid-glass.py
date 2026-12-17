#!/usr/bin/env python3
"""Run experimental liquid glass in a private KWin session, never the live compositor."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]

def stop(process):
    if process and process.poll() is None:
        process.terminate()
        try: process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--build-dir', type=Path, default=ROOT / '.staging/liquid-glass-build')
    p.add_argument('--output', type=Path, default=ROOT / 'preview/liquid-glass')
    p.add_argument('--upgrade-from', type=Path, help='Load an older v6 plugin in the private compositor before testing the new build')
    p.add_argument('--headless', action='store_true', help='Capture and verify shader rendering using software OpenGL')
    p.add_argument('--discover', action='store_true', help='Preview the installed Discover theme against a live backdrop')
    p.add_argument('--app', choices=['discover','gwenview','kweather','popup','weather'], help='Preview a native application')
    p.add_argument('--weather-binary', type=Path, help='Built standalone weather test executable')
    p.add_argument('--app-glass', action='store_true', help='Use the clearer app glass trial preset')
    p.add_argument('--glass-surfaces', action='store_true', help='Test the matching trial title bar and toolbar plugins')
    p.add_argument('--dark', action='store_true', help='Use the dark transparent palette in Discover')
    p.add_argument('--child', action='store_true', help=argparse.SUPPRESS)
    args = p.parse_args()
    if args.upgrade_from:
        if not args.headless or args.discover or args.app:
            p.error('--upgrade-from requires a headless shader test')
        args.upgrade_from = args.upgrade_from.resolve(strict=True)
    if args.app=='weather' and not args.weather_binary:p.error('--app weather requires --weather-binary')
    if args.weather_binary:args.weather_binary=args.weather_binary.resolve()
    if args.glass_surfaces:args.app_glass=True
    if args.app:args.discover=True
    args.build_dir=args.build_dir.resolve(); args.output=args.output.resolve()
    args.output.mkdir(parents=True,exist_ok=True)
    if args.child:
        compositor=None; fixture=None; app=None
        with (args.output/'kwin.log').open('w') as log, (args.output/'preview.log').open('w') as preview_log:
            try:
                backend=['--virtual'] if args.headless else ['--wayland-display',os.environ['GLASS_HOST_DISPLAY']]
                compositor=subprocess.Popen(['kwin_wayland',*backend,'--width','1200','--height','800',
                    '--no-lockscreen','--no-global-shortcuts','--no-kactivities','--inputmethod','/bin/true',
                    '--socket','sequoia-glass-test'],stdout=log,stderr=log)
                for _ in range(100):
                    if compositor.poll() is not None: raise RuntimeError('Private compositor exited; inspect kwin.log')
                    if (Path(os.environ['XDG_RUNTIME_DIR'])/'sequoia-glass-test').exists():break
                    time.sleep(.1)
                else:raise RuntimeError('Private compositor startup timed out')
                env=dict(os.environ,QT_QPA_PLATFORM='wayland',WAYLAND_DISPLAY='sequoia-glass-test')
                if args.upgrade_from:
                    # Only replace the symlink created inside this test's private plugin tree.
                    effect = 'sequoia_liquid_glass_v6'
                    relative = Path('kwin/effects/plugins') / (effect + '.so')
                    link = Path(os.environ['XDG_RUNTIME_DIR']) / 'plugins' / relative
                    if not link.is_symlink() or link.resolve() != args.upgrade_from:
                        raise RuntimeError('Private test plugin link is missing')
                    def call(method):
                        return subprocess.check_output(['qdbus-qt6', 'org.kde.KWin', '/Effects',
                            'org.kde.kwin.Effects.' + method, effect], env=env, stderr=log, text=True, timeout=10).strip()
                    for _ in range(50):
                        # The Wayland socket can appear before the Effects D-Bus object.
                        try:
                            if call('isEffectLoaded') == 'true':
                                break
                        except subprocess.CalledProcessError:
                            if compositor.poll() is not None:
                                raise RuntimeError('Private compositor exited during startup')
                        time.sleep(.1)
                    else:
                        raise RuntimeError('Previous Liquid Glass effect did not load')
                    link.with_suffix('.next').symlink_to((args.build_dir / 'lib' / relative).resolve(strict=True))
                    link.with_suffix('.next').replace(link)
                    call('unloadEffect')
                    if call('loadEffect') != 'true' or 'fineRimShaderReady: true' not in call('supportInformation'):
                        raise RuntimeError('KWin did not activate the new fine rim shader after reload')
                    print('PASS: updated both glass shaders without restarting KWin', flush=True)
                if args.headless:env['GLASS_CAPTURE']=str(args.output)
                if args.discover:env['GLASS_BACKDROP_ONLY']='1'
                fixture=subprocess.Popen([str(args.build_dir/'liquid-glass-preview')],env=env,stdout=preview_log,stderr=preview_log)
                if args.discover:
                    time.sleep(1)
                    env.pop('QT_STYLE_OVERRIDE',None);env.pop('QT_QPA_PLATFORMTHEME',None)
                    launcher=Path.home()/'.local/share/sequoia-eleven/quick-islands/sequoia-quick'
                    application='/usr/bin/plasma-discover' if args.app in (None,'discover') else str(Path.home()/'.local/bin'/args.app)
                    command=[sys.executable,str(ROOT/'tools/preview-glass-popup.py')] if args.app=='popup' else [str(launcher),application]
                    if args.app=='weather':command=[str(args.weather_binary)]
                    app=subprocess.Popen(command,env=env,stdout=preview_log,stderr=preview_log)
                    if args.headless:
                        if fixture.wait(timeout=35):raise RuntimeError('Discover capture failed')
                    else:
                        while compositor.poll() is None and app.poll() is None:time.sleep(.25)
                elif args.headless:
                    if fixture.wait(timeout=35):raise RuntimeError('Shader check failed; inspect preview.log')
                else:
                    while compositor.poll() is None and fixture.poll() is None:time.sleep(.25)
            finally:
                stop(app);stop(fixture);stop(compositor)
        return
    if not (args.build_dir/'liquid-glass-preview').exists():
        subprocess.run(['cmake','-S',str(ROOT/'desktop/effects/liquid-glass'),'-B',str(args.build_dir),'-G','Ninja','-DCMAKE_BUILD_TYPE=Release'],check=True)
        subprocess.run(['cmake','--build',str(args.build_dir),'--parallel','4'],check=True)
    host=os.environ.get('WAYLAND_DISPLAY')
    if not args.headless and not host: p.error('Interactive preview requires a Wayland session')
    with tempfile.TemporaryDirectory(prefix='sequoia-glass-',ignore_cleanup_errors=True) as temporary:
        base=Path(temporary); env=dict(os.environ)
        if host:env['GLASS_HOST_DISPLAY']=str(Path(os.environ['XDG_RUNTIME_DIR'])/host) if not host.startswith('/') else host
        for key in ('DISPLAY','WAYLAND_DISPLAY','LD_PRELOAD','QML_IMPORT_PATH','QML2_IMPORT_PATH','QT_QUICK_CONTROLS_STYLE'):
            env.pop(key,None)
        for kind in ('CONFIG','DATA','STATE','CACHE','RUNTIME'):
            directory=base/kind.lower();directory.mkdir(mode=0o700)
            env['XDG_'+kind+('_DIR' if kind=='RUNTIME' else '_HOME')]=str(directory)
        if args.discover:
            config=Path(os.environ.get('XDG_CONFIG_HOME',Path.home()/'.config'))/'kdeglobals'
            if config.exists():shutil.copy2(config,base/'config/kdeglobals')
            if args.app_glass:
                mode='Dark' if args.dark else 'Light'
                (base/'config/kdeglobals').write_text((ROOT/f'themes/color-schemes/SequoiaEleven{mode}Transparent.colors').read_text())
            if args.dark:
                (base/'config/kdeglobals').write_text((ROOT/'themes/color-schemes/SequoiaElevenDarkTransparent.colors').read_text())
            # The app wrapper and icons remain available from the existing user theme.
            env['XDG_DATA_DIRS']=str(Path.home()/'.local/share')+':/usr/local/share:/usr/share'
        else:env['XDG_DATA_DIRS']='/usr/local/share:/usr/share'
        effect_id=next(name for name in ('sequoia_liquid_glass_v6','sequoia_liquid_glass_v5','sequoia_liquid_glass_v4','sequoia_liquid_glass_v3','sequoia_liquid_glass_v2','sequoia_liquid_glass') if (args.build_dir/f'lib/kwin/effects/plugins/{name}.so').exists())
        (base/'config/kwinrc').write_text('[Plugins]\n'+effect_id+'Enabled=true\nblurEnabled=false\ncontrastEnabled=false\nscaleEnabled=false\nfadingpopupsEnabled=false\n[Windows]\nPlacement=Centered\n[Effect-blur]\nBlurStrength=7\nNoiseStrength=0\nSaturation=110\n')
        env.update(QT_FORCE_STDERR_LOGGING='1',QT_QPA_PLATFORM='offscreen',QT_QPA_PLATFORMTHEME='generic',QT_STYLE_OVERRIDE='Fusion',
                   QT_PLUGIN_PATH=str(args.build_dir/'lib'),KWIN_COMPOSE='O2',KWIN_SCREENSHOT_NO_PERMISSION_CHECKS='1')
        if args.upgrade_from:
            plugins = base / 'runtime/plugins'
            link = plugins / 'kwin/effects/plugins/sequoia_liquid_glass_v6.so'
            link.parent.mkdir(parents=True)
            link.symlink_to(args.upgrade_from)
            env['QT_PLUGIN_PATH'] = str(plugins)
        if not args.discover:
            env['QT_QUICK_CONTROLS_STYLE']='Fusion'
            with (base/'config/kwinrc').open('a') as settings:settings.write('[Effect-sequoia_liquid_glass]\nFallbackCornerRadius=28\n')
        if args.app_glass:
            from app_glass import edits, apply_settings
            apply_settings(base/'config',edits(base/'config',surfaces=args.glass_surfaces))
            if args.app=='popup':
                from glass_surfaces import build_theme
                mode='dark' if args.dark else 'light'
                name='sequoia-eleven-glass-'+mode
                build_theme(ROOT/'themes/plasma/desktoptheme'/('sequoia-eleven-'+mode),base/'data/plasma/desktoptheme'/name,args.dark)
                (base/'config/plasmarc').write_text('[Theme]\nname='+name+'\n')
        if args.headless:env['LIBGL_ALWAYS_SOFTWARE']='1'
        subprocess.run(['dbus-run-session','--',sys.executable,__file__,'--child','--build-dir',str(args.build_dir),'--output',str(args.output),
                        *(['--upgrade-from', str(args.upgrade_from)] if args.upgrade_from else []),
                        *(['--headless'] if args.headless else []),*(['--discover'] if args.discover else []),*(['--dark'] if args.dark else []),*(['--app-glass'] if args.app_glass else []),*(['--app',args.app] if args.app else []),*(['--glass-surfaces'] if args.glass_surfaces else []),*(['--weather-binary',str(args.weather_binary)] if args.weather_binary else [])],env=env,check=True)

if __name__=='__main__':main()
