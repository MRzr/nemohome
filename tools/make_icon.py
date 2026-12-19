import sys
from PIL import Image, ImageDraw, ImageFilter
S = 2048
img = Image.new("RGB", (S, S))
# Vertical sea gradient
top, bot = (126, 200, 227), (38, 110, 168)
px = img.load()
for y in range(S):
    t = y / (S - 1)
    c = tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3))
    for x in range(S):
        px[x, y] = c
d = ImageDraw.Draw(img, "RGBA")
# House silhouette in the background
hc = (255, 255, 255, 70)
d.polygon([(430, 980), (1024, 470), (1618, 980)], fill=hc)          # roof
d.rectangle([560, 960, 1488, 1640], fill=hc)                        # body
d.rectangle([1290, 560, 1400, 800], fill=hc)                        # chimney
d.rounded_rectangle([930, 1300, 1118, 1640], radius=40, fill=(38, 110, 168, 90))   # door
d.rounded_rectangle([660, 1080, 860, 1260], radius=30, fill=(38, 110, 168, 70))    # window
d.rounded_rectangle([1188, 1080, 1388, 1260], radius=30, fill=(38, 110, 168, 70))
# Fish in front (clownfish orange, white stripes)
fish = Image.new("RGBA", (S, S), (0, 0, 0, 0))
f = ImageDraw.Draw(fish)
orange, dark = (247, 135, 52, 255), (40, 40, 60, 255)
# Big fish: about 1.45x the first version, so it reads well even as a small icon.
k = 1.45
cx, cy = 900, 1200
rx, ry = int(430 * k), int(280 * k)
def K(v):
    return int(v * k)
f.polygon([(cx + rx - K(60), cy), (cx + rx + K(260), cy - K(230)), (cx + rx + K(200), cy), (cx + rx + K(260), cy + K(230))], fill=orange)  # tail
f.polygon([(cx - K(120), cy - ry + K(30)), (cx + K(60), cy - ry - K(150)), (cx + K(230), cy - ry + K(40))], fill=orange)                   # top fin
f.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=orange)                                                                              # body
# white stripes clipped to body
stripes = Image.new("L", (S, S), 0)
sd = ImageDraw.Draw(stripes)
sd.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=255)
band = Image.new("L", (S, S), 0)
bd = ImageDraw.Draw(band)
for x0 in (cx - K(230), cx + K(90)):
    bd.rounded_rectangle([x0, cy - ry - 10, x0 + K(110), cy + ry + 10], radius=K(50), fill=255)
from PIL import ImageChops
m = ImageChops.multiply(stripes, band)
white = Image.new("RGBA", (S, S), (255, 255, 255, 255))
fish.paste(white, (0, 0), m)
f = ImageDraw.Draw(fish)
f.ellipse([cx - K(300), cy - K(90), cx - K(190), cy + K(20)], fill=(255, 255, 255, 255))   # eye white
f.ellipse([cx - K(270), cy - K(65), cx - K(205), cy], fill=dark)                           # pupil

# soft shadow under the fish
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shadow).ellipse([cx - rx + 40, cy + ry - 10, cx + rx + 120, cy + ry + 90], fill=(10, 40, 80, 70))
shadow = shadow.filter(ImageFilter.GaussianBlur(30))
img = img.convert("RGBA")
img.alpha_composite(shadow)
img.alpha_composite(fish)
# bubbles
d = ImageDraw.Draw(img, "RGBA")
for (bx, by, r) in [(300, 760, 46), (230, 610, 32), (290, 480, 20)]:
    d.ellipse([bx - r, by - r, bx + r, by + r], outline=(255, 255, 255, 200), width=10)
img.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(sys.argv[1] + "/NemoHome/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png")
