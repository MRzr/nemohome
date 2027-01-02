#!/usr/bin/env python3
"""Draws the app icon in the style of the scenes: Nemo in front of his little house.

    python3 tools/make_icon.py OUT_DIR

writes AppIcon-1024.svg (day), AppIcon-dark-1024.svg (night) and AppIcon-tinted-1024.svg
(greyscale). tools/scenes/icon.js turns them into the PNGs of the asset catalogue.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent / "scenes"))
import scenes as S

COLOURS = dict(
    den=dict(sky=[(0, "#62b4e6"), (.45, "#a9daf0"), (.72, "#fdeecb")], ray="#fffbe0", rays=.26,
             back="#9bd0b4", hill="#6fb97c", sea=[(0, "#63c3d8"), (1, "#1f7f9f")], foam="#ffffff",
             wall="#fff3e2", shade="#f0dcc4", roof="#d4604a", roof2="#a8432f", glass="#9fd0ea", pine="#3f8f5c"),
    noc=dict(sky=[(0, "#11133c"), (.45, "#29337c"), (.75, "#5568b0")], ray="#fbf0c4", rays=0,
             back="#35397a", hill="#2b3570", sea=[(0, "#3d4f9c"), (1, "#171f58")], foam="#cfdaff",
             wall="#b9b3d6", shade="#9a94c2", roof="#8a4560", roof2="#63304c", glass="#ffd777", pine="#1f2a5c"),
)


def rays(cx, cy, c, o):
    import math
    out = ""
    for a in range(-90 - 171, 91, 18):
        p, q = math.radians(a), math.radians(a + 8)
        out += (f'<path d="M{cx} {cy}L{cx+1300*math.cos(p):.0f} {cy+1300*math.sin(p):.0f} '
                f'{cx+1300*math.cos(q):.0f} {cy+1300*math.sin(q):.0f}z" fill="{c}" opacity="{o}"/>')
    return out


def icon(t):
    c = COLOURS[t]
    night = t == "noc"
    sky, d1 = S.grad(*c["sky"])
    sea, d2 = S.grad(*c["sea"])
    x = d1 + d2 + f'<rect width="1024" height="1024" fill="url(#{sky})"/>'
    if night:
        x += "".join(f'<circle cx="{a}" cy="{b}" r="{r}" fill="#fff4d8" opacity=".9"/>' for a, b, r in
                     [(120, 330, 6), (210, 130, 8), (345, 215, 5), (70, 190, 5), (700, 90, 6), (60, 520, 5), (610, 180, 5), (430, 80, 6)])
        x += S.glow(868, 170, 200, "#fbf0c4", .5) + '<circle cx="868" cy="170" r="70" fill="#fbf0c4"/><circle cx="846" cy="154" r="15" fill="#e9dba6"/><circle cx="888" cy="194" r="10" fill="#e9dba6"/>'
    else:
        x += rays(512, 430, c["ray"], c["rays"]) + S.glow(512, 400, 560, "#fffbe0", .8)
    # Shore
    x += f'<path d="M0 600C150 490 300 530 440 570S800 490 1024 560V860H0z" fill="{c["back"]}"/>'
    x += S.pine(104, 700, 270, c["pine"]) + S.pine(930, 700, 300, c["pine"])
    x += f'<path d="M0 690C250 620 760 620 1024 690V900H0z" fill="{c["hill"]}"/>'
    # House: one big simple shape, its walls stay pale so that the orange fish stands out
    if night:
        x += S.glow(512, 470, 440, "#ffcf70", .4)
    win = lambda a: (f'<rect x="{a}" y="428" width="92" height="92" rx="10" fill="{c["glass"]}"/>'
                     f'<path d="M{a+46} 428v92M{a} 474h92" stroke="{c["shade"]}" stroke-width="10"/>')
    x += f'''<path d="M282 150h80v190h-80z" fill="{c["roof2"]}"/><rect x="268" y="134" width="108" height="36" rx="10" fill="{c["roof2"]}"/>
<path d="M254 370h516v360H254z" fill="{c["wall"]}"/><path d="M254 370h516v40H254z" fill="{c["shade"]}"/>
<path d="M512 112 842 372H182z" fill="{c["roof"]}" stroke="{c["roof"]}" stroke-width="34" stroke-linejoin="round"/>
<path d="M512 95 859 372q-4 17-17 17H512z" fill="{c["roof2"]}" opacity=".3"/>
<circle cx="512" cy="272" r="50" fill="{c["glass"]}" stroke="{c["wall"]}" stroke-width="17"/><path d="M512 226v92M466 272h92" stroke="{c["wall"]}" stroke-width="10"/>{win(290)}{win(642)}'''
    # Nemo swims at the surface: water behind him, a wave in front of him
    wave = lambda y, h: f"M0 {y}q64-{h} 128 0t128 0 128 0 128 0 128 0 128 0 128 0 128 0V1024H0z"
    x += f'<path d="{wave(735, 26)}" fill="{S.lt(c["sea"][0][1], .22)}"/>'
    x += f'<g transform="translate(82 462) scale(4.25) rotate(-3 100 62)">{S.fish("den" if not night else "noc")}</g>'
    x += f'<path d="{wave(862, 34)}" fill="url(#{sea})"/><path d="{wave(862, 34).split("V")[0]}" fill="none" stroke="{c["foam"]}" stroke-width="11" opacity=".75"/>'
    x += f'<g stroke="{c["foam"]}" stroke-width="13" stroke-linecap="round" opacity=".5"><path d="M120 935h130M760 930h150M420 965h190"/></g>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">{x}</svg>'


if __name__ == "__main__":
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    day, night = icon("den"), icon("noc")
    (out / "AppIcon-1024.svg").write_text(day)
    (out / "AppIcon-dark-1024.svg").write_text(night)
    (out / "AppIcon-tinted-1024.svg").write_text(
        night.replace('height="1024">', 'height="1024"><g style="filter:grayscale(1) contrast(1.15)">', 1).replace("</svg>", "</g></svg>"))
