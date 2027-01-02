"""python3 mk.py [prostředí…]: stránky se scénami do pracovní složky (kde se spustí)."""
import os,re,sys; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import scenes as S, live as L, fuji, perly, lotos
f0=S.fish; ft0=S.fishtop
S.fish=lambda *a,**k:'<g data-nemo="1">'+f0(*a,**k)+'</g>'
S.fishtop=lambda *a,**k:'<g data-nemo="1">'+ft0(*a,**k)+'</g>'
TOP=dict(zatoka=238,utes=238,jezirko=250,jezero=250,fudzi=238,perly=258,lotos=244); LEFT=dict(fudzi=60)
for e in sys.argv[1:] or S.ENV:
  for t in S.T:
    for w,q in ((0,''),(-1,'-l'),(1,'-r')):
      S.WIDE=w; L.KF.clear()
      x=S.svg(e,t,left=w*S.PER,abs_=False).replace('<svg ','<svg id="s" overflow="visible" ',1)
      open(f'{e}-{t}{q}.html','w').write('<!doctype html><style>'+S.CSS.split('@media (prefers-reduced-motion')[0]+''.join(L.KF)+'body{margin:0;background:transparent}#s{position:absolute;left:100px;top:100px;overflow:visible}</style>'+x)
    S.WIDE=0
    y=re.sub(r' class="k-[a-z]+\d*"','',S.svg(e,t,390,172,TOP[e],strip=False,left=LEFT.get(e,0),vw=300,vh=132.3,abs_=False,still=True))
    open(f'strip-{e}-{t}.html','w').write('<!doctype html><style>body{margin:0}</style>'+y)
