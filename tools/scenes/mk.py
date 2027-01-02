import sys; sys.path.insert(0,'/tmp/nd')
import scenes as S
f0=S.fish; ft0=S.fishtop
S.fish=lambda *a,**k:'<g data-nemo="1">'+f0(*a,**k)+'</g>'
S.fishtop=lambda *a,**k:'<g data-nemo="1">'+ft0(*a,**k)+'</g>'
for e in S.ENV:
  for t in S.T:
    for w,q in ((0,''),(-1,'-l'),(1,'-r')):
      S.WIDE=w
      x=S.svg(e,t,left=w*S.PER,abs_=False).replace('<svg ','<svg id="s" overflow="visible" ',1)
      open(f'{e}-{t}{q}.html','w').write('<!doctype html><style>'+S.CSS.split('@media (prefers-reduced-motion')[0]+'body{margin:0;background:transparent}#s{position:absolute;left:100px;top:100px;overflow:visible}</style>'+x)
    S.WIDE=0
    y=S.svg(e,t,390,172,206,strip=True,abs_=False)
    open(f'strip-{e}-{t}.html','w').write('<!doctype html><style>body{margin:0}</style>'+y)
