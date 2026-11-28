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
the app's available backdrop. Solid toolbar/content islands remain solid.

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
