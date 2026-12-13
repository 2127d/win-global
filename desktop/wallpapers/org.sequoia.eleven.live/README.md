# Sequoia Eleven — Blue Hour

This is Sequoia Eleven's primary wallpaper. Matching light/dark stills for Image
wallpapers, Global Theme defaults, and login/lock screens are generated from this
scene with `python3 tools/wallpaper.py` and shipped as **Blue Hour (Still)**.

A native Plasma 6 live wallpaper made entirely from procedural gradients and live text. A cobalt-blue bloom expands and contracts behind glass “Sequoia Eleven” lettering. A light ice-blue base replaces plain white. Violet light drifts along the edges, with a flowing contour and a subtle refractive veil. The letters refract the same moving colors, with beveled edges and a traveling highlight.

No video, downloaded artwork, or background processes. One fragment shader paints the scene, using a cached glyph texture for the glass lettering. All motion shares a seamless two-minute cycle; the main blue bloom breathes every 15 seconds. A static fallback remains available with Qt's software renderer.

Choose **Blue Hour, Violet, Rose, Amber, Emerald, Teal, or Graphite**, then select
**Light** or **Dark** appearance. The settings preview shows the selected combination
before Apply. All fourteen combinations share the same animation and rendering
budget. Blue Hour in Light remains the default; existing color and motion settings
are preserved when upgrading.

Animation updates are capped at 30 per second, independently of the monitor's refresh rate, to leave more rendering headroom for desktop use and screen recording. Motion follows elapsed time, and pausing preserves the current frame. Screen recording can still add load when the recorder uses software video encoding.

## Install

From the repository root:

```sh
kpackagetool6 --type Plasma/Wallpaper --install desktop/wallpapers/org.sequoia.eleven.live
```

Use `--upgrade` for an existing installation. Right-click the desktop, choose **Desktop and Wallpaper**, then choose **Sequoia Eleven — Blue Hour** as the wallpaper type. The settings control color palette, light/dark appearance, animation, speed, color intensity, and the title.

After upgrading an active wallpaper, restart Plasma Shell once to load the new
QML and configuration schema. Switching wallpaper types may retain cached code.
The theme installer does this automatically unless `--skip-restart` is used.
For a standalone upgrade, close wallpaper settings and run:

```sh
systemctl --user restart plasma-plasmashell.service
```

The desktop and panels briefly reload; applications remain open. Subsequent
changes to colors and appearance take effect with Apply, without another restart.

To remove:

```sh
kpackagetool6 --type Plasma/Wallpaper --remove org.sequoia.eleven.live
```

## Build

`python3 tools/build-live-wallpaper.py` compiles the editable GLSL source with Qt 6's `qsb` and refreshes `dist/wallpapers/sequoia-eleven-live.tar.gz` and its checksum. The compiled shader is bundled, so installing the wallpaper does not require a compiler.

## Verify and preview

`python3 tools/verify-live-wallpaper.py` checks the blue pulse, seamless loop, title masking, pause/resume, configuration, and portrait/ultrawide rendering. Add `--video /path/to/preview.mp4` to render a 16-second motion preview with ffmpeg. The theme installer's Wallpaper component also installs this plugin as an additional selectable wallpaper type.

Add `--dark` to verify the dark palette and save `preview/blue-hour-dark-bloom.png`.
