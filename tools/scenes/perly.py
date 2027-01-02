"""Perlové moře: dno s otevřenými perlorodkami. Kreslí se v celé šířce krajiny (-400…790) jako `fuji.py`."""
import math,random
import scenes as S, live as L
from live import P,wob,cross,school,jfloat,stream,kelp,seahorse
from fuji import m_,once,bump,PER
def edge(x,y,amp,seed,bush=0):
    """Obrys dna; na krajích polí má vždy stejnou výšku. `bush` = drobné kudrny keřů."""
    R=random.Random(seed*97+math.floor(x/PER)); w=[(amp*R.uniform(.5,1),n,R.random()) for n in (1,2,3)]
    b=0
    if bush:
        for n,h in ((9,1),(17,.6),(31,.35)): b+=h*abs(math.sin(math.pi*(n*(x%PER)/PER)+.5*math.sin(6*math.pi*(x%PER)/PER)))
    return y+bump(x,*w)-bush*b
def ridge(y,amp,c,seed,bush=0,line=None,a=.1,b=.2,step=5):
    f=lambda q:edge(q,y,amp,seed,bush); pts=' '.join(f'{x} {f(x):.1f}' for x in range(-400,801,2 if bush else step))
    return S.hill(f'M-400 440L{pts}L800 440z',c,a,b)+(f'<path d="M{pts}" fill="none" stroke="{line}" stroke-width="1.700" opacity=".6"/>' if line else ''),f
def rib(n,r,c,w,o=1): return f'<g stroke="{c}" stroke-width="{w}" stroke-linecap="round" opacity="{o}">'+''.join(f'<path d="M{5*math.sin(a):.1f} {-4*math.cos(a):.1f}L{r*.86*math.sin(a):.1f} {-r*.95*math.cos(a)-2:.1f}"/>' for a in [(-1.15+2.3*k/(n-1)) for k in range(n)])+'</g>'
def fanlid(r,n=9):
    p=[(r*1.02*math.sin(a),-r*math.cos(a)*1.02-3) for a in [(-1.5+3*k/n) for k in range(n+1)]]
    return f'M{-r*.62:.1f} 1L{p[0][0]:.1f} {p[0][1]:.1f}'+''.join(f'Q{(u[0]+v[0])*.56:.1f} {(u[1]+v[1])*.56:.1f} {v[0]:.1f} {v[1]:.1f}' for u,v in zip(p,p[1:]))+f'L{r*.62:.1f} 1z'
def pearl(x,y,s,t,dl,big=False):
    """Otevřená lastura s perlou, víko se občas přivře."""
    m=m_(t); nt=t=='noc'; q=(lambda c:S.mix(c,'#6a62c0',.16)) if nt else m
    i,d=S.grad((0,q('#fff3f2')),(.55,q('#fbd0d6')),(1,q('#e69bb4')))
    lid=d+f'<path d="{fanlid(25)}" fill="url(#{i})"/>'+rib(9,25,q('#e58fab'),1.3,.55)+f'<path d="M-17-16C-12-25-4-28 4-27" stroke="#fff" stroke-width="2.400" opacity=".7" fill="none" stroke-linecap="round"/>'
    low=f'<path d="M-24-3C-16 2 16 2 24-3 24 11 12 15 0 15S-24 11-24-3z" fill="{q("#d987a4")}"/><path d="M-24-3c4 5 7 5 10 2 3 4 7 4 10 1 3 3 7 3 9 0 3 3 7 3 9-1 3 3 6 2 10-2 0 5-3 8-6 9C6 9-8 9-18 6c-3-1-6-4-6-9z" fill="{q("#f9cdd6")}"/><path d="M-13 8l-3 4M-5 10l-1 4M5 10l1 4M13 8l3 4" stroke="{q("#b96488")}" stroke-width="1.300" stroke-linecap="round" opacity=".6"/>'
    j,e=S.rad(q('#8c3f63'),.95)
    return f'<g transform="translate({x} {y}) scale({s})"><ellipse cy="14" rx="27" ry="4" fill="#06122e" opacity=".22"/>'+S.A('tw',S.glow(0,-12,54,'#ffdfe6',.62 if nt else .5),dl,3.2)+P(lid,8,[(0,'scaleY(1)'),(40,'scaleY(1.03)'),(52,'scaleY(.46)'),(60,'scaleY(.46)'),(74,'scaleY(1.05)'),(100,'scaleY(1)')],dl,'ease-in-out','50% 100%')+f'<path d="M-22-3C-12-8 12-8 22-3 14 3-14 3-22-3z" fill="{q("#8c3f63")}"/>{low}'+S.glow(0,-6,13,'#fff',.8)+f'<circle cy="-6" r="7" fill="{q("#fff6ef")}"/><circle cx="1" cy="-4.500" r="5" fill="{q("#f3d9e2")}" opacity=".6"/><circle cx="-2.300" cy="-8.500" r="2.300" fill="#fff"/></g>'
def spark(x,y,s,dl): return S.A('tw',S.star(x,y,s,'#fff'),dl,1.7)
def clam(x,y,s,t):
    """Zavřená lastura s bílou vlnkou."""
    m=m_(t); a,b=m('#a99fd8'),m('#7f78b8'); i,d=S.grad((0,S.lt(a,.15)),(1,b))
    return f'{d}<g transform="translate({x} {y}) scale({s})"><ellipse cy="13" rx="22" ry="3.500" fill="#06122e" opacity=".2"/><path d="M-22 0C-20-19 20-19 22 0 19 15-19 15-22 0z" fill="url(#{i})"/><path d="M-13-10-9-2M-5-13-4-3M5-13 4-3M13-10 9-2M-12 10-9 4M0 12V5M12 10 9 4" stroke="{S.dkn(b,.12)}" stroke-width="1.300" stroke-linecap="round" opacity=".7"/><path d="M-21 0c3 4 5 4 7 0 2 4 5 4 7 0 2 4 5 4 7 0 2 4 5 4 7 0 2 4 5 4 7 0 2 4 4 4 7 0" stroke="#fff" stroke-width="1.900" opacity=".88" fill="none" stroke-linecap="round" stroke-linejoin="round"/></g>'
def table(x,y,s,t,c):
    """Stolový korál v patrech."""
    c=m_(t)(c); d=S.dkn(c,.3); o=f'<path d="M-4 2C-2-10-3-20-5-30h10C3-20 3-10 6 2z" fill="{d}"/><path d="M-2-14C-12-18-18-20-22-24M2-20c8-4 14-6 18-10" stroke="{d}" stroke-width="4" stroke-linecap="round"/>'
    for a,b,w in ((-16,-24,24),(13,-31,27),(-4,-43,30)):
        o+=f'<path d="M{a-w} {b}c3 8 {w*2-3} 8 {w*2} 0z" fill="{d}"/><ellipse cx="{a}" cy="{b}" rx="{w}" ry="5" fill="{c}"/><ellipse cx="{a-2}" cy="{b-1.3}" rx="{w*.8:.0f}" ry="2.900" fill="{S.lt(c,.25)}"/>'+''.join(f'<path d="M{a-w*.85+k*w*.19:.1f} {b+3.4}v2.600" stroke="{S.lt(c,.1)}" stroke-width="1.100" opacity=".7"/>' for k in range(1,9))
    return f'<g transform="translate({x} {y}) scale({s})">{o}</g>'
def tree(x,y,s,c,seed):
    """Tmavý větvený korál."""
    R=random.Random(seed); d=[]
    def br(a,b,an,l,w,k):
        X,Y=a+math.cos(an)*l,b+math.sin(an)*l; d.append(f'<path d="M{a:.1f} {b:.1f}Q{(a+X)/2+R.uniform(-2,2):.1f} {(b+Y)/2:.1f} {X:.1f} {Y:.1f}" stroke-width="{w:.1f}"/>')
        if k:
            for g in ((-1,1) if k<4 else (-1,0,1)): br(X,Y,an+g*R.uniform(.3,.55),l*R.uniform(.66,.84),w*.68,k-1)
    br(0,2,-math.pi/2,16,5.2,5); return f'<g transform="translate({x} {y}) scale({s})" stroke="{c}" fill="none" stroke-linecap="round">{"".join(d)}</g>'
def tuft(x,y,h,c,n=7,seed=1):
    R=random.Random(seed); return f'<g stroke="{c}" stroke-width="2" fill="none" stroke-linecap="round">'+''.join(f'<path d="M{x+(k-n/2)*2.2:.1f} {y}q{(k-n/2)*.6:.1f} {-h*.5:.0f} {(k-n/2)*R.uniform(1.8,3.2):.1f} {-h*R.uniform(.6,1):.0f}"/>' for k in range(n))+'</g>'
def mound(x,y,w,c): return f'<path d="M{x-w} {y+1}C{x-w*.7:.0f} {y-w*.8:.0f} {x+w*.7:.0f} {y-w*.8:.0f} {x+w} {y+1}z" fill="{c}"/><path d="M{x-w*.5:.0f} {y-w*.34:.0f}q{w*.4:.0f} {-w*.25:.0f} {w*.8:.0f} {-w*.05:.0f}" stroke="{S.lt(c,.35)}" stroke-width="1.400" fill="none" stroke-linecap="round" opacity=".7"/>'
def ruins(x,y,s,c):
    """Sloupy dávného chrámu."""
    l,d=S.lt(c,.14),S.dkn(c,.2); col=lambda a,h,cap=1:f'<path d="M{a-8} 4h16v-{h}h-16z" fill="{c}"/><path d="M{a-8} 4h4v-{h}h-4z" fill="{l}"/><path d="M{a-1} 0v-{h-6}M{a+3} 0v-{h-6}" stroke="{d}" stroke-width="1.200" opacity=".7"/><path d="M{a-11} 4h22v-6h-22z" fill="{l}"/>'+(f'<path d="M{a-12} {4-h}h24l-3-8h-18z" fill="{l}"/>' if cap else f'<path d="M{a-8} {5-h}l4-5 4 3 4-6 4 8z" fill="{c}"/>')
    return f'<g transform="translate({x} {y}) scale({s})">{col(-44,74)}{col(-12,74)}{col(22,48,0)}{col(54,26,0)}<path d="M-60-78h66v-10h-66z" fill="{c}"/><path d="M-60-88h66l-6-6h-50z" fill="{l}"/><path d="M-57-83h60" stroke="{d}" stroke-width="1.500" opacity=".6" stroke-dasharray="4 4"/><path d="M26 6l34-8 3 9-34 6z" fill="{l}"/></g>'
def starfish(x,y,r,c,a): return f'<g transform="translate({x} {y}) rotate({a}) scale(1 .7)">'+''.join(f'<path d="M0 {-r}C{r*.28:.1f} {-r*.5:.1f} {r*.3:.1f} 0 0 {r*.2:.1f} {-r*.3:.1f} 0 {-r*.28:.1f} {-r*.5:.1f} 0 {-r}z" transform="rotate({k*72})" fill="{c}"/>' for k in range(5))+f'<g fill="{S.lt(c,.5)}">'+''.join(f'<circle r="1" cy="{-r*.5:.1f}" transform="rotate({k*72})"/>' for k in range(5))+'</g></g>'
def trop(x,y,s,c,c2,t,dur,dl,left=False):
    """Kulatější rybka se svislými pruhy, pluje sama."""
    m=m_(t); c,c2=m(c),m(c2); f=-1 if left else 1
    b=f'<g transform="scale({s*f} {s})"><g transform="translate(0 0)">'+wob(f'<path d="M-13 0l-11-9c2 6 2 12 0 18z" fill="{c2}"/>',14,.6,dl,'100% 50%')+f'<path d="M-8-9C-4-20 8-18 10-9zM-8 9C-4 19 6 17 8 9z" fill="{c2}"/><path d="M-15 0C-8-13 10-14 19-1 10 13-8 13-15 0z" fill="{c}"/><path d="M-4-10c-2 6-2 14 0 20h5c-2-6-2-14 0-20zM8-9c-1 6-1 12 0 18h3c-1-6-1-12 0-18z" fill="#fff" opacity=".85"/><circle cx="14" cy="-3" r="2" fill="#fff"/><circle cx="14.500" cy="-3" r="1.100" fill="#1c2444"/></g></g>'
    return cross(f'<g transform="translate(0 {y})">{b}</g>',dur,dl,left=left,wob=9)
def perly(t,**_):
    m=m_(t); nt=t=='noc'
    top,mid,bot,b1,b2,g1,g2,line=dict(rano=('#4f97a4','#3a82a6','#25608f','#3a7ea0','#2c6a92','#20547f','#173f68','#9fd9dc'),den=('#4aa0b8','#2b76a9','#1c5088','#3079a8','#256699','#1b4f84','#133a6b','#8fd3ea'),zapad=('#a95676','#7c4d8d','#3f3876','#754c8c','#5b4184','#443674','#2e295c','#f3b2b8'),noc=('#1b2a6c','#152159','#0b1236','#1d2b6b','#18245c','#121b4a','#0b1235','#6f86d8'))[t]
    ray=dict(rano='#fff0c8',den='#d4f6f6',zapad='#ffc8a0',noc='#9fb6ff')[t]; ro=dict(rano=.3,den=.3,zapad=.3,noc=.15)[t]
    i,d=S.grad((0,top),(.38,mid),(1,bot)); x=d+f'<rect x="-400" width="1200" height="430" fill="url(#{i})"/>'
    x+=''.join(S.glow(a,-30,230,ray,.34 if not nt else .2) for a in (290,-97,677))
    def beam(a,w,q,o):
        i,g=S.grad((0,ray),(.5,ray),(1,ray)); g=f'<linearGradient id="{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{ray}" stop-opacity="{o}"/><stop offset=".55" stop-color="{ray}" stop-opacity="{o*.45:.2f}"/><stop offset="1" stop-color="{ray}" stop-opacity="0"/></linearGradient>'
        return g+f'<path d="M{a} -30h{w}l{q} 340h-{w*2.3:.0f}z" fill="url(#{i})" style="filter:blur(4px)"/>'
    for c in (-PER,0,PER): x+=''.join(beam(c+a,w,q,ro*.7) for a,w,q in [(150,14,-110),(230,10,-118),(330,22,-120),(268,30,-130)])
    f1,_=ridge(240,13,b1,3,5,a=.16,b=.1); x+=f1
    x+=once(ruins(-196,262,1.02,S.lt(b2,.1)))
    f2,e2=ridge(274,11,b2,8,6,a=.1,b=.2); x+=f2
    x+=''.join(tree(a,e2(a)+12,s,S.dkn(b2,.1),k+2) for k,(a,s) in enumerate([(122,1.05),(-60,1),(-330,1.15),(452,1.1),(700,1.05)]))
    x+=''.join(P(beam(a,w,q,ro),9+k%4,[(0,'translateX(-10px)',.35),(50,'translateX(12px)',1),(100,'translateX(-10px)',.35)],k*2.3,'ease-in-out') for k,(a,w,q) in enumerate([(190,26,-120),(296,18,-112),(362,24,-128),(-214,26,-120),(-60,20,-112),(590,26,-120),(716,20,-112)]))
    x+=once(cross(f'<g transform="translate(0 190) scale(.7)" opacity=".8">{L.whale(S.lt(b1,.08),t)}</g>',86,50,left=True,wob=7))
    x+=once(school([(0,210),(24,201),(28,220),(50,209),(56,226),(78,214)],m('#f6c667'),m('#e0893a'),.5,35,20,True,5))+once(school([(0,256),(26,249),(30,266),(54,258)],m('#9fd4ff'),m('#5f93d9'),.48,43,22,False,6))+once(school([(0,232),(22,240),(30,226)],m('#ff9f8c'),m('#d9705f'),.5,39,6,True,9))
    x+=once(trop(0,246,.62,'#f58a4b','#d9622f',t,52,30))+once(trop(0,268,.5,'#f6c25a','#d98f3a',t,47,8,True))
    for k,(a,b,s,c) in enumerate([(104,232,.6,'#b9c6ff'),(344,222,.66,'#f0a6dc'),(-106,214,.86,'#b9a8ff'),(-318,236,.6,'#f0a6dc'),(500,216,.84,'#f0a6dc'),(706,234,.62,'#8fe0e6')]): x+=jfloat(a,b,s,S.lt(m(c),.1) if nt else m(c),k*2.1)
    x+=once(f'<g transform="translate(634 186)">{S.turtle(0,0,1.05,S.lt(b1,.3))}</g>')
    # střední dno
    f3,e3=ridge(322,8,g1,12,0,line,a=.12,b=.22)
    x+=''.join(tuft(a,e3(a)+6,h,S.lt(g1,.13),9,a) for a,h in [(38,26),(206,22),(250,18),(-30,24),(-250,24),(-356,26),(424,24),(560,22),(740,26)])+f3
    x+=''.join(tree(a,e3(a)+8,s,S.dkn(g1,.25),k+20) for k,(a,s) in enumerate([(18,.9),(-140,.95),(-300,.8),(646,.95)]))
    x+=''.join(mound(a,e3(a)+3,w,m(c)) for a,w,c in [(98,9,'#8f7fd8'),(236,11,'#c86bb0'),(370,9,'#8f7fd8'),(-76,10,'#c86bb0'),(-228,9,'#8f7fd8'),(470,10,'#8f7fd8'),(590,11,'#c86bb0')])
    x+=table(314,e3(314)+6,.72,t,'#ef9a4a')+table(-180,e3(-180)+6,.8,t,'#e8748e')+table(540,e3(540)+6,.8,t,'#ef9a4a')+clam(168,e3(168)+1,.62,t)+clam(262,e3(262)+1,.56,t)+clam(-52,e3(-52)+1,.62,t)+clam(-276,e3(-276)+1,.6,t)+clam(430,e3(430)+1,.62,t)+clam(672,e3(672)+1,.6,t)
    x+=''.join(once(pearl(a,e3(a)-4,s,t,k*1.7)) for k,(a,s) in enumerate([(60,.74),(356,.7),(-114,.72),(-334,.7),(488,.72),(730,.72)]))
    nemo=S.fish(t,.03)
    x+=f'<g transform="translate(160 262) scale(.56)">{P(nemo,18,[(0,"translate(0,0)"),(14,"translate(-90px,-14px) rotate(5deg)"),(21,"translate(-150px,-4px) scaleX(1)"),(25,"translate(-150px,-4px) scaleX(-1)"),(44,"translate(10px,-34px) scaleX(-1) rotate(7deg)"),(62,"translate(112px,-20px) scaleX(-1) rotate(-5deg)"),(70,"translate(122px,0) scaleX(-1)"),(74,"translate(122px,0) scaleX(1)"),(88,"translate(64px,12px) rotate(3deg)"),(100,"translate(0,0)")],2)}</g>'
    # přední dno
    f4,e4=ridge(372,6,g2,21,0,line,a=.1,b=.3)
    x+=''.join(tuft(a,e4(a)+6,h,S.lt(g2,.16),9,a+5) for a,h in [(20,24),(172,28),(192,22),(292,24),(376,26),(-90,26),(-168,22),(-300,26),(440,24),(556,26),(690,24)])+f4
    x+=''.join(tree(a,e4(a)+8,s,S.mix(S.dkn(g2,.1),m('#8a4f86'),.45),k+40) for k,(a,s) in enumerate([(182,.72),(-70,.75),(-250,.7),(470,.75),(610,.7)]))
    x+=''.join(mound(a,e4(a)+3,w,m(c)) for a,w,c in [(116,8,'#8f7fd8'),(262,7,'#8f7fd8'),(-190,9,'#c86bb0'),(570,8,'#c86bb0')])+clam(142,e4(142)+3,.82,t)+clam(20,e4(20)+5,.66,t)+clam(360,e4(360)+4,.82,t)+clam(-36,e4(-36)+4,.8,t)+clam(-290,e4(-290)+4,.82,t)+clam(426,e4(426)+4,.74,t)+clam(660,e4(660)+4,.82,t)
    x+=starfish(210,390,8,m('#f08a6a'),12)+starfish(-120,392,8,m('#f6c667'),30)+starfish(700,392,8,m('#f08a6a'),-10)
    x+=''.join(once(pearl(a,e4(a)-3,s,t,k*2.1+.6)) for k,(a,s) in enumerate([(74,.94),(232,.9),(316,.98),(-140,.94),(-340,.94),(510,.94),(744,.94)]))+once(pearl(616,e4(616)-6,1.7,t,3.3))
    x+=''.join(spark(a,b,5,k*.6) for k,(a,b) in enumerate([(92,340),(334,336),(74,300),(248,344),(-122,342),(-322,340),(528,340),(650,316),(368,300)]))
    for k,a in enumerate([60,232,356,-114,-340,488,616]): x+=stream(a,[300,348,300,300,346,300,330][k],4,k*1.3,170)
    x+=once(f'<g transform="translate(290 388)">'+P(L.crab(.46,m('#ef6a4c')),14,[(0,'translate(0,0)'),(40,'translate(-44px,2px)'),(50,'translate(-44px,2px)'),(92,'translate(10px,0)'),(100,'translate(0,0)')],3)+'</g>')
    x+=once(f'<g transform="translate(-206 318)">'+P(seahorse(.85,m('#f8c95a'),m('#e8954a')),6,[(0,'translate(0,6px) rotate(-5deg)'),(50,'translate(5px,-9px) rotate(6deg)'),(100,'translate(0,6px) rotate(-5deg)')],1,'ease-in-out')+'</g>')
    k=S.dkn(g2,.35); x+=''.join(once(kelp(a,446,h,k,q*.9,f)) for q,(a,h,f) in enumerate([(-2,128,1),(390,118,-1),(-388,126,1),(776,122,1)]))
    return x
S.ENV['perly']=('Perlové moře',perly)
