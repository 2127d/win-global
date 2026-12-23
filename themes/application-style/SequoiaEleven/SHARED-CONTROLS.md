# Shared control surfaces

Ordinary Qt Widgets and KDE's `org.kde.desktop` Qt Quick Controls use the native
Sequoia QStyle painter. They do not need a makeover, a Sequoia QML import, or a
custom application stylesheet to receive these control visuals.

`desktop/glass-material/controlsurface.h` supplies a native counterpart to the
component library's ActionPill/Panel material. Push buttons, combo boxes, spin
boxes, line edits, tool-button states and slider handles use that surface.
Checkboxes and radio buttons retain their existing indicator animation and
tri-state/selection logic while using the shared glass perimeter.

The standard style uses solid pill surfaces. `SequoiaElevenGlass` adds the
component material's translucent fills and shared optical rim. Ordinary button
faces use 44% opacity, fields 50%, and slider handles 80%; hover and press
treatments respond to native control state. Saturated focus/checked button faces
stay opaque because the existing label/icon painters use HighlightedText there.
Native text, disabled states, keyboard interaction, layout, accessibility and
application actions remain owned by the original controls.

The painter composites over the containing surface with SourceOver. It does not
capture the desktop, change an app's opacity or manufacture a live backdrop.
Compositor blur/refraction still depends on the selected window material and
the app's available backdrop. Content islands keep their solid fill.

## Toolbar islands

Both Sequoia styles draw a capsule around each group of adjacent commands in
standard Qt Widgets toolbars, including KDE's `KToolBar`. Add a separator or
an expanding spacer in the app's toolbar editor to split a group. Fields keep
their own frames. The style follows the current layout, so hidden actions,
overflow buttons, vertical bars and right-to-left layouts need no app changes.
Qt still owns the controls, shortcuts and drag handles. Toolbars with a custom
stylesheet background keep it, and the file picker keeps its single capsule.

With Liquid Glass enabled, the toolbar capsules use the bottom panel's
translucent fill (15% in light mode and 35% in dark mode), soft edge and
single adjustable hairline over the window backdrop. The style reads the
KWin material setting on configuration changes so already loaded styles can
follow a switch. Solid and Transparent keep opaque toolbar islands.

Dolphin’s toolbar breadcrumbs get matching capsules and inset controls. The
toolbar hides the empty spacers that align the path with the sidebar, and
each pane in split view keeps its own path. Editing a URL uses the native
combo box and focus indicator.

## Sidebar islands

Left and right dock panels such as Dolphin’s Places panel and standalone KDE
navigation lists use 22px corners. With Liquid Glass enabled, they share the
toolbar fill, edge and rim. Main content views and bottom docks retain their
existing surface. A titleless sidebar reserves space above the scrolling rows
so they stay inside the rounded edge.

In the `[Style]` group of `sequoiaelevenrc`, set `GlassSidebars=false` for solid
sidebars and `GlassToolBars=false` for opaque toolbar and breadcrumb islands.
With both options off, the sidebar and toolbar share one opaque fill. It is
white in light mode and the window color in dark mode.
Both preferences preserve the rounded edges. Remove either key to let that
surface follow Liquid Glass again. The style reads these preferences on
startup and on configuration reload.

KDE and Qt file pickers use the same 22px corners and 12px content inset
as Dolphin’s Places panel. In KDE the dock paints the island once, with
the scrolling list inside. In Qt’s fallback dialog the list owns the frame.
Gwenview leaves the file dialog frame and controls to the platform style.

## Qt Quick

The plugin now selects the KDE QStyle bridge when the inferred Quick style is
empty or a native Sequoia style key, including in a clean user data directory
with no Quick-islands installation. The existing app-specific makeover list is
unchanged. Explicitly custom QML backgrounds, other Qt Quick styles, GTK and
browser-rendered interfaces are outside this painter's reach.

## Verification

Build the normal style and a second build with `-DSEQUOIA_GLASS_TRIAL=ON`. Place
their plugins in a test `plugins/styles` directory. Compile the native Quick
harness:

```sh
c++ -std=c++20 -O2 tools/verify-standard-quick.cpp -o /path/to/quick-probe \
  $(pkg-config --cflags --libs Qt6Widgets Qt6QuickControls2 Qt6Quick Qt6Qml Qt6Test)
QT_PLUGIN_PATH=/path/to/plugins python3 tools/verify-glass-toolbar.py
QT_PLUGIN_PATH=/path/to/plugins python3 tools/verify-glass-sidebars.py
python3 tools/verify-dolphin-breadcrumbs.py --plugin /path/to/plugins/styles/sequoiaeleven6.so --glass
python3 tools/verify-standard-controls.py --plugins /path/to/plugins --output /path/to/results --glass
python3 tools/verify-standard-controls.py --plugins /path/to/plugins --output /path/to/results \
  --quick --quick-runner /path/to/quick-probe --glass
```

Add `--dark`, omit `--glass` for solid, or add `--show` for an interactive preview.
The harness supplies isolated light/dark KDE color schemes and no makeover
overlays. The native C++ Quick harness avoids a Python 3.15/PySide loader GIL
deadlock also reproducible with the previous plugin.

Checks cover keyboard activation, disabled controls, text entry, combo/spin
selection, sliders, tri-state and radio behavior, native QStyleItem delegation,
RTL layout, rounded corners and actual fill alpha. All eight toolkit × material
× appearance cases passed, with additional Wayland and 2× scaling checks.
Existing `verify-material-menus.py` and `verify-glass-rim.py` also passed against
the new plugins.

Restart an application after replacing its style plugin. The update does not
change the selected desktop application style; choose SequoiaEleven or
SequoiaElevenGlass to apply these visuals to standard Qt controls.
