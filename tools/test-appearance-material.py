#!/usr/bin/env python3
"""Exercise the real journal/config writer in isolated XDG homes; mock only desktop notifications."""
import configparser
import importlib.util
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from glass_surfaces import ensure_appearance_themes
from theme_files import Receipt

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / 'apps/settings/appearance-material.py'
CHILD = '''import importlib.util,sys
spec=importlib.util.spec_from_file_location("material",sys.argv.pop(1))
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
m.refresh=lambda **kwargs:None
m.main()
'''

class ThemeTests(unittest.TestCase):
    def test_preview_does_not_require_optional_makeovers(self):
        spec = importlib.util.spec_from_file_location('desktop_render', HELPER.with_name('appearance-desktop-render.py'))
        renderer = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(renderer)
        with tempfile.TemporaryDirectory() as temp, patch.dict(os.environ, XDG_DATA_DIRS=''):
            data = Path(temp)
            renderer.HERE = data / 'sequoia-eleven/settings-hub-preview'
            binaries = [renderer.HERE / 'systemsettings', data / 'sequoia-eleven/gwenview/gwenview',
                        data / 'sequoia-eleven/kweather/bin/kweather']
            for binary in binaries:
                binary.parent.mkdir(parents=True)
                binary.touch(mode=0o755)
            for gwenview, weather in [(False, False), (True, False), (False, True), (True, True)]:
                with self.subTest(gwenview=gwenview, weather=weather):
                    binaries[1].chmod(0o755 if gwenview else 0o644)
                    binaries[2].chmod(0o755 if weather else 0o644)
                    scene = renderer.sample_applications(data)
                    if gwenview and weather:
                        self.assertEqual([app['name'] for app in scene], ['gwenview', 'weather'])
                    else:
                        self.assertEqual([app['command'] for app in scene], [[str(binaries[0])]])
                        self.assertEqual(scene[0]['environment']['SEQUOIA_DESKTOP_RENDERING'], '0')

    def test_install_supplies_both_modes_and_preserves_existing_assets(self):
        with tempfile.TemporaryDirectory() as temp:
            data = Path(temp)
            themes = data / 'plasma/desktoptheme'
            light = themes / 'sequoia-eleven-glass-light'
            light.mkdir(parents=True)
            (light/'metadata.json').write_text('{"custom": true}')
            ensure_appearance_themes(data)
            dark = themes / 'sequoia-eleven-glass-dark'
            self.assertEqual(json.loads((dark/'metadata.json').read_text())['KPlugin']['Id'], dark.name)
            self.assertTrue((dark/'translucent/dialogs/background.svg').is_file())
            self.assertEqual((light/'metadata.json').read_text(), '{"custom": true}')
            (dark/'custom-marker').write_text('keep')
            ensure_appearance_themes(data)
            self.assertEqual((dark/'custom-marker').read_text(), 'keep')

    def test_material_finds_themes_in_xdg_data_dirs_and_reports_missing_mode(self):
        spec = importlib.util.spec_from_file_location('material_paths', HELPER)
        m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            m.DATA = root/'user'
            m.CONFIG = root/'config'
            shared = root/'shared'
            theme = shared/'plasma/desktoptheme/sequoia-eleven-glass-light/metadata.json'
            theme.parent.mkdir(parents=True)
            theme.write_text('{}')
            with patch.dict(os.environ, XDG_DATA_DIRS=str(shared)):
                changes = m.plan('glass')
                self.assertTrue(any(e['after'] == 'sequoia-eleven-glass-light' for e in changes))
                theme.unlink()
                with self.assertRaisesRegex(RuntimeError, 'Plasma theme sequoia-eleven-glass-light'):
                    m.plan('glass')

class TrialTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='appearance-material-test-')
        self.base = Path(self.temp.name)
        self.env = dict(os.environ)
        for kind in ('CONFIG','DATA','STATE'):
            folder = self.base / kind.lower(); folder.mkdir()
            self.env['XDG_'+kind+'_HOME'] = str(folder)
        (self.base/'data/color-schemes').symlink_to(ROOT/'themes/color-schemes')
        themes = self.base / 'data/plasma'; themes.mkdir()
        (themes / 'desktoptheme').symlink_to(Path.home()/'.local/share/plasma/desktoptheme')
        (self.base/'config/kdeglobals').write_text('[Colors:Window]\nBackgroundNormal=31,34,39,150\n[KDE]\nwidgetStyle=SequoiaElevenGlass\n[Icons]\nTheme=keep-icons\n[General]\nfont=keep-font\nColorScheme=SequoiaElevenDarkTransparent\nAccentColor=120,80,160\n')
        (self.base/'config/kwinrc').write_text('[Plugins]\nsequoia_liquid_glass_v6Enabled=true\nblurEnabled=false\n[org.kde.kdecoration2]\nlibrary=org.kde.sequoiaeleven.glass-adjustable\nButtonsOnLeft=XIA\n[Effect-sequoia_liquid_glass]\nRefraction=26\nLightStrength=0.19\n')
        (self.base/'config/sequoiaelevenrc').write_text('[Windeco]\nGlassRimIntensity=67\nDecorationScale=115\n[Style]\nMenuOpacity=53\n')
        (self.base/'config/plasmarc').write_text('[Theme]\nname=sequoia-eleven-glass-dark\n')
        (self.base/'config/plasma-org.kde.plasma.desktop-appletsrc').write_text('unchanged-layout-wallpaper')
        self.before = self.values()

    def tearDown(self): self.temp.cleanup()
    def values(self):
        result={}
        for f in ['kdeglobals','kwinrc','sequoiaelevenrc','plasmarc']:
            c=configparser.ConfigParser(interpolation=None);c.optionxform=str;c.read(self.base/'config'/f)
            result[f] = {(g,k):v for g in c.sections() for k,v in c.items(g) if not k.endswith('[$d]')}
        return result
    def start(self, material='solid', mode='current'):
        return subprocess.Popen([sys.executable,'-c',CHILD,str(HELPER),material,'--mode',mode], env=self.env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    def ready(self,p):
        line=p.stdout.readline()
        self.assertTrue(line, p.stderr.read() if p.poll() is not None else 'Missing trial output')
        self.assertEqual(json.loads(line)['seconds'],15)
    def finish(self,p,command=None):
        if command: p.stdin.write(command+'\n');p.stdin.flush()
        p.wait(timeout=25)
        error = p.stderr.read()
        for stream in (p.stdin,p.stdout,p.stderr):
            if stream and not stream.closed: stream.close()
        self.assertEqual(p.returncode,0,error)
    def restored(self):
        self.assertEqual(self.values(),self.before)
        self.assertEqual((self.base/'config/plasma-org.kde.plasma.desktop-appletsrc').read_text(),'unchanged-layout-wallpaper')
    def test_explicit_revert_each_material(self):
        for material in ('solid','transparent'):
            p=self.start(material);self.ready(p);self.finish(p,'revert');self.restored()
        p=self.start('transparent');self.ready(p);self.finish(p,'keep')
        transparent=self.values()
        p=self.start('glass');self.ready(p);self.finish(p,'revert')
        self.assertEqual(self.values(),transparent)
    def test_light_dark_color_trials_restore_every_key(self):
        for mode in ('light','dark'):
            p=self.start('glass',mode);self.ready(p)
            values=self.values()
            rgb=values['kdeglobals'][('Colors:Window','BackgroundNormal')].split(',')
            self.assertEqual(sum(map(int,rgb[:3])) < 384,mode=='dark')
            self.assertEqual(values['kdeglobals'][('KDE','AutomaticLookAndFeel')],'false')
            self.assertEqual(values['kdeglobals'][('General','font')],'keep-font')
            self.finish(p,'revert');self.restored()
    def test_solid_preserves_accent_and_reverts(self):
        p=self.start('solid');self.ready(p)
        values=self.values()
        self.assertEqual(values['kdeglobals'][('General','ColorScheme')], 'SequoiaElevenDarkSolid')
        self.assertEqual(values['kdeglobals'][('Colors:Window','BackgroundNormal')], '31,34,39,255')
        self.assertEqual(values['kdeglobals'][('General','AccentColor')], '120,80,160')
        self.assertEqual(values['sequoiaelevenrc'][('Style','MenuOpacity')], '100')
        self.finish(p,'revert');self.restored()

    def test_glass_transparent_only_switch_installed_components(self):
        style=self.base/'config/sequoiaelevenrc'
        original=(style.read_bytes(),style.stat().st_mtime_ns)
        for material in ('transparent','glass','transparent','glass'):
            p=self.start(material);self.ready(p);self.finish(p,'keep')
            values=self.values()
            self.assertEqual((style.read_bytes(),style.stat().st_mtime_ns),original)
            receipt=self.base/'state/sequoia-eleven/appearance-hub/receipt.json'
            changes=json.loads(receipt.read_text())['changes']
            self.assertEqual({(e['file'],e['group'],e['key']) for e in changes}, {
                ('kdeglobals','KDE','widgetStyle'), ('kwinrc','org.kde.kdecoration2','library'),
                ('kwinrc','Plugins','sequoia_liquid_glass_v6Enabled'), ('kwinrc','Plugins','blurEnabled'),
                ('plasmarc','Theme','name')})
            self.assertTrue(all(e['before'] != e['after'] for e in changes))
            if material=='glass':
                self.restored()
            else:
                self.assertEqual(values['kdeglobals'][('KDE','widgetStyle')],'SequoiaEleven')
                self.assertEqual(values['plasmarc'][('Theme','name')],'sequoia-eleven-dark')
                self.assertEqual(values['kdeglobals'][('Colors:Window','BackgroundNormal')],'31,34,39,150')
                transparent=values
        # Re-selecting the active look must not replace the previous Undo.
        kept=receipt.read_bytes()
        self.finish(self.start('glass'))
        self.assertEqual(receipt.read_bytes(),kept)
        self.finish(self.start('restore'))
        self.assertEqual(self.values(),transparent)

    def test_reject_stale_glass_and_restore_transparent(self):
        p=self.start('transparent');self.ready(p);self.finish(p,'keep')
        transparent=self.values()
        child=CHILD.replace('m.refresh=lambda **kwargs:None', """
m.sync_effects=lambda: m.read('kwinrc','Plugins',m.EFFECT+'Enabled') == 'true'
m.effect_call=lambda *args: 'islandShaderReady: true'
original=m.subprocess.run
def run(argv, **kwargs):
 if argv[0]=='kwriteconfig6': return original(argv, **kwargs)
m.subprocess.run=run""")
        p=subprocess.run([sys.executable,'-c',child,str(HELPER),'glass'],env=self.env,input='keep\n',text=True,capture_output=True)
        self.assertNotEqual(p.returncode,0)
        self.assertIn('updated Sequoia Liquid Glass',p.stderr)
        self.assertEqual(self.values(),transparent)

    def test_timeout(self):
        p=self.start();self.ready(p);self.finish(p);self.restored()
    def test_parent_disappears(self):
        p=self.start();self.ready(p);p.stdin.close();self.finish(p);self.restored()
    def test_signal_interrupt(self):
        p=self.start();self.ready(p);p.send_signal(signal.SIGTERM);self.finish(p);self.restored()
    def test_keep_then_undo(self):
        p=self.start();self.ready(p);self.finish(p,'keep')
        self.assertNotEqual(self.values(),self.before)
        p=self.start('restore');self.finish(p);self.restored()

    def test_uninstall_without_kwin(self):
        launcher = Path('bin/settings-appearance-preview')
        stage = self.base / 'stage'
        (stage / launcher).parent.mkdir(parents=True)
        (stage / launcher).touch()
        journal = self.base / 'state/sequoia-eleven/appearance-hub/receipt.json'
        # Exercise both an empty session bus and a disconnected session.
        env = dict(self.env, DBUS_SESSION_BUS_ADDRESS='unix:path=' + str(self.base / 'missing-bus'))
        for prefix in (['dbus-run-session', '--'], []):
            with self.subTest(prefix=prefix):
                Receipt(self.base, 'data/sequoia-eleven/settings-hub-preview/installation',
                        lambda name: Path(name) == launcher).install(stage)
                p = self.start('transparent')
                self.ready(p)
                self.finish(p, 'keep')
                self.assertNotEqual(self.values(), self.before)
                result = subprocess.run([*prefix, sys.executable, ROOT / 'tools/install-settings-hub-preview.py',
                                         '--remove', '--bin-prefix', self.base / 'bin'],
                                        env=env, capture_output=True, text=True, timeout=20)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertFalse((self.base / launcher).exists())
                self.assertEqual(json.loads(journal.read_text())['status'], 'restored')
                self.restored()

    def test_uninstall_does_not_hide_live_refresh_errors(self):
        spec = importlib.util.spec_from_file_location('material', HELPER)
        m = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(m)
        m.STATE = self.base / 'state'
        m.CONFIG = self.base / 'config'
        state = dict(config=str(m.CONFIG), status='kept', changes=[])
        with patch.object(m, 'kwin_running', return_value=True), patch.object(
                m, 'refresh', side_effect=RuntimeError('live refresh failed')):
            with self.assertRaisesRegex(RuntimeError, 'live refresh failed'):
                m.restore(state, allow_offline=True)
        self.assertEqual(state['status'], 'kept')

    def test_hard_kill_recovery(self):
        p=self.start();self.ready(p);p.kill();p.wait()
        for stream in (p.stdin,p.stdout,p.stderr): stream.close()
        p=self.start('recover');self.finish(p);self.restored()
    def test_concurrent_manual_edit_wins(self):
        p=self.start();self.ready(p)
        subprocess.run(['kwriteconfig6','--file',str(self.base/'config/kdeglobals'),'--group','KDE','--key','widgetStyle','Fusion'],check=True)
        self.finish(p,'revert')
        self.before['kdeglobals'][('KDE','widgetStyle')]='Fusion'
        self.restored()
    def test_loaded_effects_reads_dbus_property_directly(self):
        spec = importlib.util.spec_from_file_location('material_dbus', HELPER)
        m = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(m)
        with patch.object(subprocess, 'check_output', return_value='blur\ncontrast\n') as query:
            self.assertEqual(m.loaded_effects(), {'blur', 'contrast'})
            query.assert_called_once_with(
                [m.QDBUS, 'org.kde.KWin', '/Effects', 'org.freedesktop.DBus.Properties.Get',
                 'org.kde.kwin.Effects', 'loadedEffects'], text=True, timeout=8)

    def test_mutually_exclusive_provider_order(self):
        spec=importlib.util.spec_from_file_location('material_order',HELPER)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        m.CONFIG=self.base/'config'
        loaded={'blur'}
        m.loaded_effects=loaded.copy
        def effect(method,*args):
            name=args[0]
            if method=='unloadEffect': loaded.discard(name);return ''
            if method=='loadEffect':
                self.assertFalse(loaded, 'Incoming effect loaded before outgoing provider was removed')
                loaded.add(name);return 'true'
            self.fail('Unexpected effect operation')
        m.effect_call=effect
        for material in ['glass','transparent','solid','glass','glass','transparent','glass']:
            for entry in m.plan(material): m.write(entry,entry['after'])
            m.sync_effects()
            self.assertEqual(loaded,{m.EFFECT} if material=='glass' else {'blur'})

    def test_failed_apply_restores(self):
        child=CHILD.replace('m.refresh=lambda **kwargs:None','''calls=0
def refresh(**kwargs):
 global calls
 calls+=1
 if calls==1: raise RuntimeError("simulated compositor failure")
m.refresh=refresh''')
        p=subprocess.run([sys.executable,'-c',child,str(HELPER),'solid'], env=self.env, input='',capture_output=True,text=True)
        self.assertNotEqual(p.returncode,0)
        self.restored()

if __name__=='__main__': unittest.main(verbosity=2)
