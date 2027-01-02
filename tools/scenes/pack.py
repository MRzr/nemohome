import json,os,sys
from PIL import Image
import numpy as np
D=sys.argv[1]; os.makedirs(D,exist_ok=True); tot=0
for e in sys.argv[2:] or ('zatoka','utes','jezirko','jezero','fudzi','perly','lotos'):
  for t in ('rano','den','zapad','noc'):
   for side in ('','-l','-r'):
    n=f'{e}-{t}{side}'; K=2 if side else 3; d=json.load(open(f'out/{n}.json')); items=[]
    for i,r in enumerate(d['rects']):
        if not r: continue
        im=Image.open(f'out/{n}-{i}.png').convert('RGBA'); a=np.array(im)[:,:,3]>2
        if not a.any(): continue
        ys,xs=np.where(a.any(1))[0],np.where(a.any(0))[0]; bx=[xs[0],ys[0],xs[-1]+1,ys[-1]+1]
        if i==0: bx=[max(bx[0],-r[0]*K),max(bx[1],-r[1]*K),min(bx[2],(390-r[0])*K),min(bx[3],(430-r[1])*K)]
        bx=[int(v) for v in bx]; im=im.crop(bx); wh=(im.width/K,im.height/K)
        # malovaná voda je měkká, v menším rozlišení vypadá stejně a ušetří paměť
        if e=='lotos' and i<4 and wh[0]>370 and wh[1]>400: z=min(1,(2 if i==0 else 1.25)/K); im=im.resize((round(im.width*z),round(im.height*z)),Image.LANCZOS)
        items.append((i,im,r[0]+bx[0]/K,r[1]+bx[1]/K,wh))
    W=1000 if side else 1480; items.sort(key=lambda q:-q[1].height); x=y=h=0; pos={}
    for i,im,sx,sy,wh in items:
        if x+im.width+4>W: x=0;y+=h;h=0
        pos[i]=(x+2,y+2,im,sx,sy,wh); x+=im.width+4; h=max(h,im.height+4)
    H=y+h; at=Image.new('RGBA',(W,H))
    for i,(px,py,im,*_) in pos.items(): at.paste(im,(px,py))
    at.save(f'{D}/scene-{n}.webp',quality=88,alpha_quality=90,method=6)
    def conv(l):
        o=[]
        for q in l:
            if 'r' in q:
                if q['r'] in pos:
                    px,py,im,sx,sy,wh=pos[q['r']]; o.append(dict(src=[px,py,im.width,im.height],at=[round(sx,3),round(sy,3),round(wh[0],3),round(wh[1],3)]))
            else:
                g={}
                if 'clip' in q: g['clip']=q['clip']
                else:
                    g['cycle']=q['d']; g['phase']=q['p']
                    if 'm' in q: g['matrices']=q['m']
                    if 'o' in q: g['opacities']=q['o']
                    if q.get('nemo'): g['nemo']=True
                if q.get('k')=='once': g=dict(once=True)
                g['children']=conv(q['c'])
                if g['children']: o.append(g)
        return o
    json.dump(dict(atlas=[W,H],nodes=conv(d['tree'])),open(f'{D}/scene-{n}.json','w'),separators=(',',':'))
    if side: print(n,W,H,[os.path.getsize(f'{D}/scene-{n}.{x}')//1024 for x in ('webp','json')]); continue
    s=Image.open(f'out/strip-{n}.png').convert('RGB'); s.save(f'{D}/strip-{n}.webp',quality=86,method=6)
    sz=[os.path.getsize(f'{D}/{f}')//1024 for f in (f'scene-{n}.webp',f'scene-{n}.json',f'strip-{n}.webp')]; tot+=sum(sz); print(n,W,H,sz)
print(tot,'KB')
