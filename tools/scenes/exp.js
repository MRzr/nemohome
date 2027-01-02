const {chromium}=require('playwright'),fs=require('fs');
const names=process.argv.slice(2);
(async()=>{const b=await chromium.launch();
for(const n of names){
 const side=/-[lr]$/.test(n), K=side?2:3; // pole do stran v menším rozlišení
 const p=await b.newPage({viewport:{width:590,height:630},deviceScaleFactor:K});
 await p.goto('file:///tmp/nd/exp/'+n+'.html');
 const tree=await p.evaluate(()=>{
  const svg=document.getElementById('s'); let id=0; window.runs=[];
  const isA=e=>e.getAttribute&&/^k-/.test(e.getAttribute('class')||'');
  const A=[...svg.querySelectorAll('[class^="k-"]')].map(e=>{const a=e.getAnimations()[0];a.pause();return [e,a]});
  const anim=new Map(A);
  // rest: animations cancelled via style override
  const rest=e=>{e.style.animationName='none'};
  const info=new Map();
  // parents first at rest: sample each with all others off
  const saved=A.map(([e,a])=>{const t=a.effect.getTiming(),kf=a.effect.getKeyframes();return {e,t:{...t},kf}});
  saved.forEach(s=>rest(s.e));
  const M=m=>new DOMMatrix([m.a,m.b,m.c,m.d,m.e-100,m.f-100]);
  for(const s of saved){
   const P=M(s.e.parentNode.getScreenCTM());
   const an=s.e.animate(s.kf,{duration:s.t.duration,iterations:Infinity,direction:s.t.direction,easing:s.t.easing,fill:'both'}); an.pause();
   const cyc=s.t.duration*(s.t.direction==='alternate'?2:1);
   const nm=s.e.getAttribute('class').slice(2);
   const N={jump:56,splash:40,swim:24,shoot:50,rip:10,rise:16,puff:10,fly:1,once:1}[nm]||12;
   const ms=[],os=[];
   for(let i=0;i<=N;i++){an.currentTime=i===N?cyc-.01:cyc*i/N;
     const T=M(s.e.getScreenCTM()).multiply(P.inverse());
     ms.push([T.a,T.b,T.c,T.d,T.e,T.f].map(v=>+v.toFixed(4))); os.push(+(+getComputedStyle(s.e).opacity).toFixed(3));}
   an.cancel();
   const ph=(((-s.t.delay)%cyc)+cyc)%cyc;
   const c={k:nm,d:cyc/1000,p:+(ph/1000).toFixed(3)};
   if(ms.some(m=>JSON.stringify(m)!=='[1,0,0,1,0,0]'))c.m=ms; if(os.some(o=>o!==1))c.o=os;
   info.set(s.e,c);}
  const skip=new Set(['defs','linearGradient','radialGradient','clipPath','style']);
  const out=[]; let cur=null;
  const has=e=>e.querySelector&&(e.querySelector('[class^="k-"]')||isA(e));
  const flush=()=>{cur=null};
  const walk=(el,list)=>{for(const c of [...el.children]){ if(skip.has(c.tagName))continue;
    if(isA(c)){flush();const g={...info.get(c),c:[]};if(c.querySelector('[data-nemo]'))g.nemo=1;list.push(g);walk(c,g.c);flush();}
    else if(has(c)){const cp=c.getAttribute('clip-path'); if(cp){flush();const d=svg.querySelector(cp.slice(4,-1)+' path').getAttribute('d');const g={clip:+d.match(/v([\d.]+)H/)[1],c:[]};list.push(g);walk(c,g.c);flush();} else walk(c,list);}
    else {if(!cur){cur={r:window.runs.length};window.runs.push([]);list.push(cur)} window.runs[cur.r].push(c);}}};
  walk(svg,out);
  const st=document.createElement('style');st.textContent='#s *{visibility:hidden}#s clipPath,#s clipPath *{visibility:visible}#s .on,#s .on *{visibility:visible!important}';document.head.append(st);
  return out;});
 const nr=await p.evaluate(()=>runs.length); const rects=[];
 for(let i=0;i<nr;i++){const r=await p.evaluate(([i,lo])=>{document.querySelectorAll('.on').forEach(e=>e.classList.remove('on'));let x0=1e9,y0=1e9,x1=-1e9,y1=-1e9;for(const e of runs[i]){e.classList.add('on');const q=e.getBoundingClientRect();if(!q.width&&!q.height)continue;x0=Math.min(x0,q.left);y0=Math.min(y0,q.top);x1=Math.max(x1,q.right);y1=Math.max(y1,q.bottom)}
   x0=Math.floor(Math.max(lo,x0-6));y0=Math.floor(Math.max(0,y0-6));x1=Math.ceil(Math.min(590-lo,x1+6));y1=Math.ceil(Math.min(630,y1+6));return [x0,y0,x1-x0,y1-y0]},[i,side?84:0]);
  if(r[2]<=0||r[3]<=0){rects.push(null);continue}
  await p.screenshot({path:`out/${n}-${i}.png`,omitBackground:true,clip:{x:r[0],y:r[1],width:r[2],height:r[3]}});rects.push([r[0]-100,r[1]-100,r[2],r[3]]);}
 fs.writeFileSync(`out/${n}.json`,JSON.stringify({tree,rects}));console.log(n,nr);await p.close(); if(side)continue;
 const q=await b.newPage({viewport:{width:390,height:172},deviceScaleFactor:3});await q.goto('file:///tmp/nd/exp/strip-'+n+'.html');await q.screenshot({path:`out/strip-${n}.png`});await q.close();
}await b.close()})()
