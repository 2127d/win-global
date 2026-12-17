#!/usr/bin/env python3
"""Execute a reviewed GUI selection using the existing reversible installers."""
import argparse
from pathlib import Path
import subprocess
import sys

import spectacle_pacing

from installer_platform import (APPS, APP_INSTALLERS, COMPONENTS, DISTROS, app_problem,
                                install_dependencies, login_available, packages_for, resolve_components, run)

ROOT = Path(__file__).resolve().parents[1]

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--distro', required=True, choices=DISTROS)
    parser.add_argument('--components', nargs='*', choices=COMPONENTS, default=[])
    parser.add_argument('--apps', nargs='*', choices=APPS, default=[])
    parser.add_argument('--repair', action='store_true', help='Recheck and repair only the selected installed items.')
    parser.add_argument('--plan', action='store_true')
    args = parser.parse_args()
    if not args.components and not args.apps:
        parser.error('Select at least one theme component or app makeover.')
    if args.repair:
        from repair import verify_selection
        verify_selection(args.apps + args.components)
    args.components = resolve_components(args.components)
    restart = bool(set(args.components) - {'capture-fix'} or (not args.repair and set(args.apps) - {'appearance-hub'}))
    if args.plan:
        print('Distribution:', DISTROS[args.distro])
        print('Components:', ', '.join(args.components) or 'None')
        print('App makeovers:', ', '.join(args.apps) or 'None')
        print('Dependencies:', ' '.join(packages_for(args.distro, args.components, args.apps)) or 'None')
        print('Final step: ' + ('Restart Plasma shell' if restart else
                               'Reopen Spectacle' if args.components else 'Reopen repaired apps' if args.repair else 'Open Appearance Hub (BETA)'))
        return
    # Reject incompatible forks before any packages or theme files are changed.
    if 'liquid-glass' in args.components:
        from liquid_glass import require_supported
        require_supported()
    if 'login' in args.components and not login_available():
        raise RuntimeError('The login theme requires Plasma Login Manager. Deselect the login screen on systems using SDDM.')
    for app in args.apps:
        problem = app_problem(app)
        if problem:
            raise RuntimeError(problem)
    if 'capture-fix' in args.components and not spectacle_pacing.applicable():
        args.components.remove('capture-fix')
        if not args.components and not args.apps:
            return
    print('STEP: Installing dependencies', flush=True)
    install_dependencies(args.distro, args.components, args.apps)
    for app in args.apps:
        problem = app_problem(app)
        if problem:
            raise RuntimeError(problem)
    if args.components:
        print('STEP: Building and installing theme components', flush=True)
        run([sys.executable, '-u', str(ROOT / 'tools/install-theme.py'), 'install',
             '--skip-deps', '--skip-restart', *(['--protect-edits'] if args.repair else []), '--distro', args.distro, '--components', *args.components])
        print('COMPLETED: Selected theme components', flush=True)
    for app in args.apps:
        print('STEP: Installing ' + APPS[app][0], flush=True)
        script = APP_INSTALLERS[app]
        run([sys.executable, '-u', str(ROOT / 'tools' / script)])
        print('COMPLETED: ' + APPS[app][0], flush=True)
    if args.repair:
        print('STEP: Verifying repaired files', flush=True)
        verify_selection(args.apps + args.components, after=True)
        print('COMPLETED: Repair verified', flush=True)
    if restart:
        print('STEP: Restarting Plasma shell', flush=True)
        run(['systemctl', '--user', 'restart', 'plasma-plasmashell.service'])
        print('COMPLETED: Plasma shell restarted', flush=True)

if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, subprocess.SubprocessError) as error:
        sys.exit(f'Installation stopped: {error}')
