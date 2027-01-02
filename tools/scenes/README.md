# Scény

Zdroj kreseb v `NemoHome/Resources/Scenes`. `scenes.py` kreslí SVG (4 prostředí × 4 denní doby).

Pořadí: `mk.py` (stránky se scénami), `exp.js` (Chromium rozloží scénu na díly a změří jejich pohyb),
`pack.py` (obrázek s díly `scene-*.webp` a strom pohybů `scene-*.json`), `strips.py` a `strips.js`
(klidné pruhy `strip-*.webp` pro záhlaví záložek).

Krajina do stran pro široké obrazovky (`scene-*-l`, `scene-*-r`) se kreslí stejnými funkcemi s `WIDE = -1` a `1`:
`E(…)` prodlouží cestu terénu, `X(…)` přidá věci do dané vrstvy, `per(…)` zopakuje to, co přesahuje kraj, a `once(…)` označí
věci, které smí být na obrazovce jen jednou (maják, mlýn, truhla). `mk.py`, `exp.js` a `pack.py` je zpracují spolu se scénami.

Skripty počítají s pracovní složkou `/tmp/nd`; před spuštěním upravte cesty na jejich začátku.
