# Sequoia Start Menu

A Plasma 6 launcher modeled on the supplied Windows 11 Start screenshot, using the installed Linux applications and current icon theme.

The main page has search, a six-column pinned grid, recommendations, an All apps view selector, square category cards, and an inset account/power island using Weather/Gwenview’s 24px floating surfaces. Pinned and Recommended use softly tinted 24px cards; square categories use 22px cards, and dropdown rows use 13px selection capsules. Search and action controls share fine rims, soft shadows and 100ms hover feedback. Scrollbars have no adjoining separator. Bundled Sequoia Tahoe Material Symbols Rounded artwork keeps action controls consistent across icon themes, with its Apache license included; application icons retain their own identities. Category, List, and Grid are interchangeable views of the installed apps. Recommendations come from Plasma activity history; the empty state explains when no history is available.

The menu defaults to 740×800 pixels, with size controls in its settings. The launcher icon scales with the panel's available icon area. On horizontal panels the menu is centered on that screen, with a 3-pixel gap from the visible panel surface, including floating panels. Its dimensions shrink to fit smaller screens. Vertical panels place it beside the panel with the same gap. Saved custom sizes remain in effect when upgrading.

## Install

Editable source is stored in `widgets/plasmoids/org.sequoia.startmenu`. Run
`python3 tools/build-start-menu.py` from the repository root to refresh
`dist/widgets/start-menu.tar.gz`. The Global Theme installer includes this widget
for its optional desktop layout.

From `dist/widgets`, run `python3 install-widgets.py --check` to validate all archives, then `python3 install-widgets.py` to install the collection. The installer requests elevation for system installation and restarts Plasma. Add **Sequoia Start Menu** from Plasma's **Add Widgets** menu.

To install only this widget for the current user:

```sh
kpackagetool6 --type Plasma/Applet --install ./org.sequoia.startmenu
```

For an existing installation, use `--upgrade` instead of `--install`. Right-click the panel launcher to configure its keyboard shortcut, or assign it as the panel's application launcher using Plasma's normal controls.

## Customize and use

- Click the gear to open settings for menu size, launcher icon, pinned rows/columns, recommendations, and the default app view. Settings have a floating navigation sidebar and a separate rounded island containing the page and OK/Apply/Cancel buttons. The selected sidebar button has a compact glow using the current accent color, with a focus outline for keyboard navigation. The outer canvas follows the decoration’s window palette in light, dark, and transparent themes. The Sequoia Application Style requests compositor blur behind the transparent settings canvas and its popup menus. Plasma retains its native keyboard navigation and unsaved-change prompts.
- Right-click an app to pin or unpin it and move it earlier or later. The **Pinned apps** settings page also provides ordering controls. Pins are stored separately for each widget instance.
- **Pin to panel** adds an app to the task manager on the panel containing Start, including Sequoia Taskbar and the animated task manager. Already-pinned apps cannot be added twice. The action is available when that panel has a task manager accepting launchers; documents are excluded.
- **Show all** and category buttons slide pages to the right, following their forward arrows. **Back** slides left to return to the main menu. These are button-driven transitions, not touch gestures.
- Opening and closing slide from/to the taskbar edge using Plasma’s Sliding Popups effect, keeping the contents, background, shadow, and blur together. KWin owns the animation and releases its retained surface and forced blur at completion; the widget never delays hiding an empty native window. Desktop animation speed controls this slide; disabling widget animations removes the slide hint. Launching an app shrinks its tile. The **Animations** settings page controls page-transition duration, launch feedback, and reduced motion, with a preview.
- App tooltips appear directly above the hovered icon in pinned, recommended, search, grid, list, and category results. They follow scrolling and close when the pointer leaves, a context menu opens, or Start closes.
- Type to search installed apps, settings, indexed files, and recent documents. File results depend on the corresponding Plasma search providers.
- Escape clears search, returns to the main page, or closes the menu. Alt+Left returns to the main page. Tab/Shift+Tab and Enter activate controls without a mouse.
- Scrollable pages and search results fade gently at the top and above the account bar when more content remains beyond those edges. Each fade eases away at its respective end; both are absent when everything fits. Software rendering retains normal scrolling without the shader fades.
- Power actions use Plasma's session backend and its normal confirmation behavior.
- The View menu opens 4px below its control at the same width. Power opens 4px
  above its button, aligned to the button's right edge. Both use native Plasma
  surfaces for themed rounded corners, shadows, transparency and compositor blur.
  Arrow keys select an entry; Enter activates it and Escape returns to the button. Clicking outside a dropdown dismisses it, including blank areas inside Start; that first click is consumed.

## Build and verify

The scroll fades use a bundled Qt shader. After editing `contents/shaders/scroll-fade.frag`,
regenerate its adjacent `.qsb` file with Qt 6's shader baker:
`qsb --qt6 --qsbversion 64 -o scroll-fade.frag.qsb scroll-fade.frag`.
Run this from the shader directory; on Fedora the executable is `/usr/lib64/qt6/bin/qsb`.

From the repository root:

```sh
python3 tools/build-start-menu.py
python3 tools/verify-start-menu.py
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib64/qt6/bin/qmltestrunner -input widgets/plasmoids/org.sequoia.startmenu/tests/tst_tooltips.qml
SEQUOIA_START_TEST_BACKEND=rhi python3 tools/verify-start-menu-native.py
SEQUOIA_START_TEST_MODE=dark SEQUOIA_START_TEST_BACKEND=rhi python3 tools/verify-start-menu-native.py
python3 dist/widgets/install-widgets.py --folder dist/widgets --check
```

The functional verifier needs PySide6, Plasma 6's Kicker QML module, `kbuildsycoca6`, and permission to create a private D-Bus socket. It uses disposable configuration/data directories and launches only a fixture that creates a temporary marker file. It also saves `preview/start-menu.png` and separate View/Power menu captures. The native verifier additionally needs `kwin_wayland`; it runs a private virtual display and verifies compositor blur-region requests without changing the current desktop.

This package uses Plasma's private Kicker models, as Plasma's own application launchers do; it should be rechecked after major Plasma upgrades. It contains no compiled native adapter. The popup background, blur mask, shadow, colors, and controls follow the active Plasma theme. The account photo is circular, with a user-icon fallback when no photo is available.

The home page stays instantiated across ordinary open/close cycles. Other pages
reset after the popup hides. Hidden app views do not create tiles, limited
collections load only their displayed tiles, and category cards load at most
four preview icons. The verifier checks these limits with a 500-row fixture and
exercises immediate native-window dismissal and repeated toggles.

Run `python3 tools/verify-start-menu-settings.py --native --desktop-style` to check the real settings window, page changes, Apply/Cancel, and small-window layout under a private Wayland compositor. Add `--transparent` to check transparent window colors and blur requests. After building the Application Style with `tools/build-desktop.sh`, use `--built-style` in place of `--desktop-style` to test the staged style before installation.
