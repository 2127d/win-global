# Power Management

The Batteries card shows a charge ring for each present device in KDE's battery
model. One device gets a compact row. Multiple devices share a grid that wraps
as the available width changes. A bolt marks charging, amber indicates 20% or
less, and red indicates 10% or less when discharging. Missing readings are
labelled Unknown. The card disappears when no battery is present.

The digital clock sidebar uses the same BatteryCardContent and BatteryGauge
components. Run `python3 tools/widget_library_components.py` after changing
either component to refresh the clock's self-contained copy.

The Power mode card shows the current mode, a short explanation and
Power Save / Balanced / Performance choices. Unsupported or inhibited choices
remain disabled. Selection follows the native backend, including failed requests
and external changes. A separate Keep awake card explains that the existing
manual inhibition blocks both automatic sleep and screen locking.

`PopupDialog.qml` connects the view to the existing battery applet signals.
The gauges retain charge state, health warnings, time estimates and charge limits. Native application inhibition rows retain Allow/Unblock and lid
warnings. Settings and Energy info use the existing authorized KDE launchers;
percentage-on-icon remains available through the applet's contextual actions.
The shared tray sizes this page to its content, capped at 660 px / screen space,
with scrolling for longer content and a fixed action footer.

`tools/control_center_power.py` integrates these files into both the overlay and
native widget builds. `tools/install-control-center.py --stage --prefix PATH`
prepares a disposable overlay; `tools/build-widget-forks.py --destination PATH`
builds distributable widget packages. The native plugin and power services are
unchanged.

Run `python3 tools/verify-power.py` for interaction tests and a light preview.
Add `--batteries` for a laptop with three accessories.
Use `--render-only --dark --large --rtl` to inspect the large-font mirrored layout.
The tests cover external state, unsupported/inhibited profiles, failed profile and
sleep requests, native action dispatch, narrow layouts and the fixed footer.
Native tray integration was also checked in a private D-Bus session with populated
battery and application-inhibition fixtures, then inspected on the live desktop.
