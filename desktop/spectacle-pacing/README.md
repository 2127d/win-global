# Spectacle recording fix

The installer’s **Spectacle recording fix** page builds a private KPipeWire
6.8.3 correction for the installed Spectacle. It fixes the frame limiter dropping
valid 60 Hz frames because it compared truncated millisecond timestamps with a
16.666 ms interval. The patch uses nanosecond timestamps and an absolute deadline,
including fractional frame rates. It does not install hardware encoding drivers
or change Spectacle’s recording format.

This is separate from the Control Center tray-update fix, which is included with
the Desktop widgets component. Install both components for both corrections.

## Install and remove

Choose **Spectacle recording fix** in `python3 install-gui.py`, or run from the
extracted installer or repository root:

```sh
python3 tools/install-theme.py install --components capture-fix
python3 tools/install-theme.py uninstall --components capture-fix
```

The default command-line installation includes this component. The Global Theme
page installs its required theme assets; the recording fix has its own page.
Missing Spectacle or a KPipeWire version other than 6.8.3 produces an explicit
skip before dependencies are installed. Flatpak Spectacle is not supported.
The standalone widget archives include the Control Center fix but do not install
this native recording component; use the portable installer for it.

After installing or removing, **close Spectacle completely and reopen it from
the application menu**. There is no Plasma restart for this component alone.
Launching `/usr/bin/spectacle` directly still uses the system libraries.

Libraries are built on the destination computer and installed under
`$XDG_DATA_HOME/sequoia-eleven/spectacle-pacing` (normally `~/.local/share`). A
per-user desktop launcher and systemd service drop-in select them for Spectacle
only. Other applications, KWin, and PipeWire services retain their system
libraries. The wrapper verifies the installed Spectacle, KPipeWire, Qt and FFmpeg
files and its private libraries before loading them. Changes cause an automatic
fallback to the system libraries on the next launch. Reinstall this component to
rebuild after updates; unsupported KPipeWire versions remain on system libraries.

The uninstaller restores saved launcher and service configuration, and removes
only files tracked by this component. Locally edited managed files stop removal
unless `--force` is supplied. Alternate data prefixes/system roots do not change
the current user’s systemd configuration.

## Sources and validation

`vendor/kpipewire-6.8.3.tar.xz` contains the unmodified source from
[KDE KPipeWire](https://invent.kde.org/plasma/kpipewire), commit
`f30b39c53092673d136660c8deaf24d3935723eb` (v6.8.3), generated with `git archive`.
`source.json` records its SHA-256 and the patch SHA-256; both are checked before
building. Upstream license texts are in the archive’s `LICENSES` directory.
The source archive, patch and licenses are also installed alongside the private
libraries. No developer-machine binaries or SDKs are distributed.

`kpipewire-nanosecond-pacing.patch` includes `TestEncoder::testFramePacing`
regressions for 60 Hz, 30 Hz, 200 Hz input limited to 60 fps, fractional 59.94 fps,
duplicate timestamps and recovery after long gaps. With upstream test dependencies
installed, configure with `BUILD_TESTING=ON`, build `TestEncoder`, and run
`QT_QPA_PLATFORM=offscreen build/bin/TestEncoder testFramePacing`.

Run `python3 tools/verify-spectacle-pacing.py` for installer integration, ownership,
version guard and launcher checks without touching the active desktop.
