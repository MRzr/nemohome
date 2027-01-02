"""Lotosová laguna: pohled shora na hlubokou a mělkou vodu. Kreslí se v celé šířce krajiny (-400…790) jako `fuji.py`.
Voda je malovaná obrázkem z šumu (numpy), všechno ostatní je SVG."""
import base64,functools,io,math,random
import numpy as np
from PIL import Image
import scenes as S, live as L
from live import P,wob,cross,leaf,loopkoi,rain,strider,topduck
from fuji import m_,once,PER,lantern
K=2; X0,X1,H=-400,800,430
def _val(seed,cell,period,x,y):
    nx=round(period/cell); g=np.random.default_rng(seed).random((int(H/cell)+6,nx)); u=(x/(period/nx)); v=y/cell+2
    a=np.floor(u).astype(int); b=np.floor(v).astype(int); f=u-a; q=v-b; f=f*f*(3-2*f); q=q*q*(3-2*q); G=lambda i,j:g[j%g.shape[0],i%nx]
    return (G(a,b)*(1-f)+G(a+1,b)*f)*(1-q)+(G(a,b+1)*(1-f)+G(a+1,b+1)*f)*q
@functools.lru_cache(None)
def _grid():
    x,y=np.meshgrid(np.arange((X1-X0)*K)/K+X0,np.arange(H*K)/K); u=np.minimum(x%PER,PER-x%PER); return x,y,np.clip(u/70,0,1)**2*(3-2*np.clip(u/70,0,1))
def noise(seed,cell,x=None,y=None):
    """Šum, který je na krajích všech polí stejný, aby se pole dala skládat vedle sebe."""
    gx,gy,w=_grid(); x=gx if x is None else x; y=gy if y is None else y
    return _val(seed,cell,PER*3,x,y)*w+_val(seed+50,cell,PER,x,y)*(1-w)
def fbm(seed,cell,n=4,**k): return sum(noise(seed+i,cell/2**i,**k)*.5**i for i in range(n))/sum(.5**i for i in range(n))-.5
st=lambda a,b,v:(lambda q:q*q*(3-2*q))(np.clip((v-a)/(b-a),0,1))
@functools.lru_cache(None)
def depth():
    """Kladné = mělčina."""
    x,y,w=_grid(); c=x-PER*np.floor(x/PER)
    side=st(150,330,c)*st(387,340,c)          # vpravo mělčina sahá výš
    h=236-44*side*w*((x>0)&(x<PER))           # hranice hluboké vody; nad ní leží pozdrav a hodiny
    d=(y-h)/88; d=np.where(d>0,np.minimum(d,1.05),d)
    d=d-1.25*st(372,432,y)                    # dole zase tůně
    return d+1.7*fbm(3,92,5)
@functools.lru_cache(None)
def caustic(seed):
    """Světelná síť na dně: hranice buněk, zvlněné šumem."""
    x,y,w=_grid(); N=5; c=PER/N; g=np.random.default_rng(seed); J=g.random((N,16,2))*.84+.08
    u=(x+fbm(seed,90,3)*58)/c; v=(y+fbm(seed+9,90,3)*58)/(c*.72)+2; a,b=np.floor(u).astype(int),np.floor(v).astype(int); f1=np.full(x.shape,9.); f2=f1.copy()
    for i in (-1,0,1):
        for j in (-1,0,1):
            q=J[(a+i)%N,(b+j)%16]; d=np.hypot(a+i+q[...,0]-u,b+j+q[...,1]-v); f2=np.where(d<f1,f1,np.minimum(f2,d)); f1=np.minimum(f1,d)
    z=noise(seed+40,80); return np.clip((np.exp(-(f2-f1)/.05)+.35*np.exp(-(f2-f1)/.2))*(.25+1.1*z),0,1)
def rgb(h): return np.array([int(h[i:i+2],16) for i in (1,3,5)],float)
def put(a,x0=X0,x1=X1):
    i0,i1=(x0-X0)*K,(x1-X0)*K; b=io.BytesIO(); Image.fromarray(np.clip(a[:,i0:i1],0,255).astype('uint8')).save(b,'png'); return f'<image x="{x0}" y="0" width="{x1-x0}" height="{H}" preserveAspectRatio="none" href="data:image/png;base64,{base64.b64encode(b.getvalue()).decode()}"/>'
WATER=dict(rano=('#41809a','#619dad','#a9d8d2','#e6f0dc','#fff6dc'),den=('#3c7cb8','#5a97c9','#8ed2dc','#d3f1ee','#ffffff'),zapad=('#453d80','#6a5ba0','#a98fc4','#eab6b4','#ffe0c4'),noc=('#131c52','#1f2c70','#2f4690','#4562ad','#bccdff'))
@functools.lru_cache(None)
def water(t):
    d=depth(); x,y,w=_grid(); q=[rgb(c) for c in WATER[t]]; s=st(-.06,.07,d)[...,None]; soft=(fbm(70,70,3)+.5)[...,None]
    deep=q[0]+(q[1]-q[0])*(soft*.9+.25*st(-.8,0,d)[...,None]); sh=q[2]+(q[3]-q[2])*np.clip(soft*1.05+.35*st(.1,1,d)[...,None]-.1,0,1)
    a=deep*(1-s)+sh*s
    rim=np.exp(-((d-.1)/.07)**2)[...,None]; a=a+(q[4]-a)*rim*.3; a=a*(1-.1*np.exp(-((d+.08)/.07)**2)[...,None])
    a=a+(q[4]-a)*(caustic(1)*dict(rano=.34,den=.42,zapad=.3,noc=.16)[t]*(.45+.55*st(-.1,.1,d)))[...,None]
    return put(a)
def shimmer(t,i):
    """Odlesky jednoho pole; pohybují se společně, takže na sebe navazují."""
    c=caustic(7)*(.5+.5*st(-.1,.1,depth()))*dict(rano=.5,den=.62,zapad=.42,noc=.24)[t]; q=rgb(WATER[t][4]); a=np.dstack([np.full(c.shape,v) for v in q]+[c*255])
    return P(put(a,i*PER,i*PER+PER),11,[(0,'translate(-6px,-4px)',.35),(25,'translate(2px,-5px)',1),(50,'translate(7px,4px)',.45),(75,'translate(0,5px)',1),(100,'translate(-6px,-4px)',.35)],1,'ease-in-out')
def rock(x,y,r,t,seed):
    """Mechový kámen pod hladinou."""
    m=m_(t); R=random.Random(seed); f=R.uniform(.7,.86); n=9; pts=[(r*(1+R.uniform(-.13,.13))*math.cos(2*math.pi*k/n),r*f*(1+R.uniform(-.13,.13))*math.sin(2*math.pi*k/n)) for k in range(n)]
    mid=[((a[0]+b[0])/2,(a[1]+b[1])/2) for a,b in zip(pts,pts[1:]+pts[:1])]; d=f'M{mid[-1][0]:.1f} {mid[-1][1]:.1f}'+''.join(f'Q{p[0]:.1f} {p[1]:.1f} {q[0]:.1f} {q[1]:.1f}' for p,q in zip(pts,mid))+'z'
    g,e=S.rad(m('#c3cf8a'),.95); h,j=S.rad('#ffffff',.5)
    return f'{e}{j}<g transform="translate({x} {y})"><path d="{d}" transform="translate({r*.2:.0f} {r*.3:.0f})" fill="#0e2c5c" opacity=".28" style="filter:blur(3px)"/><path d="{d}" fill="{m("#7d9a9c")}"/><path d="{d}" fill="{m("#3f6a80")}" opacity=".5" transform="translate({r*.1:.0f} {r*.12:.0f}) scale(.94)" style="filter:blur(2px)"/><ellipse cx="{-r*.1:.0f}" cy="{-r*.12:.0f}" rx="{r*.78:.0f}" ry="{r*.55:.0f}" fill="url(#{g})"/><ellipse cx="{-r*.35:.0f}" cy="{-r*.34:.0f}" rx="{r*.42:.0f}" ry="{r*.24:.0f}" fill="url(#{h})"/></g>'
def pad(x,y,r,t,fl=None,rot=0,dl=0,bud=False,lit=False):
    """List s jemnou žilnatinou a květ lotosu."""
    m=m_(t); a=.19; d=f'M0 0L{r*math.sin(a):.1f} {-r*math.cos(a):.1f}A{r} {r} 0 1 1 {-r*math.sin(a):.1f} {-r*math.cos(a):.1f}z'
    g,e=S.rad(m('#9bd18a'),1); ve=''.join(f'M0 0L{r*.93*math.sin(q):.1f} {-r*.93*math.cos(q):.1f}' for q in [a+.14+k*(2*math.pi-2*a-.28)/21 for k in range(22)])
    o=f'<path d="{d}" fill="{m("#4f9a58")}"/><path d="{d}" transform="scale(.95)" fill="url(#{g})"/><path d="{ve}" stroke="{m("#d2ecb4")}" stroke-width=".7" opacity=".55"/><path d="{d}" fill="none" stroke="{m("#3b7f4c")}" stroke-width="1" opacity=".7"/>'
    if fl:
        c=(lambda q:S.mix(q,'#5a5ab8',.14)) if t=='noc' else m; petal=lambda n,l,w,q,of,ed:''.join(f'<path d="M0 0C{-r*w:.1f} {-r*l*.35:.1f} {-r*w*.9:.1f} {-r*l*.72:.1f} 0 {-r*l:.1f}C{r*w*.9:.1f} {-r*l*.72:.1f} {r*w:.1f} {-r*l*.35:.1f} 0 0z" transform="rotate({of+k*360/n:.1f})" fill="{q}" stroke="{ed}" stroke-width=".55"/>' for k in range(n))
        f=c(fl); ed=S.mix(f,c('#9a86c8'),.42)
        o+=(S.glow(0,0,r*1.15,'#ffe9c0',.55) if lit else '')+f'<circle cx="1.500" cy="2.500" r="{r*.6:.1f}" fill="#12385a" opacity=".16"/>'+petal(10,.8,.17,S.mix(f,c('#b9a4e0'),.25),0,ed)+petal(10,.66,.15,f,18,ed)+petal(8,.47,.13,S.lt(f,.45),6,ed)+f'<circle r="{r*.17:.1f}" fill="{c("#f6cf5e")}"/><circle r="{r*.09:.1f}" fill="{c("#e39a3a")}"/>'
    if bud: o+=f'<g transform="scale({r/22:.2f})">'+''.join(f'<path d="M0 0C-3-3-3-7 0-9 3-7 3-3 0 0z" transform="rotate({k*72})" fill="{m("#f6b9c6")}" stroke="{m("#d98aa0")}" stroke-width=".5"/>' for k in range(5))+f'<circle r="1.800" fill="{m("#f6cf5e")}"/></g>'
    return f'<g transform="translate({x} {y})"><circle cx="{r*.18:.1f}" cy="{r*.3:.1f}" r="{r*.98:.1f}" fill="#0e2c5c" opacity=".26" style="filter:blur(1.500px)"/><g transform="rotate({rot})">'+(S.A('bob',o,dl,4.6) if dl is not None else o)+'</g></g>'
def frond(x,y,rot,l,t,seed=0,c='#3f9160'):
    """Zpeřený list kapradiny."""
    c=m_(t)(c); d=S.dkn(c,.22); n=9; o=''
    for k in range(n):
        u=k/(n-1); Y=-l*(.1+.84*u); w=l*.36*math.sin(math.pi*(.18+.72*u))**.8; h=l*.066
        for f in (-1,1): o+=f'<path d="M0 {Y:.1f}C{f*w*.35:.1f} {Y-h*1.5:.1f} {f*w*.85:.1f} {Y-h*1.7:.1f} {f*w:.1f} {Y-h*1.1:.1f} {f*w*.8:.1f} {Y+h*.35:.1f} {f*w*.35:.1f} {Y+h*.7:.1f} 0 {Y+h*.3:.1f}z" fill="{S.lt(c,.05+.14*u+(.07 if f>0 else 0))}"/><path d="M0 {Y:.1f}L{f*w*.8:.1f} {Y-h*.9:.1f}" stroke="{d}" stroke-width=".5" opacity=".6"/>'
    return f'<g transform="translate({x} {y}) rotate({rot})">{o}<path d="M0 0V{-l*.97:.1f}" stroke="{d}" stroke-width="1.300" stroke-linecap="round"/></g>'
def hydr(x,y,r,c,t,seed):
    """Hortenzie z drobných čtyřlístků."""
    R=random.Random(seed); c=m_(t)(c); o=f'<circle r="{r}" fill="{S.dkn(c,.25)}"/>'; n=40
    for k in range(n):
        a=k*2.4; q=r*.94*math.sqrt((k+.5)/n); z=S.lt(c,R.uniform(.05,.5)) if k%5 else S.lt(c,.7); s=r*.115
        o+=f'<g transform="translate({q*math.cos(a):.1f} {q*math.sin(a):.1f}) rotate({R.uniform(0,90):.0f}) scale({s:.2f})" fill="{z}"><circle cx="-1" r="1.100"/><circle cx="1" r="1.100"/><circle cy="-1" r="1.100"/><circle cy="1" r="1.100"/><circle r=".4" fill="{S.dkn(c,.1)}"/></g>'
    return f'<g transform="translate({x} {y})">{o}</g>'
def bush(x,y,s,t,rot,fl,dl,seed):
    """Trs kapradin s hortenziemi, roste směrem `rot`."""
    R=random.Random(seed); o=''.join(frond(a*.25,0,rot+a,R.uniform(44,58),t,k,R.choice(['#3f9160','#357f58','#4a9c62'])) for k,a in enumerate((-78,70,-52,46,-26,22,0)))
    o+=''.join(hydr(a,b,r,c,t,seed+k) for k,(a,b,r,c) in enumerate(fl))
    return once(f'<g transform="translate({x} {y}) scale({s})"><g transform="translate(5 8)" opacity=".2" style="filter:blur(3px)"><circle r="34" fill="#0e2c5c"/></g>'+wob(o,1.3,5.5,dl)+'</g>')
def jetty(x,y,s,t):
    """Dřevěné molo shora, na něm klobouk a lucerna."""
    m=m_(t); w=m('#b58a5f'); d=S.dkn(w,.3); o='<path d="M-20-64h46v140h-46z" fill="#0e2c5c" opacity=".24" style="filter:blur(3px)" transform="translate(5 8)"/>'
    o+=''.join(f'<path d="M-23 {b}h46v11.500h-46z" fill="{S.lt(w,.05+(k*37%5)*.05)}"/><path d="M-19 {b+4}h{14+k*7%18}M2 {b+8}h{10+k*5%9}" stroke="{d}" stroke-width=".8" opacity=".45"/><circle cx="-18" cy="{b+6}" r="1" fill="{d}"/><circle cx="18" cy="{b+6}" r="1" fill="{d}"/>' for k,b in enumerate(range(-60,76,13)))
    o+=''.join(f'<circle cx="{a}" cy="{b}" r="5" fill="{d}"/><circle cx="{a-.8}" cy="{b-1}" r="3.400" fill="{w}"/>' for a in (-25,25) for b in (-54,4))
    h=m('#f0d9a0'); o+=f'<g transform="translate(4 -28)"><ellipse cx="2" cy="3" rx="16" ry="15" fill="#3a2a20" opacity=".25"/><circle r="15" fill="{h}"/><circle r="11" fill="none" stroke="{S.dkn(h,.14)}" stroke-width=".8"/><circle r="8" fill="{S.lt(h,.25)}"/><circle r="8" fill="none" stroke="{m("#d9566f")}" stroke-width="2.600"/></g>'
    return f'<g transform="translate({x} {y}) scale({s})">{o}</g>'
def turtle(s,t):
    m=m_(t); g,d=m('#6f9a4e'),m('#4a7340'); leg=lambda a,b,r,q:wob(f'<ellipse cx="{a}" cy="{b}" rx="8" ry="4.500" transform="rotate({r} {a} {b})" fill="{g}"/>',9,2.2,q)
    return f'<g transform="scale({s})"><ellipse cx="4" cy="8" rx="24" ry="17" fill="#0e2c5c" opacity=".24"/>{leg(-14,-15,40,0)}{leg(-14,15,-40,1)}{leg(15,-14,-40,1)}{leg(15,14,40,0)}<path d="M20-2l10 2-10 2z" fill="{g}"/><ellipse cx="-25" rx="8" ry="6" fill="{g}"/><circle cx="-28" cy="-3.500" r="1.200" fill="#2a2030"/><circle cx="-28" cy="3.500" r="1.200" fill="#2a2030"/><ellipse rx="21" ry="16.500" fill="{d}"/><ellipse rx="18" ry="13.500" fill="{m("#8a7a45")}"/><path d="M-7-6L0-9 7-6V6L0 9-7 6zM-7-6l-9-3M7-6l9-3M7 6l9 3M-7 6l-9 3M0-9v-5M0 9v5" fill="{m("#a8975a")}" stroke="{d}" stroke-width="1.500"/></g>'
def paper(s,t,c='#ffffff'):
    c=m_(t)(c); return f'<g transform="scale({s})"><path d="M-24 4L0-8 24 4 0 16z" fill="#0e2c5c" opacity=".22" transform="translate(4 7)"/><path d="M-26 0L0-11 26 0 0 11z" fill="{S.dkn(c,.12)}"/><path d="M-26 0L0-11 26 0 0-3z" fill="{c}"/><path d="M-9-1L0-9 9-1 0 5z" fill="{S.lt(c,.3)}"/><path d="M0-9V5L-9-1z" fill="{S.dkn(c,.07)}"/></g>'
def lotos(t,**_):
    m=m_(t); nt=t=='noc'; lit=t in('zapad','noc'); R=random.Random(5)
    x=water(t)+'<g opacity=".3">'+''.join(S.ell(round(R.uniform(8,379)+(k%3-1)*PER),round(R.uniform(200,410)),r:=round(R.uniform(1.5,6),1),round(r*.72,1),m(R.choice(['#54808c','#6b8f8a','#8b8f78']))) for k in range(100))+'</g>'
    x+=''.join(rock(a,b,r,t,q+3) for q,(a,b,r) in enumerate([(44,276,23),(296,334,32),(352,206,24),(118,378,17),(-70,336,30),(-236,262,25),(-330,362,28),(462,292,28),(612,352,32),(724,262,22),(528,398,16)]))
    x+=''.join(shimmer(t,i) for i in (-1,0,1))
    mn=''.join(f'<g transform="translate({R.uniform(-30,30):.0f} {R.uniform(-18,18):.0f})">'+wob(f'<path d="M0 0c4-2.400 9-2.400 13 0l4-2v4l-4-2c-4 2.400-9 2.400-13 0z" fill="{m("#33557f") if not nt else "#8fa6e0"}" opacity=".7"/>',9,.5,q*.1)+'</g>' for q in range(11))
    x+=''.join(once(f'<g transform="translate({a} {b})">'+P(mn,16,[(0,'translate(0,0) rotate(0)'),(25,'translate(-40px,14px) rotate(-24deg)'),(50,'translate(-62px,-10px) rotate(30deg)'),(75,'translate(-14px,-22px) rotate(150deg)'),(100,'translate(0,0) rotate(360deg)')],q*4,'ease-in-out')+'</g>') for q,(a,b) in enumerate([(330,284),(-160,276),(626,226)]))
    w,rd,or_='#fff8ef','#e2502f','#f09a3c'
    x+=''.join(once(k) for k in (loopkoi(266,298,.7,t,w,rd,19,6,78,44),loopkoi(104,318,.62,t,w,or_,23,2,56,44,-1),loopkoi(246,280,.54,t,'#fdf1e0','#3f3a4e',27,10,92,14),loopkoi(300,262,.48,t,'#f6b04a','#e8862f',21,15,64,30,-1),loopkoi(-190,322,.72,t,w,rd,21,3,100,46),loopkoi(-120,272,.54,t,'#f6b04a','#e8862f',25,9,96,24,-1),loopkoi(566,306,.72,t,w,or_,22,7,104,48,-1)))
    x+=''.join(rain(R.uniform(10,370)+(k%3-1)*PER,R.uniform(210,392),R.uniform(0,6),R.uniform(12,22)) for k in range(9))
    x+=once(jetty(-322,206,.92,t))
    A,B,C='#f0ecff','#fff3e6','#ffdfe8'
    P_=[(30,240,17,A,20,1),(132,266,15,None,-60,0),(330,250,21,B,35,0),(366,306,18,C,-20,0),(66,346,22,B,-35,0),(222,372,19,A,10,1),(282,384,15,'bud',60,0),(20,388,16,None,30,0),(-42,258,20,C,-30,0),(-128,372,22,B,15,1),(-236,344,16,'bud',50,0),(-284,304,21,A,-15,0),(-196,392,15,None,70,0),(436,240,19,A,-25,0),(508,344,22,C,25,0),(592,262,17,B,-40,1),(664,392,20,A,10,0),(742,334,19,C,-10,0),(446,386,15,'bud',40,0)]
    x+=''.join((once if a%PER<r+6 or a%PER>PER-r-6 else str)(pad(a,b,r,t,None if f in(None,'bud') else f,rt,q*.9,f=='bud',lit)) for q,(a,b,r,f,rt,_) in enumerate(P_))
    x+=S.frog(132,265,.46,-20,t)+S.frog(-196,391,.48,20,t)
    x+=f'<g transform="translate(146 306) rotate(-16) scale(.84)">{P(S.fishtop(t),17,[(0,"translate(0,0)"),(18,"translate(-44px,-14px) rotate(-4deg)"),(36,"translate(-58px,-4px) rotate(-12deg)"),(54,"translate(-14px,8px) rotate(-8deg)"),(74,"translate(48px,10px) rotate(10deg)"),(88,"translate(36px,-10px) rotate(13deg)"),(100,"translate(0,0)")],2,"ease-in-out")}</g>'
    x+=once(cross('<g transform="translate(0 216)">'+topduck(.52,t,'#fbf7f0','#d9dde6')+''.join(f'<g transform="translate({26+q*16} {(-1)**q*3})">'+wob(topduck(.29,t),8,.9,q*.3)+'</g>' for q in range(4))+'</g>',62,33,left=True,wob=9))
    x+=once(f'<g transform="translate(676 290)">'+P(f'<g transform="rotate(20)">{turtle(.8,t)}</g>',18,[(0,'translate(0,0)'),(50,'translate(-46px,-20px) rotate(-8deg)'),(100,'translate(0,0)')],3,'ease-in-out')+'</g>')
    x+=once(f'<g transform="translate(486 226)">'+P(paper(.84,t,'#f0705c'),13,[(0,'translate(0,0) rotate(-8deg)'),(50,'translate(26px,8px) rotate(9deg)'),(100,'translate(0,0) rotate(-8deg)')],1,'ease-in-out')+f'</g><g transform="translate(552 232)">'+P(paper(.62,t,'#f8cf6a'),15,[(0,'translate(0,0) rotate(14deg)'),(50,'translate(-18px,8px) rotate(-6deg)'),(100,'translate(0,0) rotate(14deg)')],5,'ease-in-out')+'</g>')
    x+=once(strider(206,344,.62,2))+once(strider(-90,304,.7,4))
    pk,bl,vi,wh='#e48ab2','#7f8be0','#b18adf','#f3eefb'
    x+=bush(394,404,.92,t,-70,[(-4,4,17,pk),(-24,-14,14,bl),(-20,18,13,vi)],0,3)+bush(-4,410,.8,t,62,[(4,4,16,bl),(24,-10,13,pk)],2,5)+bush(400,186,.8,t,-82,[(-4,-4,16,vi),(-22,12,14,pk),(-12,-26,12,wh)],3,7)
    x+=bush(-386,410,.9,t,60,[(6,2,17,vi),(28,-10,14,wh)],1,9)+bush(-214,432,.8,t,0,[(-10,-14,15,pk),(14,-18,14,bl)],3,11)+bush(778,404,.9,t,-64,[(-6,2,17,bl),(-28,-10,14,pk)],2,13)+bush(584,434,.8,t,0,[(-12,-14,14,vi),(12,-18,15,pk)],1,15)
    if lit: x+=''.join(S.A("bob",S.A("tw",S.glow(a,b,26,"#ffcf70",.95),q,1.8)+f'<path d="M{a-7} {b-7}h14v14h-14z" fill="#8a5636"/><path d="M{a-5.5} {b-5.5}h11v11h-11z" fill="#ffe3a0"/><circle cx="{a}" cy="{b}" r="2.600" fill="#fff8e0"/>',q,3.5) for q,(a,b) in enumerate([(186,232),(280,212),(338,372),(-60,228),(-176,232),(500,300),(650,232)]))
    else: x+=once(S.dragonfly(244,228,t,2))+once(S.dragonfly(-150,292,t,4))+once(S.dragonfly(600,312,t,3))+S.butterfly(322,366,m('#f3a25c'),2)
    if nt: x+=''.join(S.A('swim',S.A('tw',S.glow(R.uniform(10,375)+(q%3-1)*PER,R.uniform(200,390),8,'#e8ff9a',.95),q,1.5),q*2,9) for q in range(18))
    x+=''.join(leaf(k,(k*53)%330+(k%3-1)*PER+8,R.uniform(150,300),m(R.choice(['#f9c6d6','#ffffff','#d9c6f6'])),R.uniform(9,15),R.uniform(0,15),R.uniform(30,60),R.uniform(80,140)) for k in range(24))
    return x
S.ENV['lotos']=('Lotosová laguna',lotos)
