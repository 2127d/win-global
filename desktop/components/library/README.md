# Sequoia component library · Qt Quick 1.0

Use this library when building a new app layout or replacing an app's controls.
The canonical implementation is `qml/`, imported as `org.sequoia.components 1.0`.
The catalog renders these same files. Appearance Hub now uses thin adapters for
its shared controls, so its layout and actions remain in the application.

## Standalone application package

This bundled copy comes from the standalone `sequoia-component-library`
development package. It includes its own CMake build, QML module, native rim sources,
catalog, app identity, icon, installer and runtime-archive builder. No runtime or
build path depends on a sibling project. The theme checkout includes these
sources directly for Appearance Hub and Quick overlay builds.

```sh
python3 manage.py --package --install
```

The installable archive is in `dist/`. Extract it anywhere, then run `python3
run.py` to try it or `python3 install.py` to install it as a normal desktop app.
The default install is for the current account; `install.py --prefix /usr/local`
can be used by an administrator for a system-wide install. The archive needs
compatible Qt 6 and Kirigami libraries on the target system, but no source checkout
or compiler. This is a relocatable runtime archive, not an RPM.

## Explore and validate

```sh
python3 manage.py                    # build and open the catalog
python3 manage.py --check            # isolated GPU/interaction checks
python3 manage.py --check --capture .build/captures
python3 manage.py --install          # install library + catalog launcher
sequoia-component-catalog
```

The application launcher is **Sequoia Component Library**. Its five shape pages share one preview canvas. The toolbar selects
Solid, Transparent or Glass, in Light or Dark. Buttons, menus, selectors, searches and navigation samples are interactive.
Catalog actions only change local sample state. They never apply themes or open
system settings modules. Hover or keyboard-focus icon tiles to see their names.

## Components

| Type | Purpose | Main API / behavior |
| --- | --- | --- |
| `Theme` | Shared appearance context | `material`: solid/transparent/glass; `mode`: system/light/dark; `reducedMotion`, `shaderEnabled` |
| `ActionPill` | Primary and secondary actions | Native button `text`, `icon.name`, `enabled`, `onClicked`; 42 px base height; `checkable` / `checked` for selected pills |
| `CircleButton` | Back, overflow and compact actions | `label`, `icon.name`, `ellipsis`; 42 × 42 px implicit size |
| `Panel` | Floating content island | `tint`, `accent`, `emphasized`, `radius`; flat surfaces with soft shadows in Solid/Transparent, optical rims only in Glass |
| `MaterialSurface` | App canvas or surface over scenery | `backdropItem`, `radius`; real sampled blur/refraction with an opaque fallback |
| `PopupMenu` | Content-sized action menu | `trigger`, `backdropItem`; right edge anchored; below-first placement with above fallback |
| `MenuItem` | Menu action | Native `text`, `enabled`, `checkable`, `checked`, `onTriggered`; native icons, shortcuts, switch/radio indicators and inherited menu theme |
| `GlassPillSwitcher` / `GlassPillTab` | Glass segmented tabs | Native `currentIndex`, `currentItem`, `itemAt()` and tab input; sliding selection; optional `theme`; inherited live palette by default |
| `ModePill` | Light/Dark/Auto selection | `mode`, `onModeSelected`; the host decides what the choice does |
| `ThemeSelector` | Saved look / theme combo box | Native `model`, `textRole`, `onActivated`; rounded, scrollable glass dropdown; `minimumPopupWidth`, below-first placement with above fallback |
| `FullIcons` | Colored navigation icon tile from Software Center | `source`, `theme`, `selected`, `hovered`, `enabled`, optional accessible `label`; 26 px default |
| `IconTile` | Appearance grid item | `text`, `iconName`, `onClicked`; 64 px hit area, 32 px icon, tooltip and focus ring |
| `SettingsGrid` | Compact settings controls | `model`, `maximumColumns` (3), `minimumCellWidth` (160), `settingEdited(key, value)`, `actionRequested(key)` |
| `SettingTile` | One labeled setting | `spec`, `backdropItem`, `theme`; choice, toggle, range, color or action; read-only and disabled states |
| `RoundedPreview` | Rounded local/QRC artwork | `source`, optional `secondarySource` for a split preview, `radius` (12 px), `sourceSize`, `ready`; preserves aspect ratio and antialiases image corners with hardware or software rendering |
| `CheckPill` | Independent checkbox selection | Native `text`, `checked`, `onToggled`, `enabled`; keyboard and pointer control |
| `SpinPill` | Numeric stepper | Native `from`, `to`, `value`, `onValueModified`, `textFromValue`, `valueFromText`; pill outline and plus/minus controls |
| `TextFieldPill` | Text entry | Native `text`, `placeholderText`, `validator`, `acceptableInput`; themed selection and focus |
| `SurfaceDialog` | Rounded dialog with the shared refracted glass material and optical rim | `theme`, `backdropItem`, `title`, `contentItem`, `footer`, optional `fitContentWidth`; modal, Escape dismissal, viewport-constrained size; put scrollable content and padded footer controls in host slots |
| `ThemePreviewCard` | Selectable theme preview | `text`, `caption`, `previewSource`, optional `secondaryPreviewSource`, `checked`, `wrapTitle`, `changeEnabled`, `changeRequested`; exclusive native button behavior and independent circle picker trigger |
| `MessagePanel` | Inline status and installation feedback | `text`, `severity` (information/success/warning/error), `dismissible`, `dismissed`; wrapped plain text, accessible alert, rounded material surface; host handles dismissal |
| `LivePreviewCard` | Selectable live widget preview | `text`, `caption`, `previewComponent`, `previewItem`, `previewActive`, `previewHeight`, `checked`, `actionsEnabled`, `actionsRequested`; rounded loaded content, pointer/keyboard selection and separate circular actions trigger |
| `ChoiceCard` | Radio choice with supporting text | `text`, `description`, `checked`, `onToggled`; native radio keyboard/exclusivity and disabled behavior |
| `SliderPill` | Horizontal settings slider | Native `from`, `to`, `stepSize`, `snapMode`, `value`, `onMoved`; `showTicks`; pill track and handle; pointer, arrows and Home/End |
| `SearchField` | Search entry | Native `text`, `placeholderText`, `onTextChanged`; pill surface and search glyph |
| `NavigationItem` | Sidebar page-switching pill | `text`, `icon.name` or `icon.source`, `highlighted`, `description`, `onClicked`; 42 px height, Full Icons, 8 px padding |
| `Tokens` | Geometry and motion constants | Control height, spacing, padding, radii, icon sizes, focus width, transitions |
| `Icons` | Semantic asset names | Back, save, refresh, related settings, search, and the 14 Appearance options |

`catalog.json` is the machine-readable inventory. Add a new named component there
and in the visual catalog when expanding the library. Use semantic icons from
`Icons` or an existing application's catalog metadata; avoid picking a different
asset for the same action in each app.

## Theme behavior

| Material | Canvas | Action buttons | Popups |
| --- | --- | --- | --- |
| Solid | Opaque | Opaque | Opaque with rounded polished edges |
| Transparent | Translucent, frosted | Opaque | Sampled blur and a legibility tint |
| Liquid Glass | Translucent with edge refraction | Translucent with optical rims | Blur, refraction, rounded optical rims |

Light/dark color roles come from the existing Sequoia color schemes. The default
`Theme` follows the desktop material by watching `kdeglobals` and `kwinrc`, and
uses the host's live Kirigami palette. Explicit modes are useful for isolated
previews; no component writes desktop configuration. Settings can supply its
own `Theme.material` binding when previewing staged choices. Shared rim intensity
still follows the existing desktop setting. Text and icons remain opaque.

Give related controls the same `Theme` instance. Variants are properties on the
same components, not six separate implementations. Layout, data, navigation,
persistence and destructive-action confirmation belong to the host application.

```qml
import QtQuick
import QtQuick.Layouts
import org.sequoia.components 1.0 as S

Item {
    id: page
    property S.Theme appearance: S.Theme {} // follows the desktop
    RowLayout {
        S.CircleButton {
            theme: page.appearance
            label: qsTr("Back")
            icon.name: S.Icons.back
            onClicked: appNavigation.back()
        }
        S.ActionPill {
            id: related
            theme: page.appearance
            text: qsTr("Related settings")
            icon.name: S.Icons.related
            onClicked: menu.visible ? menu.close() : menu.open()
            S.PopupMenu {
                id: menu
                theme: page.appearance
                trigger: related
                backdropItem: page
                S.MenuItem { text: qsTr("Desktop Effects"); onTriggered: appNavigation.openEffects() }
            }
        }
    }
}
```

Menus exclude their trigger from automatic outside-press dismissal, avoiding the
close-and-reopen flash. Escape and outside clicks still dismiss them. Always pass
a backdrop item that excludes the popup itself: the application page is suitable
because Qt reparents item popups to the window overlay. Do not sample the overlay
or a parent containing both the scene and the sampled surface recursively.

## Settings grids

Use **SettingsGrid** when the request is “a settings grid for Appearance/Colors”
or another compact quick-access settings view. It holds real setting controls;
`IconTile` is for destinations. First inspect the installed KDE KCM's schema and
backend for the requested category, then map the useful controls into this grid.
Keep a shortcut to the full settings page for detailed options. Do not invent
settings based on a screenshot or replace existing KDE persistence with raw
configuration writes.

The grid defaults to up to three columns, reduces columns at 160 px per cell,
and has content-driven height, 12 px tile padding and 8 px gaps. Put it in a
ScrollView for short windows. Each tile inherits the shared Theme. Tiles stay
opaque in Solid/Transparent and translucent in Glass. Labels wrap; long selected
values elide. Native editors support keyboard focus and accessible labels.

`model` is a JavaScript array of setting descriptors. Each entry needs a stable,
unique `key`, `label`, `type` and (except actions) `value`. Optional common fields:
`description`, `enabled` (default true), and `readOnly` (default false).

| Type | Descriptor fields | Edit value |
| --- | --- | --- |
| `choice` | `options: [{name, value}, …]` | Selected option's value |
| `toggle` | Boolean `value` | Boolean |
| `range` | `minimum` (0), `maximum` (100), `step` (1), `decimals` (0), `suffix` | Number |
| `color` | `value: "#rrggbb"` | Validated hex string, committed on Enter/focus loss |
| `action` | `actionText` ("Open") | `actionRequested(key)` instead of an edit |

The host owns state. `settingEdited(key, value)` requests an edit; update the
model with the accepted value, and retain the host KCM's Apply/Reset behavior.
The grid does not persist changes. Replacing an array with updated entries of
the same order preserves editor objects and keyboard focus. Unknown types show
an unsupported label. `SettingTile` can also be used outside a grid.

```qml
S.SettingsGrid {
    Layout.fillWidth: true
    Layout.fillHeight: false
    theme: page.appearance
    backdropItem: page
    model: [
        {key: "accentSource", label: qsTr("Accent source"), type: "choice",
         value: draft.accentSource,
         options: [{name: qsTr("From scheme"), value: "scheme"},
                   {name: qsTr("From wallpaper"), value: "wallpaper"},
                   {name: qsTr("Custom color"), value: "custom"}]},
        {key: "customAccent", label: qsTr("Custom accent"), type: "color",
         value: draft.customAccent, enabled: draft.accentSource === "custom"},
        {key: "colors", label: qsTr("All color settings"), type: "action",
         actionText: qsTr("Open Colors…")}
    ]
    onSettingEdited: function(key, value) { draft.setValue(key, value); }
    onActionRequested: function(key) { navigation.openKcm("kcm_colors"); }
}
```

The catalog's **Rounded rectangle → SettingsGrid / SettingTile** example reads installed color schemes
and a read-only startup snapshot of `kdeglobals`. Its mapping is based on the
installed `/usr/share/config.kcfg/colorssettings.kcfg`: `General/ColorScheme`,
`AccentColor`, `accentColorFromWallpaper`, and `LastUsedCustomAccentColor`.
Wallpaper takes precedence; a transparent accent means the scheme's own accent.
An unnamed active palette is labeled “Current palette (custom)”. The example's
edits and full-settings action stay in the catalog; it does not call the live
KCM or apply colors. Reopen the catalog to refresh the snapshot. Its header
lets you choose the material and light/dark appearance independently of this Colors draft.

Checks exercise all six themes, keyboard choice/color edits, dependent enabled
state, focus retention, toggle/slider edits, read-only protection, responsive
column counts and KDE color serialization, using a temporary configuration.

## Build and package

CMake can include this directory with `add_subdirectory`, then depend on
`sequoiacomponentsplugin`. The module is assembled under
`<build>/bin/qml/org/sequoia/components`. Add `<application-dir>/qml` to the QML
engine import paths and ship that generated module directory beside the app.
It includes the real C++ rim painters, palette-colored action glyph renderer,
read-only desktop material watcher, QML sources and compiled surface shader.

The Settings preview builder and installer now do this automatically. For Python
hosts, use `QQmlApplicationEngine.addImportPath`. Dependencies are Qt 6 Widgets,
Quick/QML, Kirigami, the Sequoia icon theme, a C++17 compiler, CMake and `qsb`.
The native catalog uses Qt Quick Controls and Qt Test. Native rim sources are
vended under `native/glass-material` with their MIT headers; QML and catalog code
retain their per-file licenses, including GPL-2.0-or-later. See `LICENSES`. GPU checks exercise the
OpenGL shader through Mesa in a private Wayland compositor; software
hosts can set `Theme.shaderEnabled: false` to request opaque fallback surfaces.

## Scope and existing libraries

This is the first application-component foundation. Appearance Hub is the first
consumer. Existing QWidget applications and Plasma-specific widgets are not
silently converted; they need adapters to this design vocabulary in their own
frameworks. The actual desktop/window decoration remains the compositor's job.

The older `win-global/desktop/components/popups` library remains the canonical implementation for the
Control Center, Start menu and Digital Clock. Its packaging and token generator
are preserved. Consult that directory’s README for those consumers. Unifying their
implementation is a separate migration; do not edit generated copies.

## Updating shared appearance

1. Edit these canonical components, `Tokens.qml` or `Icons.qml`.
2. Update the catalog inventory and examples if the API changes.
3. Run the catalog check and inspect all six variants; confirm readable icons,
   hover/pressed/disabled/focus behavior, menu placement, Escape and repeat clicks.
4. Build each migrated consumer and run its existing interaction tests.
5. Package the generated module. Never edit an installed or staged copy directly.

## Full Icons

`FullIcons` extracts the Software Center remake's `SidebarIcon.qml` into the
shared module. It preserves its semantic accent palette, rounded colored tile,
masked glyph, white selected icon and one-pixel hover lift. It accepts the shared
`Theme` for explicit light/dark previews and reduced motion. The colored icon
treatment stays legible across all three materials; its host supplies the surface.
Use `source` for a theme icon name or URL and bind `selected` / `hovered` to the
host navigation control. Leave `label` empty when adjacent text already names the
control. System Settings' Home, Quick Settings and category navigation use it.
The existing Software Center remains unchanged.

## Reusable sidebar navigation

`NavigationItem` is the Appearance Hub page-switching button, now implemented
entirely in the library. It combines `FullIcons` and `PillHighlight`: 42 px implicit
height, pill radius (21 px at default height), zero background insets, equal
8 px top/bottom padding and vertically centered 26 px icons. Place it in a
`ColumnLayout` with `Layout.fillWidth: true` to match a full-width search field.
The Templates base avoids style-specific asymmetric delegate padding.

Use a monochrome theme glyph with `icon.name`, or a bundled vector URL with
`icon.source`; full-color app badges are unsuitable as masks. The icon preserves
Full Icons' selected colors and hover motion. Labels elide, keyboard focus has
a visible rim, and `description` supplies optional tooltip/accessibility text.
The host binds `highlighted` to its active page and handles `onClicked`; clicking
does not maintain a competing selection state. Solid, Transparent and Glass in
Light/Dark all come from the same `theme` object. The catalog sidebar uses this component for its own page navigation.

```qml
ColumnLayout {
    S.SearchField { Layout.fillWidth: true; theme: appTheme }
    S.NavigationItem {
        Layout.fillWidth: true
        theme: appTheme
        text: qsTr("Home")
        icon.name: "go-home"
        highlighted: router.currentPage === "home"
        onClicked: router.open("home")
    }
}
```

Appearance Hub's Home, Quick Settings and category delegates use this exact
component. Navigation behavior and page metadata remain in the Settings app.

## Catalog playground

The catalog is organized only by shape, with each example labeled by its actual
component name. Material (Solid, Transparent, Glass) and Appearance (Light, Dark)
selectors change the same live preview. Choices persist when switching shape
pages and never change the desktop theme. Long pages scroll.

| Shape page | Components |
| --- | --- |
| Pill | AudioSliderPill, ActionPill (sizes, text, icons, selected and navigation variants), NavigationItem, PillHighlight, SearchField, GlassPillSwitcher, GlassPillTab, ModePill, ThemeSelector |
| Circle | CircleButton (icon actions, navigation, ellipsis and disabled state) |
| Rounded rectangle | MenuHighlight, PopupMenu, MenuItem, Panel, MaterialSurface, SettingsGrid, SettingTile |
| Rounded square | IconTile, FullIcons |
| Freeform | Icons (the standalone glyph assets) |

Classification uses the control's normal outer shape. Composite examples keep
their children, such as pill editors inside SettingsGrid tiles, and dropdowns
still open rectangular menus. IconTile examples retain their square dimensions.
Theme and Tokens remain shared nonvisual helpers, documented in this README;
they do not get shape pages. The component inventory records each shape.

Checks exercise all six theme combinations, toolbar selection, compact layout,
menu toggling, navigation activation, local settings editing and GPU shaders.

Rounded rectangle also includes **SurfaceDialog · Account actions**, matching
Merkuro's account popup with Cancel, Modify, and Delete `ActionPill` buttons.
All three demo actions are preview-only. The dialog uses `MaterialSurface` for
the same refraction, tint, rounded corners and optical rim as the library's
other glass surfaces. Solid and Transparent keep their corresponding material.

Selected pills use native `checkable` / `checked` button state, an accent-tinted
fill and accent border. The selected catalog example starts checked; click or
press Space to toggle it. Solid/Transparent stay opaque and Glass keeps its rim.

## Dropdown menu highlight

`MenuItem` delegates to the desktop application style, including native action
groups, shortcuts, submenus and keyboard interaction. It shares the 24 px menu
surface, 8 px padding and 13 px selection corners with QWidget menus.
`PopupMenu` retains its local backdrop shader and placement behavior.

`MenuHighlight` remains the background for `ThemeSelector` options and pills. It accepts `theme`, `highlighted`, `hovered`, `pressed`, `focused`, and
native `enabled`. It restores the original dropdown’s Panel surface: 12 px corners, 20% accent
tint, native glass rim, and an emphasized keyboard-focus edge. Disabled and
inactive rows stay clear. The containing menu
supplies the Solid/Transparent/Glass surface and blur, so highlights do not
sample the backdrop again. It handles no
input: bind its state to the host control.

Rounded rectangle shows MenuHighlight and the live PopupMenu / MenuItem example.
The ThemeSelector dropdown is on Pill; both use the shared menu highlight.

## Pill highlight

`PillHighlight` derives from `MenuHighlight` and changes only the radius to
`height / 2` (21 px at 42 px tall). It shares the original accent glass surface,
native rim and state API. This appearance already existed in NavigationItem’s
selected background, so NavigationItem now consumes the shared component and
the Pill page labels that existing group **NavigationItem · PillHighlight**
instead of adding a duplicate specimen. Navigation retains its neutral hover
fill and faded disabled selection. The standalone highlight receives state from
its host and does not handle clicks.

## AudioSliderPill

A horizontal native Qt Quick slider in a 42 px pill, with a 6 px level line and
28 × 20 px pill handle. The level and handle use the shared rim; Glass makes
them translucent, while Solid and Transparent keep opaque control surfaces.
Use `theme`, `from`, `to`, `value`, `stepSize`, `enabled` and the native `moved()`
signal. Defaults are 0–100 with steps of 1. Pointer dragging, track clicks,
arrow keys, accessibility and RTL come from the native slider; Home/End shortcuts
set the range endpoints. Wheel
adjustment is disabled to avoid accidental changes while scrolling the catalog.

The host applies audio changes from `onMoved`; this component has no audio
backend or system side effects. The Pill page demonstrates a local 65% value.


## Color components

- `ColorSwatch` (Circle): a 42 px accessible color choice with a round sample,
  selected checkmark and the shared material/focus treatment. The host owns
  `checked` and handles `clicked`.
- `ColorDialog` (Rounded rectangle): reusable HSV, keyboard-accessible spectrum,
  hue slider, validated hex input and preset colors. Supply `backdropItem` and
  `theme`, seed it with `chooseColor(color)`, and handle `accepted` to stage
  `selectedColor`. Cancel never calls a host mutation. `namePrefix` supports
  host-specific automation; `scrollViewport` supports host edge effects.
- `ColorSchemePreview` (Rounded rectangle): a palette specimen for titlebar,
  window/button, normal/highlighted/disabled text and links. Supply the `colors`
  map from the actual scheme/backend, including optional selected link colors.
  It intentionally previews the candidate palette rather than the catalog's
  active palette. Use it inside LivePreviewCard for a selectable scheme gallery.

The catalog includes all three. Appearance Hub's custom accent chooser is now a
thin adapter around ColorDialog; the Colors KCM uses the same component.

### Glass calendar switcher

`GlassPillSwitcher` contains `GlassPillTab` children and keeps Qt TabBar semantics.
A single translucent `GlassPillSurface` slides between the tabs, with the shared
rounded glass rim, soft shadow, and full-contrast labels. It uses the host's
existing backdrop blur, so it does not capture or blur its own labels. Set
`theme` for catalog/application previews, or inherit the host palette directly.
The selection animation follows the theme's reduced-motion duration.

Sequoia Digital Clock uses this component for Days / Months / Years. Its
standalone plasmoid vendors these three pure-QML files verbatim through
`tools/widget_library_components.py` in win-global. The package builder checks
for drift; edit the library source, then regenerate the widget copy.
