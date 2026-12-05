#!/usr/bin/env python3
"""Open the extension trial in a disposable Firefox window, leaving personal profiles alone."""
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import tempfile
import time

from inspect_browser import Browser

ROOT = Path(__file__).resolve().parents[1]


def main():
    firefox = shutil.which('firefox')
    if not firefox:
        raise SystemExit('Firefox is not installed.')
    with tempfile.TemporaryDirectory(prefix='sequoia-extension-trial-') as directory:
        profile = Path(directory)
        shutil.copytree(ROOT / 'chrome', profile / 'chrome')
        with socket.socket() as sock:
            sock.bind(('127.0.0.1', 0))
            port = sock.getsockname()[1]
        prefs = {
            'marionette.port': port,
            'toolkit.legacyUserProfileCustomizations.stylesheets': True,
            'browser.shell.checkDefaultBrowser': False,
            'browser.startup.homepage_override.mstone': 'ignore',
            'browser.aboutwelcome.enabled': False,
            'browser.startup.page': 0,
        }
        (profile / 'user.js').write_text(''.join(
            f'user_pref({json.dumps(key)}, {json.dumps(value)});\n' for key, value in prefs.items()))
        env = dict(os.environ, MOZ_REMOTE_ALLOW_SYSTEM_ACCESS='1')
        with (profile / 'firefox.log').open('w') as log:
            process = subprocess.Popen([firefox, '--no-remote', '--profile', directory,
                                        '--marionette', 'about:blank'], env=env, stdout=log, stderr=log)
            browser = None
            try:
                deadline = time.monotonic() + 30
                while time.monotonic() < deadline and process.poll() is None:
                    try:
                        browser = Browser(port)
                        break
                    except (ConnectionError, OSError):
                        time.sleep(.25)
                if browser is None:
                    raise RuntimeError('The Firefox trial window could not start.')
                actual = browser.js('return Services.dirsvc.get("ProfD",Ci.nsIFile).path;')
                if Path(actual).resolve() != profile.resolve():
                    raise RuntimeError('Unexpected Firefox profile; trial cancelled.')
                browser.command('Addon:Install', {'path': str(ROOT / 'extension'), 'temporary': True})
                url = browser.js('return WebExtensionPolicy.getByID("newtab-trial@sequoia-eleven.local").getURL("newtab.html");')
                browser.command('WebDriver:SetWindowRect', {'width': 1440, 'height': 1000})
                browser.command('Marionette:SetContext', {'value': 'content'})
                browser.command('WebDriver:Navigate', {'url': url})
                browser.close(); browser = None
                print('Sequoia extension trial opened in a separate Firefox window. Close that window to finish.', flush=True)
                process.wait()
            finally:
                if browser:
                    try:
                        browser.close()
                    except (ConnectionError, OSError):
                        pass
                if process.poll() is None:
                    process.terminate()
                    try:
                        process.wait(timeout=10)
                    except subprocess.TimeoutExpired:
                        process.kill(); process.wait()


if __name__ == '__main__':
    main()
