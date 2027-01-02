# Scény

Zdroj kreseb v `NemoHome/Resources/Scenes`. `scenes.py` kreslí SVG (4 prostředí × 4 denní doby).

Pořadí: `mk.py` (stránky se scénami), `exp.js` (Chromium rozloží scénu na díly a změří jejich pohyb),
`pack.py` (obrázek s díly `scene-*.webp` a strom pohybů `scene-*.json`), `strips.py` a `strips.js`
(klidné pruhy `strip-*.webp` pro záhlaví záložek).

Nakonec `sides.py <složka> <Resources/Scenes>` a `sides.js <složka>` vykreslí oblohu do stran (`sides-*.webp`)
pro široké obrazovky, aby tam nebylo dvakrát slunce; čísla dílů s měsícem v `sides.py` platí pro současné kresby.

Skripty počítají s pracovní složkou `/tmp/nd`; před spuštěním upravte cesty na jejich začátku.
