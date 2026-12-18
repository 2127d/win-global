#!/usr/bin/env python3
"""Create one portable installer archive, excluding builds, SDKs and local state."""
import argparse
import hashlib
import io
from pathlib import Path
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
NAME = 'Sequoia-Eleven'
# Include sources for every option exposed by the GUI. Native plugins are built
# on the recipient's machine; development SDKs and prior builds are not portable.
PAYLOAD = (
    'install-gui.py', 'Install Sequoia Eleven.desktop', 'install.sh',
    'uninstall-gui.py', 'Uninstall Sequoia Eleven.desktop',
    'README.md', 'LICENSE', 'docs', 'desktop', 'widgets', 'tools',
    'themes/application-style', 'themes/color-schemes', 'themes/fonts',
    'themes/icons', 'themes/lockscreen', 'themes/login-screen',
    'themes/plasma', 'themes/wallpapers', 'themes/union',
    'apps/settings', 'apps/gwenview', 'apps/kcalc', 'apps/kweather', 'apps/qrca', 'apps/merkuro',
)
EXCLUDED = {'.git', '.staging', '__pycache__', '.gradle', 'CMakeFiles', 'CMakeCache.txt'}
# These source trees are bundled in the checkout. Also accept legacy development
# links when exporting, embedding their contents as real directories.
EMBEDDED_SOURCES = ('desktop/components/library', 'apps/qrca', 'apps/merkuro')
INTRO = '''SEQUOIA ELEVEN — INSTALLER

1. Extract this entire archive to a writable folder on a KDE Plasma 6 computer.
2. Open the extracted Sequoia-Eleven folder.
3. Run: python3 install-gui.py
   For an existing installation, select Repair installation on the distribution
   page. Check the suggested repairs and choose Repair selected. Items marked
   Review only are left in place.
   Or open "Install Sequoia Eleven.desktop" (KDE may ask you to trust the launcher).
4. Choose your distribution, then review Dependencies. Copy command gives you a
   terminal-ready package-manager command; Copy package list copies package names.
   Choose Global Theme, another component/app, or all components and apps. Commands
   use no machine-specific paths. Run them in your terminal, then Continue.
   Manual preparation is optional; each install still checks for missing packages.
   Next, walk through one page per component, starting with Global Theme.
   Each page explains what changes and offers Report bug,
   Install, and Skip. Install only that page, or Skip to leave it out.
   After a successful installation, Skip becomes Next. Failed pages can be
   retried or skipped without closing the installer. Save log includes all pages.
   Report bug opens a GitHub issue draft for you to review and submit.
   The installer downloads missing dependencies and builds native theme
   components for the destination system. Optional app makeovers have their own pages.
   Native desktop builds use CMake 3.24+ and rediscover compilers and libraries
   on every attempt, including when retrying a build from another distribution.
   Ubuntu/Debian install plasma-widgets-addons, which includes the dependency
   kdeplasma-addons-data; the data package alone does not supply the widgets.
   Global Theme automatically includes the components referenced by its presets.
   Their later pages are marked installed; skip Global Theme to choose each piece.
   Spectacle recording fix has its own page. It builds a private KPipeWire 6.8.3
   frame-pacing correction for Spectacle; other versions are skipped. Close and
   reopen Spectacle afterward. Library updates disable the fix until rebuilt.
   Remove it through the uninstaller. Hardware encoding still requires working
   drivers. See desktop/spectacle-pacing/README.md for scope and source details.
   Modal dimming has its own optional page. It builds a native
   KWin effect for Plasma 6.7+, with Weather integration for embedded dialogs.
   It requires administrator permission for its shared plugin.
   Remove it using the matching uninstaller checkbox.
   The Icons component keeps native and Flatpak GTK apps on default Adwaita
   icons (including GTK 3), while KDE uses Sequoia Tahoe. Automatic KDE-to-GTK
   appearance syncing is disabled; removing Icons restores the saved settings.
   Restart GTK apps after installation; log out/in if X11 keeps cached icons.
5. In System Settings > Colors & Themes > Global Theme, select Sequoia Eleven.
   Enable Desktop layout to recreate the included top bar and bottom dock.
   Leave it unchecked to preserve existing panels and desktop widgets.

Do not run the installer itself as root. It requests administrator permission
when needed. Keep the extracted folder to open Uninstall Sequoia Eleven.desktop later.
You can also run python3 uninstall-gui.py to choose components to remove.

The custom System Tray, Trash, animated task manager, layout widgets, Analog Clock
and adaptive grid test widget are included. The Digital Clock review package's
sources and standalone builder are included too. Native widgets are built for the destination machine. Pinned applications must be
installed separately. Folder Stack uses your own Downloads folder. Choose Appearance Hub (BETA) to install a separate
settings launcher alongside System Settings. The Settings makeover is optional.
On KWin 6.8.2–6.8.4 Global Theme includes Liquid Glass. Choose the Liquid Glass
page to upgrade just the glass plugins and light and dark panel artwork. Sign
out and back in to reload existing plugins. Appearance Hub keeps your tint and
opacity when you switch between Transparent and Liquid Glass.

Choose Sequoia Blue Hour live wallpaper or install Global Theme. Set the wallpaper
type to Sequoia Eleven — Blue Hour. Choose Blue Hour, Violet, Rose, Amber, Emerald,
Teal or Graphite in light or dark. The settings include a preview, speed,
intensity, animation and title visibility. Matching Blue Hour (Still) images
provide automatic light/dark switching for Global Themes and login/lock screens.
The installer restarts Plasma Shell to load updated wallpaper code; standalone
upgrades need one shell restart too.

This archive includes the theme, layout, installer and sources for the optional
Appearance Hub (BETA) and Settings/Gwenview/KCalc/Weather/QRCA makeovers. It excludes build caches, SDKs, screenshots, backups,
and Firefox projects.

The installer supports Arch, Fedora 45, Ubuntu and Debian when their releases
provide the required Plasma 6 development packages. Fedora 44 is no longer
supported. Optional app makeovers require the
matching application versions shown by the installer. Weather bundles its own
app and engine and accepts newer KWeather Flatpak versions. The login theme requires
Plasma Login Manager; it does not support SDDM.
Both the GUI and default command-line installation omit the login screen when
Plasma Login Manager is unavailable. Other components can still be installed.

See README.md and desktop/layouts/README.md for details.
'''


def include(member):
    relative = Path(member.name).relative_to(NAME)
    if (relative.match('apps/gwenview/*/lib/libjpeg-*/.clang-format')
            or relative.match('apps/*/*/android/build')):
        return None  # Vendored editor settings and generated Android build reports.
    if str(relative) == 'desktop/control-center/details/NativeMenus/libsequoiatraymenus.so':
        return None  # Built for the destination system by the tray installer.
    if any(part in EXCLUDED for part in relative.parts) or relative.suffix in ('.pyc', '.pyo'):
        return None
    if any(relative.is_relative_to(Path(entry)) and any(part.startswith('.build') or part == 'dist' for part in relative.parts)
           for entry in EMBEDDED_SOURCES):
        return None
    if member.issym():
        if str(relative) in EMBEDDED_SOURCES:
            return None  # Added below as a real source directory, not a local link.
        source = ROOT / relative
        target = source.resolve(strict=True)
        inside_embedded_source = any(
            relative.is_relative_to(Path(entry)) and target.is_relative_to((ROOT / entry).resolve(strict=True))
            for entry in EMBEDDED_SOURCES)
        if not inside_embedded_source and not any(target == ROOT / entry or target.is_relative_to(ROOT / entry) for entry in PAYLOAD):
            raise RuntimeError(f'Link points outside the installer payload: {relative}')
        if Path(member.linkname).is_absolute():
            raise RuntimeError(f'Nonportable absolute symlink: {relative}')
    member.uid = member.gid = 0
    member.uname = member.gname = ''
    member.pax_headers = {}
    return member


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=ROOT / 'dist/Sequoia-Eleven-Installer.tar.xz')
    args = parser.parse_args()
    output = args.output.resolve()
    if not output.name.endswith('.tar.xz'):
        parser.error('Output must end in .tar.xz')
    if any(output == ROOT / entry or output.is_relative_to(ROOT / entry) for entry in PAYLOAD):
        parser.error('Output must be outside the input files/directories')
    output.parent.mkdir(parents=True, exist_ok=True)
    for entry in PAYLOAD:
        if not (ROOT / entry).exists():
            raise RuntimeError(f'Missing installer source: {entry}')
    # A broken compatibility link would otherwise be filtered out and silently
    # omitted, leaving an archive that fails only on the recipient's machine.
    for entry in EMBEDDED_SOURCES:
        if not (ROOT / entry).is_dir():
            raise RuntimeError(f'Missing embedded installer source: {entry} -> {(ROOT / entry).resolve()}')
    if not (ROOT / 'desktop/components/library/CMakeLists.txt').is_file():
        raise RuntimeError('Missing embedded component library CMakeLists.txt; restore the complete sources before exporting.')
    with tempfile.TemporaryDirectory(prefix='.installer-export-', dir=output.parent) as temporary:
        incoming = Path(temporary) / output.name
        with tarfile.open(incoming, 'w:xz', preset=6, dereference=False) as archive:
            info = tarfile.TarInfo(NAME + '/START-HERE.txt')
            data = INTRO.encode()
            info.size = len(data)
            info.mode = 0o644
            archive.addfile(info, io.BytesIO(data))
            for entry in PAYLOAD:
                archive.add(ROOT / entry, arcname=NAME + '/' + entry, filter=include)
            for entry in EMBEDDED_SOURCES:
                if (ROOT / entry).is_symlink():
                    archive.add((ROOT / entry).resolve(strict=True), arcname=NAME + '/' + entry, filter=include)
        with tarfile.open(incoming, 'r:xz') as archive:
            members = archive.getmembers()
            count = sum(m.isfile() or m.issym() for m in members)
            unpacked = sum(m.size for m in members)
        incoming.replace(output)
    digest = hashlib.file_digest(output.open('rb'), 'sha256').hexdigest()
    output.with_name(output.name + '.sha256').write_text(digest + '  ' + output.name + '\n')
    print(f'Created {output}')
    print(f'{output.stat().st_size / 1024**2:.1f} MiB compressed; {unpacked / 1024**2:.1f} MiB file contents; '
          f'{count:,} files/links in one archive')


if __name__ == '__main__':
    main()
