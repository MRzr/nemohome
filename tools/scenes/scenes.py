import math,itertools
_n=itertools.count()
def mix(c,a,k):
    f=lambda s:[int(s[i:i+2],16) for i in(1,3,5)]
    if len(c)==4:c='#'+''.join(x*2 for x in c[1:])
    return '#%02x%02x%02x'%tuple(round(x*(1-k)+y*k) for x,y in zip(f(c),f(a)))
T=('rano','den','zapad','noc')
AMB=dict(rano=('#ffdca8',.10),den=('#8fd8ea',.06),zapad=('#d9507c',.20),noc=('#2a3a90',.34))
def grad(*c,x2=0,y2=1):
    i=f'g{next(_n)}'
    return i,f'<linearGradient id="{i}" x1="0" y1="0" x2="{x2}" y2="{y2}">'+''.join(f'<stop offset="{o}" stop-color="{x}"/>' for o,x in c)+'</linearGradient>'
def rad(c,o=.9):
    i=f'g{next(_n)}'
    return i,f'<radialGradient id="{i}"><stop offset="0" stop-color="{c}" stop-opacity="{o}"/><stop offset="1" stop-color="{c}" stop-opacity="0"/></radialGradient>'
def glow(x,y,r,c,o=.8):
    i,d=rad(c,o); return d+f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#{i})"/>'
BODY='M8 62C14 34 48 16 86 18c36 2 60 20 72 36 2 4 2 16 0 20-12 18-38 34-74 34C46 108 14 90 8 62z'
def fish(t='den',extra=0):
    a,k=AMB[t]; a,k=('#5a4aa0',.17) if t=='noc' else (a,k); m=lambda c:mix(c,a,min(.6,k+extra))
    g,d=grad((0,m('#dd6426')),(.5,m('#f58d3f')),(1,m('#ffc485'))); f,d2=grad((0,m('#f9a558')),(1,m('#dc6a2c')))
    c=f'c{next(_n)}'; dk=m('#3a2733'); w=m('#fffaf0'); ray=m('#c9561f')
    b=lambda p:f'<path d="{p}" fill="{w}" stroke="{dk}" stroke-width="2.600"/>'
    return f'''{d}{d2}<clipPath id="{c}"><path d="{BODY}"/></clipPath><g class="k-tail"><path d="M152 58c14-18 30-28 42-26-4 14-4 18-8 32 4 14 6 20 8 34-14 0-28-10-42-28z" fill="url(#{f})"/><path d="M194 32c-4 14-4 18-8 32 4 14 6 20 8 34" fill="none" stroke="{dk}" stroke-width="3" stroke-linecap="round" opacity=".75"/><path d="M160 58l24-17M161 61l22-9M162 64h18M161 67l22 9M160 70l24 19" stroke="{ray}" stroke-width="1.500" stroke-linecap="round" opacity=".55"/></g><path d="M58 24C66 4 96-2 112 10c6-6 22 0 26 26-20-14-50-20-80-12zM92 106c4 16 20 22 32 16 6-8 10-18 10-28zM58 103c2 14 12 24 24 24 4-8 2-16-2-22z" fill="url(#{f})"/><path d="M60 21C68 4 96-2 112 10c6-5 20 0 25 22M94 110c5 13 19 18 30 12M60 110c3 10 12 17 22 17" fill="none" stroke="{dk}" stroke-width="2.600" stroke-linecap="round" opacity=".7"/><g stroke="{ray}" stroke-width="1.600" stroke-linecap="round" opacity=".55"><path d="M74 18l4-9M88 15l3-10M102 17l2-8M122 23l2-9M66 20l4-7M95 15l3-11M110 18l2-5M130 26l3-7M100 110l5 9M108 109l6 10M116 107l7 9M66 109l4 9M72 110l5 9"/></g><path d="{BODY}" fill="url(#{g})"/><g clip-path="url(#{c})"><g fill="none" stroke="{ray}" stroke-width="1.300" opacity=".28">{"".join(f'<path d="M{a} {b_}q5 5 0 10"/>' for a,b_ in [(74,32),(82,44),(74,88),(84,92),(122,34),(130,46),(122,84),(130,76),(126,60),(118,94),(134,90),(80,58)])}</g>{b("M46 10c-10 30-8 78 4 106h17C55 88 55 40 65 10z")}{b("M92 10c8 20-8 40-2 54s6 36 0 52h21c8-22 4-36 0-52s6-34 0-54z")}{b("M141 20c-6 30-6 60 0 90h12c-4-30-4-60 0-90z")}<path d="M0 78c40 26 110 30 165-8v50H0z" fill="{a}" opacity="{.10+k*.6:.2f}"/><path d="M20 38c26-20 78-22 118 0" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round" opacity=".28"/></g><path d="M76 66c14-9 34-2 36 13-10 11-30 8-36-5z" fill="url(#{f})"/><path d="M110 72c4 6 3 9 2 9-10 9-28 7-35-5" fill="none" stroke="{dk}" stroke-width="2.200" stroke-linecap="round" opacity=".6"/><path d="M86 71l16 1M87 76l14 5" stroke="{ray}" stroke-width="1.500" stroke-linecap="round" opacity=".6"/><circle cx="30" cy="53" r="9.500" fill="{w}"/><circle cx="29" cy="53" r="6.800" fill="{dk}"/><circle cx="26.500" cy="50" r="2.500" fill="#fff"/><ellipse cx="33" cy="71" rx="6.500" ry="4" fill="{m('#f0655a')}" opacity=".45"/><path d="M12 71c4 5 9 6 14 3" fill="none" stroke="{dk}" stroke-width="2.400" stroke-linecap="round"/>'''
def fishtop(t):
    a,k=AMB[t]; a,k=('#5a4aa0',.15) if t=='noc' else (a,k); m=lambda c:mix(c,a,min(.6,k+.06)); g,d=grad((0,m('#e87a33')),(.5,m('#f9a152')),(1,m('#e87a33')))
    B='M0 0C8-17 38-22 70-15c26 5 42 10 54 15-12 5-28 10-54 15C38 22 8 17 0 0z'; c=f'c{next(_n)}'; dk=m('#3a2733'); w=m('#fffaf0')
    fin=f'<path d="M36-15c4-20 24-26 34-19-5 10-12 16-20 19zM82-12c4-9 12-12 18-9-3 6-7 9-12 10z" fill="{m("#f08c42")}"/><path d="M37-20c6-13 22-20 33-14" fill="none" stroke="{dk}" stroke-width="2" opacity=".55"/>'
    S=f'<g transform="translate(12 16)" fill="#0d1c48" opacity=".26"><path d="{B}"/><path d="M118 0c12-12 24-16 34-10-6 6-6 14 0 20-10 6-22 2-34-10zM36-15c4-20 24-26 34-19-5 10-12 16-20 19zM36 15c4 20 24 26 34 19-5-10-12-16-20-19z"/></g>'
    b=lambda x,u:f'<path d="M{x}-26c-6 16-6 36 0 52h{u}c-6-16-6-36 0-52z" fill="{w}" stroke="{dk}" stroke-width="2"/>'
    return f'{d}{S}<g class="k-tail"><path d="M116 0c12-10 26-18 38-10-7 5-5 13 2 19-14 6-28 2-40-9z" fill="{m("#f08c42")}"/><path d="M154-10c-7 5-5 13 2 19" fill="none" stroke="{dk}" stroke-width="2.400" opacity=".6"/><path d="M124-2l22-7M125 1h20M124 3l22 6" stroke="{m("#c9561f")}" stroke-width="1.500" opacity=".5"/></g>{fin}<g transform="scale(1 -1)">{fin}</g><clipPath id="{c}"><path d="{B}"/></clipPath><path d="{B}" fill="url(#{g})"/><g clip-path="url(#{c})">{b(30,12)}{b(66,14)}{b(106,8)}</g><path d="M44 0c20-4 44-4 62 0-18 4-42 4-62 0z" fill="{m("#c9561f")}" opacity=".7"/><g fill="{dk}"><circle cx="13" cy="-10" r="3.600"/><circle cx="13" cy="10" r="3.600"/></g><g fill="#fff"><circle cx="12" cy="-11" r="1.200"/><circle cx="12" cy="9" r="1.200"/></g><path d="M10-4c30-8 70-8 100-2" stroke="#fff" stroke-width="3" opacity=".22" fill="none" stroke-linecap="round"/>'
def ell(x,y,rx,ry,c,o=1): return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{c}" opacity="{o}"/>'
def cloud(x,y,s,c,o=1): return f'<g transform="translate({x} {y}) scale({s})" fill="{c}" opacity="{o}"><ellipse rx="54" ry="14"/><circle cx="-18" cy="-12" r="18"/><circle cx="8" cy="-20" r="24"/><circle cx="31" cy="-8" r="15"/></g>'
def tree(x,y,h,c): return f'<path d="M{x} {y-h}l{h*.2:.0f} {h*.38:.0f}h-{h*.08:.0f}l{h*.15:.0f} {h*.3:.0f}h-{h*.08:.0f}l{h*.14:.0f} {h*.32:.0f}h-{h*.66:.0f}l{h*.14:.0f}-{h*.32:.0f}h-{h*.08:.0f}l{h*.15:.0f}-{h*.3:.0f}h-{h*.08:.0f}z" fill="{c}"/>'
def star(x,y,r,c='#fff4d8'): return f'<path d="M{x} {y-r}Q{x} {y} {x+r} {y}Q{x} {y} {x} {y+r}Q{x} {y} {x-r} {y}Q{x} {y} {x} {y-r}z" fill="{c}"/>'
def stars(n=46,h=240): return ''.join(f'<circle cx="{int(390*((i*.754877)%1))}" cy="{int(h*((i*.569840)%1))}" r="{.7+i%3*.5}" fill="#fff" opacity=".75"/>' for i in range(1,n))
def sky(t,sx,sy):
    c=dict(rano=[(0,'#9ccbe8'),(.34,'#dfe6dc'),(.62,'#fbd9b0')],den=[(0,'#7cc0ea'),(.4,'#b4def2'),(.66,'#e4f3f2')],zapad=[(0,'#4b4588'),(.34,'#8b5290'),(.52,'#d97682'),(.66,'#fbb878')],noc=[(0,'#11133c'),(.4,'#29337c'),(.68,'#5568b0')])[t]
    i,d=grad(*c); x=d+f'<rect width="390" height="430" fill="url(#{i})"/>'
    if t=='noc': return x+stars()+glow(sx,sy,58,'#fbf0c4',.45)+f'<circle cx="{sx}" cy="{sy}" r="19" fill="#fbf0c4"/><circle cx="{sx-6}" cy="{sy-4}" r="4" fill="#e9dba6"/><circle cx="{sx+6}" cy="{sy+6}" r="2.500" fill="#e9dba6"/>'
    s=dict(rano=('#fff0b8','#fdd873',30),den=('#fffbe0','#fff0a0',24),zapad=('#ffcf80','#ffdf9a',36))[t]
    if t!='den': x+=''.join('<path d="M%d %d %.0f %.0f %.0f %.0fz" fill="%s" opacity=".%s"/>'%(sx,sy,sx+430*math.cos(a/57.3),sy+430*math.sin(a/57.3),sx+430*math.cos((a+6)/57.3),sy+430*math.sin((a+6)/57.3),s[0],'32' if t=='rano' else '13') for a in range(182,360,18))
    return x+glow(sx,sy,s[2]*2.6,s[0],.85)+f'<circle cx="{sx}" cy="{sy}" r="{s[2]}" fill="{s[1]}"/>'
def leap(t,x,y,s,w):
    c=f'c{next(_n)}'; wy=y+118*s; cx=x+138*s
    e=lambda rx,ry,o:f'<ellipse cx="{cx:.0f}" cy="{wy:.0f}" rx="{rx*s:.0f}" ry="{ry*s:.0f}" opacity="{o}"/>'
    dr=''.join(f'<circle cx="{cx+a*s:.0f}" cy="{wy-b*s:.0f}" r="{r}"/>' for a,b,r in [(-74,30,2),(-62,52,1.5),(70,34,2),(58,60,1.6),(84,14,1.5),(-88,12,1.4)])
    return f'<clipPath id="{c}"><path d="M0 0h390v{wy:.1f}H0z"/></clipPath><g fill="none" stroke="{w}" stroke-width="2" opacity=".8">{e(104,17,.45)}{e(70,11,.8)}</g><g clip-path="url(#{c})"><g transform="translate({x} {y}) scale({s}) rotate(38 100 62)">{fish(t)}</g></g><g fill="{w}"><path d="M{cx-52*s:.0f} {wy+3*s:.0f}c{-6*s:.0f} {-22*s:.0f} {-16*s:.0f} {-32*s:.0f} {-28*s:.0f} {-38*s:.0f} {2*s:.0f} {20*s:.0f} {2*s:.0f} {30*s:.0f} {12*s:.0f} {38*s:.0f}zM{cx+44*s:.0f} {wy+3*s:.0f}c{4*s:.0f} {-24*s:.0f} {16*s:.0f} {-36*s:.0f} {28*s:.0f} {-42*s:.0f} {0:.0f} {18*s:.0f} {-2*s:.0f} {32*s:.0f} {-12*s:.0f} {42*s:.0f}z" opacity=".9"/><path d="M{cx-58*s:.0f} {wy:.0f}q{29*s:.0f} {-12*s:.0f} {56*s:.0f} {-2*s:.0f}t{52*s:.0f} {2*s:.0f}q{-50*s:.0f} {16*s:.0f} {-108*s:.0f} 0z" opacity=".9"/>{dr}</g>'
def house(x,y,w,t):
    a,k=AMB[t]; m=lambda c:mix(c,a,k*.95); lit=t in('zapad','noc'); win='#ffd777' if lit else '#a9d2ea'
    return (glow(x+18*w,y+40*w,46*w,'#ffcf70',.5) if lit else '')+f'<g transform="translate({x} {y}) scale({w})"><path d="M42 2h9v20h-9z" fill="{m("#8f3f33")}"/><path d="M47-4c-4-7 5-9 1-17" stroke="#fff" stroke-width="3" opacity=".45" fill="none" stroke-linecap="round"/><path d="M6 26h52v34H6z" fill="{m("#fdf0e0")}"/><path d="M0 28 32 4l32 24z" fill="{m("#c9553f")}"/><path d="M13 35h13v12H13z" fill="{win}"/><path d="M37 37h12v23H37z" fill="{m("#74422f")}"/></g>'
def flower(x,y,c,st): return f'<g transform="translate({x} {y})"><path d="M0 0v20" stroke="{st}" stroke-width="2.500"/>'+''.join(f'<circle cx="{4.6*math.cos(k*1.257):.1f}" cy="{4.6*math.sin(k*1.257):.1f}" r="3.600" fill="{c}"/>' for k in range(5))+'<circle r="2.600" fill="#f8d46a"/></g>'
def refl(sx,y,c,o=.8): return f'<g stroke="{c}" stroke-width="2.600" stroke-linecap="round" opacity="{o}"><path d="M{sx-24} {y}h48M{sx-13} {y+12}h28M{sx-30} {y+24}h42M{sx-8} {y+36}h22"/></g>'
def jellyfish(x,y,s,c): return glow(x,y,30*s,c,.55)+f'<g transform="translate({x} {y}) scale({s})"><path d="M-14 2C-14-20 14-20 14 2c-5 4-23 4-28 0z" fill="{c}" opacity=".9"/><path d="M-8 5c-4 10 4 12 0 24M0 6c4 10-4 14 0 28M8 5c4 10-4 12 0 22" stroke="{c}" stroke-width="2" fill="none" stroke-linecap="round" opacity=".8"/></g>'
def shell(x,y,s,lit,t):
    m=lambda c:mix(c,*AMB[t]); c,i=(m('#ffe3df'),m('#f4b8c4')) if lit else (m('#9d98c6'),m('#7674ac'))
    return (glow(x,y-12*s,34*s,'#ffe9e4',.5 if t=='noc' else .25) if lit else '')+f'<g transform="translate({x} {y}) scale({s})"><path d="M-20 0C-24-34 24-34 20 0z" fill="{c}"/><path d="M0-25V0M-10-22-7 0M10-22 7 0" stroke="{i}" stroke-width="2"/><path d="M-20 0h40c-2 12-38 12-40 0z" fill="{i}"/>'+('<circle cy="-3" r="5.500" fill="#fffaf2"/>' if lit else '')+'</g>'
def minif(x,y,s,c): return f'<g transform="translate({x} {y}) scale({s})"><path d="M0 0c6-8 20-8 26 0-6 8-20 8-26 0zM25 0l9-6v12z" fill="{c}"/><circle cx="6" cy="-1" r="1.400" fill="#1c2444"/></g>'
def tent(cx,cy,n,a0,a1,L,c1,c2,w):
    o=''
    for i in range(n):
        a=math.radians(a0+(a1-a0)*i/(n-1)); l=L*(.86+.14*((i*7)%3)); bx=cx+(i/(n-1)-.5)*64; ex=bx+math.cos(a)*l*.9; ey=cy+math.sin(a)*l; b=7 if i%2 else -7
        o+=f'<path d="M{bx:.0f} {cy}Q{(bx+ex)/2+b:.0f} {(cy+ey)/2:.0f} {ex:.0f} {ey:.0f}" stroke="{c1 if i%2 else c2}" stroke-width="{w}" fill="none" stroke-linecap="round"/><circle cx="{ex:.0f}" cy="{ey:.0f}" r="{w*.62:.1f}" fill="#fff" opacity=".45"/>'
    return o

import random
CSS="""@keyframes sway{from{transform:rotate(-2.5deg)}to{transform:rotate(2.5deg)}}@keyframes bob{from{transform:translateY(-3px)}to{transform:translateY(4px)}}
@keyframes drift{from{transform:translateX(-12px)}to{transform:translateX(14px)}}@keyframes tw{from{opacity:.25}to{opacity:1}}
@keyframes rise{0%{transform:translateY(0);opacity:0}12%{opacity:.9}100%{transform:translateY(-120px);opacity:0}}@keyframes puff{0%{transform:translate(0,0) scale(.5);opacity:.7}100%{transform:translate(9px,-26px) scale(1.5);opacity:0}}
@keyframes rip{0%{transform:scale(.55);opacity:.9}100%{transform:scale(1.35);opacity:0}}@keyframes tail{from{transform:scaleX(1)}to{transform:scaleX(.74)}}
@keyframes shim{from{transform:scaleX(.55)}to{transform:scaleX(1.1)}}@keyframes fly{from{transform:translateX(-60px)}to{transform:translateX(440px)}}
@keyframes flap{from{transform:scaleY(1)}to{transform:scaleY(.25)}}@keyframes jump{0%,8%{transform:translate(8px,62px) rotate(18deg)}34%{transform:translate(0,-9px)}56%{transform:translate(0,0)}86%,100%{transform:translate(-6px,66px) rotate(-26deg)}}
@keyframes splash{0%,6%{opacity:0;transform:scale(.4)}20%{opacity:1;transform:scale(1.1)}60%{opacity:.85;transform:scale(1)}80%{opacity:1;transform:scale(1.15)}100%{opacity:0;transform:scale(.6)}}
@keyframes swim{0%{transform:translate(9px,-5px) rotate(-3deg)}50%{transform:translate(-9px,5px) rotate(4deg)}100%{transform:translate(9px,-5px) rotate(-3deg)}}@keyframes shoot{0%,86%{transform:translate(0,0);opacity:0}88%{opacity:1}96%,100%{transform:translate(-120px,62px);opacity:0}}
[class^="k-"]{transform-box:fill-box;transform-origin:50% 50%;animation:0s ease-in-out -1s infinite alternate}
.k-sway{animation-name:sway;animation-duration:3.6s;transform-origin:50% 100%}.k-bob{animation-name:bob;animation-duration:3s}.k-drift{animation-name:drift;animation-duration:11s}.k-tw{animation-name:tw;animation-duration:2.2s}
.k-rise{animation:rise 7s linear infinite}.k-puff{animation:puff 4.5s ease-out infinite}.k-rip{animation:rip 5s ease-out infinite}.k-tail{animation-name:tail;animation-duration:.55s;transform-origin:0 50%}.k-shim{animation-name:shim;animation-duration:2.6s}
.k-fly{animation:fly 34s linear infinite}.k-flap{animation-name:flap;animation-duration:.45s}.k-jump{animation:jump 5.6s ease-in-out -2.6s infinite}.k-splash{animation:splash 5.6s ease-in-out -2.6s infinite;transform-origin:50% 100%}
.k-swim{animation:swim 9s ease-in-out infinite}.k-shoot{animation:shoot 11s linear infinite}@media (prefers-reduced-motion:reduce){[class^="k-"]{animation:none!important}}"""
def A(c,x,dl=0,du=None): return f'<g class="k-{c}" style="animation-delay:{-dl:.1f}s{f";animation-duration:{du}s" if du else ""}">{x}</g>'
def lt(c,k): return mix(c,'#ffffff',k)
def dkn(c,k): return mix(c,'#0b0f26',k)
def hill(d,c,a=.16,b=.2):
    i,g=grad((0,lt(c,a)),(.45,c),(1,dkn(c,b))); return g+f'<path d="{d}" fill="url(#{i})"/>'
def pine(x,y,h,c,sn=None):
    l,r=lt(c,.13),dkn(c,.2); o=f'<path d="M{x-h*.03:.1f} {y-h*.1:.1f}h{h*.06:.1f}v{h*.12:.1f}h-{h*.06:.1f}z" fill="{mix("#5a3b30",c,.45)}"/>'
    for i in range(3,-1,-1):
        T=y-h+i*h*.19; w=h*(.14+.072*i); H=h*.36; b=T+H
        o+=f'<path d="M{x} {T:.1f}C{x-w*.3:.1f} {T+H*.5:.1f} {x-w*.7:.1f} {T+H*.8:.1f} {x-w:.1f} {b:.1f}l{w*.3:.1f} -2 {w*.16:.1f} 4 {w*.24:.1f} -3 {w*.3:.1f} 4z" fill="{l}"/><path d="M{x} {T:.1f}C{x+w*.3:.1f} {T+H*.5:.1f} {x+w*.7:.1f} {T+H*.8:.1f} {x+w:.1f} {b:.1f}l-{w*.3:.1f} -2 -{w*.16:.1f} 4 -{w*.24:.1f} -3 -{w*.3:.1f} 4z" fill="{r}"/>'
    return o
def grass(x0,x1,y,n,c,hh=10,seed=1,f=None):
    R=random.Random(seed); d=''
    for _ in range(n):
        x=R.uniform(x0,x1); yy=(f(x) if f else y)+R.uniform(-2,10); h=R.uniform(.6,1.2)*hh; b=R.uniform(-5,5); d+=f'M{x:.0f} {yy:.0f}q{b*.2:.1f} {-h*.6:.1f} {b:.1f} {-h:.1f}'
    return f'<path d="{d}" stroke="{c}" stroke-width="1.500" fill="none" stroke-linecap="round"/>'
def flor(x,y,c,t,s=1,k=0):
    m=lambda q:mix(q,*AMB[t]); st=m('#2c6440')
    if k==0: hd=''.join(f'<ellipse cx="0" cy="-5" rx="2.700" ry="4.600" transform="rotate({a*45})" fill="{m(c)}"/>' for a in range(8))+f'<circle r="3" fill="{m("#f8d46a")}"/><circle r="1.300" fill="{m("#d99a3a")}"/>'
    elif k==1: hd=f'<path d="M-6-8c0 10 2 12 6 12s6-2 6-12l-3 4-3-6-3 6z" fill="{m(c)}"/><path d="M0-10 3-4c0 4-1 7-3 8-2-1-3-4-3-8z" fill="{lt(m(c),.25)}"/>'
    else: hd=''.join(f'<circle cx="{q}" cy="{w}" r="2.300" fill="{m(c)}"/>' for q,w in [(0,-12),(-2.5,-8),(2.5,-8),(-3,-4),(3,-4),(0,-5),(0,0)])
    return f'<g transform="translate({x} {y}) scale({s})">'+A('sway',f'<path d="M0 0c1 8-1 14 0 23" stroke="{st}" stroke-width="2" fill="none"/><path d="M0 16c-7-1-9-6-10-9 6 0 10 3 10 9zM0 19c6-1 8-5 9-8-6 0-9 3-9 8z" fill="{lt(st,.15)}"/>{hd}',(x*.37)%4,3+(x%5)*.3)+'</g>'
def cloud2(x,y,s,t,o=1,dl=0):
    a,b=dict(rano=('#ffffff','#f3d9cf'),den=('#ffffff','#cfe4f2'),zapad=('#ffcfae','#c97f9c'),noc=('#55639f','#39447f'))[t]; i,d=grad((0,a),(1,b))
    return d+f'<g transform="translate({x} {y}) scale({s})" opacity="{o}">'+A('drift',f'<path d="M-54 10c-14-2-14-22 4-22 0-16 20-22 30-12 6-22 42-20 42 4 12-8 28 2 24 14 14 0 14 16 0 16z" fill="url(#{i})"/><path d="M-38-6c4-8 14-10 20-4M-6-14c6-10 20-10 24 0" stroke="#fff" stroke-width="2.500" fill="none" stroke-linecap="round" opacity=".55"/>',dl,13)+'</g>'
def birds(y,c,dl): return f'<g opacity=".7">'+A('fly',''.join(f'<g transform="translate({a} {y+b})">'+A('flap',f'<path d="M-7-3Q-3-6 0 0 3-6 7-3" stroke="{c}" stroke-width="1.700" fill="none" stroke-linecap="round"/>',a*.1,.5)+'</g>' for a,b in [(0,0),(16,7),(-14,9)]),dl)+'</g>'
def smoke(x,y,c='#fff'): return f'<g fill="{c}" opacity=".7">'+''.join(A('puff',f'<circle cx="{x}" cy="{y}" r="4"/>',d,4.5) for d in (.6,2.1,3.6))+'</g>'
def butterfly(x,y,c,dl): return f'<g transform="translate({x} {y})">'+A('swim',f'<g transform="rotate(-20)">'+A('flap',f'<path d="M0 0c-3-9-11-8-10-2 0 5 6 5 10 2zM0 0c3-9 11-8 10-2 0 5-6 5-10 2z" fill="{c}"/><path d="M0 1c-2 6-8 6-7 2zM0 1c2 6 8 6 7 2z" fill="{lt(c,.3)}"/>',dl,.35)+'<path d="M0-4v8" stroke="#3a2733" stroke-width="1.600" stroke-linecap="round"/></g>',dl,7)+'</g>'
def waves(x0,x1,y0,y1,n,c,o,seed=3):
    R=random.Random(seed); return f'<g stroke="{c}" stroke-width="1.700" stroke-linecap="round" opacity="{o}">'+''.join(A('shim',f'<path d="M{(x:=R.uniform(x0,x1)):.0f} {R.uniform(y0,y1):.0f}h{R.uniform(12,38):.0f}"/>',i*.7,2.2+i%4*.5) for i in range(n))+'</g>'
def glit(sx,y,c,o=.8,n=5): return f'<g stroke="{c}" stroke-width="2.600" stroke-linecap="round" opacity="{o}">'+''.join(A('shim',f'<path d="M{sx-w+d} {y+i*9}h{2*w}"/>',i*.6,2+i*.3) for i,(w,d) in enumerate([(24,0),(14,4),(28,-4),(10,6),(18,-6)][:n]))+'</g>'
def house2(x,y,w,t):
    a,k=AMB[t]; m=lambda c:mix(c,a,k*.95); lit=t in('zapad','noc'); win='#ffd777' if lit else '#a9d2ea'
    W=lambda X,Y:f'<path d="M{X} {Y}h13v12h-13z" fill="{win}"/><path d="M{X} {Y}h13v12h-13zM{X+6.5} {Y}v12M{X} {Y+6}h13" fill="none" stroke="{m("#8a5a44")}" stroke-width="1.500"/><path d="M{X-1} {Y+12}h15v3h-15z" fill="{m("#8a5a44")}"/>'+''.join(f'<circle cx="{X+1+q*3.6:.1f}" cy="{Y+11.5}" r="1.900" fill="{m(["#f08a7a","#fff","#f7a9bd","#f8d46a"][q])}"/>' for q in range(4))
    return (A('tw',glow(x+20*w,y+40*w,50*w,'#ffcf70',.55),1,3.5) if lit else '')+smoke(x+46*w,y-3*w)+f'<g transform="translate({x} {y}) scale({w})"><path d="M41 0h11v22H41z" fill="{m("#9a4a3b")}"/><path d="M41 5h11M41 10h11M46 0v5M44 5v5M49 5v5M40-2h13v3H40z" stroke="{m("#6f3128")}" stroke-width="1" fill="{m("#6f3128")}"/><path d="M6 26h52v34H6z" fill="{m("#fdf0e0")}"/><path d="M34 26h24v34H34z" fill="{m("#ecd9c5")}"/><path d="M5 56h54v5H5z" fill="{m("#a9978c")}"/><path d="M-3 30 32 2l35 28-4 2L32 8 1 32z" fill="{m("#9c3c2e")}"/><path d="M1 30 32 5l31 25z" fill="{m("#cf5d46")}"/><path d="M12 24h40M21 17h22M28 11h8M19 24v5M30 24v5M42 24v5M26 17v6M37 17v6" stroke="{m("#a8432f")}" stroke-width="1.300"/>{W(11,34)}<path d="M38 60V41c0-7 13-7 13 0v19z" fill="{m("#74422f")}"/><path d="M44.500 37v23M38 47h13" stroke="{m("#5a3022")}" stroke-width="1"/><circle cx="48.500" cy="50" r="1.100" fill="#f8d46a"/></g>'
def nstars(n=60,h=240): return ''.join((A('tw',q,i*.37,1.6+i%4*.5) if i%3==0 else q) for i in range(1,n) for q in [f'<circle cx="{int(390*((i*.754877)%1))}" cy="{int(h*((i*.569840)%1))}" r="{.6+i%4*.45:.1f}" fill="{["#fff","#dfe6ff","#fff1cf"][i%3]}" opacity=".8"/>'])
def shooting(): return A('shoot','<path d="M330 60l34-18" stroke="#fff" stroke-width="2" stroke-linecap="round"/><circle cx="330" cy="60" r="2" fill="#fff"/>',9.6)
def sky2(t,sx,sy):
    x=sky(t,sx,sy)
    if t=='noc': x=x.replace(stars(),nstars())+shooting()
    return x
def leap2(t,x,y,s,w):
    c=f'c{next(_n)}'; wy=y+118*s; cx=x+138*s
    e=lambda rx,ry,d:A('rip',f'<ellipse cx="{cx:.0f}" cy="{wy:.0f}" rx="{rx*s:.0f}" ry="{ry*s:.0f}"/>',d)
    drops=''.join(f'<circle cx="{cx+a*s:.0f}" cy="{wy-b*s:.0f}" r="{r}"/>' for a,b,r in [(-74,30,2),(-62,54,1.5),(70,34,2),(58,62,1.6),(84,14,1.5),(-88,12,1.4),(-50,74,1.2),(76,58,1.2)])
    crown=f'<path d="M-52 3c-6-22-16-32-28-38 2 20 2 30 12 38zM-36 4c-4-16-8-26-16-34 6 4 20 14 26 32zM44 3c4-24 16-36 28-42 0 18-2 32-12 42zM30 4c2-18 8-28 16-36 2 12 0 24-4 36z" opacity=".92"/><path d="M-58 0q29-12 56-2t52 2q-50 16-108 0z" opacity=".92"/>'
    return f'<clipPath id="{c}"><path d="M0 0h390v{wy:.1f}H0z"/></clipPath><g fill="none" stroke="{w}" stroke-width="1.800" opacity=".8">{e(96,16,0)}{e(96,16,1.7)}{e(96,16,3.3)}</g><g clip-path="url(#{c})">'+A('jump',f'<g transform="translate({x} {y}) scale({s}) rotate(38 100 62)">{fish(t)}</g>',2.6)+f'</g>'+A('splash',f'<g fill="{w}"><g transform="translate({cx:.1f} {wy:.1f}) scale({s})">{crown}</g>{drops}</g>',2.6)
def zatoka(t,**_):
    C=dict(rano=('#a3c9b2','#f4dcc8','#8cc095','#45835a','#5d9a7a','#fff','#c6d9cf','#d9b9b4'),den=('#8cc7a6','#8fd4e4','#7fc27f','#3f8f52','#47936a','#fff','#b6dcd0','#4fa9c9'),zapad=('#8a5f8c','#ee9f86','#7c6a86','#473f66','#5b4f7c','#ffe3c0','#b47a98','#a85f86'),noc=('#35397a','#3d4f9c','#2c3a6e','#171c40','#232d5e','#cfdaff','#46508f','#232e70'))[t]
    sx,sy=dict(rano=(262,232),den=(238,104),zapad=(236,258),noc=(262,196))[t]; m=lambda c:mix(c,*AMB[t]); nt=t=='noc'
    x=sky2(t,sx,sy)
    x+=cloud2(226,206,.8,t,.95 if not nt else .55,2)+cloud2(44,236,.55,t,.85 if not nt else .5,6)+cloud2(338,186,.46,t,.8 if not nt else .5,9)
    if not nt: x+=birds(222,dkn(C[4],.3),12)
    x+=f'<path d="M0 250c40 0 90-4 140-10s100-18 150-4 70 2 100 2v46H0z" fill="{C[6]}"/>'+hill('M0 252c60 0 130-14 200 16h190v30H0z',C[0])
    x+=''.join(pine(a,b,h,mix(C[4],C[0],.5)) for a,b,h in [(96,258,18),(108,258,24),(120,259,19),(150,264,16),(160,266,20),(228,272,18),(240,272,24),(252,272,17)])
    i,d=grad((0,C[1]),(1,C[7])); x+=d+f'<path d="M0 272h390v100H0z" fill="url(#{i})"/>'+glit(sx if t!='den' else 250,282,'#fff3cf',.75)+waves(70,300,284,356,14,C[5],.55)
    x+='<g transform="translate(0 0)">'+A('bob',f'<path d="M110 289h34c-3 11-29 11-34 0z" fill="{m("#b5533f")}"/><path d="M110 289h34l-1 3h-32z" fill="{m("#f3d9c0")}"/><path d="M127 252v37" stroke="{m("#6b4030")}" stroke-width="1.800"/><path d="M125 256v30h-15c8-8 13-18 15-30z" fill="{m("#fff8ee")}"/><path d="M129 258c9 8 13 18 13 28h-13z" fill="{m("#f6e2cf")}"/><path d="M127 252l9 3-9 3z" fill="{m("#f08a7a")}"/><path d="M114 300h26M119 304h16" stroke="{m("#b5533f")}" stroke-width="1.800" opacity=".35" stroke-linecap="round"/>',1,3.4)+'</g>'
    x+=leap2(t,166,276,.46,C[5])
    x+=''.join(pine(*a) for a in [(-2,318,70,C[4]),(40,322,58,C[4]),(18,328,86,C[4]),(60,334,66,mix(C[4],C[2],.25)),(84,338,46,C[4]),(386,312,78,C[4]),(364,318,62,C[4])])
    x+=hill('M0 314c50 0 90 52 196 52s124-56 194-56v122H0z',C[2],.14,.14)+grass(0,390,0,70,lt(C[2],.2),8,2,lambda q:322+46*math.exp(-((q-196)/95)**2)+4)
    x+=f'<path d="M334 318c-6 16-34 22-30 40 2 10 10 16 8 30h22c2-16-10-20-10-32 2-16 22-22 20-38z" fill="{m("#ecd9bd")}" opacity=".85"/>'+house2(304,262,.9,t)+''.join(ell(a,b,r,r*.72,c) for a,b,r,c in [(302,318,9,dkn(C[4],.05)),(312,320,7,C[4]),(366,318,10,C[4]),(376,321,8,dkn(C[4],.1))])
    x+=f'<g stroke="{m("#fdf3e4")}" stroke-width="2.200" stroke-linecap="round"><path d="M268 336v13M280 331v13M292 328v13M266 340l28-9M266 345l28-9"/></g>'
    x+=f'<g fill="{m("#a9805f")}"><path d="M150 356h52l4 6h-60z"/><path d="M154 362h3v14h-3zM194 362h3v14h-3z"/></g>'
    x+=hill('M0 370c70 0 90-6 170-4s150 4 220 4v70H0z',C[3],.12,.3)+grass(0,390,0,110,lt(C[3],.18),13,5,lambda q:376)+grass(0,390,0,60,dkn(C[3],.25),11,9,lambda q:384)
    x+=''.join(flor(a,b,c,t,s_,k) for a,b,c,s_,k in [(18,354,'#f7a9bd',.9,1),(36,344,'#f08a7a',1.05,0),(56,360,'#fff',.8,0),(84,350,'#b9a2ee',1.1,2),(108,362,'#f8c95a',.9,1),(136,364,'#fff',1,0),(222,368,'#b9a2ee',1,2),(246,366,'#f08a7a',.9,1),(272,362,'#f7a9bd',1.1,0),(322,356,'#fff',.9,0),(344,346,'#b9a2ee',1.1,2),(366,350,'#f08a7a',1.1,1),(382,356,'#f8c95a',.9,0)])
    if nt: x+=''.join(A('swim',A('tw',glow(a,b,9,'#ffe98a',.95)+f'<circle cx="{a}" cy="{b}" r="1.500" fill="#fffbe0"/>',q,1.4+q*.2),q*1.7,8) for q,(a,b) in enumerate([(110,338),(60,326),(286,340),(212,374),(344,334),(160,370),(30,372)]))
    else: x+=butterfly(110,330,m('#f3a25c'),1)+butterfly(300,346,m('#b79cf0'),4)
    return x
def jezero(t,**_):
    C=dict(rano=('#b3b6cf','#93a5bd','#e9d9cf','#6f9b8a','#4b7a66','#fff','#fff6ec','#aebfcc'),den=('#9db7d6','#7d9fc4','#86cbe2','#5ea070','#3c7a54','#fff','#ffffff','#3f8fb8'),zapad=('#9a5f8f','#6f4a80','#e99a86','#54436f','#37305a','#ffe3c0','#ffc4a0','#8a4f82'),noc=('#3c437f','#2c3268','#34468e','#1a1e48','#151836','#cfdaff','#aab8ec','#181f55'))[t]
    sx,sy=dict(rano=(112,246),den=(236,100),zapad=(120,250),noc=(300,222))[t]; m=lambda c:mix(c,*AMB[t]); nt=t=='noc'
    x=sky2(t,sx,sy)
    if nt:
        i,d=grad((0,'#7be0e0'),(1,'#8a6fe0')); i2,d2=grad((0,'#7ff0c0'),(1,'#5a7fe0')); pts=[(24,222),(66,206),(112,218),(158,178),(204,204),(250,182)]
        x+=d+d2+A('drift',f'<path d="M60 196c90-90 190-20 360-130v76c-130 80-230 0-360 54z" fill="url(#{i})" opacity=".32"/>',2,9)+A('drift',f'<path d="M140 176c80-70 130-10 280-90v34c-120 66-180 10-280 56z" fill="url(#{i2})" opacity=".24"/>',7,7)+f'<path d="M'+'L'.join(f'{a} {b}' for a,b in pts)+'" fill="none" stroke="#dfe4ff" stroke-width="1.200" opacity=".5"/>'+''.join(A('tw',star(a,b,12 if j%2 else 9),j*.8,2.4) for j,(a,b) in enumerate(pts))
    else: x+=cloud2(60,228,.5,t,.85,3)+cloud2(322,188,.55,t,.9,8)+birds(214,dkn(C[1],.35),20)
    far=lt(C[0],.28) if not nt else lt(C[0],.1)
    x+=f'<path d="M-10 320 30 262l30 26 44-44 40 50 60-56 50 50 44-46 40 40 60-42 20 30v60H-10z" fill="{far}" opacity=".8"/>'
    i,d=grad((0,lt(C[0],.1)),(1,mix(C[0],C[1],.6)))
    def mt(px,py,l,r,base,sn):
        sh=dkn(C[0],.2); o=f'<path d="M{px-l} {base} {px} {py} {px+r} {base}z" fill="url(#{i})"/><path d="M{px} {py}l{r} {base-py}h-{r*.72:.0f}l-14-{(base-py)*.3:.0f} 10-{(base-py)*.2:.0f}-12-{(base-py)*.18:.0f}z" fill="{sh}" opacity=".75"/>'
        q=sn; return o+f'<path d="M{px} {py}l-{l*q:.1f} {(base-py)*q:.1f} {l*q*.38:.1f}-4 {l*q*.3:.1f} 11 {l*q*.32:.1f}-9 {r*q*.3:.1f} 12 {r*q*.3:.1f}-12 {r*q*.4:.1f} 2z" fill="{C[6]}"/><path d="M{px} {py}l{r*q:.1f} {(base-py)*q:.1f}-{r*q*.4:.1f}-2-{r*q*.24:.1f} 9z" fill="{mix(C[6],C[0],.45)}"/><path d="M{px-l*.5:.0f} {base-(base-py)*.44:.0f}l8 10M{px-l*.3:.0f} {base-(base-py)*.5:.0f}l5 14M{px+r*.12:.0f} {base-(base-py)*.6:.0f}l-5 16" stroke="{sh}" stroke-width="1.600" opacity=".55" stroke-linecap="round"/>'
    x+=d+mt(56,238,70,62,322,.22)+mt(352,236,76,62,322,.24)+mt(256,226,74,84,322,.28)+mt(158,196,92,88,322,.3)
    x+=hill('M-10 326c50-40 84-34 120-14 50-30 92-20 130 2 50-34 110-28 160 4v20H-10z',C[1],.1,.1)
    R=random.Random(4); x+=''.join(pine(q,324+R.uniform(-2,2),R.uniform(14,26),mix(C[4],C[1],.42)) for q in range(6,390,13))
    if t in('rano','den'): x+=A('drift',ell(110,318,150,7,'#fff',.5 if t=='rano' else .22),3,12)+A('drift',ell(310,312,110,6,'#fff',.45 if t=='rano' else .18),8,10)
    i,d=grad((0,C[2]),(1,C[7])); x+=d+f'<path d="M0 325h390v110H0z" fill="url(#{i})"/><g opacity=".3"><path d="M66 326 158 398l88-72z" fill="{C[0]}"/><path d="M182 326l74 62 84-62z" fill="{C[0]}"/><path d="M130 376l28 22 26-22-14 4-12-8-14 6z" fill="{C[6]}"/></g>'+glit(sx if t!='den' else 232,332,'#fff3cf',.7)+waves(120,340,334,384,14,C[5],.5,8)
    x+=f'<path d="M104 362h62v5h-62z" fill="{m("#8a6449")}"/><path d="M108 358h56l4 5H104z" fill="{m("#b98d68")}"/><path d="M118 358v5M130 358v5M142 358v5M154 358v5M112 367v16M134 367v16M158 367v16" stroke="{m("#6b4a35")}" stroke-width="2"/>'
    x+=leap2(t,192,296,.47,C[5])
    x+=hill('M0 330c50 0 88 2 118 30 18 20 24 44 24 70H0z',C[3],.14,.24)+''.join(pine(*a) for a in [(-4,340,86,C[4]),(34,342,66,mix(C[4],C[3],.3)),(14,352,104,C[4])])+house2(58,302,.84,t)+grass(4,126,0,46,lt(C[3],.2),10,3,lambda q:352+max(0,q-70)*.35)+''.join(flor(a,b,c,t,.8,k) for a,b,c,k in [(30,362,'#fff',0),(52,366,'#f7a9bd',2),(84,366,'#f8c95a',0),(108,374,'#fff',0)])
    x+=hill('M322 430c2-54 24-88 68-88h10v88z',C[3],.14,.24)+''.join(pine(*a) for a in [(392,362,112,C[4]),(366,372,90,C[4]),(344,384,58,mix(C[4],C[3],.3))])
    x+=''.join(A('sway',f'<path d="M{a} 392q-2-20 {b} -{h}" stroke="{m("#7a9a5a")}" stroke-width="2" fill="none"/><path d="M{a+b} {392-h}v-9" stroke="{m("#8a5a3c")}" stroke-width="4" stroke-linecap="round"/>',a*.3,3) for a,b,h in [(312,3,32),(320,-3,40),(328,4,28),(150,3,26),(157,-2,20)])
    if nt or t=='zapad':
        x+=A('tw',glow(118,344,26,'#ffb050',.8),1,.7)+'<path d="M110 350l16 4M126 350l-16 4" stroke="#5a3a28" stroke-width="3" stroke-linecap="round"/>'+A('flap','<path d="M118 334c6 8 8 16 0 17-8-1-6-9 0-17z" fill="#ff9a45"/><path d="M118 341c3 5 4 9 0 9.500-4-.5-3-4.500 0-9.500z" fill="#ffe07a"/>',.3,.8).replace('k-flap','k-sway')
    return x
def turtle(x,y,s,c): return f'<g transform="translate({x} {y}) scale({s})" opacity=".55">'+A('swim',f'<ellipse rx="22" ry="13" fill="{c}"/><path d="M-12-6 0-11 12-6 14 3 0 9-14 3zM0-11V9M-14 3l14-5 14 5" stroke="{lt(c,.25)}" stroke-width="1.500" fill="none"/><path d="M-21-2c-10-6-16-2-14 2s8 4 14 1zM-10 10c-6 12-14 14-18 12 2-6 8-12 12-14zM14 9c2 8 8 10 11 8-1-5-4-9-7-10z" fill="{c}"/>',2,10)+'</g>'
def star5(x,y,r,c,rot=0): return f'<g transform="translate({x} {y}) rotate({rot})"><path d="'+'M'+'L'.join(f'{(r if k%2==0 else r*.48)*math.sin(k*math.pi/5):.1f} {-(r if k%2==0 else r*.48)*math.cos(k*math.pi/5):.1f}' for k in range(10))+f'z" fill="{c}" stroke="{c}" stroke-width="3" stroke-linejoin="round"/><g fill="#fff" opacity=".5"><circle r="1.200"/><circle cy="-{r*.5:.1f}" r="1"/><circle cx="{r*.45:.1f}" cy="-1" r="1"/><circle cx="-{r*.45:.1f}" cy="-1" r="1"/></g></g>'
def fan(x,y,s,c,dl=0):
    d=''
    def br(a,b,an,l,k):
        nonlocal d
        X,Y=a+math.cos(an)*l,b+math.sin(an)*l; d+=f'M{a:.0f} {b:.0f}L{X:.1f} {Y:.1f}'
        if k: br(X,Y,an-.42,l*.74,k-1); br(X,Y,an+.42,l*.74,k-1)
    br(0,0,-math.pi/2,17,4); return f'<g transform="translate({x} {y}) scale({s})">'+A('sway',f'<path d="{d}" stroke="{c}" stroke-width="2.800" stroke-linecap="round" fill="none"/>',dl,4)+'</g>'
def weed(x,y,h,c,dl): return A('sway',f'<path d="M{x} {y}C{x-12} {y-h*.3:.0f} {x+12} {y-h*.6:.0f} {x} {y-h}" stroke="{c}" stroke-width="5" fill="none" stroke-linecap="round"/><path d="M{x-3} {y-h*.3:.0f}l-9-7M{x+3} {y-h*.55:.0f}l9-7M{x+1} {y-h*.78:.0f}l-7-6" stroke="{lt(c,.15)}" stroke-width="3.500" stroke-linecap="round"/>',dl,3.2)
def utes(t,strip=False,plain=False):
    C=dict(rano=('#3f8f9c','#3c86a0','#1f5a84','#2f7396','#26648a','#d8b690','#ffeec0',.16),den=('#3488a6','#2b72a6','#1b4a88','#2a679f','#22578f','#c9b394','#c4f0f2',.13),zapad=('#9a4f74','#6a4787','#2e2f6c','#56437f','#433874','#9a6a86','#ffb98a',.16),noc=('#141c52','#15235c','#0c1236','#1c2c66','#16224f','#2a3468','#9fb6ff',.08))[t]
    i,d=grad((0,C[0]),(.35,C[1]),(1,C[2])); m=lambda c:mix(c,*AMB[t]); nt=t=='noc'
    x=d+f'<rect width="390" height="430" fill="url(#{i})"/>'+''.join(A('tw',f'<path d="M{a} -10h{w}l{q} 380h-{w*2.6:.0f}z" fill="{C[6]}" opacity="{C[7]}"/>',k*1.3,4+k*.7) for k,(a,w,q) in enumerate(dict(rano=[(-10,16,150),(20,24,150),(90,40,170),(160,14,160),(200,26,160)],den=[(70,14,-70),(120,26,-60),(200,18,-20),(262,34,30),(340,20,70)],zapad=[(370,18,-170),(330,30,-170),(250,40,-160),(200,12,-130),(160,20,-130)],noc=[(230,34,10),(290,18,30),(180,12,-10)])[t]))
    if not strip: x+=turtle(318,214,.8,lt(C[3],.1))
    x+=f'<path d="M0 250c40 0 80-14 110-30s70 4 100-8 60 22 90 6 60 4 90 4v208H0z" fill="{C[3]}"/>'
    fc=lt(C[3],.09); x+=''.join(fan(a,b,s_,fc,q) for q,(a,b,s_) in enumerate([(30,290,.8),(150,284,.9),(290,282,.9),(370,290,.8)]))+f'<g fill="{fc}"><path d="M76 290c-2-16 4-24 12-24s12 10 10 24zM204 270c20-10 50-8 62 0-4 6-20 4-26 6l2 14h-12l1-14c-8-2-24 0-27-6z"/></g>'
    x+=hill('M0 310c70 0 120 6 200 0s130 6 190 6v114H0z',C[4],.06,.2)
    if not strip:
        R=random.Random(6); x+='<g fill="#fff">'+''.join(A('bob',f'<circle cx="{R.uniform(0,390):.0f}" cy="{R.uniform(150,350):.0f}" r="{R.uniform(.7,1.600):.1f}" opacity=".5"/>',q*.5,4+q%5) for q in range(26))+'</g>'
        if nt: x+=''.join(f'<g>{A("bob",jellyfish(a,b,s_,c),q*1.3,4)}</g>' for q,(a,b,s_,c) in enumerate([(318,196,1,'#a9b4ff'),(150,222,.62,'#f0a6dc'),(74,236,.8,'#8fe0e6'),(360,262,.5,'#f0a6dc')]))
        else: x+=A('drift',''.join(minif(a,b,s_,m(c)) for a,b,s_,c in [(150,226,.55,'#f6c667'),(168,218,.5,'#f6c667'),(172,234,.5,'#f6c667'),(190,226,.55,'#f6c667'),(206,218,.45,'#f6c667')]),4,9)+A('drift',''.join(minif(a,b,s_,m(c)) for a,b,s_,c in [(40,222,.8,'#8fdff0'),(74,210,.6,'#f29a8b')]),9,12)
    tw=lambda a,b,k,c:f'<g transform="translate({a} {b}) scale({k})">{"".join(f"<path d=~M{q} 0V-{h}~ stroke=~{m(c)}~ stroke-width=~11~ stroke-linecap=~round~/><path d=~M{q-2.5} -4V-{h-4}~ stroke=~{lt(m(c),.25)}~ stroke-width=~2.5~ stroke-linecap=~round~/><ellipse cx=~{q}~ cy=~-{h+3}~ rx=~4~ ry=~2.600~ fill=~{dkn(m(c),.45)}~/>" for q,h in [(-12,26),(0,40),(12,20)])}</g>'.replace('~','"')
    x+=weed(20,352,62,m('#5fae95'),0)+weed(36,354,44,m('#4f9a7c'),1)+weed(374,352,58,m('#5fae95'),2)+weed(128,350,40,m('#4f9a7c'),1.600)+fan(66,350,1.15,m('#b58be0'),1)+fan(350,350,1.15,m('#f08f74'),2)+tw(324,350,.7,'#f2c25e')+tw(98,346,.62,'#ef8fa0')
    i,d=grad((0,lt(C[5],.16)),(1,dkn(C[5],.32))); x+=d+f'<path d="M0 347c50 0 90-5 150-4s190 1 240 1v86H0z" fill="url(#{i})"/><g stroke="{dkn(C[5],.16)}" stroke-width="1.600" fill="none" stroke-linecap="round" opacity=".6"><path d="M14 372q20-7 40 0t40 0M130 384q18-6 36 0t36 0M288 372q16-6 32 0t34 0M60 396q20-7 40 0M250 396q20-7 40 0t30 0"/></g>'
    br=lambda a,b,r,c:f'<ellipse cx="{a}" cy="{b}" rx="{r}" ry="{r*.7:.1f}" fill="{m(c)}"/><path d="M{a-r*.7:.0f} {b}q{r*.35:.1f} -{r*.5:.1f} {r*.7:.1f} 0t{r*.7:.1f} 0M{a-r*.5:.0f} {b-r*.34:.0f}q{r*.25:.1f} -{r*.35:.1f} {r*.5:.1f} 0t{r*.5:.1f} 0" stroke="{dkn(m(c),.22)}" stroke-width="1.700" fill="none" stroke-linecap="round"/>'
    x+=br(30,360,17,'#e08fb0')+br(366,362,15,'#8fc7a6')+shell(108,362,.8,1,t)+shell(150,368,.6,0,t)+shell(60,378,.75,0,t)+shell(330,378,.8,1,t)+star5(84,380,7,m('#f08a5c'),14)+star5(300,384,6,m('#f5c05e'),-10)
    x+=''.join(ell(a,b,r,r*.6,m(c)) for a,b,r,c in [(128,378,5,'#a9a0b0'),(136,380,3.5,'#8d869c'),(312,366,4,'#a9a0b0'),(16,384,5,'#8d869c'),(372,384,4,'#a9a0b0')])
    ax,ay=(198,374) if strip else (240,366)
    if not strip: x+='<g fill="none" stroke="#d8f5fa" stroke-width="1.500">'+''.join(A('rise',f'<circle cx="{a}" cy="{b}" r="{r}"/><path d="M{a-r*.4:.1f} {b-r*.5:.1f}q1-1 2-1"/>',q*1.150,6+q%3) for q,(a,b,r) in enumerate([(178,258,5),(172,262,3),(184,256,2.5),(108,340,4),(112,344,2.5),(332,350,4),(66,360,3)]))+'</g>'
    if nt: x+=A('tw',glow(ax,ay-60,96,'#d98be0',.42),1,3.5)
    c1,c2=m('#f2a3b8'),m('#d77fb0')
    if not plain:
        x+=ell(ax,ay+2,48,13,m('#a8578f'))+A('sway',tent(ax,ay,19,-170,-10,76,c1,c2,7.5),0,3.4)+f'<g transform="translate({ax-58} {ay-116}) scale(.56) rotate(-5 100 62)">{A("swim",fish(t,.05),2,6)}</g>'+A('sway',tent(ax,ay+3,15,-160,-20,42,m('#f9bccb'),m('#e792bd'),7.5),1.8,3)+f'<path d="M{ax-40} {ay+5}q10 6 20 1t20 1 20 0 20-3" stroke="{dkn(m("#a8578f"),.2)}" stroke-width="2" fill="none"/>'
    return x
def lily(x,y,r,f,t,op=1,dl=0):
    m=lambda c:mix(c,*AMB[t]); L=.38 if op==1 else .25
    P=lambda n,l,w,c,o:''.join(f'<path d="M0 0C{-r*w:.1f} {-r*l*.4:.1f} {-r*w*.8:.1f} {-r*l*.8:.1f} 0 {-r*l:.1f}C{r*w*.8:.1f} {-r*l*.8:.1f} {r*w:.1f} {-r*l*.4:.1f} 0 0z" transform="rotate({o+k*360/n:.0f})" fill="{c}" stroke="{m("#e0a5b8")}" stroke-width=".5"/>' for k in range(n))
    pet=(P(9,L*2,.2 if op==1 else .13,m(f),0)+P(8,L*1.45,.16,lt(m(f),.35),20)) if op else ''
    v=''.join(f'<path d="M0 0L{r*.86*math.cos(a/57.3):.1f} {r*.86*math.sin(a/57.3):.1f}"/>' for a in range(40,330,32))
    g,d=rad(m('#8fd28f'),1)
    return f'{d}<g transform="translate({x} {y})"><circle cx="5" cy="8" r="{r}" fill="#0d1c48" opacity=".25"/>'+A('bob',f'<path d="M0 0 {r*.94:.1f} {-r*.34:.1f}A{r} {r} 0 1 0 {r*.94:.1f} {r*.34:.1f}z" fill="{m("#4d9c60")}"/><path d="M0 0 {r*.86:.1f} {-r*.31:.1f}A{r*.92:.1f} {r*.92:.1f} 0 1 0 {r*.86:.1f} {r*.31:.1f}z" fill="url(#{g})"/><g stroke="{m("#3f8a54")}" stroke-width="1" opacity=".55">{v}</g>{pet}'+(f'<circle r="{r*.17:.1f}" fill="{m("#f4c65a")}"/><circle r="{r*.08:.1f}" fill="{m("#d98f3a")}"/>' if op else f'<circle cx="{-r*.3:.1f}" cy="{-r*.2:.1f}" r="2" fill="#fff" opacity=".6"/>'),dl,4)+'</g>'
def koi(x,y,rot,s,t,dl,a='#fff6ec',b='#e8703a'):
    m=lambda c:mix(c,*AMB[t]); c=f'c{next(_n)}'; B='M0 0C5-9 22-11 38-7c10 2 16 5 22 7-6 2-12 5-22 7C22 11 5 9 0 0z'
    return f'<g transform="translate({x} {y}) rotate({rot}) scale({s})">'+A('swim',f'<path d="{B}" transform="translate(6 9)" fill="#0d1c48" opacity=".22"/><g class="k-tail"><path d="M57 0c7-6 14-9 20-6-4 3-4 9 0 12-6 3-13 0-20-6z" fill="{m(a)}" opacity=".85"/></g><path d="M18-8c2-9 10-11 15-9-2 5-5 8-9 9zM18 8c2 9 10 11 15 9-2-5-5-8-9-9z" fill="{m(a)}" opacity=".8"/><clipPath id="{c}"><path d="{B}"/></clipPath><path d="{B}" fill="{m(a)}"/><g clip-path="url(#{c})" fill="{m(b)}"><ellipse cx="14" cy="-3" rx="8" ry="6"/><ellipse cx="34" cy="3" rx="9" ry="7"/><ellipse cx="50" cy="-2" rx="5" ry="4"/></g><circle cx="6" cy="-4.500" r="1.300" fill="#2a2030"/><circle cx="6" cy="4.500" r="1.300" fill="#2a2030"/>',dl,11)+'</g>'
def fern(x,y,rot,s,c,dl): 
    d=''.join(f'<path d="M0 {-q*9}c{w*.5:.0f}-9 {w:.0f}-9 {w*1.2:.0f}-5-{w*.3:.0f} 6-{w*.8:.0f} 7-{w*1.2:.0f} 5zM0 {-q*9}c-{w*.5:.0f}-9-{w:.0f}-9-{w*1.2:.0f}-5 {w*.3:.0f} 6 {w*.8:.0f} 7 {w*1.2:.0f} 5z" fill="{lt(c,.03*q)}"/>' for q in range(9) for w in [18-q*1.6])
    return f'<g transform="translate({x} {y}) rotate({rot}) scale({s})">'+A('sway',f'<path d="M0 0V-84" stroke="{dkn(c,.2)}" stroke-width="2"/>{d}',dl,4)+'</g>'
def dragonfly(x,y,t,dl): return f'<g transform="translate({x} {y})">'+A('swim',f'<g transform="rotate(28)">'+A('flap','<path d="M0-3c-6-8-20-10-24-6 4 6 16 8 24 6zM0-3c6-8 20-10 24-6-4 6-16 8-24 6zM0 2c-6-3-18 0-20 4 6 3 15 1 20-4zM0 2c6-3 18 0 20 4-6 3-15 1-20-4z" fill="#dff6ff" opacity=".8"/>',0,.18)+f'<path d="M0-6V22" stroke="{mix("#2f9bb0",*AMB[t])}" stroke-width="2.800" stroke-linecap="round"/><circle cy="-8" r="3" fill="{mix("#24788c",*AMB[t])}"/></g>',dl,6)+'</g>'
def jezirko(t,**_):
    C=dict(rano=('#b4d9d0','#a3cfc8','#6fb0ae','#fdebc8',.5,'#5fa39c'),den=('#257b8c','#2b8797','#1d6a80','#c9f2ee',.22,'#15566c'),zapad=('#4a4184','#76589a','#3d3a80','#ffb692',.45,'#2f2c6c'),noc=('#121a48','#1a2860','#0e1438','#8fa4ec',.18,'#090e2b'))[t]
    i,d=grad((0,C[0]),(.5,C[1]),(1,C[2])); m=lambda c:mix(c,*AMB[t]); nt=t=='noc'
    x=d+f'<rect width="390" height="430" fill="url(#{i})"/><g fill="{C[5]}" opacity=".38"><path d="M220 -10c0 50 30 90 70 84s50 36 110 14V-10z"/><path d="M-10 300c40-30 80 0 120 10s60 50 10 60-130 20-130 0z"/><path d="M250 330c40-20 110-30 150-10v70c-50 10-160-10-150-60z"/></g>'
    R=random.Random(12); x+='<g opacity=".34">'+''.join(ell(round(R.uniform(0,390)),round(R.uniform(230,392)),r:=round(R.uniform(4,13),1),round(r*.72,1),m(R.choice(['#8d9a94','#a7ada0','#737f86','#b6a890']))) for _ in range(34))+'</g>'
    x+=f'<g fill="{C[3]}" opacity="{C[4]}">'+A('drift','<path d="M-20 214c80-24 120 12 190-4s90-4 110 8c-60 22-120 6-170 16S20 242-20 232z"/>',2,12)+A('drift','<path d="M230 176c60-16 110-8 180-20v26c-70 10-140 12-180-6z"/>',7,10)+'</g>'
    caus=''.join(f'M{a} {b}q14-12 30-3t30-2q8 14-4 24t-26 6q-18 8-28-4t-2-21z' for a,b in [(20,240),(92,262),(168,236),(246,262),(300,290),(40,312),(118,338),(214,328),(310,350),(180,374),(250,212)])
    x+=A('bob',f'<path d="{caus}" fill="none" stroke="#fff" stroke-width="1.500" opacity="{dict(rano=.3,den=.26,zapad=.14,noc=.08)[t]}"/>',1,5)
    if nt: x+=nstars(30,190)+A('bob',glow(262,196,44,'#fbf0c4',.5)+'<circle cx="262" cy="196" r="15" fill="#fbf0c4" opacity=".9"/><path d="M240 190h44M244 201h38M250 207h26" stroke="#1a2860" stroke-width="1.600" opacity=".5"/>',0,4)
    if t=='zapad': x+=glow(262,196,64,'#ffd08a',.8)+glit(262,184,'#ffe9c0',.5,4)
    if t=='rano': x+=A('drift',ell(70,262,110,10,'#fff',.32),3,12)+A('drift',ell(330,232,90,8,'#fff',.32),8,10)
    x+=koi(236,230,24,.62,t,1)+koi(222,374,-16,.6,t,5,'#f6c667','#f09a3c')+koi(92,284,200,.5,t,8,'#fff6ec','#d9483a')
    x+='<g fill="none" stroke="#fff" stroke-width="1.600" opacity=".5">'+''.join(A('rip','<ellipse cx="198" cy="296" rx="92" ry="56"/>',q*1.7) for q in range(3))+'</g>'
    op=dict(rano=1,den=1,zapad=1,noc=.5)[t]
    x+=''.join(lily(*a[:4],t,op if a[4] else 0,q*.9) for q,a in enumerate([(44,258,22,'#fff3ec',1),(128,240,17,'#ffdbe8',1),(330,212,20,'#fff3ec',1),(352,276,23,'#f6c6e0',1),(84,328,24,'#ffe2c2',1),(286,354,23,'#fff3ec',1),(36,376,19,'#fff',0),(172,384,16,'#fff',0),(304,250,14,'#fff',0),(62,292,11,'#fff',0),(316,324,12,'#fff',0)]))
    x+=f'<g transform="translate(140 320) rotate(-24) scale(.86)">{A("swim",fishtop(t),3,8)}</g>'
    x+=''.join(A('drift',f'<ellipse cx="{a}" cy="{b}" rx="4.500" ry="2.400" transform="rotate({r} {a} {b})" fill="{m("#f9c6d6")}"/>',q*2,9) for q,(a,b,r) in enumerate([(160,262,20),(244,284,-30),(112,364,50),(260,312,10)]))
    g1,g2=m('#3f8f5c'),m('#5aa873'); x+=fern(-4,410,30,.9,g1,0)+fern(8,420,58,.8,g2,1)+fern(394,414,-34,.95,g1,2)+fern(384,424,-60,.8,g2,3)+fern(398,330,-62,.55,g1,1)+fern(-6,330,62,.5,g2,2)+''.join(f'<g transform="translate({a} {b}) scale({s_})">'+''.join(f'<circle cx="{7*math.cos(k*1.047):.1f}" cy="{7*math.sin(k*1.047):.1f}" r="5.500" fill="{m(c)}"/>' for k in range(6))+f'<circle r="5" fill="{lt(m(c),.3)}"/></g>' for a,b,s_,c in [(12,380,.9,'#e878a8'),(376,384,.9,'#a98be8'),(386,366,.7,'#c3a8f2')])
    if t in('zapad','noc'): x+=''.join(f'<g>{A("bob",A("tw",glow(a,b,24,"#ffcf70",.95),q,1.800)+f"""<path d="M{a-7} {b-6}h14l-2 13h-10z" fill="#ffdf94"/><path d="M{a-8} {b-7}h16v2h-16zM{a-6} {b+6}h12v2h-12z" fill="#8a5636"/><path d="M{a} {b-4}c3 4 3 8 0 8s-3-4 0-8z" fill="#ff9a45"/>""",q,3.500)}</g>' for q,(a,b) in enumerate([(176,206),(370,236)]))
    else: x+=dragonfly(226,250,t,2)
    if nt: x+=''.join(A('swim',A('tw',glow(a,b,8,'#e8ff9a',.95),q,1.5),q*2,9) for q,(a,b) in enumerate([(70,290),(262,318),(110,378),(320,380),(150,262)]))
    return x
ENV=dict(zatoka=('Zátoka',zatoka),utes=('Útes',utes),jezirko=('Jezírko',jezirko),jezero=('Horské jezero',jezero))
DARKTXT={('zatoka','rano'),('zatoka','den'),('jezero','rano'),('jezero','den'),('jezirko','rano')}
def svg(e,t,w=390,h=430,top=0,strip=False,left=0,vw=390,vh=None,abs_=True):
    return f'<svg aria-hidden="true" width="{w}" height="{h}" viewBox="{left} {top} {vw} {vh or h}" preserveAspectRatio="xMidYMid slice" style="{"position:absolute;inset:0;" if abs_ else ""}display:block">{ENV[e][1](t,strip=strip) if e=="utes" else ENV[e][1](t)}</svg>'
import re as _re
_svg=svg
def svg(e,t,w=390,h=430,top=0,strip=False,left=0,vw=390,vh=None,abs_=True,still=None):
    x=_svg(e,t,w,h,top,strip,left,vw,vh,abs_)
    if still if still is not None else (strip or w<390): x=_re.sub(r' class="k-[a-z]+"','',_re.sub(r' style="animation-[^"]*"','',x))
    return x
