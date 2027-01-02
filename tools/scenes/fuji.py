"""Sakury pod Fudži. Kreslí se rovnou v celé šířce krajiny (-400…790); `scenes.WIDE` jen posouvá výřez.
Terén má na krajích polí (-387, 0) a (387, 774) stejnou výšku, takže se pole dají opakovat. Co přes kraj přesahuje
nebo má být jen jednou, je v `once`."""
import math,random
import scenes as S, live as L
from live import P,wob,leaf,hopper,swell,cross
PER=387
L.patch(S)
def m_(t): return lambda q:S.mix(q,*S.AMB[t])
def once(x): return '<g class="k-once">'+x+'</g>'
def bump(x,*w):
    """Nerovnost uvnitř pole, na jeho krajích nulová: w = (výška, počet vln, posun)."""
    u=(x%PER)/PER; return math.sin(math.pi*u)**2*sum(a*math.sin(2*math.pi*(n*u+f)) for a,n,f in w)
def land(f,c,x0=-400,x1=790,a=.12,b=.2,step=8):
    pts=[(x,f(x)) for x in range(x0,x1+1,step)]; return S.hill(f'M{x0} 440L'+' '.join(f'{x} {y:.1f}' for x,y in pts)+f'L{x1} 440z',c,a,b)
def sky(t,sx,sy):
    c=dict(rano=[(0,'#9ccbe8'),(.34,'#dfe6e4'),(.62,'#fbdcc0')],den=[(0,'#86b9e8'),(.4,'#c3dff3'),(.64,'#eef2f4')],zapad=[(0,'#4b4588'),(.34,'#8b5290'),(.52,'#d97682'),(.66,'#fbb878')],noc=[(0,'#11133c'),(.4,'#29337c'),(.68,'#5568b0')])[t]
    i,d=S.grad(*c); x=d+f'<rect x="-400" width="1200" height="430" fill="url(#{i})"/>'
    if t=='noc':
        R=random.Random(2)
        for k in range(120):
            q=f'<circle cx="{R.uniform(4,383)+(k%3-1)*PER:.0f}" cy="{R.uniform(0,230):.0f}" r="{R.uniform(.6,1.9):.1f}" fill="{R.choice(["#fff","#dfe6ff","#fff1cf"])}" opacity=".8"/>'; x+=S.A('tw',q,k*.37,1.6+k%4*.5) if k%4==0 else q
        return x+S.shooting()+S.glow(sx,sy,58,'#fbf0c4',.45)+f'<circle cx="{sx}" cy="{sy}" r="18" fill="#fbf0c4"/><circle cx="{sx-6}" cy="{sy-4}" r="4" fill="#e9dba6"/><circle cx="{sx+6}" cy="{sy+6}" r="2.500" fill="#e9dba6"/>'
    s=dict(rano=('#fff0b8','#fdd873',26),den=('#fffbe0','#fff6cf',19),zapad=('#ffcf80','#ffdf9a',32))[t]
    return x+S.glow(sx,sy,s[2]*3,s[0],.85)+f'<circle cx="{sx}" cy="{sy}" r="{s[2]}" fill="{s[1]}"/>'
def fujisan(t,cx,top):
    """Hora s rozeklaným sněhem: jemné pruhy od vrcholu dolů."""
    nt=t=='noc'
    body,foot,snow,shade=dict(rano=('#a4a6cc','#d8cbd6','#ffffff','#8f92c0'),den=('#8f9ed2','#d3dcef','#ffffff','#7b8bc6'),zapad=('#7a5694','#cf8a98','#ffe2cf','#67477f'),noc=('#3b4484','#5a69aa','#d3dbff','#303876'))[t]
    B=276
    side=lambda s,k:(cx+s*(15+(k**1.55)*205),top+(B-top)*k)   # k 0 vrchol … 1 úpatí
    lft=[side(-1,k/20) for k in range(21)]; rgt=[side(1,k/20) for k in range(21)]
    rim=f'L{cx-9} {top-2}L{cx-3} {top+1}L{cx+4} {top-1}L{cx+10} {top+1}'
    d='M'+' '.join(f'{x:.1f} {y:.1f}' for x,y in reversed(lft))+rim+'L'+' '.join(f'{x:.1f} {y:.1f}' for x,y in rgt)+'z'
    i,g=S.grad((0,body),(.62,S.mix(body,foot,.35)),(1,foot)); R=random.Random(11)
    o=g+f'<path d="{d}" fill="url(#{i})"/>'
    def ray(f,k0,k1,w):
        a=lambda k:(cx+f*(15+(k**1.55)*205),top+(B-top)*k)
        n=7; p=[a(k0+(k1-k0)*j/n) for j in range(n+1)]; ws=[w*(1-j/n)**.8*(.5+k0+(k1-k0)*j/n)*1.3 for j in range(n+1)]
        return 'M'+' '.join(f'{x-q:.1f} {y:.1f}' for (x,y),q in zip(p,ws))+'L'+' '.join(f'{x+q:.1f} {y:.1f}' for (x,y),q in reversed(list(zip(p,ws))))+'z'
    o+=f'<path d="'+''.join(ray(R.uniform(.05,.97),R.uniform(.1,.4),R.uniform(.55,.95),R.uniform(1,3)) for _ in range(26))+f'" fill="{shade}" opacity=".34"/>'
    cap=[a for a in (('M'+' '.join(f'{x:.1f} {y:.1f}' for x,y in reversed([side(-1,k/40) for k in range(7)]))+rim+'L'+' '.join(f'{x:.1f} {y:.1f}' for x,y in [side(1,k/40) for k in range(7)])+'z'),)][0]
    s=''.join(ray(-.97+1.94*(j+.5)/46+R.uniform(-.015,.015),.02,R.choice([R.uniform(.26,.42),R.uniform(.38,.62),R.uniform(.5,.78)]),R.uniform(2.1,3.6)) for j in range(46))
    j,h=S.grad((0,snow),(.55,snow),(1,S.mix(snow,foot,.45)))
    o+=h+f'<path d="{cap}{s}" fill="url(#{j})"/><path d="{"".join(ray(R.uniform(.1,.95),.03,R.uniform(.2,.5),R.uniform(.5,1.1)) for _ in range(12))}" fill="{shade}" opacity=".4"/>'
    return o
def sakura(x,y,h,t,dl=0,seed=1,lilac=False):
    """Strom s tmavými větvemi, mezi květy je vidět nebe."""
    R=random.Random(seed*13+5); m=m_(t); bk=m('#4a3038'); seg=[]; tips=[]
    def grow(a,b,ang,ln,w,d):
        q=ang+R.uniform(-.12,.12); X,Y=a+math.cos(q)*ln,b+math.sin(q)*ln; mx,my=(a+X)/2+R.uniform(-3,3),(b+Y)/2
        seg.append((a,b,mx,my,X,Y,w))
        if d>=2: tips.append((X,Y)); tips.append((mx,my))
        if d==4: return
        for s in ((-1,1) if d else (-1,.15,1)): grow(X,Y,ang+s*R.uniform(.38,.62)*(1 if d else 1.15),ln*R.uniform(.66,.82),w*.62,d+1)
    grow(0,2,-math.pi/2+R.uniform(-.12,.12),30,7,0)
    nt=t=='noc'; col=('#b7a2d8','#d3c3ea','#ece4f8') if lilac else ('#e99ab4','#f5bccd','#fde0e7')
    col=[S.mix(q,'#4a4aa8',.24) if nt else m(q) for q in col]
    wood=''.join(f'<path d="M{a:.1f} {b:.1f}Q{c:.1f} {d:.1f} {e:.1f} {f:.1f}" stroke-width="{w:.1f}"/>' for a,b,c,d,e,f,w in seg)
    bl=''
    for k,(c,n,r0,r1,sp) in enumerate([(col[0],2,3,5,5),(col[1],3,2.6,4.6,6.5),(col[2],3,1.4,2.8,7)]):
        bl+=f'<g fill="{c}">'+''.join(f'<circle cx="{a+R.uniform(-sp,sp):.1f}" cy="{b+R.uniform(-sp,sp)-k:.1f}" r="{R.uniform(r0,r1):.1f}"/>' for a,b in tips for _ in range(n) if R.random()<.62)+'</g>'
    return f'<g transform="translate({x} {y}) scale({h/100:.2f})"><ellipse cx="2" cy="2" rx="28" ry="4.500" fill="#0d1c48" opacity=".14"/>'+wob(f'<path d="M-7 4C-4-4-4-14-2-24h5C4-14 4-4 9 4z" fill="{bk}"/><g fill="none" stroke="{bk}" stroke-linecap="round">{wood}</g>'+bl,1.1,5.2,dl,'50% 100%')+'</g>'
def torii(x,y,s,t):
    m=m_(t); r,d,k=m('#cf4f3c'),m('#8f3328'),m('#3a2733')
    return f'<g transform="translate({x} {y}) scale({s})"><path d="M-25 2l4-62h6l-2 62zM25 2l-4-62h-6l2 62z" fill="{r}"/><path d="M-19 2l2-62h2l-2 62zM23 2l-4-62h-2l2 62z" fill="{d}" opacity=".55"/><path d="M-32-49h64v5h-64z" fill="{r}"/><path d="M-32-45h64v1.500h-64z" fill="{d}" opacity=".6"/><path d="M-42-69c20 6 64 6 84 0l-2 8c-20 4-60 4-80 0z" fill="{r}"/><path d="M-45-75c24 7 66 7 90 0l-3 7c-22 5-62 5-84 0z" fill="{k}"/><path d="M-4.500-62h9v14h-9z" fill="{k}"/><path d="M-3-60.500h6v11h-6z" fill="{m("#f3d9a0")}"/><path d="M-20-42q20 7 40 0" stroke="{m("#f2e3bd")}" stroke-width="2.200" fill="none"/><path d="M-10-39l2 6-3 0 2 6M0-38l2 6-3 0 2 6M10-39l2 6-3 0 2 6" stroke="#fff" stroke-width="1.700" fill="none" opacity=".9"/><path d="M-27-3h12v5h-12zM15-3h12v5H15z" fill="{k}"/></g>'
def pagoda(x,y,s,t):
    m=m_(t); lit=t in('zapad','noc'); o=''; k=m('#473a4e')
    for i in range(5):
        w=25-i*3.5; Y=-i*17; o+=f'<path d="M{-w*.55:.1f} {Y}h{w*1.1:.1f}v-11h-{w*1.1:.1f}z" fill="{m("#a9483b")}"/>'+''.join(f'<path d="M{a*w*.33-2:.1f} {Y-1.5}h4v-6.500h-4z" fill="{"#ffd777" if lit else m("#f6e4cc")}"/>' for a in(-1,0,1))+f'<path d="M{-w-4:.1f} {Y-10.5}C{-w*.8:.1f} {Y-10} {-w*.55:.1f} {Y-14} {-w*.4:.1f} {Y-17.5}h{w*.8:.1f}C{w*.55:.1f} {Y-14} {w*.8:.1f} {Y-10} {w+4:.1f} {Y-10.5}q-{w*.3:.1f} 3-{w*.6:.1f} 3h-{w*.8+8:.1f}q-{w*.3:.1f} 0-{w*.6:.1f}-3z" fill="{k}"/>'
    return (S.glow(x,y-40*s,55*s,'#ffcf70',.35) if lit else '')+f'<g transform="translate({x} {y}) scale({s})"><path d="M-20 0h40v4h-40z" fill="{m("#8a8078")}"/>{o}<path d="M0-85v-22M-3-91h6M-2.500-96h5M-2-101h4" stroke="{k}" stroke-width="1.800"/></g>'
def lantern(x,y,s,dl,lit=True): return f'<g transform="translate({x} {y})">'+wob((S.A('tw',S.glow(0,8*s,20*s,'#ffb35c',.8),dl,2) if lit else '')+f'<g transform="scale({s})"><path d="M0-4v4" stroke="#5a3a28"/><ellipse cy="8" rx="6.500" ry="8" fill="#e85f45"/><path d="M-6 5q6 2 12 0M-6 11q6 2 12 0" stroke="#ffd28a" stroke-width="1" fill="none"/><path d="M-3-1h6v2h-6zM-3 15h6v2h-6z" fill="#4a2a24"/></g>',6,3,dl,'50% 0')+'</g>'
def teahouse(x,y,s,t):
    m=m_(t); lit=t in('zapad','noc'); w='#ffd777' if lit else m('#fff6e2'); d=m('#5d3f35')
    return (S.glow(x,y-20*s,60*s,'#ffcf70',.5) if lit else '')+f'<g transform="translate({x} {y}) scale({s})"><path d="M-38-30h76V0h-76z" fill="{m("#e4cba8")}"/><path d="M-32-25h22v20h-22zM12-25h20v20H12z" fill="{w}"/><path d="M-32-25h22v20h-22zM-25-25v20M-17-25v20M-32-15h22M12-25h20v20H12zM19-25v20M26-25v20M12-15h20" stroke="{d}" stroke-width="1.400" fill="none"/><path d="M-9-27H11v13H-9z" fill="{m("#4a6fb0")}"/><path d="M-2.300-27v13M4.300-27v13" stroke="#fff" stroke-width=".9" opacity=".8"/><g fill="#fff"><circle cx="-5.600" cy="-20" r="1.800"/><circle cx="1" cy="-20" r="1.800"/><circle cx="7.600" cy="-20" r="1.800"/></g><path d="M-9-14H11V0H-9z" fill="{m("#6e4b3c")}"/><path d="M-54-26C-40-31-31-44-24-54h48c7 10 16 23 30 28-10 3-20 1-26 1h-56c-6 0-16 2-26-1z" fill="{m("#77624f")}"/><path d="M-44-29C-33-35-27-45-21-53M-30-28C-22-35-18-45-13-53M-15-27c4-8 6-18 8-26M0-27v-26M15-27c-4-8-6-18-8-26M30-28C22-35 18-45 13-53M44-29C33-35 27-45 21-53" stroke="{d}" stroke-width="1" opacity=".45" fill="none"/><path d="M-27-54h54l-3-5h-48z" fill="{d}"/><path d="M-18-59l3-4M-6-59l2-4M6-59l-2-4M18-59l-3-4" stroke="{d}" stroke-width="2"/><path d="M-46 0h92v5h-92z" fill="{d}"/></g>'+lantern(x-43*s,y-25*s,.72*s,.5,lit)+lantern(x+43*s,y-25*s,.72*s,1.5,lit)
def crane(x,y,s,t,dl):
    m=m_(t); k=m('#2f2a3a')
    return f'<g transform="translate({x} {y}) scale({s})"><path d="M-1-18-2 0M4-18 5 0" stroke="{k}" stroke-width="1.400"/><path d="M-10-26C-4-34 8-32 18-22 8-16-8-16-10-26z" fill="{m("#ffffff")}"/><path d="M10-26l12 6-10 4z" fill="{k}"/>'+P(f'<path d="M-7-25c-8-6-1-14-6-22" stroke="{m("#ffffff")}" stroke-width="3.400" fill="none" stroke-linecap="round"/><path d="M-8-28c-4-4-2-8-3-12" stroke="{k}" stroke-width="2" fill="none"/><circle cx="-13" cy="-48" r="3" fill="#fff"/><path d="M-15-50q2-2 4 0" stroke="#e0483a" stroke-width="2.200" fill="none"/><path d="M-15-48l-9 2.500 8 .5z" fill="{k}"/>',9,[(0,'rotate(0)'),(35,'rotate(0)'),(45,'rotate(-58deg)'),(60,'rotate(-52deg)'),(72,'rotate(0)'),(100,'rotate(0)')],dl,'ease-in-out','90% 100%')+'</g>'
def lady(t,c='#d9566f',u='#c8402f',umb=True):
    """Postava v kimonu, nohy v bodě 0 0."""
    m=m_(t); c=m(c); return f'<path d="M-5 0C-5-8-4-14-3-18h6c1 4 3 10 3 18z" fill="{c}"/><path d="M-3-18C-7-16-8-11-8-8l4-1 1-4zM3-18c4 2 5 5 6 8l-4 0-2-3z" fill="{S.lt(c,.16)}"/><path d="M-3.600-13.500h7.400v3.600h-7.600z" fill="{m("#f4d27a")}"/><path d="M-1.500-18L0-14l1.500-4z" fill="#fff"/><circle cy="-21.500" r="3.300" fill="{m("#f7d6bd")}"/><path d="M-3.600-21c-1-6 8-6.500 7.200 0-2-2-5-2.500-7.200 0z" fill="#2c2230"/><circle cx="-1" cy="-26" r="1.900" fill="#2c2230"/>'+(f'<path d="M7-11 4-33" stroke="{m("#5d3f35")}" stroke-width="1"/><path d="M-9-29C-6-38 12-40 17-32z" fill="{m(u)}"/><path d="M-9-29C-3-33 10-35 17-32" stroke="#fff" stroke-width=".8" opacity=".6" fill="none"/>' if umb else '')
def leap(t,x,y,s,w):
    c=f'c{next(S._n)}'; wy=y+118*s; cx=x+138*s
    e=lambda rx,ry,d:S.A('rip',f'<ellipse cx="{cx:.0f}" cy="{wy:.0f}" rx="{rx*s:.0f}" ry="{ry*s:.0f}"/>',d)
    drops=''.join(f'<circle cx="{cx+a*s:.0f}" cy="{wy-b*s:.0f}" r="{r}"/>' for a,b,r in [(-74,30,2),(-62,54,1.5),(70,34,2),(58,62,1.6),(84,14,1.5),(-88,12,1.4),(-50,74,1.2),(76,58,1.2)])
    crown=f'<path d="M-52 3c-6-22-16-32-28-38 2 20 2 30 12 38zM-36 4c-4-16-8-26-16-34 6 4 20 14 26 32zM44 3c4-24 16-36 28-42 0 18-2 32-12 42zM30 4c2-18 8-28 16-36 2 12 0 24-4 36z" opacity=".92"/><path d="M-58 0q29-12 56-2t52 2q-50 16-108 0z" opacity=".92"/>'
    return f'<clipPath id="{c}"><path d="M0 0h390v{wy:.1f}H0z"/></clipPath><g fill="none" stroke="{w}" stroke-width="1.800" opacity=".8">{e(96,16,0)}{e(96,16,1.7)}{e(96,16,3.3)}</g><g clip-path="url(#{c})">'+P(f'<g transform="translate({x} {y}) scale({s}) rotate(38 100 62)">{S.fish(t)}</g>',5.6,[(0,'translate(44px,74px) rotate(22deg)'),(6,'translate(42px,62px) rotate(22deg)'),(20,'translate(26px,18px) rotate(12deg)'),(34,'translate(8px,-8px) rotate(-10deg)'),(44,'translate(-6px,-13px) rotate(-32deg)'),(56,'translate(-22px,-3px) rotate(-56deg)'),(72,'translate(-42px,36px) rotate(-84deg)'),(82,'translate(-50px,76px) rotate(-92deg)'),(100,'translate(-50px,90px) rotate(-92deg)')],1.9)+f'</g>'+''.join(f'<g transform="translate({a} 0)">'+P(f'<g fill="{w}"><g transform="translate({cx:.1f} {wy:.1f}) scale({s*b})">{crown}</g>{drops}</g>',5.6,fr,1.9,'ease-out','50% 100%')+'</g>' for a,b,fr in [(30,.8,[(0,'scale(.3)',0),(4,'scale(.4)',0),(12,'scale(1.1)',1),(24,'scale(1.15,.7)',.7),(34,'scale(1.3,.2)',0),(100,'scale(.3)',0)]),(-44,1,[(0,'scale(.3)',0),(68,'scale(.3)',0),(77,'scale(1.15,1.25)',1),(88,'scale(1.25,.8)',.8),(99,'scale(1.4,.2)',0),(100,'scale(.3)',0)])])
def koinobori(x,y,s,t):
    """Stožár s kapry ve větru."""
    m=m_(t); k=m('#5d3f35'); o=f'<path d="M0 2V-112" stroke="{k}" stroke-width="2.600" stroke-linecap="round"/><circle cy="-114" r="3.400" fill="{m("#f4d27a")}"/>'
    for i,(Y,w,c,d) in enumerate([(-104,52,'#33415f','#dfe6f2'),(-83,46,'#d9503f','#ffe3d6'),(-64,38,'#3f86b8','#e2f2fb')]):
        a,b=m(c),m(d)
        o+=f'<g transform="translate(1 {Y})">'+wob(f'<path d="M0-6C{w*.3:.0f}-9 {w*.6:.0f}-7 {w*.82:.0f}-4L{w}-9 {w*.93:.0f} 0 {w} 9 {w*.82:.0f} 4C{w*.6:.0f} 7 {w*.3:.0f} 9 0 6z" fill="{a}"/><path d="M{w*.16:.0f}-7.500q5 7.500 0 15l-5-.5v-14z" fill="{b}"/><g fill="none" stroke="{b}" stroke-width="1.500" opacity=".85">'+''.join(f'<path d="M{w*q:.0f}-5q4 5 0 10"/>' for q in (.34,.48,.62,.75))+f'</g><circle cx="5" cy="-1.500" r="2.600" fill="#fff"/><circle cx="5" cy="-1.500" r="1.300" fill="#241c2a"/>',7,2.6,i*.7,'0 50%')+'</g>'
    return f'<g transform="translate({x} {y}) scale({s})">{o}</g>'
def islet(x,y,s,t):
    """Ostrůvek s pokroucenou borovicí a kamennou lucernou."""
    m=m_(t); lit=t in('zapad','noc'); k,g,st=m('#5d4038'),m('#4f8a63'),m('#a9a59c')
    pads=[(-25,-34,15,6),(-6,-46,17,7),(15,-37,14,6),(-12,-58,12,5)]
    o=f'<path d="M-44 3C-38-8-20-13-2-12 16-15 36-9 44 3z" fill="{m("#8d8a86")}"/><path d="M-34-4C-22-15 14-17 32-5 14-9-14-9-34-4z" fill="{m("#7fae6c")}"/><path d="M-50 5h28M-10 7h44" stroke="#fff" stroke-width="1.600" opacity=".55" stroke-linecap="round"/>'
    o+=wob(f'<path d="M-10-8C-2-20-18-26-10-40-8-46-11-52-12-56M-12-26C-18-30-22-31-26-33M-11-34C-2-32 8-34 14-36" stroke="{k}" stroke-width="4" fill="none" stroke-linecap="round"/>'+''.join(f'<ellipse cx="{a}" cy="{b}" rx="{w}" ry="{h}" fill="{g}"/><ellipse cx="{a-2}" cy="{b-2}" rx="{w*.7:.0f}" ry="{h*.5:.0f}" fill="{S.lt(g,.18)}"/>' for a,b,w,h in pads),1,6,1,'50% 100%')
    o+=(S.glow(24,-22,24,'#ffcf70',.8) if lit else '')+f'<path d="M19-8h10v-3h-3v-8h-4v8h-3zM18-19h12v-2h-12zM20-21h8v-7h-8zM15-28h18l-7-6h-4z" fill="{st}"/><path d="M22-21h4v-6h-4z" fill="{"#ffd777" if lit else m("#6b675f")}"/><circle cx="24" cy="-35" r="2" fill="{st}"/>'
    return f'<g transform="translate({x} {y}) scale({s})">{o}</g>'
def picnic(x,y,s,t):
    """Lavice pod velkým červeným slunečníkem."""
    m=m_(t); r=m('#cf4436')
    return f'<g transform="translate({x} {y}) scale({s})"><path d="M0 0V-58" stroke="{m("#5d3f35")}" stroke-width="2.400"/><g transform="translate(-15 -10)">{lady(t,"#e08aa6",umb=False)}</g><g transform="translate(15 -10)">{lady(t,"#4f8f7c",umb=False)}</g><path d="M-30-12h60v5h-60z" fill="{r}"/><path d="M-25-7h3v9h-3zM22-7h3v9h-3z" fill="{m("#5d3f35")}"/><path d="M-46-42C-34-62-12-66 0-66S34-62 46-42C30-47-30-47-46-42z" fill="{r}"/><path d="M0-66C-8-60-15-52-17-45M0-66C8-60 15-52 17-45M0-66v20" stroke="#fff" stroke-width="1" opacity=".4" fill="none"/><path d="M-46-42C-30-47 30-47 46-42" stroke="{m("#f4d27a")}" stroke-width="1.600" fill="none"/></g>'
def fudzi(t,**_):
    m=m_(t); nt=t=='noc'; lit=t in('zapad','noc')
    far,mid,wa,wb,ga,gb,mist=dict(rano=('#b9bcd2','#a8bfae','#ecd9d0','#9fb6c8','#86b07c','#6a9a6a','#fff'),den=('#b4c6e2','#a3c2bd','#b9dbec','#4f9ec0','#86b46f','#68a05c','#fff'),zapad=('#8e6898','#85608a','#f2aa8c','#8f5585','#74637c','#564a6e','#ffd6c4'),noc=('#3a4588','#33407c','#4456a4','#1e2a68','#2b3b70','#1e2c58','#8fa0e0'))[t]
    sx,sy=dict(rano=(346,206),den=(338,112),zapad=(112,236),noc=(338,112))[t]; fx,fy=250,150
    x=sky(t,sx,sy)+''.join(S.cloud2(a,b,s,t,.9 if not nt else .4,d) for a,b,s,d in [(96,222,.5,3),(330,178,.34,7),(-90,196,.6,2),(-270,214,.5,5),(520,190,.6,1),(680,212,.5,8)])
    if not nt: x+=once(S.birds(196,m('#5b6a90'),14))
    hz=lambda q:262+bump(q,(7,1,.1),(4,3,.4))
    x+=land(hz,far,a=.2,b=0)+once(fujisan(t,fx,fy))
    x+=''.join(S.A('drift',S.ell(a,b,w,h,mist,o*(.4 if nt else 1)),q*2,11+q) for q,(a,b,w,h,o) in enumerate([(150,264,110,7,.5),(292,262,84,8,.55),(-180,264,120,7,.45),(580,264,120,7,.45)]))
    R=random.Random(7); shore=lambda q:272+bump(q,(1.5,2,.2))
    x+=land(shore,S.mix(mid,far,.25),a=.1,b=.1)
    dots=[q for q in range(-392,790,7)]; cc=[S.mix(m(q),far,.28 if nt else .2) for q in ('#eda3bb','#f6c3d0','#fbdbe3','#cdb6e2')]
    x+=''.join(S.ell(round(q+R.uniform(-3,3)),round(270+R.uniform(-3,2),1),round(R.uniform(3,6.5),1),round(R.uniform(2.6,5),1),R.choice(cc)) for q in dots if R.random()<.8)
    x+=''.join(f'<path d="M{a-9} 272q5-1 7-6h8q2 5 7 6l-3 1v3h-16v-3z" fill="{S.mix(m("#5d5060"),far,.25)}"/>'+(f'<path d="M{a-3} 273h3v2.500h-3z" fill="#ffd777"/>' if lit else '') for a in (44,92,176,206,300,-70,-190,-300,480,560,690))
    x+=pagoda(354,275,.66,t)
    i,d=S.grad((0,wa),(1,wb)); x+=d+f'<rect x="-400" y="276" width="1200" height="164" fill="url(#{i})"/>'
    body=dict(rano='#a4a6cc',den='#8f9ed2',zapad='#7a5694',noc='#3b4484')[t]
    x+=once(f'<path d="M{fx-196} 277C{fx-96} 292 {fx-46} 318 {fx-12} 346h24c34-28 84-54 184-69z" fill="{body}" opacity=".26"/><path d="M{fx-50} 318l38 28h24l38-28-16 5-9-8-12 7-13-8-12 8-12-7-10 8z" fill="#fff" opacity="{.28 if not nt else .14}"/>')
    x+=f'<g fill="{mist}" opacity="{.34 if not nt else .1}"><rect x="-400" y="276" width="1200" height="5"/><rect x="-400" y="276" width="1200" height="11" opacity=".5"/></g>'
    x+=S.glit(sx-20,290,'#fff3cf',.6)+swell(286,372,'#fff',.6 if not nt else .32,34,31,2.2)
    x+=once(cross(f'<g transform="translate(0 302) scale(.72)"><path d="M-28-2C-18 1 18 1 30-5 24 9-16 12-28-2z" fill="{m("#4f382f")}"/><path d="M-12-3v-9h20v9" fill="none" stroke="{m("#4f382f")}" stroke-width="2"/><path d="M-16-11q14-10 28 0z" fill="{m("#8a6a4a")}"/><g transform="translate(20 -4) scale(.62)">{lady(t,"#4a5f8f",umb=False)}</g><path d="M28-22 34 12" stroke="{m("#6b4030")}" stroke-width="1.300"/><path d="M-36 9h22M-2 12h34" stroke="#fff" stroke-width="1.500" opacity=".5" stroke-linecap="round"/>{lantern(-19,-8,.5,0,lit)}</g>',96,31,wob=1.2))
    x+=torii(136,322,.86,t)+f'<g stroke="{m("#cf4f3c")}" stroke-width="2.400" opacity=".36" stroke-linecap="round">'+S.A('shim','<path d="M113 328h11M147 328h11M116 334h8M147 334h8M108 340h56"/>',1,3)+'</g>'+once(islet(-130,322,.9,t))
    x+=f'<g transform="translate(286 318) scale(.66)">{L.duckfam(t)}</g>'+once(f'<g transform="translate(540 326)">{L.sboat(.62,t,"#c9584a")}</g>')
    x+=once(leap(t,172,290,.44,m('#ffffff')))
    # břehy: voda uprostřed a mezi kopci po stranách
    def gauss(q,c,w): return math.exp(-((q-c)/w)**2)
    bank=lambda q:346+bump(q,(5,2,.3))+(74*gauss(q,190,62) if 0<=q<=387 else 62*gauss(q,-130,56)+0*q if q<0 else 62*gauss(q,540,58))
    x+=land(bank,ga)+S.grass(-390,112,0,70,S.lt(ga,.2),8,2,bank)+S.grass(268,784,0,70,S.lt(ga,.2),8,3,bank)
    tr=[(58,350,92,1,0),(20,362,70,4,1),(300,354,70,6,1),(364,352,96,3,0),(-62,352,88,5,0),(-210,352,92,7,0),(-262,362,68,8,1),(-330,354,90,9,0),(450,354,92,10,0),(618,354,90,11,0),(668,364,66,12,1),(728,352,90,2,0)]
    x+=''.join(once(sakura(a,b,h,t,k*.8,sd,bool(li))) for k,(a,b,h,sd,li) in enumerate(tr))
    x+=teahouse(322,377,.66,t)+once(koinobori(-292,382,.95,t))+once(picnic(690,380,.9,t))
    x+=f'<g transform="translate(86 378)">{L.deer(.5,t)}</g><g transform="translate(42 384) scale(-1 1)">{L.deer(.36,t)}</g>'+crane(112,354,.5,t,2)+crane(122,358,.42,t,6)
    x+=f'<g transform="translate(276 380) scale(.72)">{lady(t,"#7c6bb5","#7c6bb5",umb=False)}</g><g transform="translate(286 381) scale(.74)">{lady(t,"#46618f",umb=False)}</g>'
    x+=f'<g transform="translate(432 384)">{L.cat(.6,t)}</g><g transform="translate(-82 382)">{L.deer(.5,t)}</g>'
    # most
    r,dk=m('#b9533d'),m('#7d3026'); X0,X1=116,266; arc=lambda q:380-24*math.sin(math.pi*(q-X0)/(X1-X0))
    d=lambda o:' '.join(f'{q} {arc(q)+o:.1f}' for q in range(X0,X1+1,6)); back=' '.join(f'{q} {arc(q)+8:.1f}' for q in range(X1,X0-1,-6))
    N=12; walk=[(round(100*k/N,1),f'translate({X0+14+(X1-X0-28)*k/N:.0f}px,{arc(X0+14+(X1-X0-28)*k/N):.1f}px)',0 if k in(0,N) else 1) for k in range(N+1)]
    x+=''.join(f'<path d="M{a} {arc(a)+4:.0f}V430" stroke="{dk}" stroke-width="3.600"/>' for a in (146,191,236))+f'<path d="M{d(-12)}" stroke="{dk}" stroke-width="2" fill="none" opacity=".7"/>'
    x+=P(f'<g transform="scale(.82)">{lady(t)}</g>',26,walk,9)+f'<path d="M{d(0)}L{back}z" fill="{r}"/><path d="M{d(1)}" stroke="{S.lt(r,.3)}" stroke-width="1.400" fill="none"/><path d="M{d(-9)}" stroke="{r}" stroke-width="2.800" fill="none"/><path d="M{d(-5)}" stroke="{r}" stroke-width="1.300" fill="none"/>'+''.join(f'<path d="M{a} {arc(a)+3:.1f}v-14" stroke="{r}" stroke-width="2.200"/><circle cx="{a}" cy="{arc(a)-12:.1f}" r="1.700" fill="{dk}"/>' for a in range(X0,X1+1,15))
    st=lambda a,b:f'<path d="M{a-7} {b}c0-5 14-5 14 0 0 3-14 3-14 0z" fill="{m("#b9b3a4")}"/><path d="M{a-6} {b+1}q6 2.500 12 0" stroke="#0d1c48" stroke-width="1" opacity=".2" fill="none"/>'
    x+=''.join(st(a,386+(k%2)*1.5) for k,a in enumerate([10,28,46,64,82,100,282,300,318,336,354,372]))
    front=lambda q:394+bump(q,(3,2,.1))+(34*gauss(q,190,70) if 0<=q<=387 else 0)
    x+=land(front,gb,a=.1,b=.25)+S.grass(-390,128,0,110,S.lt(gb,.18),10,9,front)+S.grass(254,784,0,110,S.lt(gb,.18),10,10,front)
    x+=''.join(S.flor(a,b,c,t,.72,k) for a,b,c,k in [(20,382,'#f7a9bd',0),(112,384,'#fff',0),(266,386,'#b9a2ee',2),(300,392,'#f7a9bd',0),(360,384,'#fff',0),(-40,384,'#fff',0),(-160,386,'#f7a9bd',0),(-350,384,'#b9a2ee',2),(480,384,'#fff',0),(580,386,'#f7a9bd',0),(750,384,'#b9a2ee',2)])
    if lit: x+=''.join(f'<g>{S.A("bob",S.A("tw",S.glow(a,b,20,"#ffcf70",.9),q,1.8)+f"""<path d="M{a-5} {b-5}h10l-1.300 9h-7.400z" fill="#ffdf94"/><path d="M{a-7} {b+4}h14v1.800h-14z" fill="#8a5636"/>""",q,3.5)}</g>' for q,(a,b) in enumerate([(186,302),(246,314),(214,330),(-60,306),(480,306)]))
    x+=''.join(leaf(k,(k*53)%330+(k%3-1)*PER+8,R.uniform(170,300),m(R.choice(['#f6bfcf','#fcd9e1','#fff'])),R.uniform(8,13),R.uniform(0,13),R.uniform(30,60),R.uniform(90,160)) for k in range(36))
    return x
S.ENV['fudzi']=('Sakury pod Fudži',fudzi)
