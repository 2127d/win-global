# Sequoia Eleven Floating for Firefox

A Firefox companion to the Sequoia Eleven desktop: inset floating surfaces,
14px corners, shadow-free popup menus, Adwaita Sans typography, and blue selections.
Light and dark palettes follow the system appearance. Built and checked on
Firefox **156.0.1** on Linux, with the redesigned Settings additionally checked
on **Firefox 161.0**.

Settings uses a centered, wider workspace, a floating navigation island with
quiet accent selections, a pill search field, and matching rounded cards and
controls in light and dark. The navigation becomes an icon rail on narrow windows.
`chrome/sequoia/settings.css` styles Firefox's current native settings components
through their CSS tokens; search, navigation and settings behavior remain native.

![Light Settings](preview/settings-light.png)
![Dark Settings](preview/settings-dark.png)

## Concept palettes

The browser now uses **Blue Hour** in light mode and **Midnight Glass** in dark
mode: an inset, rounded toolbar, a softly tinted sidebar, a blue glass canvas,
gentle selected tabs and matching settings colors. The floating surfaces have
10px spacing and 20px corners, making the concept visible beyond the new-tab page.
Existing toolbar icons, favicons, Firefox logos and traffic-light artwork are
preserved. Toolbar button order and native tab behavior remain unchanged.

`chrome/sequoia/appearance.css` selects `presets/blue-hour.css` by default.
Choose **Blue Hour** or **Fox Aurora** in Sequoia's settings to coordinate the
toolbar, sidebar, tabs, menus, settings pages and new tab. Fox Aurora provides
lavender/peach light mode and plum dark mode. The generated `browser-palette.css`
overrides the base palette and survives theme updates. Existing icons stay intact.

The appearance validation reports in `preview/` record checks of both presets
in light and dark, including unchanged toolbar/window-control icon references,
native Firefox logo presence, matching settings, shadow-free menus and website
color isolation. The full browser captures include Firefox's automation address
bar indicator. `appearance-frame-validation.json` checks window bounds, vertical
and horizontal tab closing, and edge-to-edge fullscreen with the Dusk Firefox
theme enabled in an isolated profile.

## Sequoia controls in Firefox's Appearance panel

The optional [native integration](native-panel/README.md) adds a Sequoia section
to New Tab → Customize, keeping Firefox's existing themes, wallpapers, shortcuts,
widgets and stories controls. Colors and light/dark appearance apply live across
Firefox's interface; backgrounds, motion and intensity apply to the new tab.
Layout changes take effect after restarting Firefox.
It uses a privileged local AutoConfig loader and explicit per-profile opt-in;
the regular CSS theme does not install the loader automatically.

## Glass Studio new-tab layout trial

Glass Studio restyles Firefox Home and its existing Appearance panel with a
floating, rounded panel, a bounded page on wide displays, and matching light/dark
cards. Native icons, search, shortcuts, widget controls and stories remain owned
by Firefox. Use the bottom-right Customize button to open the panel.

Open the separate native settings window with `python3 tools/newtab_settings.py`
(requires PySide6). It selects the default Firefox profile, or accepts
`--profile PATH`. Choose Glass Studio or the original layout, Blue Hour or Fox
Aurora colors, system/light/dark appearance, motion and intensity, and Sequoia,
Firefox or your own image background. Colors and appearance coordinate the
whole browser; layout and background choices affect the new tab. Icons stay intact.

Apply, then fully quit and reopen Firefox. For **Firefox wallpaper**, enable
Wallpapers and select an image in Firefox's existing Customize panel. Shortcuts,
native widgets and stories continue to use Firefox's own controls. The CSS-only
installation does not add controls to that panel; enable the optional native
integration above to place Sequoia's controls there too.

Settings write scoped theme CSS and `.sequoia-newtab-settings.json`, with backups
beside the profile; they never rewrite `prefs.js`. Choices survive theme updates.
The search styles support Firefox's native shadow-root handoff component as well
as its newer in-page URL bar. `chrome/sequoia/newtab-layout.css` remains the layout
selection file; `newtab-user.css` contains generated appearance overrides.

### Separate extension trial

`python3 tools/try_newtab.py` opens option 2 in a disposable Firefox window with
the extension preloaded. It does not use your normal Firefox profile, history or
logins. Close that window to finish; its test data is discarded. It offers live
switching among Glass Studio, Appearance Shelf and Personal Dashboard, working
appearance controls, search, frequent sites, clock, timer, checklist and reading
list. These are Sequoia widgets, not Firefox's native widget/story catalog.

To try it in your normal profile, see [the extension instructions](extension/README.md).
The development extension is unsigned and uses Firefox's temporary-addon flow;
the normal profile is not switched automatically.

## Blue Hour new-tab wallpaper

`chrome/sequoia/blue-hour.css` brings the desktop wallpaper into Firefox Home and
New Tab: gently breathing blue gradients, violet edges and glass Sequoia Eleven
lettering beside the Firefox logo. Light and dark follow system appearance.
Native search, shortcuts and customization controls keep their existing behavior.
The wallpaper uses two CSS transform/opacity animations with 28- and 37-second
half-cycles, no animated blur filters, video or JavaScript timers. Firefox manages
background-tab rendering; reduced-motion mode turns the animation off.

Restart Firefox after installing. To disable just this wallpaper, remove the
`sequoia/blue-hour.css` import from `chrome/userContent.css` before installing.

The animated [concept gallery](concepts/firefox-sequoia.html) compares Blue Hour,
Midnight Glass and Fox Aurora. Those browser frames are design mockups; the
installed default provides Blue Hour's light and dark versions; Fox Aurora is
available through the optional palette described above.

`tools/verify_blue_hour.py` checks both palettes, animation, tab visibility,
reduced motion, rounded lettering and isolation from other pages in a disposable
`sequoia-firefox-wallpaper-*` profile on port 2834. The automation profile did not
receive its initial new-tab state, so captures use Firefox's native cached-page
renderer with that profile's state. Its search engine was not initialized;
search interaction was not verified in this fixture. No fixture script is installed
in the theme. `preview/blue-hour-validation.json` records the 20 passing checks.

The top toolbar follows the supplied reference: individual circular buttons,
a pill-shaped address field, and a wide rounded tab strip below it. Native window
controls sit at the upper left in the desktop's exact red `#ff625a`, yellow
`#ffbd44`, and green `#30c84b`. Their symbols appear on hover or keyboard focus;
inactive windows use neutral controls. Maximize switches to the matching restore
symbol. `chrome/sequoia/header.css` controls this layout and its vector icons.

Full-width tabs use Firefox's native `--tab-max-width` token so closing animations
can finish and remove tabs from the live and saved session. The earlier direct
`max-width: none !important` override prevented that removal. After updating,
restart Firefox and close any previously stuck/restored tabs once more. Firefox
briefly holds tab widths while the pointer remains over the strip for repeated
mouse closes; remaining tabs expand when the pointer moves into the page.

![Reference-style toolbar and traffic lights](preview/header-light.png)

![Dark appearance with the History sidebar](preview/dark.png)
![Light appearance](preview/light.png)

## Coverage

- Navigation, address/search bars, bookmarks toolbar, horizontal and vertical tabs.
- Sidebar launcher, History, Bookmarks, synced tabs, and extension sidebar frames.
- App, context, bookmark, download, extension, identity, and permission menus/panels.
- Find bar, tooltips, status text, browser dialogs, and notification corners.
- Settings, Add-ons, New Tab/Home, Downloads, Passwords, Firefox View, and other
  selected built-in pages; Library/Places, print controls, and preferences dialogs.
- Developer tools surface colors, with syntax and diagnostic colors preserved.

Firefox's own controls and security indicators remain available. The theme does
not inject scripts or change page contents. Web pages and third-party extension
interiors own their styling; their Firefox frames receive the theme. Native file
pickers and separate OS titlebars use the desktop theme. Firefox's integrated
titlebar uses the matching traffic lights. This CSS theme uses opaque
floating surfaces; it does not request compositor blur or desktop transparency.
Firefox updates can change internal selectors. The original browser checks cover
156; the dedicated Settings checks cover 161.

## Install and restore

Run from this directory:

```sh
python3 install.py --dry-run
python3 install.py
```

**Restart Firefox** to load both browser and built-in-page styling. The installer
selects the registered installation default when unambiguous. To choose another:

```sh
python3 install.py --list
python3 install.py --profile /path/to/firefox/profile
```

The installer backs up the existing `chrome` directory (preserving any symlink)
and `user.js` inside the selected profile, then installs the CSS and adds the
`toolkit.legacyUserProfileCustomizations.stylesheets` startup preference.
Firefox loads these profile stylesheets when that preference is enabled; see
[Mozilla's explanation](https://support.mozilla.org/en-US/questions/1550191).
It leaves the current Firefox process running. Bookmarks, extensions, browsing
data, and `prefs.js` are not edited. Updates retain the initial backup.

```sh
python3 install.py --restore
```

Restart Firefox after restoring. Later `user.js` additions are preserved, and
restoration refuses to discard edits to the installed CSS. The stylesheet-loading
preference may remain enabled in Firefox's saved preferences; restoring replaces
the CSS with your original files. Backup folders remain available in the profile.

## Customize

Edit `chrome/sequoia/palette.css` for colors, radius, spacing, shadows, and font.
Browser layout is in `browser.css`, popup surfaces in `menus.css`, and scoped
built-in-page styling in `internal.css`. Re-run the installer after editing these
files; the Settings-specific overrides are in `settings.css`. Edit source
files instead of installed copies to keep update/restore checks working.

## Validation

`tools/verify_settings.py` checks Settings in a disposable profile named
`sequoia-firefox-settings-*` on Marionette port 2834. Launch Firefox 161 with
`MOZ_REMOTE_ALLOW_SYSTEM_ACCESS=1` for this test profile only, plus `--headless
--no-remote --marionette --profile /tmp/sequoia-firefox-settings-YOUR-PROFILE`.
Install the theme in that profile and set `marionette.port` to 2834 in its `user.js`.
The verifier records 33 checks in `preview/settings-validation.json`, including
both palettes, native search and category navigation, narrow and ultrawide layouts,
CSS diagnostics and isolation from websites. The previews use a signed-out test
profile; no personal account is required.

`tools/verify_tab_closing.py` tests real close-button clicks and Ctrl+W in a
disposable profile on port 2832, including removal from the DOM, reclaimed tab
width, and the flushed session state. After gracefully quitting and reopening
that profile with `browser.startup.page=3`, run it with `--restored` to check that
only retained tabs return. `preview/tab-closing-validation.json` records the
passing result, including the actual restart. This check reproduced the old bug
before the fix: a closing tab remained connected and retained its full width.

`python3 tools/check_install.py` exercises installation, updates, rollback to
the original theme, symlink preservation, and protection of later user edits.

The included `preview/validation.json` records 23 checks against an isolated
Firefox 156.0.1 profile: light/dark toolbar and sidebar colors, address-bar corners,
app and context menu surfaces, vertical-tab visibility, fullscreen CSS insets,
built-in-page canvases, ordinary page color preservation, and Firefox CSS
diagnostics. Screenshots are from actual Firefox chrome. The striped address bar
is Firefox's automation indicator, not part of the theme. Headless screenshots do
not capture separately rendered popup windows; menu colors and radii were checked
through computed styles. Print, Developer Tools, and every individual permission
dialog are styled but have not each received a visual interaction test.

`preview/header-validation.json` records 18 additional checks in a graphical
Firefox window: toolbar ordering, control placement and colors, native maximize
and restore behavior, native minimize command dispatch, and narrow-window tab
and address-field dimensions. `tools/verify_header.py` repeats these checks in
the disposable profile, launched without `--headless`. It briefly maximizes and
minimizes that test window. Firefox does not reliably report the compositor's
minimized state through this automation connection, so minimize is verified by
its native command dispatch. Narrow-window sizing is checked after explicitly
restoring the window through WebDriver.

To repeat the browser checks, create a disposable profile, install into it, add
`user_pref("marionette.port", 2829);` and
`user_pref("sidebar.revamp", true);` to its `user.js`, and launch:

```sh
firefox --headless --no-remote --profile /tmp/YOUR-TEST-PROFILE \
  --marionette --remote-allow-system-access about:preferences
```

In another terminal run `python3 tools/verify_browser.py`. Use automation only
with a disposable profile. The verifier changes test-profile appearance and tab
layout, navigates test pages, and writes preview captures.
