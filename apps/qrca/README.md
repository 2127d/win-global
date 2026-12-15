# Sequoia QRCA

The bundled KDE Qrca 26.08.3 fork also supports Qrca 26.12.0. For 26.12.0
the builder applies the compatibility patch in a private build directory.
The theme repository references this package through `apps/qrca`; the installer
embeds the actual source directory, so extracted installers are self-contained.
Upstream source, translations, copyright notices and licenses are preserved.
The source archive URL and checksum are recorded in `override.json`.

Scan and Create use the shared Sequoia component library: pill navigation and
actions, rounded inset panels, themed inputs, and blurred result/camera dialogs.
The app follows Solid, Transparent and Liquid Glass materials in light and dark.
Its header and page canvas share the system window color and opacity, matching
the window decoration in glass mode without stacked backgrounds. Content stays
compact on wide windows while stacking vertically on narrow windows. QR pixels and the quiet zone always remain
black on white, regardless of the application theme.

Native KDE features remain available: camera selection and torch, scanning image
files, QR creation, image export and clipboard copying, detected links, contacts,
OTP codes, product codes, tickets, and Wi-Fi connection handling. The camera starts
only when **Start camera** is pressed and pauses while a result or file chooser is
open. Scanning a file requires no camera. The Wi-Fi launcher retains `--wifi` and
accepts only Wi-Fi codes. Network connection and external application actions are
always explicit user actions.

Select **QRCA makeover** in the installer, or run from the theme repository:

```sh
python3 tools/build-qrca.py
python3 tools/install-qrca.py --skip-build
```

Both normal and Wi-Fi desktop entries use the private executable and bundled
component library. `/usr/bin/qrca` remains untouched. A launcher fingerprint check
falls back to the stock app if QRCA is upgraded or the private payload is damaged.
Existing user launchers are backed up using the installer's ownership receipts.
Uninstall restores them and keeps application preferences:

```sh
python3 tools/install-qrca.py --remove
```

Build verification instrumentation separately (never installed):

```sh
python3 tools/build-qrca.py --verify --build-dir apps/qrca/.build-verify
python3 tools/verify-qrca.py --mode dark --material glass
python3 tools/verify-qrca-install.py
```

The UI verifier uses private XDG paths and a private session bus. It round-trips
exported QR images through the native decoder, checks copying and empty input,
loads an image through the scanner, opens the result dialog, preserves input when
switching pages, and captures wide/narrow layouts. It never activates a camera,
connects to Wi-Fi, or opens a decoded link. Use `light|dark` with
`solid|transparent|glass` to exercise all six styles. KDE's upstream parser and
barcode tests are also built as `qrcatest` in the verification build.
