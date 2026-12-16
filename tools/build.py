#!/usr/bin/env python3
"""Generate original, Qt-compatible nine-slice SVG assets and theme packages."""
from pathlib import Path
import json
import shutil
from typography import FONT_SETTINGS
from wallpaper import DEFAULT_WALLPAPER_ID, build_wallpaper
from task_progress import without_progress_endcaps

ROOT = Path(__file__).resolve().parents[1]
POPUP_RADIUS = json.loads((ROOT / 'desktop/components/popups/tokens.json').read_text())['panelRadius']
VERSION = "2.0.0"
PALETTES = {
    "light": dict(surface="#f2f3f5", raised="#ffffff", view="#ffffff", text="#24262b", muted="#666b75",
                  border="#cdd0d6", accent="#2463d4", hover="#e7ebf2", selected="#d5e2ff", track="#d6dce8",
                  panel="#f3f5fa", widget_active="#ffffff"),
    "dark": dict(surface="#252629", raised="#303135", view="#1e1f22", text="#f2f3f5", muted="#adb0b8",
                 border="#494b51", accent="#8db3ff", hover="#36383e", selected="#3b5279", track="#42454d",
                 panel="#202020", widget_active="#b0b0b0"),
}


class Svg:
    def __init__(self):
        self.parts = []
        self.row = 0
        self.extent = 0

    def hint(self, name, width=1, height=1):
        self.parts.append(f'<rect id="{name}" x="800" y="{len(self.parts)*3}" width="{width}" height="{height}" fill="#ff00ff"/>')

    def frame(self, prefix, fill, radius=8, border=None, opacity=1, margin=None, stroke=1, inset=0, border_opacity=1, panel=False):
        """Independent slices; no clipping, filters, or CSS unsupported by QtSvg."""
        ix, iy = inset if isinstance(inset, tuple) else (inset, inset)
        rx, ry, c, b = radius + ix, radius + iy, 32, stroke
        key = prefix + "-" if prefix else ""
        y0 = self.row * 100
        self.row += 1
        self.extent = max(self.extent, y0 + 2 * ry + c)

        def corner(depth):
            r = radius - depth
            if panel:
                # A wider sweep inside a 16px slice. Larger tiles overlap on
                # thin panels. Use the same contour for the inset blur mask.
                handle = round(r * 0.47, 3)
                curve = f'C {rx-handle} {iy+depth} {ix+depth} {ry-handle} {ix+depth} {ry}'
            else:
                curve = f'A {r} {r} 0 0 0 {ix+depth} {ry}'
            return f'M {rx} {iy+depth} {curve} L {rx} {ry} Z'

        outer, inner = corner(0), corner(b)
        positions = {
            "topleft": (0, 0, rx, ry, ""),
            "top": (rx, 0, c, ry, None),
            "topright": (rx+c, 0, rx, ry, f'translate({rx} 0) scale(-1 1)' if ix != iy else f'translate({rx} 0) rotate(90)'),
            "left": (0, ry, rx, c, None),
            "center": (rx, ry, c, c, None),
            "right": (rx+c, ry, rx, c, None),
            "bottomleft": (0, ry+c, rx, ry, f'translate(0 {ry}) scale(1 -1)' if ix != iy else f'translate(0 {ry}) rotate(-90)'),
            "bottom": (rx, ry+c, c, ry, None),
            "bottomright": (rx+c, ry+c, rx, ry, f'translate({rx} {ry}) rotate(180)'),
        }
        for pos, (x, y, w, h, transform) in positions.items():
            paint = fill[pos] if isinstance(fill, dict) else fill
            rim = border[pos] if isinstance(border, dict) else border
            # Invisible bounds make even empty/outline slices reliably measurable.
            content = f'<rect width="{w}" height="{h}" fill="#000" fill-opacity="0"/>'
            if transform is not None:
                shape = f'<path d="{outer}" fill="{paint}" fill-opacity="{opacity}"/>'
                if rim:
                    shape += f'<path d="{outer} {inner}" fill-rule="evenodd" fill="{rim}" fill-opacity="{border_opacity}"/>'
                content += f'<g transform="{transform}">{shape}</g>' if transform else shape
            else:
                fx, fy, fw, fh = {
                    "top": (0, iy, w, h-iy), "bottom": (0, 0, w, h-iy),
                    "left": (ix, 0, w-ix, h), "right": (0, 0, w-ix, h),
                    "center": (0, 0, w, h),
                }[pos]
                origin = f' x="{fx}" y="{fy}"' if inset else ''
                content += f'<rect{origin} width="{fw}" height="{fh}" fill="{paint}" fill-opacity="{opacity}"/>'
                if rim and pos != "center":
                    bx, by, bw, bh = {"top":(0,iy,w,b), "bottom":(0,h-iy-b,w,b),
                                      "left":(ix,0,b,h), "right":(w-ix-b,0,b,h)}[pos]
                    content += f'<rect x="{bx}" y="{by}" width="{bw}" height="{bh}" fill="{rim}" fill-opacity="{border_opacity}"/>'
            self.parts.append(f'<g id="{key}{pos}" transform="translate({x} {y+y0})">{content}</g>')
        if margin is not None:
            for direction in ("top", "bottom", "left", "right"):
                self.hint(f'{key}hint-{direction}-margin', margin, margin)

    def shadow(self, radius, strength=1):
        # A hollow shadow stays outside the surface, so translucent widgets do
        # not reveal a dark rectangular band around the transparent center tile.
        spread = 12
        r = radius + spread
        # Use the same opacity at each distance from the surface for both the
        # straight edges and rounded corners, avoiding seams at tile boundaries.
        profile = [(0, 0.14), (3, 0.09), (6, 0.045), (9, 0.015), (spread, 0)]
        def stop(offset, opacity):
            return f'<stop offset="{offset:.8f}" stop-color="#091326" stop-opacity="{round(opacity * strength, 4)}"/>'
        edge_stops = ''.join(stop((spread-distance)/r, opacity)
                             for distance, opacity in reversed(profile))
        edge_stops += stop(spread/r, 0) + stop(1, 0)
        corner_stops = stop(0, 0) + stop(radius/r, 0)
        corner_stops += ''.join(stop((radius+distance)/r, opacity)
                               for distance, opacity in profile)
        self.parts.append(f'''<defs>
          <linearGradient id="shade" x1="0" y1="0" x2="0" y2="1" gradientUnits="objectBoundingBox">
            {edge_stops}
          </linearGradient>
          <radialGradient id="cornerShade" cx="1" cy="1" r="1">
            {corner_stops}
          </radialGradient></defs>''')
        y = self.row * 100
        self.row += 1
        self.extent = max(self.extent, y + 2 * r + 32)
        for name, x, yy, w, h, transform in [
            ("topleft",0,0,r,r,""), ("topright",r+32,0,r,r,f'translate({r} 0) rotate(90)'),
            ("bottomleft",0,r+32,r,r,f'translate(0 {r}) rotate(-90)'),
            ("bottomright",r+32,r+32,r,r,f'translate({r} {r}) rotate(180)'),
            ("top",r,0,32,r,""), ("bottom",r,r+32,32,r,f'translate(32 {r}) rotate(180)'),
            ("left",0,r,r,32,f'translate(0 32) rotate(-90)'),
            ("right",r+32,r,r,32,f'translate({r} 0) rotate(90)'),
        ]:
            corner = "left" in name or "right" in name
            corner = corner and name not in ("left", "right")
            sw, sh = (r,r) if corner else (32,r)
            self.parts.append(f'<g id="shadow-{name}" transform="translate({x} {y+yy})"><g transform="{transform}"><rect width="{sw}" height="{sh}" fill="url(#{"cornerShade" if corner else "shade"})"/></g></g>')
        self.parts.append(f'<rect id="shadow-center" x="{r}" y="{y+r}" width="32" height="32" fill="#091326" fill-opacity="0"/>')
        for d in ("top", "bottom", "left", "right"):
            self.hint(f'shadow-hint-{d}-margin',spread,spread)
            self.hint(f'shadow-hint-{d}-inset',spread,spread)

    def save(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        self.hint("hint-stretch-borders")
        height = max(100, self.row * 100, self.extent)
        path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="900" height="{height}" viewBox="0 0 900 {height}">\n' + '\n'.join(self.parts) + '\n</svg>\n')


def colors(p, name, material=None):
    def rgb(h):
        return ','.join(str(int(h[i:i+2],16)) for i in (1,3,5))
    sections = []
    for role in ["Window", "View", "Button", "Selection", "Tooltip", "Complementary", "Header"]:
        bg = p["accent"] if role == "Selection" else p["raised"] if role == "Button" else p["surface"]
        fg = ("#ffffff" if "Light" in name.split() else "#15213a") if role == "Selection" else p["text"]
        values = dict(BackgroundNormal=bg, BackgroundAlternate=p["hover"], ForegroundNormal=fg,
                      ForegroundInactive=p["muted"], ForegroundActive=p["accent"], ForegroundLink=p["accent"],
                      ForegroundVisited="#a17cce", ForegroundNegative="#d34a58", ForegroundNeutral="#ba770e",
                      ForegroundPositive="#25805d", DecorationFocus=p["accent"], DecorationHover=p["accent"])
        if role == 'Complementary':
            values.update(BackgroundNormal='#252629',BackgroundAlternate='#303135',ForegroundNormal='#f2f3f5',ForegroundInactive='#adb0b8')
        # Only the canvas/chrome backing is glass; content views are solid islands.
        alpha = 184 if role in ('Window', 'Header') else 255
        sections.append(f'[Colors:{role}]\n'+'\n'.join(
            f'{k}={rgb(v)}' + (f',{alpha}' if material == 'transparent' and k.startswith('Background') and alpha < 255 else '')
            for k,v in values.items()))
    sections.extend([f'[General]\nName={name}\nColorScheme={name.replace(" ", "")}\nshadeSortColumn=true',
                     '[KDE]\ncontrast=4\nframeContrast=0',
                     '[ColorEffects:Inactive]\nEnable=false\nChangeSelectionColor=true',
                     '[ColorEffects:Disabled]\nColor=112,115,122\nColorAmount=0\nColorEffect=0\nContrastAmount=0.55\nContrastEffect=1\nIntensityAmount=0\nIntensityEffect=0',
                     '[WM]\n'+ '\n'.join(f'{k}={rgb(v)}' + (',184' if material == 'transparent' and k.endswith('Background') else '') for k,v in dict(activeBackground=p["surface"], activeForeground=p["text"], inactiveBackground=p["surface"], inactiveForeground=p["muted"]).items())])
    return '\n\n'.join(sections)+'\n'


def build_tabbar(base, p, widget_alpha):
    s = Svg()
    s.parts.append(f'''<style id="current-color-scheme" type="text/css">
.ColorScheme-Highlight {{ color: {p['accent']}; }}
</style>''')
    for direction in ('north', 'south', 'east', 'west'):
        prefix = f'{direction}-active-tab'
        # Keep the native frame geometry and hit areas, but paint only a 3px
        # underline, inset 6px horizontally and 3px from the bottom edge.
        start = len(s.parts)
        s.frame(prefix, '#000000', radius=6, opacity=0, margin=6)
        for index in range(start, len(s.parts)):
            if f'id="{prefix}-bottom"' in s.parts[index]:
                s.parts[index] = s.parts[index].replace('</g>',
                    '<rect width="32" height="3" class="ColorScheme-Highlight" fill="currentColor"/></g>')
    # The stock launcher has its own compact square feedback in the shell.
    s.frame('sequoia-launcher', p['widget_active'], 7, opacity=widget_alpha,
            margin=6, inset=4)
    s.save(base / 'widgets/tabbar.svg')


def surface_paints(svg, key, radius, tint, alpha, dark, glass):
    """One soft shoulder and a directional hairline, continuous across KSvg tiles."""
    # The edge fades into a constant center, so stretching a panel in either
    # direction cannot stretch the lighting. Corners rotate with Svg.frame.
    def stops(colors):
        return ''.join(f'<stop offset="{at}" stop-color="{color}" stop-opacity="{a}"/>'
                       for at, color, a in colors)

    def gradient(name, axis, colors, radial=False):
        tag = 'radialGradient' if radial else 'linearGradient'
        svg.parts.append(f'<defs><{tag} id="{key}-{name}" {axis}>{stops(colors)}</{tag}></defs>')
        return f'url(#{key}-{name})'

    solid = alpha == 1
    light = '#d0dff5' if dark else '#ffffff'
    rim = (0.34, 0.23, 0.17) if dark else (0.36, 0.28, 0.21)
    if solid:
        rim = (0.10, 0.07, 0.04) if dark else (0.85, 0.60, 0.36)
    top, side, bottom = rim
    # Gradually cool the last few pixels. Keep opaque fallbacks fully opaque.
    edge = ('#354154' if dark else '#ffffff') if not solid else ('#292c31' if dark else '#fafbfe')
    lift = (0.09 if glass else 0.055) if not solid else 0
    profile = [(0, tint, alpha), (round(1-6/radius, 4), tint, alpha),
               (round(1-2/radius, 4), tint, min(1, round(alpha+lift*0.35, 4))),
               (1, edge, min(1, round(alpha+lift, 4)))]
    corner = gradient('curve', 'cx="1" cy="1" r="1"', profile, True)
    paint = {'center': gradient('center', 'x2="1" y2="0"', [(0, tint, alpha), (1, tint, alpha)])}
    border = {'center': None}
    for pos, axis, strength in [
            ('top', 'x1="0" y1="1" x2="0" y2="0"', top),
            ('right', 'x1="0" y1="0" x2="1" y2="0"', side),
            ('bottom', 'x1="0" y1="0" x2="0" y2="1"', bottom),
            ('left', 'x1="1" y1="0" x2="0" y2="0"', side)]:
        paint[pos] = gradient(pos, axis, profile)
        border[pos] = gradient(pos+'-rim', axis, [(0, light, strength), (1, light, strength)])
    for pos, a, b in [('topleft', side, top), ('topright', top, side),
                      ('bottomright', side, bottom), ('bottomleft', bottom, side)]:
        paint[pos] = corner
        border[pos] = gradient(pos+'-rim', 'x1="0" y1="1" x2="1" y2="0"',
                               [(0, light, a), (1, light, b)])
    return paint, border


def build_glass_highlights(base, dark):
    # Plasma MenuItem and ItemDelegate use different FrameSvg prefixes.
    # Only the Liquid Glass desktop themes receive these assets.
    for name, states in [('viewitem', ('hover', 'selected', 'selected+hover')),
                         ('listitem', ('hover', 'pressed'))]:
        svg = Svg()
        svg.frame('normal', '#000000', 13, opacity=0, margin=6)
        for state in states:
            opacity = (0.28 if dark else 0.33) + (0 if state == 'hover' else 0.10)
            paint, rim = surface_paints(svg, state.replace('+', '-'), 13,
                                        '#121d32' if dark else '#fafbff', opacity, dark, True)
            svg.frame(state, paint, 13, rim, margin=6)
        svg.save(base / 'widgets' / (name + '.svg'))


def build_surfaces(base, mode, glass=False):
    dark = mode == 'dark'
    p = PALETTES[mode]
    if glass:
        build_glass_highlights(base, dark)
    for folder in ('', 'translucent', 'opaque', 'solid'):
        solid = folder in ('opaque', 'solid')
        for file, radius, margin in [('widgets/panel-background', 16, 6),
                                     ('dialogs/background', POPUP_RADIUS, 12),
                                     ('widgets/background', POPUP_RADIUS, 12),
                                     ('widgets/tooltip', 14, 8)]:
            s = Svg()
            panel = file == 'widgets/panel-background'
            tint = '#111b2b' if dark else '#f3f8ff'
            if solid:
                tint, alpha = p['panel' if panel else 'surface'], 1
            elif panel:
                alpha = (0.35 if dark else 0.15) if glass else (0.40 if dark else 0.18)
            else:
                # Text-bearing surfaces need more contrast than launcher icons.
                alpha = (0.53 if dark else 0.51) if glass else (0.66 if dark else 0.64)
                if file == 'widgets/tooltip':
                    alpha = round(alpha + 0.1, 2)
            paint, rim = surface_paints(s, 'surface', radius, tint, alpha, dark, glass)
            s.frame('', paint, radius, rim, margin=margin, panel=panel)
            if panel:
                s.frame('mask', '#000000', radius-1, inset=1, panel=True)
                s.frame('thick', paint, radius, rim, margin=10, panel=True)
            else:
                s.frame('mask', '#000000', radius)
            if file == 'widgets/background' and not solid:
                # BasicAppletContainer only blurs wallpaper with this prefix.
                paint, rim = surface_paints(s, 'frost', radius, tint, 0.44 if dark else 0.34, dark, glass)
                s.frame('blurred', paint, radius, rim, margin=margin)
                s.frame('blurred-mask', '#ffffff', radius)
            s.shadow(18 if panel else radius, strength=0.64 if panel else 0.85)
            s.save(base/folder/(file+'.svg'))


def build_theme(mode,p):
    slug = f'sequoia-eleven-{mode}'
    base = ROOT / 'themes/plasma/desktoptheme' / slug
    base.mkdir(parents=True, exist_ok=True)
    (base/'LICENSE').write_text((ROOT/'LICENSE').read_text())
    name = f'Sequoia Eleven {mode.title()}'
    (base/'metadata.json').write_text(json.dumps({'KPlugin': {'Id':slug,'Name':name,
        'Description':'Frosted, softly rounded surfaces with crisp blue focus and selection.',
        'Version':VERSION,'License':'MIT','Authors':[{'Name':'Sequoia Eleven contributors'}]},
        'X-Plasma-API':'5.0'},indent=2)+'\n')
    (base/'plasmarc').write_text('[Settings]\nFallbackTheme=default\n\n[BlurBehindEffect]\nenabled=true\n\n[ContrastEffect]\nenabled=false\n\n[AdaptiveTransparency]\nenabled=true\n')
    scheme = colors(p,name)
    # A theme-local palette overrides the account accent in KSvg controls.
    # Keep named application color schemes, but let Plasma use kdeglobals.
    (base/'colors').unlink(missing_ok=True)
    (ROOT/'themes/color-schemes').mkdir(exist_ok=True)
    (ROOT/'themes/color-schemes'/f'SequoiaEleven{mode.title()}.colors').write_text(scheme)
    build_surfaces(base, mode)
    from toggle_assets import build_switch
    build_switch(base, p, Svg)
    # Plasma uses Breeze assets for controls not explicitly overridden here.
    widget_alpha = 0.45 if mode == 'light' else 0.18
    files = {
      'button': [('normal','raised','border',1),('hover','widget_active',None,widget_alpha),
                 ('pressed','widget_active',None,widget_alpha),
                 ('focus','surface','accent',0),('toolbutton-hover','widget_active',None,widget_alpha),
                 ('toolbutton-pressed','widget_active',None,widget_alpha),('toolbutton-focus','surface','accent',0)],
      'lineedit': [('base','raised','border',1),('hover','surface','accent',0),
                   ('focus','surface','accent',0),('focusframe','surface','accent',0)],
      'pager': [('normal','raised','border',0.45),('hover','hover','border',1),('active','selected','accent',1)],
    }
    for file,states in files.items():
        s=Svg()
        for state,color,border,alpha in states:
            # Plasma expands line-edit overlays by their frame margins. Only
            # the base needs text padding; outlines must follow its border.
            s.frame(state,p[color],7,p[border] if border else None,alpha,6,
                    stroke=2 if 'focus' in state else 1)
            if file == 'lineedit' and state != 'base':
                s.hint(f'{state}-hint-no-border-padding')
        if file=='lineedit': s.hint('hint-focus-over-base')
        s.save(base/'widgets'/f'{file}.svg')
    from menu_highlight_assets import build_viewitem
    build_viewitem(base, p, Svg)
    build_tabbar(base, p, widget_alpha)
    s=Svg()
    # Pinned launchers have no running window and use the unprefixed frame.
    s.frame('',p['surface'],7,opacity=0,margin=5,inset=4)
    running = '#b8c1cf'
    running_alpha = 0.5 if mode == 'light' else 0.25
    task_states = [
        ('normal',running,running_alpha),
        ('minimized',running,running_alpha),
        ('focus',p['accent'],0.38),
        ('hover',running,running_alpha+0.12),
        ('normal-hover',running,running_alpha+0.12),
        ('minimized-hover',running,running_alpha+0.12),
        ('focus-hover',p['accent'],0.48),
        ('launcher-hover',running,0.15),
        ('attention',p['accent'],0.5),
        ('attention-hover',p['accent'],0.6),
        ('progress',p['accent'],0.3),
    ]
    for direction in ['', 'north-', 'south-', 'west-', 'east-']:
        for state,color,alpha in task_states:
            # Keep task layout margins stable; transparent edges shrink the painted
            # background even when Plasma stretches its frame to the panel height.
            s.frame(direction+state,color,7,opacity=alpha,margin=5,inset=4)
    s.save(base/'widgets/tasks.svg')
    tasks = base/'widgets/tasks.svg'
    tasks.write_text(without_progress_endcaps(tasks.read_text()))


def main():
    wallpaper = build_wallpaper()
    for mode,p in PALETTES.items():
        build_theme(mode,p)
        package = ROOT/'themes/plasma/look-and-feel'/f'org.sequoia.eleven.{mode}'
        (package/'contents').mkdir(parents=True,exist_ok=True)
        (package/'contents/splash').mkdir(exist_ok=True)
        splash = (ROOT/'themes/plasma/Splash.qml').read_text()
        if mode == 'light':
            for old,new in [('#202124','#f2f3f5'),('#f1f3f7','#24262b'),('#34373e','#d7dae1'),('#9ebfff','#5085de')]:
                splash = splash.replace(old,new)
        (package/'contents/splash/Splash.qml').write_text(splash)
        preview = ROOT/'preview'/f'{mode}.png'
        if preview.exists():
            (package/'contents/previews').mkdir(exist_ok=True)
            shutil.copy2(preview,package/'contents/previews/preview.png')
        (package/'metadata.json').write_text(json.dumps({
            'KPackageStructure':'Plasma/LookAndFeel',
            'KPlugin':{'Id':f'org.sequoia.eleven.{mode}','Name':f'Sequoia Eleven {mode.title()}',
                       'Description':'Coordinated Sequoia Eleven desktop, application style, colors, and window decoration.',
                       'Version':VERSION,'License':'MIT'},
            'X-Plasma-APIVersion':'2'},indent=2)+'\n')
        (package/'contents/defaults').write_text(f'''[kdeglobals][KDE]
widgetStyle=SequoiaEleven

[kdeglobals][Icons]
Theme=SequoiaTahoe-{mode}

[kdeglobals][General]
ColorScheme=SequoiaEleven{mode.title()}
{chr(10).join(f'{key}={value}' for key, value in FONT_SETTINGS['General'].items())}

[kdeglobals][WM]
activeFont={FONT_SETTINGS['WM']['activeFont']}

[plasmarc][Theme]
name=sequoia-eleven-{mode}

[Wallpaper]
Image={DEFAULT_WALLPAPER_ID}

[kwinrc][org.kde.kdecoration2]
library=org.kde.sequoiaeleven
ButtonsOnLeft=XIA
ButtonsOnRight=
BorderSize=None

[ksplashrc][KSplash]
Engine=KSplashQML
Theme=org.sequoia.eleven.{mode}
''')
    # Keep the original theme IDs for existing installations, and offer explicit
    # material choices as coordinated Global Themes and color schemes.
    for mode, palette in PALETTES.items():
        original = ROOT/'themes/plasma/look-and-feel'/f'org.sequoia.eleven.{mode}'
        for material in ('solid', 'transparent'):
            scheme_id = f'SequoiaEleven{mode.title()}{material.title()}'
            name = f'Sequoia Eleven {mode.title()} {material.title()}'
            (ROOT/'themes/color-schemes'/f'{scheme_id}.colors').write_text(colors(palette, name, material))
            package = original.with_name(f'{original.name}.{material}')
            shutil.copytree(original, package, dirs_exist_ok=True)
            metadata = json.loads((package/'metadata.json').read_text())
            metadata['KPlugin'].update(Id=package.name, Name=name,
                Description=f'{material.title()} application backgrounds with matching window decoration.')
            (package/'metadata.json').write_text(json.dumps(metadata, indent=2)+'\n')
            defaults = (original/'contents/defaults').read_text()
            defaults = defaults.replace(f'ColorScheme=SequoiaEleven{mode.title()}', f'ColorScheme={scheme_id}')
            defaults = defaults.replace('library=org.kde.sequoiaeleven', f'library=org.kde.sequoiaeleven.{material}')
            # Desktop panels remain translucent with either application material.
            defaults += '\n[kwinrc][Plugins]\nblurEnabled=true\nsequoia_liquid_glass_v6Enabled=false\n'
            (package/'contents/defaults').write_text(defaults)
    from glass_global_themes import build as build_glass_palettes
    build_glass_palettes(ROOT)
    # The portable installer is the supported source distribution. Do not
    # recreate the obsolete source tarball containing preview captures.
    from dist_packages import assets
    assets()
    print('Built light and dark styles, matching color schemes, adaptive wallpaper, and installation archives.')


if __name__=='__main__': main()
