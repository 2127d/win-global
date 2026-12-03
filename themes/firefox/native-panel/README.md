# Native Appearance panel integration

Adds a Sequoia section inside Firefox Home's existing Customize → Appearance
panel. Firefox keeps its native theme picker, wallpaper gallery, shortcuts,
widgets and stories. Existing browser icons are preserved.

The section offers Blue Hour/Fox Aurora colors, system/light/dark appearance,
Sequoia/Firefox/image backgrounds, gentle motion, intensity and layout selection.
Colors and light/dark appearance apply immediately across Firefox's toolbar,
sidebar, menus, internal pages and new tab, and are saved for the next session.
Background and motion settings affect the new tab only. Layout changes require
a Firefox restart. Ordinary websites and existing icons remain unchanged.

## Install

Install the Sequoia CSS theme in your profile first, then run from the project:

```bash
python3 tools/install_native_panel.py --enable-profile /absolute/path/to/firefox/profile
sudo python3 tools/install_native_panel.py --system
```

The default Firefox directory is `/usr/lib64/firefox`. Use `--firefox-dir PATH`
for another unpackaged installation containing `application.ini`. Fully quit
and reopen Firefox, open a new tab and choose Customize at the bottom right.
Flatpak and Snap installations are not supported by this installer.

This optional integration uses a privileged local AutoConfig loader, because
CSS alone cannot add working controls to Firefox's internal page. Only profiles
with `chrome/sequoia/native-panel.enabled` opt in. The actor is limited to
top-level `about:newtab` and `about:home` in Firefox's privileged-about process;
ordinary websites cannot access it. No browser binaries or archives are patched.
The installer refuses to overwrite another AutoConfig loader or changed files.

Installed application files are `sequoia-native.cfg`,
`defaults/pref/sequoia-native-autoconfig.js`, the three modules in
`sequoia-native-panel/`, and `.sequoia-native-install.json`.

Settings share `.sequoia-newtab-settings.json` with the separate Sequoia settings
window. Saves update the managed theme CSS and its installation receipt, with
backups beside the theme files and rollback on a failed save. They do not change
`prefs.js`. Image selection uses Firefox's native picker and copies the selected
image into the theme; page content cannot supply arbitrary file paths.

## Disable or remove

```bash
python3 tools/install_native_panel.py --disable-profile /absolute/path/to/firefox/profile
sudo python3 tools/install_native_panel.py --remove-system
```

Restart Firefox afterward. Disabling the integration preserves saved appearance
choices and the CSS theme. System removal affects all opted-in profiles and
only removes unchanged files tracked by the loader receipt.

## Validation

Experimental integration tested with Firefox 161.0 in a copied application and
disposable profiles. Checks covered live colors/motion/background changes,
persistence, native controls, React rerenders, reduced motion, profile opt-in,
ordinary-page isolation, receipt updates and installer update/removal protection.
Image import was exercised with a controlled native file-picker result.
The automated new-tab fixture used Firefox's own cached-page renderer when its
initial state was unavailable. No test fixture is installed in normal profiles.
Firefox internal APIs and panel markup may require updates in future releases.
