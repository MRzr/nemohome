#!/usr/bin/env python3
"""Draws the app icon: the Nemo of the scenes in front of his house, all made of 3D glass.

    python3 tools/make_icon.py OUT_DIR

writes AppIcon-1024.svg (day), AppIcon-dark-1024.svg (night) and AppIcon-tinted-1024.svg
(greyscale). tools/scenes/icon.js turns them into the PNGs of the asset catalogue.
"""
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent / "scenes"))
import scenes as S

COLOURS = dict(
    den=dict(sky=[(0, "#3f9fe0"), (.5, "#8fd0f0"), (.78, "#fdebc8")], back="#8ccbb0", hill="#5fb47a",
             sea=[(0, "#5fd0e2"), (1, "#0f6f96")], wall=("#ffffff", .86, "#fff4e4", .62),
             roof=("#ff8a70", .92, "#d8452f", .82), glass="#57b4ea", glow="#fffbe0", shadow="#0b3a5c"),
    noc=dict(sky=[(0, "#0c0e33"), (.5, "#27307a"), (.8, "#5a63b4")], back="#35397a", hill="#2a3370",
             sea=[(0, "#5468c4"), (1, "#121a52")], wall=("#d9d6ff", .46, "#8f90d8", .28),
             roof=("#c76a8e", .9, "#6d2f58", .85), glass="#ffd777", glow="#fbf0c4", shadow="#050720"),
)
HOUSE = "M262 388V700q0 44 44 44H718q44 0 44-44V388z"
ROOF = "M484 108q28-24 56 0L846 352q20 18 10 38t-36 20H204q-26 0-36-20t10-38z"
CHIMNEY = "M292 138h62q16 0 16 16v150H276V154q0-16 16-16z"


def bevel(name, blur, scale, light, shade):
    """A rounded 3D edge: light from the upper left, a darker lower right, both kept inside the shape."""
    return f'''<filter id="{name}" x="-15%" y="-15%" width="130%" height="130%" color-interpolation-filters="sRGB">
<feGaussianBlur in="SourceAlpha" stdDeviation="{blur}" result="b"/>
<feSpecularLighting in="b" surfaceScale="{scale}" specularConstant="1.05" specularExponent="26" lighting-color="#ffffff" result="s"><feDistantLight azimuth="235" elevation="48"/></feSpecularLighting>
<feComponentTransfer in="s" result="s1"><feFuncA type="linear" slope="{light*2:.2f}" intercept="{-light*.9:.2f}"/></feComponentTransfer>
<feGaussianBlur in="s1" stdDeviation="{blur*.3:.1f}" result="s3"/><feComposite in="s3" in2="SourceAlpha" operator="in" result="s2"/>
<feOffset in="b" dx="{-blur*.9}" dy="{-blur*1.3}" result="o"/><feComposite in="SourceAlpha" in2="o" operator="out" result="e"/>
<feFlood flood-color="#3a1030" flood-opacity="{shade}"/><feComposite in2="e" operator="in" result="d"/><feGaussianBlur in="d" stdDeviation="{blur*.45}" result="d1"/><feComposite in="d1" in2="SourceAlpha" operator="in" result="d2"/>
<feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="d2"/><feMergeNode in="s2"/></feMerge></filter>'''


def glass_fish(t):
    """The fish of the scenes without its ink outlines, which a glass body doesn't have."""
    f = S.fish(t)
    dk = re.search(r'stroke="(#\w+)" stroke-width="2\.600"', f).group(1)
    f = re.sub(rf'<path d="[^"]*" fill="none" stroke="{dk}"[^>]*opacity="[^"]*"/>', "", f)
    f = f.replace(f'stroke="{dk}" stroke-width="2.600"', 'stroke="#b9481c" stroke-opacity=".35" stroke-width="2"')
    return f


def rim(d, w, o):
    return f'<path d="{d}" fill="none" stroke="url(#rim)" stroke-width="{w}" opacity="{o}"/>'


def icon(t):
    c = COLOURS[t]
    night = t == "noc"
    sky, d1 = S.grad(*c["sky"])
    sea, d2 = S.grad(*c["sea"])
    wave = lambda y, h: f"M-20 {y}q66-{h} 132 0t132 0 132 0 132 0 132 0 132 0 132 0 132 0V1044H-20z"
    front, behind = wave(846, 36), wave(744, 26)
    w1, o1, w2, o2 = c["wall"]
    r1, p1, r2, p2 = c["roof"]
    lin = lambda i, a, oa, b, ob: (f'<linearGradient id="{i}" x1="0" y1="0" x2=".35" y2="1"><stop offset="0" stop-color="{a}" stop-opacity="{oa}"/>'
                                   f'<stop offset="1" stop-color="{b}" stop-opacity="{ob}"/></linearGradient>')
    defs = f'''<defs>{d1}{d2}{lin("wall", w1, o1, w2, o2)}{lin("roof", r1, p1, r2, p2)}
<linearGradient id="rim" x1="0" y1="0" x2=".6" y2="1"><stop offset="0" stop-color="#fff"/><stop offset=".45" stop-color="#fff" stop-opacity=".25"/><stop offset="1" stop-color="#fff" stop-opacity=".8"/></linearGradient>
<linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".75"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
{bevel("bevel", 9, 9, .8, .22)}{bevel("puffy", 17, 17, .75, .42)}
<filter id="frost" x="-5%" y="-5%" width="110%" height="110%"><feGaussianBlur stdDeviation="16"/></filter>
<filter id="soft" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="20"/></filter>
<filter id="haze"><feGaussianBlur stdDeviation="5"/></filter>
<clipPath id="inHouse"><path d="{HOUSE}"/><path d="{ROOF}"/></clipPath><clipPath id="inSea"><path d="{front}"/></clipPath></defs>'''
    # Background, a little out of focus so that the glass in front of it reads as depth
    bg = f'<rect width="1024" height="1024" fill="url(#{sky})"/>'
    if night:
        bg += "".join(f'<circle cx="{a}" cy="{b}" r="{r}" fill="#fff4d8"/>' for a, b, r in
                      [(110, 330, 7), (205, 120, 9), (64, 190, 6), (690, 84, 7), (400, 76, 6), (945, 395, 6)])
        bg += S.glow(872, 164, 210, c["glow"], .55) + f'<circle cx="872" cy="164" r="68" fill="{c["glow"]}" filter="url(#bevel)"/>'
        bg += S.glow(512, 480, 470, "#ffcf70", .45)
    else:
        bg += S.glow(512, 420, 600, c["glow"], .9)
    bg += (f'<g filter="url(#haze)"><path d="M-20 610C150 500 300 540 440 580S800 500 1044 570V860H-20z" fill="{c["back"]}"/>'
           f'<path d="M-20 700C250 630 760 630 1044 700V900H-20z" fill="{c["hill"]}"/></g>')
    pane = lambda d: (f'<path d="{d}" fill="{c["glass"]}" fill-opacity="{.95 if night else .85}" filter="url(#bevel)"/>' + rim(d, 6, .9))
    win = lambda a: pane(f"M{a+20} 440h56q20 0 20 20v56q0 20-20 20h-56q-20 0-20-20v-56q0-20 20-20z")
    house = f'''<path d="{ROOF}{HOUSE}" transform="translate(10 26)" fill="{c["shadow"]}" opacity=".38" filter="url(#soft)"/>
<path d="{CHIMNEY}" fill="url(#roof)" filter="url(#bevel)"/>{rim(CHIMNEY, 5, .7)}
<g clip-path="url(#inHouse)"><use href="#bg" filter="url(#frost)"/></g>
<path d="{HOUSE}" fill="url(#wall)" filter="url(#bevel)"/>{rim(HOUSE, 7, .95)}
<path d="{ROOF}" transform="translate(0 14)" fill="{c["shadow"]}" opacity=".22" filter="url(#haze)"/>
<path d="{ROOF}" fill="url(#roof)" filter="url(#bevel)"/>{rim(ROOF, 7, .9)}
<path d="M496 138q16-13 32 0L700 276Q512 236 324 276z" fill="url(#gloss)" opacity=".5"/>
{pane("M512 226a50 50 0 1 0 .1 0z")}{win(292)}{win(636)}'''
    place = "translate(82 452) scale(4.25) rotate(-3 100 62)"
    nemo = f'''<g transform="translate(6 30)"><path d="{S.BODY}" transform="{place}" fill="{c["shadow"]}" opacity=".45" filter="url(#soft)"/></g>
<g filter="url(#puffy)"><g transform="{place}">{glass_fish(t)}</g></g>
<g transform="{place}"><path d="M44 31C62 21 104 20 128 34 104 30 66 31 46 41 40 42 39 35 44 31z" fill="#fff" opacity=".62"/><ellipse cx="25" cy="39" rx="5" ry="2.600" transform="rotate(-42 25 39)" fill="#fff" opacity=".7"/></g>'''
    water = f'<path d="{behind}" fill="{S.lt(c["sea"][0][1], .2)}" opacity=".8" filter="url(#bevel)"/>'
    bubbles = "".join(f'<circle cx="{a}" cy="{b}" r="{r}" fill="#fff" fill-opacity=".22" stroke="url(#rim)" stroke-width="5"/>'
                      f'<circle cx="{a-r*.35:.0f}" cy="{b-r*.38:.0f}" r="{r*.2:.1f}" fill="#fff"/>' for a, b, r in [(92, 560, 34), (150, 470, 20), (84, 418, 12)])
    sheet = f'''<g clip-path="url(#inSea)"><use href="#all" filter="url(#haze)"/></g>
<path d="{front}" fill="url(#{sea})" opacity=".56" filter="url(#bevel)"/><path d="{front.split("V")[0]}" fill="none" stroke="#fff" stroke-width="8" opacity=".85"/>
<path d="M110 934q60-16 130 0M770 930q60-16 130 0M420 964q90-18 180 0" fill="none" stroke="#fff" stroke-width="13" stroke-linecap="round" opacity=".45"/>'''
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">{defs}'
            f'<g id="all"><g id="bg">{bg}</g>{house}{water}{nemo}{bubbles}</g>{sheet}</svg>')


if __name__ == "__main__":
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    day, night = icon("den"), icon("noc")
    (out / "AppIcon-1024.svg").write_text(day)
    (out / "AppIcon-dark-1024.svg").write_text(night)
    (out / "AppIcon-tinted-1024.svg").write_text(night.replace("<svg ", '<svg style="filter:grayscale(1) contrast(1.2)" ', 1))
