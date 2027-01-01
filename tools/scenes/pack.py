import json,os,sys
from PIL import Image
import numpy as np
D=sys.argv[1]; os.makedirs(D,exist_ok=True); tot=0
for e in ('zatoka','utes','jezirko','jezero'):
  for t in ('rano','den','zapad','noc'):
    n=f'{e}-{t}'; d=json.load(open(f'out/{n}.json')); items=[]
    for i,r in enumerate(d['rects']):
        if not r: continue
        im=Image.open(f'out/{n}-{i}.png').convert('RGBA'); a=np.array(im)[:,:,3]>2
        if not a.any(): continue
        ys,xs=np.where(a.any(1))[0],np.where(a.any(0))[0]; bx=[xs[0],ys[0],xs[-1]+1,ys[-1]+1]
        if i==0: bx=[max(bx[0],-r[0]*3),max(bx[1],-r[1]*3),min(bx[2],(390-r[0])*3),min(bx[3],(430-r[1])*3)]
        bx=[int(v) for v in bx]; im=im.crop(bx); items.append((i,im,r[0]+bx[0]/3,r[1]+bx[1]/3))
    W=1480; items.sort(key=lambda q:-q[1].height); x=y=h=0; pos={}
    for i,im,sx,sy in items:
        if x+im.width+4>W: x=0;y+=h;h=0
        pos[i]=(x+2,y+2,im,sx,sy); x+=im.width+4; h=max(h,im.height+4)
    H=y+h; at=Image.new('RGBA',(W,H))
    for i,(px,py,im,_,_) in pos.items(): at.paste(im,(px,py))
    at.save(f'{D}/scene-{n}.webp',quality=88,alpha_quality=90,method=6)
    def conv(l):
        o=[]
        for q in l:
            if 'r' in q:
                if q['r'] in pos:
                    px,py,im,sx,sy=pos[q['r']]; o.append(dict(src=[px,py,im.width,im.height],at=[round(sx,3),round(sy,3),round(im.width/3,3),round(im.height/3,3)]))
            else:
                g={}
                if 'clip' in q: g['clip']=q['clip']
                else:
                    g['cycle']=q['d']; g['phase']=q['p']
                    if 'm' in q: g['matrices']=q['m']
                    if 'o' in q: g['opacities']=q['o']
                    if q.get('nemo'): g['nemo']=True
                g['children']=conv(q['c']); o.append(g)
        return o
    json.dump(dict(atlas=[W,H],nodes=conv(d['tree'])),open(f'{D}/scene-{n}.json','w'),separators=(',',':'))
    s=Image.open(f'out/strip-{n}.png').convert('RGB'); s.save(f'{D}/strip-{n}.webp',quality=86,method=6)
    sz=[os.path.getsize(f'{D}/{f}')//1024 for f in (f'scene-{n}.webp',f'scene-{n}.json',f'strip-{n}.webp')]; tot+=sum(sz); print(n,W,H,sz)
print(tot,'KB')
