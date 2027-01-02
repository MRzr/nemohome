# Scény

Zdroj kreseb v `NemoHome/Resources/Scenes`. `scenes.py` kreslí SVG (7 prostředí × 4 denní doby).

Pořadí: `mk.py` (stránky se scénami), `exp.js` (Chromium rozloží scénu na díly a změří jejich pohyb),
`pack.py` (obrázek s díly `scene-*.webp`, strom pohybů `scene-*.json` a klidný náhled `strip-*.webp` do Nastavení).

Krajina do stran pro široké obrazovky (`scene-*-l`, `scene-*-r`) se kreslí stejnými funkcemi s `WIDE = -1` a `1`:
`E(…)` prodlouží cestu terénu, `X(…)` přidá věci do dané vrstvy, `per(…)` zopakuje to, co přesahuje kraj, a `once(…)` označí
věci, které smí být na obrazovce jen jednou (maják, mlýn, truhla). `mk.py`, `exp.js` a `pack.py` je zpracují spolu se scénami.

`fuji.py` (Sakury pod Fudži) kreslí celou krajinu najednou a `WIDE` jen posouvá výřez; pohyby skládá z `live.py` (`P(…)` = vlastní pohyb).
Stejně jsou udělané `perly.py` (Perlové moře) a `lotos.py` (Lotosová laguna, vodu maluje numpy; `pack.py` ji ukládá v menším rozlišení).
`exp.js` umí i věci, které do pole teprve připlují, a vynechá ty, které do něj nikdy nezasáhnou.

Spouští se v prázdné pracovní složce, všechno jde omezit na vyjmenovaná prostředí:

```
mkdir out; python3 …/mk.py fudzi; node …/exp.js fudzi-den fudzi-den-l fudzi-den-r …; python3 …/pack.py vystup fudzi
```
