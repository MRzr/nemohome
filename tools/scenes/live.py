"""Další detaily a pohyb ve scénách. Vše se kreslí v souřadnicích celé krajiny (-387…777), takže plynule pluje i přes okraje polí."""
import math,random,itertools
S=None; KF=[]; _k=itertools.count()
def P(x,dur,frames,dl=0,ease='linear',org='50% 50%'):
    """Vlastní pohyb: frames = [(procenta, transform[, opacity])]."""
    n=f'p{next(_k)}'
    b=''.join(f'{f[0]}%{{transform:{f[1]}'+(f';opacity:{f[2]}' if len(f)>2 else '')+'}' for f in frames)
    KF.append(f'@keyframes {n}{{{b}}}.k-{n}{{animation:{n} {dur}s {ease} infinite!important;animation-delay:{-dl}s!important;transform-origin:{org}!important}}')
    return f'<g class="k-{n}">{x}</g>'
def tr(x,y,s=1,r=0,o=1): return lambda q:f'<g transform="translate({x} {y}) rotate({r}) scale({s})" opacity="{o}">{q}</g>'
def cross(x,dur,dl,x0=-430,x1=820,left=False,wob=5):
    a,b=(x1,x0) if left else (x0,x1); n=8
    return P(x,dur,[(round(100*i/n,1),f'translate({a+(b-a)*i/n:.0f}px,{wob*math.sin(i*math.pi/2):.1f}px)') for i in range(n+1)],dl)
def wob(x,a,dur,dl=0,org='50% 50%'): return P(x,dur,[(0,f'rotate({-a}deg)'),(50,f'rotate({a}deg)'),(100,f'rotate({-a}deg)')],dl,'ease-in-out',org)
def pulse(x,dur,dl=0,a=.82): return P(x,dur,[(0,'scale(1,1)'),(45,f'scale({a},1.12)'),(100,'scale(1,1)')],dl,'ease-in-out','50% 0')

# ---------- pod vodou
def sfish(s,c,c2,dl=0,f=1):
    lt,dk=S.lt,S.dkn
    return f'<g transform="scale({s*f} {s})"><g transform="translate(-16 0)">'+wob(f'<path d="M28 0c6-7 10-9 14-8-2 5-2 11 0 16-4 1-8-1-14-8z" fill="{c2}"/>',16,.5,dl,'0 50%')+f'<path d="M12-8c4-6 12-7 16-4-2 4-5 6-8 7zM14 8c3 5 8 6 11 4-1-3-4-5-7-6z" fill="{c2}"/><path d="M0 1C5-9 21-11 31-1c-9 10-25 11-31 2z" fill="{c}"/><path d="M4-3C10-8 20-8 26-3 18-5 10-5 4-3z" fill="{lt(c,.4)}" opacity=".8"/><path d="M13-7.500c-2 5-2 10 0 15" stroke="{c2}" stroke-width="2.200" fill="none"/><circle cx="6" cy="-1" r="2" fill="#fff"/><circle cx="5.600" cy="-1" r="1.100" fill="#1c2444"/></g></g>'
def school(pts,c,c2,s,dur,dl,left=True,seed=1):
    R=random.Random(seed); o=''
    for i,(x,y) in enumerate(pts):
        o+=f'<g transform="translate({x} {y})">'+P(sfish(s*R.uniform(.85,1.15),c,c2,R.random(),1 if left else -1),R.uniform(2.4,3.8),[(0,'translate(0,0)'),(50,f'translate({R.uniform(-7,7):.1f}px,{R.uniform(-6,6):.1f}px)'),(100,'translate(0,0)')],R.uniform(0,3),'ease-in-out')+'</g>'
    return cross(o,dur,dl,left=left,wob=8)
def whale(c,t):
    l=S.lt(c,.1)
    return wob(f'<path d="M104 4c16-2 26-10 30-20 6 6 14 8 22 4-4 14-14 22-24 24 8 4 14 12 14 22-8-2-14-2-20 2 0-10-8-18-22-20z" fill="{c}"/>',7,4.2,0,'0 50%')+f'<path d="M0 6C2-22 38-36 74-22c20 8 32 18 46 24-10 14-36 30-70 30C20 32 0 24 0 6z" fill="{c}"/><path d="M2 12c16 8 40 8 62-2-8 16-26 22-36 22C14 30 4 24 2 12z" fill="{l}"/><path d="M10 15q20 5 40-1M14 20q16 4 30-1M20 25q10 2 20-1" stroke="{c}" stroke-width="1.300" fill="none"/>'+wob(f'<path d="M44 18c2 14 12 24 26 26-2-12-6-20-14-28z" fill="{c}"/>',9,3.6,1,'0 0')+f'<circle cx="17" cy="3" r="1.800" fill="{l}"/>'
def jelly(s,c,dl):
    ten=''.join(wob(f'<path d="M{a} 3c-5 9 5 12 0 {22+abs(a)%3*4}" stroke="{S.lt(c,.15)}" stroke-width="2" fill="none" stroke-linecap="round" opacity=".8"/>',7,2+i*.25,i*.4,'50% 0') for i,a in enumerate((-10,-5,0,5,10)))
    return S.glow(0,-2,30*s,c,.35)+f'<g transform="scale({s})">{ten}'+pulse(f'<path d="M-16 2C-17-22 17-22 16 2c-3 3-6-1-8 2-3 3-5-1-8 2-3-3-5 1-8-2-2-3-5 1-8-2z" fill="{c}" opacity=".88"/><path d="M-9-5c1-6 5-9 9-9" stroke="#fff" stroke-width="2.200" stroke-linecap="round" fill="none" opacity=".7"/>',2.2,dl)+'</g>'
def jfloat(x,y,s,c,dl): return f'<g transform="translate({x} {y})">'+P(jelly(s,c,dl),11,[(0,'translate(0,12px) rotate(-4deg)'),(35,'translate(9px,-22px) rotate(5deg)'),(70,'translate(-5px,-12px) rotate(-3deg)'),(100,'translate(0,12px) rotate(-4deg)')],dl,'ease-in-out')+'</g>'
def seahorse(s,c,c2): return f'<g transform="scale({s})">'+wob(f'<path d="M6-4c7-2 11 2 10 9-5 1-9-1-11-4z" fill="{c2}" opacity=".9"/>',14,.35,0,'0 50%')+f'<path d="M-3-22c6-4 13 0 12 7-1 6-4 8-3 14 2 9-1 16-8 19-5 2-9 0-9-4 0-3 4-4 5-1 1 2 4 0 4-4-1-5-6-9-6-16 0-5 3-7 3-10-3 0-8 3-11 1 0-3 5-4 13-6z" fill="{c}"/><path d="M3-23l-1-5 4 3 3-3 0 5z" fill="{c2}"/><path d="M-4-4q4 2 9-1M-4 1q4 2 9-1M-2 6q4 1 6-2" stroke="{c2}" stroke-width="1.500" fill="none"/><circle cx="1" cy="-17" r="1.600" fill="#2a2030"/></g>'
def crab(s,c):
    dk=S.dkn(c,.25); leg=lambda f:''.join(wob(f'<path d="M{f*12} {4+i*2}q{f*9} {-3+i*2} {f*(13-i)} {7+i}" stroke="{dk}" stroke-width="2.600" fill="none" stroke-linecap="round"/>',10,.4,i*.13,('0 0' if f>0 else '100% 0')) for i in range(3))
    claw=lambda f,dl:wob(f'<path d="M{f*12}-2q{f*10}-2 {f*11}-12" stroke="{dk}" stroke-width="3" fill="none"/><path d="M{f*23}-13c{-f*9}-2 {-f*8}-14 {f*1}-15l{-f*1} 7 {f*6}-5c{f*3} 7 {f*0} 13 {-f*6} 13z" fill="{c}"/>',13,1.7,dl,('0 100%' if f>0 else '100% 100%'))
    return f'<g transform="scale({s})">{leg(1)}{leg(-1)}{claw(1,0)}{claw(-1,.7)}<path d="M-5-8v-6M5-8v-6" stroke="{dk}" stroke-width="2"/><circle cx="-5" cy="-15" r="3.600" fill="#fff"/><circle cx="5" cy="-15" r="3.600" fill="#fff"/><circle cx="-4.500" cy="-15" r="1.800" fill="#2a2030"/><circle cx="5.500" cy="-15" r="1.800" fill="#2a2030"/><path d="M-16 1C-15-12 15-12 16 1c0 10-32 10-32 0z" fill="{c}"/><path d="M-9-5q5-4 11-3" stroke="#fff" stroke-width="2" opacity=".5" fill="none" stroke-linecap="round"/><path d="M-4 2q4 3 8 0" stroke="{dk}" stroke-width="1.600" fill="none" stroke-linecap="round"/></g>'
def stream(x,y,n,dl,h=190,c='#d8f5fa'):
    R=random.Random(x); o=''
    for i in range(n):
        r=R.uniform(1.6,5); w=R.uniform(4,11)
        o+=P(f'<g><circle cx="{x}" cy="{y}" r="{r:.1f}" fill="#fff" fill-opacity=".12" stroke="{c}" stroke-width="1.300"/><path d="M{x-r*.5:.1f} {y-r*.3:.1f}q{r*.2:.1f}-{r*.5:.1f} {r*.6:.1f}-{r*.4:.1f}" stroke="#fff" stroke-width="1.100" fill="none" stroke-linecap="round"/></g>',R.uniform(5,7.5),[(0,'translate(0,0) scale(.4)',0),(8,'translate(0,-10px) scale(.7)',.95),(35,f'translate({w:.0f}px,-{h*.35:.0f}px) scale(.9)',.95),(65,f'translate(-{w:.0f}px,-{h*.66:.0f}px)',.85),(92,f'translate({w*.6:.0f}px,-{h*.93:.0f}px) scale(1.1)',.7),(100,f'translate({w*.6:.0f}px,-{h}px) scale(1.4)',0)],dl+i*6/n)
    return o
def caust(y0,y1,x0,x1,c,o,n=10):
    R=random.Random(4); return ''.join(P(f'<path d="M{(x:=R.uniform(x0,x1)):.0f} {(y:=R.uniform(y0,y1)):.0f}q10-5 22 0t24-1" stroke="{c}" stroke-width="2" fill="none" stroke-linecap="round"/>',R.uniform(3,5),[(0,'translateX(-8px) scaleX(.6)',0),(50,'translateX(4px) scaleX(1.2)',o),(100,'translateX(14px) scaleX(.7)',0)],R.uniform(0,5)) for _ in range(n))
def kelp(x,y,h,c,dl,f=1):
    l=S.lt(c,.12); o=''; 
    for i in range(7):
        Y=-h*(.12+i*.125); g=(1 if i%2 else -1)*f; o+=f'<path d="M0 {Y:.0f}c{g*10} {-4} {g*22} {-14} {g*24} {-30} {-g*14} {4} {-g*24} {14} {-g*24} {30}z" fill="{l if i%2 else c}"/>'
    return f'<g transform="translate({x} {y})">'+wob(f'<path d="M0 0C-8 {-h*.3:.0f} 8 {-h*.6:.0f} 0 {-h}" stroke="{c}" stroke-width="5" fill="none" stroke-linecap="round"/>{o}',3.5,5,dl,'50% 100%')+'</g>'
def utes_back(t,C):
    lt,m=S.lt,lambda c:S.mix(c,*S.AMB[t]); nt=t=='noc'; c=S.mix(C[3],C[1],.45)
    x=cross(f'<g transform="translate(0 188) scale(.92)" opacity=".8">{whale(S.lt(C[1],.13),t)}</g>',74,46,left=True,wob=7)
    x+=school([(0,232),(24,222),(26,242),(50,232),(50,214),(72,224),(76,244),(98,234),(100,216),(122,228)],lt(C[3],.3),lt(C[3],.16),.42,44,27,True,3)
    R=random.Random(11)
    x+=''.join(f'<circle cx="{R.uniform(-380,770):.0f}" cy="{R.uniform(40,200):.0f}" r="{R.uniform(.7,1.7):.1f}" fill="#fff" opacity=".35"/>' for _ in range(60))
    return x
def utes_mid(t,C):
    m=lambda c:S.mix(c,*S.AMB[t]); nt=t=='noc'
    x=school([(0,206),(26,196),(30,216),(56,204),(58,222),(84,212)],m('#f6c667'),m('#e0893a'),.62,30,19.5,True,5)
    x+=school([(0,252),(30,244),(34,262),(62,254)],m('#8fdff0'),m('#4d9fd0'),.66,38,17,False,6)
    L=[(326,236,.62,'#f0a6dc'),(70,214,.8,'#a9b4ff'),(-120,206,.95,'#f0a6dc'),(-262,238,.6,'#8fe0e6'),(520,212,.9,'#a9b4ff'),(676,234,.62,'#f0a6dc')]
    x+=''.join(jfloat(a,b,s,c if nt else m(c),i*2.3) for i,(a,b,s,c) in enumerate(L))
    return x
def utes_front(t,C):
    m=lambda c:S.mix(c,*S.AMB[t]); lt=S.lt
    x=caust(352,398,-380,770,C[6],.5 if t!='noc' else .3,26)
    for i,(a,b) in enumerate([(300,368),(-240,378),(560,380)]): x+=f'<g transform="translate({a} {b})">'+P(crab(.62,m('#ef6a4c')),13,[(0,'translate(0,0)'),(8,'translate(0,0)'),(40,'translate(58px,4px)'),(52,'translate(58px,4px)'),(90,'translate(-8px,0)'),(100,'translate(0,0)')],3+i*4)+'</g>'
    for i,(a,b,c,d) in enumerate([(124,300,'#f8c95a','#e8954a'),(-60,312,'#f29a8b','#d9705f'),(590,316,'#f8c95a','#e8954a')]): x+=f'<g transform="translate({a} {b})">'+P(seahorse(.95,m(c),m(d)),6,[(0,'translate(0,6px) rotate(-5deg)'),(50,'translate(5px,-9px) rotate(6deg)'),(100,'translate(0,6px) rotate(-5deg)')],i*2,'ease-in-out')+'</g>'
    for i,a in enumerate([108,330,-262,548]): x+=stream(a,[352,368,362,364][i],6,i*1.3)
    k=S.dkn(m('#3f8f74'),.34)
    x+=''.join(kelp(a,440,h,S.mix(k,C[2],.35),i*.9,f) for i,(a,h,f) in enumerate([(4,150,1),(26,104,-1),(388,128,1),(-180,120,1),(-200,86,-1),(-382,140,1),(566,116,-1),(774,142,1)]))
    return x

# ---------- u vody
def gull(s,c): return f'<g transform="scale({s})">'+P(f'<path d="M-2 0C-10-14-24-14-34-6c12-1 22 3 30 9z" fill="{c}"/>',1.1,[(0,'rotate(16deg)'),(50,'rotate(-26deg)'),(100,'rotate(16deg)')],0,'ease-in-out','100% 100%')+P(f'<path d="M2 0C10-14 24-14 34-6c-12-1-22 3-30 9z" fill="{S.dkn(c,.1)}"/>',1.1,[(0,'rotate(-16deg)'),(50,'rotate(26deg)'),(100,'rotate(-16deg)')],0,'ease-in-out','0 100%')+f'<path d="M-9 1c4-5 14-5 20 0-5 6-15 6-20 0z" fill="#fff"/><path d="M11 0l6 2-6 2z" fill="#f2a04a"/><circle cx="8" cy="0" r="1" fill="#333"/></g>'
def balloon(s,t):
    m=lambda c:S.mix(c,*S.AMB[t]); lit=t in('zapad','noc')
    return (S.glow(0,-8,46*s,'#ffcf70',.55) if lit else '')+f'<g transform="scale({s})"><path d="M-9 24-5 36M9 24 5 36" stroke="{m("#6b4030")}" stroke-width="1.300"/><path d="M-26-10C-26-48 26-48 26-10 26 6 12 18 8 26H-8C-12 18-26 6-26-10z" fill="{m("#f08a7a")}"/><path d="M-10-36c-8 18-6 42 4 62h-3C-14 16-26 6-26-10c0-14 7-23 16-26zM10-36c8 18 6 42-4 62h3c5-10 17-20 17-36 0-14-7-23-16-26z" fill="{m("#fff1dc")}"/><path d="M-4-38c-4 20-4 44 0 64h8c4-20 4-44 0-64z" fill="{m("#f8c95a")}"/><path d="M-6 36H6l-1 9H-5z" fill="{m("#a9744a")}"/><path d="M-6 39H6" stroke="{m("#7a4f30")}" stroke-width="1.200"/></g>'
def sboat(s,t,c='#4f86b8'):
    m=lambda q:S.mix(q,*S.AMB[t])
    return f'<g transform="scale({s})">'+wob(f'<path d="M0-40v40" stroke="{m("#6b4030")}" stroke-width="2"/><path d="M-2-38v32h-20c12-8 18-18 20-32z" fill="{m("#fff8ee")}"/><path d="M2-36c12 8 18 20 18 30H2z" fill="{m("#f3c6a8")}"/><path d="M0-40l10 3-10 4z" fill="{m("#f08a7a")}"/><path d="M-24 0h48c-4 13-44 13-48 0z" fill="{m(c)}"/><path d="M-24 0h48l-1 3.500h-46z" fill="{m("#fff1dc")}"/>',4,3.4,0,'50% 100%')+f'<g stroke="#fff" stroke-width="1.600" stroke-linecap="round" opacity=".55"><path d="M-34 10h20M-4 12h30M-20 15h22"/></g></g>'
def hopper(x,y,s,c,c2,dur,dl,w):
    """Malá rybka, která občas vyskočí."""
    cid=f'h{next(_k)}'
    return f'<clipPath id="{cid}"><path d="M{x-60} {y-80}v80H{x+60}v-80z"/></clipPath><g clip-path="url(#{cid})"><g transform="translate({x} {y})">'+P(sfish(s,c,c2),dur,[(0,'translate(24px,20px) rotate(50deg)'),(6,'translate(18px,-6px) rotate(44deg)'),(12,'translate(2px,-24px) rotate(2deg)'),(18,'translate(-14px,-6px) rotate(-44deg)'),(23,'translate(-20px,20px) rotate(-56deg)'),(100,'translate(-20px,20px) rotate(-56deg)')],dl)+'</g></g>'+''.join(P(f'<ellipse cx="{x+a}" cy="{y}" rx="12" ry="3" fill="none" stroke="{w}" stroke-width="1.500"/>',dur,[(0,'scale(.2)',0),(b,'scale(.3)',0),(b+2,'scale(.5)',.9),(b+14,'scale(1.8)',0),(100,'scale(1.8)',0)],dl) for a,b in ((18,3),(-16,18)))
def leaf(i,x,y,c,dur,dl,dx=90,dy=150): return P(f'<path d="M{x} {y}c3-5 9-6 12-3-2 5-8 6-12 3z" fill="{c}"/>',dur,[(0,'translate(0,0) rotate(0)',0),(8,f'translate({dx*.06:.0f}px,{dy*.08:.0f}px) rotate(40deg)',1),(30,f'translate({dx*.5:.0f}px,{dy*.28:.0f}px) rotate(160deg)',1),(55,f'translate({dx*.4:.0f}px,{dy*.55:.0f}px) rotate(230deg)',1),(85,f'translate({dx:.0f}px,{dy*.88:.0f}px) rotate(380deg)',1),(100,f'translate({dx*1.1:.0f}px,{dy}px) rotate(430deg)',0)],dl)
def swell(y0,y1,c,o,n,seed,h=3):
    """Dlouhé vlnky, které putují po hladině."""
    R=random.Random(seed); return ''.join(P(f'<path d="M{(x:=R.uniform(-380,770)):.0f} {(y:=R.uniform(y0,y1)):.0f}q{(w:=R.uniform(9,20)):.0f}-{h*1.6:.0f} {2*w:.0f} 0t{2*w:.0f} 0" stroke="{c}" stroke-width="1.700" fill="none" stroke-linecap="round"/>',R.uniform(4,7),[(0,'translateX(-20px) scaleX(.5)',0),(40,'translateX(-2px)',o),(70,'translateX(12px)',o),(100,'translateX(28px) scaleX(.6)',0)],R.uniform(0,7)) for _ in range(n))
def cat(s,t,c='#f0a860'):
    m=lambda q:S.mix(q,*S.AMB[t]); c=m(c); d=S.dkn(c,.18)
    return f'<g transform="scale({s})">'+wob(f'<path d="M9-2c10 2 14-6 10-14" stroke="{c}" stroke-width="4" fill="none" stroke-linecap="round"/>',13,1.9,0,'0 100%')+f'<path d="M-9 0c-3-16 4-20 9-20s13 6 11 20z" fill="{c}"/><path d="M-10-30l2 8h10l3-8-6 3h-4z" fill="{c}"/><circle cx="-2" cy="-23" r="8" fill="{c}"/><path d="M-4-29v4M0-29v4M5-13h6M5-8h7" stroke="{d}" stroke-width="1.600" stroke-linecap="round"/><path d="M-7-23q1.500 1.500 3 0M0-23q1.500 1.500 3 0M-3-20.500h2" stroke="#3a2733" stroke-width="1.300" fill="none" stroke-linecap="round"/></g>'
def zatoka_back(t,C):
    nt=t=='noc'; x=f'<g transform="translate(300 152)">'+P(balloon(.78,t),19,[(0,'translate(-16px,8px) rotate(-3deg)'),(50,'translate(34px,-16px) rotate(3deg)'),(100,'translate(-16px,8px) rotate(-3deg)')],3,'ease-in-out')+'</g>'
    x+=f'<g transform="translate(-170 150)">'+P(balloon(.6,t),23,[(0,'translate(0,0) rotate(3deg)'),(50,'translate(-30px,-14px) rotate(-3deg)'),(100,'translate(0,0) rotate(3deg)')],8,'ease-in-out')+'</g><g transform="translate(610 156)">'+P(balloon(.66,t),21,[(0,'translate(0,0)'),(50,'translate(28px,12px)'),(100,'translate(0,0)')],5,'ease-in-out')+'</g>'
    return x
def zatoka_mid(t,C):
    m=lambda q:S.mix(q,*S.AMB[t])
    x=swell(282,352,'#fff',.75 if t!='noc' else .4,34,9)
    x+=cross(f'<g transform="translate(0 296)">{sboat(.5,t)}</g>',62,30,x0=-430,x1=820,wob=1.5)
    x+=hopper(300,312,.5,m('#f6c667'),m('#e0893a'),7,1.2,C[5])+hopper(-230,330,.55,m('#8fdff0'),m('#4d9fd0'),8,3,C[5])+hopper(640,344,.5,m('#f29a8b'),m('#d9705f'),9,5,C[5])
    return x
def zatoka_front(t,C):
    m=lambda q:S.mix(q,*S.AMB[t]); nt=t=='noc'; R=random.Random(8)
    x='' if nt else cross('<g transform="translate(0 196)">'+''.join(f'<g transform="translate({a} {b})">{gull(s,m("#f4f4f6"))}</g>' for a,b,s in [(0,0,.62),(46,16,.48),(-38,20,.42)])+'</g>',27,15,wob=14)
    x+=f'<g transform="translate(184 357)">{cat(.72,t)}</g>'
    cs=['#f7a9bd','#fff','#f8c95a','#f08a7a']; x+=''.join(leaf(i,R.uniform(-380,720),R.uniform(190,280),m(cs[i%4]),R.uniform(8,13),R.uniform(0,13),R.uniform(60,130),R.uniform(110,170)) for i in range(26))
    return x

# ---------- jezero
def eagle(s,c): return f'<g transform="scale({s})">'+P(f'<path d="M0 0C-12-10-30-10-44-2l6 1-4 4 7-1-2 5C-26 3-10 6 0 5z" fill="{c}"/>',2.6,[(0,'rotate(5deg)'),(50,'rotate(-12deg)'),(100,'rotate(5deg)')],0,'ease-in-out','100% 60%')+P(f'<path d="M0 0C12-10 30-10 44-2l-6 1 4 4-7-1 2 5C26 3 10 6 0 5z" fill="{c}"/>',2.6,[(0,'rotate(-5deg)'),(50,'rotate(12deg)'),(100,'rotate(-5deg)')],0,'ease-in-out','0 60%')+f'<path d="M-6 2C-6-4 6-4 6 2l-3 12H-3z" fill="{S.dkn(c,.1)}"/></g>'
def fall(x,y,h,w,c,t):
    return f'<path d="M{x-w} {y}q{w}-5 {2*w} 0l{w*.5:.0f} {h}h-{3*w}z" fill="{c}" opacity=".85"/>'+''.join(P(f'<path d="M{x-w+i*w*.5:.1f} {y}v{h*.3:.0f}" stroke="#fff" stroke-width="1.500" stroke-linecap="round"/>',1.3+i*.17,[(0,'translateY(0)',0),(20,f'translateY({h*.15:.0f}px)',.95),(80,f'translateY({h*.62:.0f}px)',.9),(100,f'translateY({h*.7:.0f}px)',0)],i*.4) for i in range(5))+''.join(P(f'<circle cx="{x+a}" cy="{y+h}" r="5" fill="#fff"/>',2.4,[(0,'scale(.4)',.0),(25,'scale(.8)',.7),(100,'translate(0,-7px) scale(1.7)',0)],i*.6) for i,a in enumerate((-6,0,6,2)))
def deer(s,t):
    m=lambda q:S.mix(q,*S.AMB[t]); c=m('#a9714a'); d=m('#85532f')
    head=f'<path d="M-15-26c-4-9-3-16-9-21-7 0-13 4-15 8 4 3 8 3 10 3 1 6 3 12 6 16z" fill="{c}"/><path d="M-23-47l-2-9M-22-48l4-9M-25-56l-5-4M-25-52l-6 0M-18-57l5-3M-20-53l6-1" stroke="{d}" stroke-width="1.800" stroke-linecap="round"/><path d="M-20-46l6-3-3 6z" fill="{d}"/><circle cx="-29" cy="-41" r="1.200" fill="#2a2030"/><circle cx="-38.500" cy="-39" r="1.500" fill="#2a2030"/>'
    return f'<g transform="scale({s})"><path d="M-15-12-16 4M-9-10-10 4M12-12 14 4M17-14 18 4" stroke="{d}" stroke-width="3.400" stroke-linecap="round"/>'+P(head,11,[(0,'rotate(0)'),(30,'rotate(0)'),(42,'rotate(-64deg)'),(72,'rotate(-60deg)'),(84,'rotate(0)'),(100,'rotate(0)')],6,'ease-in-out','85% 100%')+f'<path d="M-20-20C-14-32 14-30 20-24c4 6 0 14-6 14H-12c-6 0-10-4-8-10z" fill="{c}"/><path d="M20-24c4 0 5 4 3 8z" fill="#fff"/><g fill="#fff" opacity=".6"><circle cx="2" cy="-23" r="1.300"/><circle cx="8" cy="-21" r="1.200"/><circle cx="-3" cy="-20" r="1.100"/><circle cx="12" cy="-24" r="1.100"/></g></g>'
def duckfam(t): return S.duck(0,0,.6,t)+''.join(f'<g transform="translate({26+i*15} {3})">'+P(S.duck(0,0,.34,t,'#e8c05a','#d9a93a'),1.6,[(0,'translateY(0)'),(50,'translateY(-2px)'),(100,'translateY(0)')],i*.4,'ease-in-out')+'</g>' for i in range(3))+'<path d="M-14 9q-10 5-18 4M70 9h20M62 13h40" stroke="#fff" stroke-width="1.500" opacity=".5" fill="none" stroke-linecap="round"/>'
def jezero_back(t,C):
    nt=t=='noc'
    return '' if nt else f'<g transform="translate(196 176)">'+P(eagle(.62,S.dkn(C[1],.45)),18,[(0,'translate(0,0) rotate(0)'),(25,'translate(70px,-22px) rotate(-12deg)'),(50,'translate(10px,-46px) rotate(0)'),(75,'translate(-76px,-20px) rotate(12deg)'),(100,'translate(0,0) rotate(0)')],2,'ease-in-out')+'</g>'
def jezero_mid(t,C):
    m=lambda q:S.mix(q,*S.AMB[t]); nt=t=='noc'
    x=swell(332,400,'#fff',.7 if not nt else .4,34,21,2.4)
    x+=cross(f'<g transform="translate(0 346)">{duckfam(t)}</g>',58,20,left=True,wob=1.5)
    x+=hopper(322,344,.46,m('#f6c667'),m('#e0893a'),7,2,C[5])+hopper(-170,352,.5,m('#8fdff0'),m('#4d9fd0'),8,3,C[5])+hopper(690,350,.46,m('#f29a8b'),m('#d9705f'),9,6,C[5])
    return x
def jezero_falls(t,C): return ''.join(fall(a,266,62,3.2,S.lt(C[2],.45),t) for a in (204,-160,604))
def jezero_front(t,C):
    m=lambda q:S.mix(q,*S.AMB[t]); nt=t=='noc'; R=random.Random(5)
    x=f'<g transform="translate(352 396)">{deer(.78,t)}</g>'
    if t in('zapad','noc'): x+=''.join(P(f'<circle cx="{118+R.uniform(-5,5):.0f}" cy="340" r="{R.uniform(.9,1.9):.1f}" fill="#ffc25a"/>',R.uniform(2,3.6),[(0,'translate(0,0)',1),(50,f'translate({R.uniform(-9,9):.0f}px,-34px)',.9),(100,f'translate({R.uniform(-18,18):.0f}px,-76px)',0)],R.uniform(0,3)) for _ in range(12))
    cs=['#e8954a','#f2c25e','#d9705f','#9ab86a']
    if not nt: x+=''.join(leaf(i,R.uniform(-380,700),R.uniform(190,300),m(cs[i%4]),R.uniform(9,14),R.uniform(0,14),R.uniform(60,140),R.uniform(100,160)) for i in range(24))
    return x

# ---------- jezírko (pohled shora)
def loopkoi(x,y,s,t,a,b,dur,dl,rx,ry,cw=1):
    """Kapr, který krouží po elipse a otáčí se po směru plavání."""
    fr=[]
    for i in range(25):
        th=2*math.pi*i/24*cw; px,py=rx*math.cos(th),ry*math.sin(th); dx,dy=-rx*math.sin(th)*cw,ry*math.cos(th)*cw
        ang=math.degrees(math.atan2(dy,dx))+180
        if fr:
            while ang-last>180: ang-=360
            while ang-last<-180: ang+=360
        last=ang; fr.append((round(i/24*100,2),f'translate({px:.1f}px,{py:.1f}px) rotate({ang:.1f}deg)'))
    k=S.koi(0,0,0,s,t,dl,a,b)
    return f'<g transform="translate({x} {y})">'+P(k,dur,fr,dl,'linear','50% 50%')+'</g>'
def strider(x,y,s,dl):
    c='#3a3348'; return f'<g transform="translate({x} {y})">'+P(f'<g transform="scale({s})"><ellipse cx="0" cy="3" rx="13" ry="7" fill="#0d1c48" opacity=".16"/><path d="M-3-3-14-11M3-3 14-11M-3 2-15 9M3 2 15 9M-2 0-10 0M2 0 10 0" stroke="{c}" stroke-width="1.300" stroke-linecap="round"/><ellipse rx="2.400" ry="6.500" fill="{c}"/></g>',7,[(0,'translate(0,0) rotate(20deg)'),(14,'translate(0,0) rotate(20deg)'),(20,'translate(24px,-18px) rotate(50deg)'),(40,'translate(24px,-18px) rotate(70deg)'),(46,'translate(46px,-4px) rotate(110deg)'),(66,'translate(46px,-4px) rotate(200deg)'),(74,'translate(16px,14px) rotate(260deg)'),(90,'translate(16px,14px) rotate(330deg)'),(100,'translate(0,0) rotate(380deg)')],dl,'ease-in-out')+'</g>'
def topduck(s,t,a='#e8c05a',b='#d99f35'):
    m=lambda q:S.mix(q,*S.AMB[t]); a,b=m(a),m(b)
    return f'<g transform="scale({s})"><ellipse cx="8" cy="9" rx="19" ry="12" fill="#0d1c48" opacity=".2"/><path d="M14 0l12-5-2 5 2 5z" fill="{b}"/><ellipse cx="2" rx="18" ry="12" fill="{a}"/><path d="M-6-8C4-13 14-8 18-2 8-2-2-3-6-8zM-6 8C4 13 14 8 18 2 8 2-2 3-6 8z" fill="{b}"/><path d="M-22-3l-9 1.500v3l9 1.500z" fill="{m("#f08a3c")}"/><circle cx="-16" r="8" fill="{S.lt(a,.2)}"/><circle cx="-19" cy="-4" r="1.300" fill="#2a2030"/><circle cx="-19" cy="4" r="1.300" fill="#2a2030"/></g>'
def rain(x,y,dl,r=20): return ''.join(P(f'<ellipse cx="{x}" cy="{y}" rx="{r}" ry="{r*.75:.0f}" fill="none" stroke="#fff" stroke-width="1.400"/>',6,[(0,'scale(.05)',0),(3,'scale(.1)',.8),(45,'scale(1)',0),(100,'scale(1)',0)],dl+q*.7,'ease-out') for q in range(3))
def jezirko_mid(t,C):
    x=loopkoi(262,300,.66,t,'#fff6ec','#e8703a',19,7,74,46)+loopkoi(92,300,.56,t,'#f6c667','#f09a3c',23,4,58,52,-1)+loopkoi(226,226,.5,t,'#fff6ec','#d9483a',21,13,96,18)
    x+=loopkoi(-190,310,.62,t,'#fff6ec','#e8703a',20,2,90,44)+loopkoi(600,310,.62,t,'#f6c667','#f09a3c',22,9,90,48,-1)
    R=random.Random(3); x+=''.join(rain(R.uniform(-380,770),R.uniform(200,392),R.uniform(0,6),R.uniform(12,24)) for _ in range(22))
    return x
def jezirko_front(t,C):
    m=lambda q:S.mix(q,*S.AMB[t]); nt=t=='noc'; R=random.Random(9)
    x=cross('<g transform="translate(0 184)">'+topduck(.62,t,'#b98d68','#8a6449')+''.join(f'<g transform="translate({30+i*19} {(-1)**i*3})">'+wob(topduck(.34,t),8,.9,i*.3)+'</g>' for i in range(4))+'<path d="M-16-12q50-16 112-12M-16 12q50 16 112 12" stroke="#fff" stroke-width="1.500" opacity=".35" fill="none" stroke-linecap="round"/></g>',52,26,left=True,wob=12)
    x+=strider(206,262,.8,1)+strider(300,374,.7,4)+strider(-110,330,.8,2)+strider(500,320,.8,5)
    cs=['#f9c6d6','#fff','#f6b3c8']; x+=''.join(leaf(i,R.uniform(-380,740),R.uniform(60,300),m(cs[i%3]),R.uniform(9,15),R.uniform(0,15),R.uniform(40,110),R.uniform(90,160)) for i in range(26))
    return x
def patch(mod):
    """Zapojí vrstvy do kreslicích funkcí."""
    global S; S=mod
