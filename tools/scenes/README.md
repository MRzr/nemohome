# Scény

Zdroj kreseb v `NemoHome/Resources/Scenes`. `scenes.py` kreslí SVG (4 prostředí × 4 denní doby).

Pořadí: `mk.py` (stránky se scénami), `exp.js` (Chromium rozloží scénu na díly a změří jejich pohyb),
`pack.py` (obrázek s díly `scene-*.webp` a strom pohybů `scene-*.json`), `strips.py` a `strips.js`
(klidné pruhy `strip-*.webp` pro záhlaví záložek).

Skripty počítají s pracovní složkou `/tmp/nd`; před spuštěním upravte cesty na jejich začátku.
