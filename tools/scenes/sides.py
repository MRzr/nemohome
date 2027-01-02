# Obloha do stran pro široké obrazovky: sides-*.html (sides.js z nich udělá obrázky) a značka
# "once" u měsíce a slunečních odlesků, aby se v zrcadlených kopiích neopakovaly.
import sys,json,re; sys.path.insert(0,'/tmp/nd')
import scenes as S,inspect
OUT=sys.argv[1]; R=sys.argv[2]
SUN=dict(zatoka=dict(rano=(262,232),den=(238,104),zapad=(236,258)),jezero=dict(rano=(112,246),den=(236,100),zapad=(120,250)))
exec(inspect.getsource(S.sky).replace('def sky(','def wide(').replace('430*math','2200*math').replace('<rect width="390"','<rect x="-780" width="1950"'),S.__dict__)
for e in SUN:
  for t,(x,y) in SUN[e].items():
    open(f'{OUT}/sides-{e}-{t}.html','w').write(f'<!doctype html><style>body{{margin:0}}</style><svg style="display:block" width="1950" height="430" viewBox="-780 0 1950 430">{S.wide(t,x,y)}</svg>')
for n,i in {'jezero-noc':38,'zatoka-noc':38,'jezirko-noc':23,'jezirko-zapad':4}.items():
    p=f'{R}/scene-{n}.json'; d=json.load(open(p)); d['nodes'][i]['once']=True; json.dump(d,open(p,'w'),separators=(',',':'))
