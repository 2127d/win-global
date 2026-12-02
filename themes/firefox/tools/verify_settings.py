#!/usr/bin/env python3
"""Check actual Firefox Settings in a disposable Marionette profile on port 2834."""
import base64
import json
from pathlib import Path
import time
from inspect_browser import Browser

out = Path(__file__).resolve().parents[1] / 'preview'
b = Browser(2834)
checks = []


def check(label, code):
    result = b.js(code)
    assert result, (label, result)
    checks.append(label)


def capture(name):
    data = b.command('WebDriver:TakeScreenshot', {'full': False})['value']
    (out / name).write_bytes(base64.b64decode(data))


try:
    profile = b.js('return Services.dirsvc.get("ProfD", Ci.nsIFile).path;')
    assert Path(profile).name.startswith('sequoia-firefox-settings-'), 'Use a disposable settings test profile'
    version = b.js('return Services.appinfo.version;')
    for mode, value, surface in [('light', 0, 'rgb(249, 251, 255)'), ('dark', 1, 'rgb(41, 54, 75)')]:
        b.command('Marionette:SetContext', {'value': 'chrome'})
        b.js(f'Services.prefs.setIntPref("ui.systemUsesDarkTheme", {value});return true;')
        b.command('WebDriver:SetWindowRect', {'width': 1440, 'height': 1000})
        b.command('Marionette:SetContext', {'value': 'content'})
        b.command('WebDriver:Navigate', {'url': 'about:preferences#sync'})
        time.sleep(.6)
        check(mode + ' wider bounded content', 'return document.querySelector(".pane-container").getBoundingClientRect().width === 820;')
        check(mode + ' floating navigation', 'return getComputedStyle(document.querySelector("#categories")).borderRadius === "24px";')
        check(mode + ' quiet navigation buttons', 'return getComputedStyle(document.querySelector("#category-home").shadowRoot.querySelector("button")).backgroundColor === "rgba(0, 0, 0, 0)";')
        check(mode + ' pill search', 'return getComputedStyle(document.querySelector("#searchInput").shadowRoot.querySelector("input")).borderRadius === "999px";')
        check(mode + ' card palette', 'return [...document.querySelectorAll("moz-card")].filter(e=>e.getBoundingClientRect().height>0).every(e=>getComputedStyle(e).backgroundColor === '+json.dumps(surface)+');')
        capture('settings-' + mode + '.png')
        for category in ('appearance', 'privacy', 'downloads', 'search'):
            b.js('document.querySelector("#category-'+category+'").shadowRoot.querySelector("button").click();return true;')
            time.sleep(.25)
            check(mode + ' navigation ' + category, 'return document.querySelector("#category-'+category+'").shadowRoot.querySelector("button").getAttribute("aria-selected") === "true";')
            check(mode + ' no overflow ' + category, 'return document.documentElement.scrollWidth <= innerWidth;')
        b.js('const input=document.querySelector("#searchInput").shadowRoot.querySelector("input");input.value="password";input.dispatchEvent(new Event("input",{bubbles:true,composed:true}));return true;')
        time.sleep(.5)
        check(mode + ' search results work', 'return document.querySelector("#header-searchResults").getBoundingClientRect().height > 0;')
        b.command('WebDriver:SetWindowRect', {'width': 760, 'height': 900})
        b.command('WebDriver:Navigate', {'url': 'about:preferences#privacy'})
        time.sleep(.3)
        check(mode + ' narrow layout', 'return document.documentElement.scrollWidth <= innerWidth && document.querySelector("#categories").getBoundingClientRect().width === 76;')
        capture('settings-narrow-' + mode + '.png')
        b.command('WebDriver:SetWindowRect', {'width': 3440, 'height': 1440})
        time.sleep(.2)
        check(mode + ' ultrawide centered workspace', 'const r=document.querySelector("#preferences-stack > hbox").getBoundingClientRect();return r.width<=1220 && Math.abs((r.left+r.right)/2-innerWidth/2)<2;')
    b.command('WebDriver:Navigate', {'url': 'data:text/html,<body style="background:rgb(12,34,56)">Website</body>'})
    check('websites unchanged', 'return getComputedStyle(document.body).backgroundColor === "rgb(12, 34, 56)";')
    b.command('Marionette:SetContext', {'value': 'chrome'})
    errors = b.js(r'''return Services.console.getMessageArray().filter(m=>m instanceof Ci.nsIScriptError && /sequoia\/settings\.css/.test(m.sourceName)).map(m=>m.errorMessage);''')
    assert not errors, errors
    (out / 'settings-validation.json').write_text(json.dumps({'firefox': version, 'checks': checks, 'css_errors': errors}, indent=2)+'\n')
    print(f'PASS: {len(checks)} Settings checks on Firefox {version}; light/dark captures saved.')
finally:
    b.close()
