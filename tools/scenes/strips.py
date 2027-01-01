import sys; sys.path.insert(0,'/tmp/nd')
import scenes as S
TOP=dict(zatoka=238,utes=238,jezirko=250,jezero=250)
for e in S.ENV:
  for t in S.T:
    y=S.svg(e,t,390,172,TOP[e],strip=False,left=0,vw=300,vh=132.3,abs_=False,still=True)
    open(f'strip-{e}-{t}.html','w').write('<!doctype html><style>body{margin:0}</style>'+y)
