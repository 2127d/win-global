# Merkuro Calendar makeover

One native calendar with Today, Month + Agenda, Week / Work week / Day,
Schedule, and Tasks views. A floating navigation card and separate content cards
sit inside the application's shared palette/material background. Desktop gaps
are 16 px, card content padding is 12–16 px, and navigation/buttons come from
`org.sequoia.components`. Narrow windows collapse navigation and reduce side
columns so the main calendar remains usable. The top sidebar button hides the
sidebar completely and gives its space back to the calendar; clicking again
restores it. The visible sidebar-to-calendar gap is 16 px.
The Month calendar has palette-aware day-cell grid lines and a rounded outer
frame using the shared theme panel radius, including its header and bottom row.
Selected days have square outlines, and date-number buttons have no background
fill. The Month agenda includes events, tasks, and subtasks for the selected day,
with event and task creation actions initialized to that date.
The Month toolbar also offers **Extend view** and a glass **1–4 months** dropdown.
Extended calendars use two columns and up to two rows, with native event models,
day selection, and drag/drop in every calendar. Selecting a day in a visible
month leaves the grid anchored; previous/next advances the whole grid. Narrow
windows temporarily show one month; shorter windows show at most two. The saved
choice returns when enough space is available. Week has a separate **Extend
view / Single week** toggle, limited to the current and following week in equal
panes. Both timelines scroll together in either direction, sharing header space
so all-day events and holidays cannot offset the hour rows. Week remembers the
visible time in minutes across view changes, single/split mode changes, and app
restarts; native automatic positioning cannot overwrite the restored time. The
Today action still explicitly returns to the current time. Its day/hour lines
use a subtle palette-relative grid. Both layouts save
independent preferences alongside Schedule in `sequoia-merkuro.ini`.
Tasks now keeps its toolbar outside the content card, with a 16 px inner margin
around the list and task-entry field. The entry field fits its placeholder and
grows with typed text up to the card width, shrinking again when cleared. Task rows use the Today Tasks card's muted
hover treatment, rounded square accent checkboxes, and palette-aware text while
retaining native sorting, hierarchy, task details, and completion behavior.
Schedule shows the agenda on the left and a weather column on the right.
On narrow windows, the weather column moves below the agenda. One forecast
card appears per event day in the displayed month, including each day of a
multi-day event. Calendar selection and filters also apply to these cards.
The location picker reads saved Weather locations and temperature units, defaults
to the first location, and remembers its own selection.
The location picker uses the shared liquid-glass selector and refracted rounded
menu, with the theme's hover, selection, and keyboard-focus styling.
Open-Meteo supplies up to 16 days of daily conditions, highs/lows, and precipitation probability. Only the
selected location coordinates and forecast settings are sent to the provider;
event details remain local. Past dates and dates beyond the forecast horizon
have explicit unavailable states. Forecasts refresh hourly and manually; network
failures retain cached data for at most 24 hours and label it as saved data.
Add locations in Weather, then use the Schedule weather refresh button.
Both scrolling lists fade gently at edges where more content remains. Schedule
event cards resize vertically as their titles, locations, and descriptions wrap
to the available width, without truncating those details.
Event-card widths fit their content up to the available column width. Their
liquid-glass finish uses the shared optical rim, translucent calendar-color tint,
and a calendar-colored edge, with palette-aware text. Both Schedule scrollbars
use matching glass thumbs with hover/drag feedback and retain native scrolling.
Glass scrollbars hide when idle. The weather scrollbar floats over full-width
cards and appears only while the pointer is over the weather panel (or while
dragging the thumb), with fades below it. Month agenda, Today lists, Week, and
Tasks use the same auto-hiding scrollbar.
On wide Schedule pages, **Extend view** adds independently scrolling month columns.
The adjacent glass dropdown chooses **1–4 months total**; **Single month** closes
an extended layout without forgetting its chosen count. Both the enabled state
and count are saved in `sequoia-merkuro.ini` in the user's config directory.
Below 1100 px of page width only one month appears; wider pages show as many of
the requested months as fit, restoring the saved layout when widened/maximized
or reopened. Each column names its month and follows month/year navigation.
Schedule remembers an independent scroll anchor for each calendar month, including
all extended columns, and restores it when navigating back or reopening the app.
Weather separately remembers its selected month and each month's visible card.
Saved anchors use a day/card plus its offset so asynchronously loaded event rows
can change height without restoring to a different date. The Month and Schedule
extend dropdown arrows use the standard 8 px toolbar gap.
The weather panel's previous/next arrows cover every visible month and stop at
the first/last month, retaining the normal forecast-availability limits.

The sidebar automatically returns from its narrow icon rail to its full width
when the window grows past 1050 px, while respecting an explicit compact-sidebar
preference and the separate show/hide toggle.

The package is bundled directly in `win-global/apps/merkuro`. Both a repository
checkout and the portable installer include its sources without sibling projects.

Merkuro's native calendar models, collection selection, sync, filtering,
recurrence, drag/drop, settings and event/task editors are preserved. The Today
view uses five cards: a full-height native day timeline, Up next above Tasks,
and a mini calendar above Coming up. Up next selects the next timed event on the
selected day and shows its title, time range, calendar name, countdown, and a
View event pill. With no upcoming event, only an empty-state message is shown;
no event details or action are created. Coming up lists events over the following
30 days. The cards
reflow into two or one column at smaller sizes, with scrolling to reach every
card. Today uses a fine hourly grid starting at 08:00, pastel event cards with
calendar-colored edge strips and labels (including all-day events), and a blue
current-time marker. The 08:00 starting position is applied to the viewport after
asynchronous all-day loading has settled. Native
occurrence positioning, overlap, dragging, resizing, and event opening remain
in place. The top actions align with the sidebar card’s top edge. The Tasks card lists real incomplete tasks with square checkboxes and an Add task
pill. Calendar selection uses 18 px color circles before the names: outlined
when unchecked and filled when checked. Expand controls use glass circles with
chevrons. Native collection checks and context menus remain connected. No sample
events, tasks, or calendars are installed.

The account configuration popup uses the library's `SurfaceDialog` with a
refracted glass background and optical rim. Cancel, Modify and Delete are all
shared `ActionPill` controls; the native edit/remove handlers and removal
eligibility remain intact. The Component Library's Rounded rectangle page
includes the same three-button account-dialog example.

Add Account uses `SequoiaAddAccountDialog.qml`: the shared glass surface,
palette-aware source names/descriptions, accent highlights, auto-hiding
scrollbar, keyboard selection and a Close pill. It uses Akonadi's native
available-resource model and creation action.

The app-local `accountdialogs.cpp` adapter styles Akonadi's native account
configuration dialogs (both Modify and newly added sources). It retains the
plugin's fields, validation and OK/Apply/Cancel connections, places the form
inside a scrollable shared `Panel`, and renders the native button actions with
the library's 42 px `ActionPill` (including footer and provider configuration
buttons). Enabled and checked states remain bound to their native controls.
The account card paints its rounded fill and border into the native widget
before the form's children. Its live colors and rim painter still come from the
shared `Panel` recipe; it does not embed a separate Quick background texture,
whose transparent corners otherwise expose rectangular patches on the desktop.
The corner size is named `panelRadius` in `AccountCard`. Composited verifier
captures are available with `SEQUOIA_MERKURO_PANEL_CAPTURE=1` and `--composited`;
ordinary widget grabs do not reproduce the original blending defect.
Native action pills draw their local window/card background underneath the
shared `ActionPill` inside the same Quick scene. They use normal widget stacking:
`WA_AlwaysStackOnTop` removes rectangular holes but Qt's additive alpha in that
path darkens translucent buttons. The backdrop is refreshed after style polish,
palette changes and painting, while the library still owns every button state.
`SEQUOIA_MERKURO_BUTTON_CAPTURE=1` with `--composited` checks corner continuity
and light-glass fill brightness on the actual desktop composition.
The native window retains its decoration and compositor
material. The adapter is loaded only by the Merkuro bridge.

The settings window uses the same liquid-glass sidebar, navigation pills,
rounded cards, action buttons, text/password fields, sliders, spinboxes and
holiday-region dropdown as the rest of the theme. Appearance, Accounts and
Availability retain their native models, settings bindings and save handlers.
Settings scrollbars use the shared glass thumb and hide when idle. The form
viewport and calendar-source picker fade at the top and bottom while more
content remains, with headings and scrollbar controls above the fades.
Settings remembers its last page and independent page scroll offsets in
`sequoia-merkuro.ini`. KDE's native window-state saver restores the window size
and supported placement; the app-specific **Merkuro Settings position** KWin
Remember rule also preserves placement on Wayland. The rule matches only this
dialog, and leaves the main calendar and event/task editor placement alone.
Settings verification also closes/reopens the window and restarts the app to
check geometry, page selection, and scroll restoration.
The app-local adapters in `tools/merkuro_settings.py` fingerprint the installed
KDE forms, leaving other applications' settings untouched. Holiday selection
retains multiple regions and uses the native row's checked state.
Settings verification: add `--settings-only --material glass` to the verifier;
it opens all three native pages and checks navigation, holiday multi-selection,
task visibility and an availability field in a private profile.

`tools/merkuro_islands.py` extracts the installed application's resources and
applies these layouts. On Merkuro 26.12, `SequoiaDates` converts between
JavaScript dates for display and KDE's `KDateTime` for selection, calendar
models, and editors. Each Schedule column uses a separate month of occurrences
with Merkuro's event delegate. Earlier releases keep their native month lists.

`tools/install-quick-islands.py` builds and installs the
version-checked QML overlay and launcher. Qt or Merkuro updates require refreshing
that installation; a stale overlay falls back to the stock application.

Verification: `python3 tools/verify-merkuro-makeover.py --mode light --material solid`.
The verifier runs a private calendar profile and D-Bus/Akonadi session, exercises
all five views plus a compact layout, and opens/closes the native event editor.
It never copies or changes the user's calendars. Screenshots go under `preview/`.
The Schedule verifier also covers day grouping, missing forecasts, and narrow
layout using private fixtures. `tests/scheduleweather.cpp` checks provider parsing,
missing values, saved-location order, unit preference, rapid location switching,
cache expiry, and offline fallback through a blocked local proxy.
