#!/usr/bin/env python3
"""Validate the CSS wallpaper in an isolated Firefox profile, port 2834.

If automation doesn't deliver initial new-tab state, use Firefox's native cached
renderer with the disposable profile's state. This is a visual fixture, not a
replacement new-tab implementation. No script ships in the installed theme.
"""
import base64
import json
from pathlib import Path
import time
from inspect_browser import Browser

root = Path(__file__).resolve().parents[1]
b = Browser(2834)
checks, fixtures = [], []


def check(label, expression):
    assert b.js(expression), label
    checks.append(label)


def capture(name):
    (root / 'preview' / name).write_bytes(base64.b64decode(
        b.command('WebDriver:TakeScreenshot', {'full': False})['value']))


try:
    profile = b.js('return Services.dirsvc.get("ProfD", Ci.nsIFile).path;')
    assert Path(profile).name.startswith('sequoia-firefox-wallpaper-')
    b.command('WebDriver:SetWindowRect', {'width': 1440, 'height': 1000})
    for mode, value, color in [('light', 0, 'rgb(205, 228, 255)'), ('dark', 1, 'rgb(8, 14, 32)')]:
        b.command('Marionette:SetContext', {'value': 'chrome'})
        b.js(f'Services.prefs.setIntPref("ui.systemUsesDarkTheme",{value});return true;')
        state = b.js('return ChromeUtils.importESModule("resource:///modules/AboutNewTab.sys.mjs").AboutNewTab.activityStream.store.getState();')
        b.command('Marionette:SetContext', {'value': 'content'})
        b.command('WebDriver:Navigate', {'url': 'about:newtab'})
        time.sleep(.6)
        if not b.js('return !!document.querySelector(".logo-and-wordmark");'):
            b.js('window.NewtabRenderUtils.renderCache('+json.dumps(state)+');return true;')
            fixtures.append(mode)
            time.sleep(.5)
        check(mode+' palette', 'return getComputedStyle(document.body).backgroundColor === '+json.dumps(color)+';')
        check(mode+' wordmark', 'return getComputedStyle(document.querySelector(".wordmark"),"::after").content.includes("Sequoia Eleven");')
        check(mode+' native Firefox identity retained', 'return document.querySelector(".logo-and-wordmark").getAttribute("aria-label")==="Mozilla Firefox";')
        check(mode+' visible animation', 'return getComputedStyle(document.body,"::before").animationPlayState === "running";')
        before = b.js('return getComputedStyle(document.body,"::before").transform;')
        time.sleep(.3)
        assert b.js('return getComputedStyle(document.body,"::before").transform;') != before
        checks.append(mode+' gradient motion')
        check(mode+' no animated blur filters', 'return ["::before","::after"].every(p=>getComputedStyle(document.body,p).filter==="none");')
        check(mode+' no horizontal overflow', 'return document.documentElement.scrollWidth<=innerWidth;')
        capture('blue-hour-firefox-'+mode+'.png')
        b.js('document.addEventListener("visibilitychange",()=>{if(document.hidden)setTimeout(()=>document.documentElement.dataset.hiddenState=document.visibilityState,50)});return true;')
        b.command('Marionette:SetContext', {'value': 'chrome'})
        b.js('window.sequoiaTestTab=gBrowser.selectedTab;gBrowser.selectedTab=gBrowser.addTab("about:blank",{triggeringPrincipal:Services.scriptSecurityManager.getSystemPrincipal()});return true;')
        time.sleep(.4)
        b.js('const other=gBrowser.selectedTab;gBrowser.selectedTab=window.sequoiaTestTab;gBrowser.removeTab(other);return true;')
        b.command('Marionette:SetContext', {'value': 'content'})
        check(mode+' hidden tab lifecycle', 'return document.documentElement.dataset.hiddenState === "hidden";')
        b.command('Marionette:SetContext', {'value': 'chrome'})
        b.js('Services.prefs.setIntPref("ui.prefersReducedMotion",1);return true;')
        time.sleep(.2)
        b.command('Marionette:SetContext', {'value': 'content'})
        check(mode+' reduced motion', 'return getComputedStyle(document.body,"::before").animationName === "none";')
        b.command('Marionette:SetContext', {'value': 'chrome'})
        b.js('Services.prefs.clearUserPref("ui.prefersReducedMotion");return true;')
    b.command('Marionette:SetContext', {'value': 'content'})
    b.command('WebDriver:Navigate', {'url': 'about:preferences'})
    check('settings has no wallpaper animation', 'return getComputedStyle(document.body,"::before").animationName==="none";')
    b.command('WebDriver:Navigate', {'url': 'data:text/html,<body style="background:rgb(12,34,56)">Website</body>'})
    check('websites unchanged', 'return getComputedStyle(document.body).backgroundColor==="rgb(12, 34, 56)" && getComputedStyle(document.body,"::before").content==="none";')
    b.command('Marionette:SetContext', {'value': 'chrome'})
    errors=b.js(r'''return Services.console.getMessageArray().filter(m=>m instanceof Ci.nsIScriptError && /sequoia\/blue-hour\.css/.test(m.sourceName)).map(m=>m.errorMessage);''')
    assert not errors, errors
    (root/'preview/blue-hour-validation.json').write_text(json.dumps({'checks':checks,'native_cached_renderer_fixture':fixtures,'css_errors':errors},indent=2)+'\n')
    b.command('WebDriver:SetWindowRect', {'width':1800,'height':1120})
    b.command('Marionette:SetContext', {'value': 'content'})
    b.command('WebDriver:Navigate', {'url':(root/'concepts/firefox-sequoia.html').as_uri()})
    time.sleep(.4)
    capture('firefox-concepts.png')
    print(f'PASS: {len(checks)} wallpaper checks; native cached renderer fixture used for {fixtures}.')
finally:
    b.close()
